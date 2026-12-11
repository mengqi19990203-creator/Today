from __future__ import annotations

import sqlite3
from datetime import date, timedelta

import pytest
from fastapi.testclient import TestClient

from app.main import create_app

DEVICE_A = "device-aaaa-1111"
DEVICE_B = "device-bbbb-2222"
DAY = "2026-11-09"
NEXT_DAY = "2026-11-10"


@pytest.fixture()
def client(tmp_path, monkeypatch):
    # 测试不访问网络，也不让后台同步线程碰临时数据库。
    monkeypatch.setenv("TODAY_REMOTE_SYNC", "0")
    app = create_app(tmp_path / "test.db")
    with TestClient(app) as test_client:
        yield test_client


def headers(device_id: str = DEVICE_A) -> dict[str, str]:
    return {"X-Device-ID": device_id}


def test_health(client):
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"


def test_today_bootstraps_user_and_returns_words(client):
    response = client.get(f"/api/v1/today?day={DAY}", headers=headers())
    assert response.status_code == 200

    payload = response.json()
    assert payload["day"] == DAY
    assert payload["word"]["id"]
    assert len(payload["queue"]) == 4
    assert payload["progress"] == {
        "learned_today": 0,
        "learned_total_today": 0,
        "daily_goal": 15,
        "workout_done": False,
        "checked_in": False,
        "streak": 0,
    }
    assert "partner" not in payload
    assert payload["learn"]["extra_words"]
    plan_ids = {word["id"] for word in payload["learn"]["words"]}
    assert all(
        word["id"] not in plan_ids for word in payload["learn"]["extra_words"]
    )


def test_review_and_workout_auto_check_in(client):
    today = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    word_id = today["word"]["id"]

    response = client.post(
        f"/api/v1/words/{word_id}/review?day={DAY}",
        headers=headers(),
    )
    assert response.status_code == 200
    progress = response.json()["progress"]
    assert progress["learned_today"] == 1
    assert progress["checked_in"] is False

    response = client.post(
        f"/api/v1/workouts/indoor-main/complete?day={DAY}",
        headers=headers(),
    )
    assert response.status_code == 200
    progress = response.json()["progress"]
    assert progress["workout_done"] is True
    assert progress["checked_in"] is True
    assert progress["streak"] == 1

    tomorrow = client.get(
        f"/api/v1/today?day={NEXT_DAY}",
        headers=headers(),
    ).json()
    assert tomorrow["progress"]["learned_today"] == 0
    assert tomorrow["progress"]["streak"] == 1

    later = client.get(
        "/api/v1/today?day=2026-11-11",
        headers=headers(),
    ).json()
    assert later["progress"]["streak"] == 0


def test_review_is_idempotent_per_day(client):
    word_id = client.get(
        f"/api/v1/today?day={DAY}",
        headers=headers(),
    ).json()["word"]["id"]

    for _ in range(2):
        response = client.post(
            f"/api/v1/words/{word_id}/review?day={DAY}",
            headers=headers(),
        )
        assert response.status_code == 200

    assert response.json()["progress"]["learned_today"] == 1
    reviewed_word = next(
        word
        for word in response.json()["learn"]["words"]
        if word["id"] == word_id
    )
    assert reviewed_word["is_reviewed_today"] is True


def test_unknown_word_returns_404(client):
    response = client.post(
        f"/api/v1/words/not-a-word/review?day={DAY}",
        headers=headers(),
    )
    assert response.status_code == 404


def test_unknown_workout_returns_404(client):
    response = client.post(
        f"/api/v1/workouts/dance/complete?day={DAY}",
        headers=headers(),
    )
    assert response.status_code == 404


