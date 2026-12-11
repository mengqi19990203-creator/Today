from __future__ import annotations

import os
import sqlite3
from contextlib import asynccontextmanager
from datetime import date, datetime
from pathlib import Path
from zoneinfo import ZoneInfo

from fastapi import Depends, FastAPI, Header, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from fastapi import Request

from . import db, online_words
from .schemas import (
    HealthModel,
    LearnedTodayModel,
    MeModel,
    StudyPlanModel,
    TodayModel,
    UpdateMeRequest,
    UpdateStudyPlanRequest,
    WorkoutCompleteRequest,
    WorkoutHistoryModel,
    WorkoutRecordModel,
)

SHANGHAI = ZoneInfo("Asia/Shanghai")
WORKOUT_PLANS = {
    "indoor-main": ("室内轻有氧 + 拉伸", 20),
    "outdoor-walk": ("出门走走", 30),
    "neck": ("肩颈放松", 8),
    "core": ("核心唤醒", 10),
    "sleep": ("睡前拉伸", 12),
}


def local_today() -> date:
    return datetime.now(SHANGHAI).date()


def create_app(db_path: str | Path | None = None) -> FastAPI:
    database_path = Path(
        db_path
        or os.environ.get("DAILY_BLOOM_DB")
        or db.DEFAULT_DB_PATH
    )

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        db.init_db(app.state.db_path)
        online_words.initial_sync(app.state.db_path)
        yield

    app = FastAPI(
        title="Today API",
        version="0.1.0",
        description="每日单词、学习进度和运动打卡的最小同步后端。",
        lifespan=lifespan,
    )
    app.state.db_path = database_path
    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=False,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    def get_db(request: Request):
        conn = db.connect(request.app.state.db_path)
        try:
            yield conn
        finally:
            conn.close()

    def current_device_id(
        x_device_id: str | None = Header(default=None, alias="X-Device-ID"),
    ) -> str:
        device_id = (x_device_id or "").strip()
        if len(device_id) < 8:
            raise HTTPException(status_code=401, detail="缺少有效的 X-Device-ID")
        return device_id

    def current_user(
        device_id: str = Depends(current_device_id),
        conn: sqlite3.Connection = Depends(get_db),
    ) -> sqlite3.Row:
        return db.ensure_user(conn, device_id)

    def resolve_day(day: date | None) -> str:
        return (day or local_today()).isoformat()

    def today_response(
        conn: sqlite3.Connection,
        user: sqlite3.Row,
        day: str,
    ) -> TodayModel:
        try:
            return TodayModel(**db.today_payload(conn, user["id"], day))
        except db.PlanError as error:
            raise HTTPException(
                status_code=error.status_code,
                detail=error.message,
            ) from error

    @app.get("/health", response_model=HealthModel)
    def health() -> HealthModel:
        return HealthModel(status="ok", service="today-backend")

    @app.get("/api/v1/today", response_model=TodayModel)
    def get_today(
        request: Request,
        day: date | None = None,
        user: sqlite3.Row = Depends(current_user),
        conn: sqlite3.Connection = Depends(get_db),
    ) -> TodayModel:
        # 到刷新时间就顺手在后台更新词库；今天的词单快照不会因此变化。
        online_words.schedule_remote_sync(request.app.state.db_path)
        return today_response(conn, user, resolve_day(day))

    @app.get("/api/v1/today/learned", response_model=LearnedTodayModel)
    def get_learned_today(
        day: date | None = None,
        user: sqlite3.Row = Depends(current_user),
        conn: sqlite3.Connection = Depends(get_db),
    ) -> LearnedTodayModel:
        return LearnedTodayModel(
            **db.learned_today_payload(conn, user["id"], resolve_day(day))
        )

    @app.get("/api/v1/words")
    def list_words(
        user: sqlite3.Row = Depends(current_user),
        conn: sqlite3.Connection = Depends(get_db),
    ) -> list[dict]:
        return db.all_words(conn)

    @app.get("/api/v1/words/status")
    def words_status(
        user: sqlite3.Row = Depends(current_user),
        conn: sqlite3.Connection = Depends(get_db),
    ) -> dict:
        return online_words.remote_status(conn)

    @app.post("/api/v1/words/{word_id}/review", response_model=TodayModel)
    def review_word(
        word_id: str,
        day: date | None = None,
        user: sqlite3.Row = Depends(current_user),
        conn: sqlite3.Connection = Depends(get_db),
    ) -> TodayModel:
        day_string = resolve_day(day)
        if not db.add_review(conn, user["id"], word_id, day_string):
            raise HTTPException(status_code=404, detail="单词不存在")
        return today_response(conn, user, day_string)

    @app.post("/api/v1/sentences/{sentence_id}/learn", response_model=TodayModel)
    def learn_sentence(
        sentence_id: str,
        day: date | None = None,
        user: sqlite3.Row = Depends(current_user),
        conn: sqlite3.Connection = Depends(get_db),
    ) -> TodayModel:
        day_string = resolve_day(day)
        if not db.learn_sentence(conn, user["id"], sentence_id, day_string):
            raise HTTPException(status_code=404, detail="句子不存在")
        return today_response(conn, user, day_string)

    @app.post("/api/v1/workouts/{plan_id}/complete", response_model=TodayModel)
    def complete_workout(
        plan_id: str,
        payload: WorkoutCompleteRequest | None = None,
        day: date | None = None,
        user: sqlite3.Row = Depends(current_user),
        conn: sqlite3.Connection = Depends(get_db),
    ) -> TodayModel:
        plan = WORKOUT_PLANS.get(plan_id)
        if plan is None:
            raise HTTPException(status_code=404, detail="训练计划不存在")

        title, default_minutes = plan
        minutes = payload.minutes if payload and payload.minutes > 0 else default_minutes
        day_string = resolve_day(day)
        db.complete_workout(
            conn,
            user["id"],
            day_string,
            plan_id=plan_id,
            title=title,
            minutes=minutes,
        )
        return today_response(conn, user, day_string)

    @app.get("/api/v1/workouts", response_model=WorkoutHistoryModel)
    def list_workouts(
        limit: int = Query(default=21, ge=1, le=60),
        user: sqlite3.Row = Depends(current_user),
        conn: sqlite3.Connection = Depends(get_db),
    ) -> WorkoutHistoryModel:
        return WorkoutHistoryModel(
            items=[
                WorkoutRecordModel(**item)
                for item in db.workout_history(conn, user["id"], limit=limit)
            ]
        )

    @app.post("/api/v1/checkins", response_model=TodayModel)
    def create_checkin(
        day: date | None = None,
        user: sqlite3.Row = Depends(current_user),
        conn: sqlite3.Connection = Depends(get_db),
    ) -> TodayModel:
        day_string = resolve_day(day)
        db.check_in(conn, user["id"], day_string)
        return today_response(conn, user, day_string)

    @app.get("/api/v1/me", response_model=MeModel)
    def get_me(user: sqlite3.Row = Depends(current_user)) -> MeModel:
        return MeModel(id=user["id"], display_name=user["display_name"])

    @app.patch("/api/v1/me", response_model=MeModel)
    def update_me(
        payload: UpdateMeRequest,
        user: sqlite3.Row = Depends(current_user),
        conn: sqlite3.Connection = Depends(get_db),
    ) -> MeModel:
        display_name = payload.display_name.strip()
        if not display_name:
            raise HTTPException(status_code=400, detail="昵称不能为空")

        conn.execute(
            "UPDATE users SET display_name = ? WHERE id = ?",
            (display_name, user["id"]),
        )
        conn.commit()
        return MeModel(id=user["id"], display_name=display_name)

    @app.get("/api/v1/study-plan", response_model=StudyPlanModel)
    def get_study_plan(
        user: sqlite3.Row = Depends(current_user),
        conn: sqlite3.Connection = Depends(get_db),
    ) -> StudyPlanModel:
        return StudyPlanModel(
            **db.study_plan_payload(conn, user["id"])
        )

    @app.patch("/api/v1/study-plan", response_model=StudyPlanModel)
    def update_study_plan(
        payload: UpdateStudyPlanRequest,
        day: date | None = None,
        user: sqlite3.Row = Depends(current_user),
        conn: sqlite3.Connection = Depends(get_db),
    ) -> StudyPlanModel:
        try:
            result = db.update_study_plan(
                conn,
                user["id"],
                payload.word_goal,
                payload.sentence_goal,
                resolve_day(day),
            )
        except db.PlanError as error:
            raise HTTPException(
                status_code=error.status_code,
                detail=error.message,
            ) from error
        return StudyPlanModel(**result)

    return app


app = create_app()