def test_workout_minutes_and_history(client):
    response = client.post(
        f"/api/v1/workouts/outdoor-walk/complete?day={DAY}",
        headers=headers(),
        json={"minutes": 32},
    )
    assert response.status_code == 200
    assert response.json()["progress"]["workout_done"] is True

    history = client.get(
        "/api/v1/workouts?limit=7",
        headers=headers(),
    )
    assert history.status_code == 200

    items = history.json()["items"]
    assert len(items) == 1
    assert items[0]["day"] == DAY
    assert items[0]["plan_id"] == "outdoor-walk"
    assert items[0]["title"] == "出门走走"
    assert items[0]["minutes"] == 32
    assert items[0]["created_at"]


def test_workout_history_keeps_latest_session_of_the_day(client):
    client.post(
        f"/api/v1/workouts/indoor-main/complete?day={DAY}",
        headers=headers(),
        json={"minutes": 20},
    )
    client.post(
        f"/api/v1/workouts/core/complete?day={DAY}",
        headers=headers(),
        json={"minutes": 9},
    )

    items = client.get("/api/v1/workouts", headers=headers()).json()["items"]
    assert len(items) == 1
    assert items[0]["plan_id"] == "core"
    assert items[0]["title"] == "核心唤醒"
    assert items[0]["minutes"] == 9


def test_workout_minutes_are_clamped_to_valid_range(client):
    negative = client.post(
        f"/api/v1/workouts/indoor-main/complete?day={DAY}",
        headers=headers(),
        json={"minutes": -5},
    )
    assert negative.status_code == 422

    huge = client.post(
        f"/api/v1/workouts/indoor-main/complete?day={DAY}",
        headers=headers(),
        json={"minutes": 500},
    )
    assert huge.status_code == 422

    fallback = client.post(
        f"/api/v1/workouts/indoor-main/complete?day={DAY}",
        headers=headers(),
        json={"minutes": 0},
    )
    assert fallback.status_code == 200
    item = client.get("/api/v1/workouts", headers=headers()).json()["items"][0]
    assert item["minutes"] == 20


def test_workout_history_is_scoped_to_the_device(client):
    client.post(
        f"/api/v1/workouts/indoor-main/complete?day={DAY}",
        headers=headers(),
        json={"minutes": 20},
    )

    other = client.get(
        "/api/v1/workouts",
        headers=headers(DEVICE_B),
    )
    assert other.status_code == 200
    assert other.json()["items"] == []


def test_explicit_checkin(client):
    response = client.post(
        f"/api/v1/checkins?day={DAY}",
        headers=headers(),
    )
    assert response.status_code == 200
    assert response.json()["progress"]["checked_in"] is True
    assert response.json()["progress"]["streak"] == 1


def test_missing_device_id_is_rejected(client):
    response = client.get(f"/api/v1/today?day={DAY}")
    assert response.status_code == 401


def test_default_display_name_is_neutral(client):
    me = client.get("/api/v1/me", headers=headers())
    assert me.status_code == 200
    assert me.json()["display_name"] == "小晴"


def test_nickname_is_trimmed(client):
    updated = client.patch(
        "/api/v1/me",
        headers=headers(),
        json={"display_name": "  小晴  "},
    )
    assert updated.status_code == 200
    assert updated.json()["display_name"] == "小晴"

    empty = client.patch(
        "/api/v1/me",
        headers=headers(),
        json={"display_name": "   "},
    )
    assert empty.status_code == 400

    me = client.get("/api/v1/me", headers=headers())
    assert me.status_code == 200
    assert me.json()["display_name"] == "小晴"


def _learn_ids(payload: dict) -> list[str]:
    return [word["id"] for word in payload["learn"]["words"]]


def _open_db(client: TestClient) -> sqlite3.Connection:
    conn = sqlite3.connect(client.app.state.db_path)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON")
    return conn


def _shrink_library(client: TestClient, keep_ids: list[str]) -> None:
    conn = _open_db(client)
    placeholders = ",".join("?" for _ in keep_ids)
    conn.execute(
        f"DELETE FROM words WHERE id NOT IN ({placeholders})",
        keep_ids,
    )
    conn.commit()
    conn.close()


def test_first_day_plan_has_fifteen_new_words(client):
    payload = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    learn = payload["learn"]

    assert learn["goal"] == 15
    assert len(learn["words"]) == 15
    assert len(set(_learn_ids(payload))) == 15
    assert learn["new_count"] == 15
    assert learn["review_count"] == 0
    assert learn["learned_count"] == 0
    assert all(word["is_new"] is True for word in learn["words"])
    assert all(word["is_reviewed_today"] is False for word in learn["words"])


def test_plan_is_stable_within_a_day(client):
    first = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    second = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()

    assert _learn_ids(first) == _learn_ids(second)
    assert [word["is_new"] for word in first["learn"]["words"]] == [
        word["is_new"] for word in second["learn"]["words"]
    ]


def test_plan_does_not_drift_after_reviewing_a_word(client):
    before = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    word_id = before["learn"]["words"][0]["id"]

    reviewed = client.post(
        f"/api/v1/words/{word_id}/review?day={DAY}",
        headers=headers(),
    ).json()

    assert _learn_ids(reviewed) == _learn_ids(before)
    assert reviewed["learn"]["learned_count"] == 1
    assert reviewed["progress"]["learned_today"] == 1
    reviewed_word = next(
        word for word in reviewed["learn"]["words"] if word["id"] == word_id
    )
    assert reviewed_word["is_reviewed_today"] is True


def test_today_word_and_queue_follow_unlearned_plan_words(client):
    payload = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    words = payload["learn"]["words"]
    unlearned = [word for word in words if not word["is_reviewed_today"]]

    assert payload["word"]["id"] == unlearned[0]["id"]
    assert [word["id"] for word in payload["queue"]] == [
        word["id"] for word in unlearned[1:5]
    ]


def test_second_day_plan_is_five_new_and_ten_reviews(client):
    day_one = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    for word in day_one["learn"]["words"]:
        response = client.post(
            f"/api/v1/words/{word['id']}/review?day={DAY}",
            headers=headers(),
        )
        assert response.status_code == 200

    day_two = client.get(f"/api/v1/today?day={NEXT_DAY}", headers=headers()).json()
    learn = day_two["learn"]
    ids = _learn_ids(day_two)

    assert len(ids) == 15
    assert len(set(ids)) == 15
    assert learn["new_count"] == 5
    assert learn["review_count"] == 10
    assert learn["learned_count"] == 0

    day_one_ids = {word["id"] for word in day_one["learn"]["words"]}
    review_ids = {
        word["id"] for word in learn["words"] if word["is_new"] is False
    }
    assert review_ids.issubset(day_one_ids)


def test_eight_days_of_fifteen_distinct_words(client):
    start = date.fromisoformat(DAY)
    for offset in range(8):
        day = (start + timedelta(days=offset)).isoformat()
        payload = client.get(f"/api/v1/today?day={day}", headers=headers()).json()
        ids = _learn_ids(payload)
        assert len(ids) == 15
        assert len(set(ids)) == 15

        for word_id in ids:
            response = client.post(
                f"/api/v1/words/{word_id}/review?day={day}",
                headers=headers(),
            )
            assert response.status_code == 200

        completed = client.get(
            f"/api/v1/today?day={day}",
            headers=headers(),
        ).json()
        assert completed["learn"]["learned_count"] == 15
        assert completed["progress"]["learned_today"] == 15
        assert _learn_ids(completed) == ids


def test_learned_count_only_counts_plan_words(client):
    payload = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    plan_ids = set(_learn_ids(payload))

    all_words = client.get("/api/v1/words", headers=headers()).json()
    outside_word = next(word for word in all_words if word["id"] not in plan_ids)

    reviewed = client.post(
        f"/api/v1/words/{outside_word['id']}/review?day={DAY}",
        headers=headers(),
    ).json()

    assert reviewed["learn"]["learned_count"] == 0
    assert reviewed["progress"]["learned_today"] == 0
    assert reviewed["progress"]["learned_total_today"] == 1


def test_extra_words_support_continue_learning(client):
    today = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    plan_ids = {word["id"] for word in today["learn"]["words"]}
    extra_words = today["learn"]["extra_words"]

    assert extra_words
    assert all(word["id"] not in plan_ids for word in extra_words)
    assert all(word["is_reviewed_today"] is False for word in extra_words)
    assert today["progress"]["learned_total_today"] == 0

    word_id = extra_words[0]["id"]
    reviewed = client.post(
        f"/api/v1/words/{word_id}/review?day={DAY}",
        headers=headers(),
    ).json()

    assert reviewed["learn"]["learned_count"] == 0
    assert reviewed["progress"]["learned_today"] == 0
    assert reviewed["progress"]["learned_total_today"] == 1
    learned_extra = next(
        word
        for word in reviewed["learn"]["extra_words"]
        if word["id"] == word_id
    )
    assert learned_extra["is_reviewed_today"] is True


def test_sentence_plan_and_learning(client):
    today = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    plan = today["sentences"]

    assert plan["goal"] == 5
    assert len(plan["items"]) == 5
    assert plan["learned_count"] == 0
    assert all(item["is_learned_today"] is False for item in plan["items"])
    assert all(item["sentence"] for item in plan["items"])
    assert all(item["translation"] for item in plan["items"])

    sentence_id = plan["items"][0]["id"]
    learned = client.post(
        f"/api/v1/sentences/{sentence_id}/learn?day={DAY}",
        headers=headers(),
    )
    assert learned.status_code == 200
    assert learned.json()["sentences"]["learned_count"] == 1

    again = client.post(
        f"/api/v1/sentences/{sentence_id}/learn?day={DAY}",
        headers=headers(),
    )
    assert again.status_code == 200
    assert again.json()["sentences"]["learned_count"] == 1

    unknown = client.post(
        f"/api/v1/sentences/not-a-word/learn?day={DAY}",
        headers=headers(),
    )
    assert unknown.status_code == 404


def test_learned_today_lists_words_and_sentences(client):
    today = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    word_id = today["learn"]["words"][0]["id"]
    extra_id = next(
        word["id"]
        for word in today["learn"]["extra_words"]
        if word["id"] not in {item["id"] for item in today["learn"]["words"]}
    )
    sentence_id = today["sentences"]["items"][0]["id"]

    client.post(
        f"/api/v1/words/{word_id}/review?day={DAY}",
        headers=headers(),
    )
    client.post(
        f"/api/v1/words/{extra_id}/review?day={DAY}",
        headers=headers(),
    )
    client.post(
        f"/api/v1/sentences/{sentence_id}/learn?day={DAY}",
        headers=headers(),
    )

    learned = client.get(
        f"/api/v1/today/learned?day={DAY}",
        headers=headers(),
    )
    assert learned.status_code == 200

    payload = learned.json()
    assert payload["day"] == DAY
    assert {word["id"] for word in payload["words"]} == {word_id, extra_id}
    assert [item["id"] for item in payload["sentences"]] == [sentence_id]
    assert all(word["is_reviewed"] is True for word in payload["words"])
    assert payload["sentences"][0]["is_learned_today"] is True


def test_short_review_pool_is_filled_with_new_words(client):
    all_words = client.get("/api/v1/words", headers=headers()).json()
    keep_ids = [word["id"] for word in all_words[:15]]
    user_id = client.get("/api/v1/me", headers=headers()).json()["id"]

    _shrink_library(client, keep_ids)

    conn = _open_db(client)
    for word_id in keep_ids[:12]:
        conn.execute(
            """
            INSERT INTO reviews (user_id, word_id, day, created_at)
            VALUES (?, ?, ?, ?)
            """,
            (user_id, word_id, "2026-11-08", "2026-11-08T08:00:00+00:00"),
        )
    conn.commit()
    conn.close()

    payload = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    learn = payload["learn"]

    assert len(learn["words"]) == 15
    assert learn["new_count"] == 3
    assert learn["review_count"] == 12
    assert len(set(_learn_ids(payload))) == 15


def test_library_smaller_than_goal_returns_error(client):
    all_words = client.get("/api/v1/words", headers=headers()).json()
    keep_ids = [word["id"] for word in all_words[:10]]
    _shrink_library(client, keep_ids)

    response = client.get(f"/api/v1/today?day={DAY}", headers=headers())
    assert response.status_code == 409
    assert "词库数量不足" in response.json()["detail"]


def test_study_plan_settings_adjust_today_plan(client):
    defaults = client.get("/api/v1/study-plan", headers=headers()).json()
    assert defaults == {"word_goal": 15, "sentence_goal": 5}

    updated = client.patch(
        f"/api/v1/study-plan?day={DAY}",
        headers=headers(),
        json={"word_goal": 10, "sentence_goal": 3},
    )
    assert updated.status_code == 200
    assert updated.json() == {"word_goal": 10, "sentence_goal": 3}

    other_user = client.get(
        "/api/v1/study-plan",
        headers=headers(DEVICE_B),
    ).json()
    assert other_user == {"word_goal": 15, "sentence_goal": 5}

    today = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    assert today["learn"]["goal"] == 10
    assert len(today["learn"]["words"]) == 10
    assert today["progress"]["daily_goal"] == 10
    assert today["sentences"]["goal"] == 3
    assert len(today["sentences"]["items"]) == 3


def test_reducing_word_goal_keeps_words_already_learned_today(client):
    today = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    learned_ids = [word["id"] for word in today["learn"]["words"][:6]]
    for word_id in learned_ids:
        client.post(
            f"/api/v1/words/{word_id}/review?day={DAY}",
            headers=headers(),
        )

    client.patch(
        f"/api/v1/study-plan?day={DAY}",
        headers=headers(),
        json={"word_goal": 5, "sentence_goal": 5},
    )

    adjusted = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    adjusted_ids = {word["id"] for word in adjusted["learn"]["words"]}
    assert set(learned_ids) <= adjusted_ids
    assert adjusted["learn"]["goal"] == 6
    assert len(adjusted["learn"]["words"]) == 6
    assert adjusted["learn"]["learned_count"] == 6
    assert adjusted["progress"]["daily_goal"] == 6

    tomorrow = client.get(
        f"/api/v1/today?day={NEXT_DAY}",
        headers=headers(),
    ).json()
    assert tomorrow["learn"]["goal"] == 5
    assert len(tomorrow["learn"]["words"]) == 5


def test_reducing_sentence_goal_keeps_sentences_already_read_today(client):
    today = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    learned_ids = [item["id"] for item in today["sentences"]["items"][:3]]
    for sentence_id in learned_ids:
        client.post(
            f"/api/v1/sentences/{sentence_id}/learn?day={DAY}",
            headers=headers(),
        )

    client.patch(
        f"/api/v1/study-plan?day={DAY}",
        headers=headers(),
        json={"word_goal": 15, "sentence_goal": 2},
    )

    adjusted = client.get(f"/api/v1/today?day={DAY}", headers=headers()).json()
    adjusted_ids = {item["id"] for item in adjusted["sentences"]["items"]}
    assert set(learned_ids) <= adjusted_ids
    assert adjusted["sentences"]["goal"] == 3
    assert adjusted["sentences"]["learned_count"] == 3

    tomorrow = client.get(
        f"/api/v1/today?day={NEXT_DAY}",
        headers=headers(),
    ).json()
    assert tomorrow["sentences"]["goal"] == 2
    assert len(tomorrow["sentences"]["items"]) == 2


def test_study_plan_rejects_out_of_range_values(client):
    response = client.patch(
        f"/api/v1/study-plan?day={DAY}",
        headers=headers(),
        json={"word_goal": 4, "sentence_goal": 0},
    )
    assert response.status_code == 422

    response = client.patch(
        f"/api/v1/study-plan?day={DAY}",
        headers=headers(),
        json={"word_goal": 51, "sentence_goal": 21},
    )
    assert response.status_code == 422
