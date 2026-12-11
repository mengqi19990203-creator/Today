from __future__ import annotations

import hashlib
import json
import os
import sqlite3
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

DEFAULT_DB_PATH = Path(__file__).resolve().parent.parent / "data" / "daily_bloom.db"
DEFAULT_WORD_GOAL = max(5, int(os.environ.get("DAILY_GOAL", "15")))
DEFAULT_SENTENCE_GOAL = max(1, int(os.environ.get("SENTENCE_GOAL", "5")))
NEW_WORDS_TARGET = 5

SCHEMA = """
CREATE TABLE IF NOT EXISTS users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    device_id TEXT NOT NULL UNIQUE,
    display_name TEXT NOT NULL DEFAULT '小晴',
    word_goal INTEGER NOT NULL DEFAULT 15,
    sentence_goal INTEGER NOT NULL DEFAULT 5,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS words (
    id TEXT PRIMARY KEY,
    spelling TEXT NOT NULL,
    phonetic TEXT NOT NULL,
    part_of_speech TEXT NOT NULL,
    meaning TEXT NOT NULL,
    example TEXT NOT NULL,
    example_translation TEXT NOT NULL,
    tag TEXT NOT NULL,
    sort_order INTEGER NOT NULL,
    source TEXT NOT NULL DEFAULT 'local'
);

CREATE TABLE IF NOT EXISTS remote_meta (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS reviews (
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    word_id TEXT NOT NULL REFERENCES words(id) ON DELETE CASCADE,
    day TEXT NOT NULL,
    created_at TEXT NOT NULL,
    PRIMARY KEY (user_id, word_id, day)
);

CREATE TABLE IF NOT EXISTS daily_stats (
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    day TEXT NOT NULL,
    workout_done INTEGER NOT NULL DEFAULT 0,
    checked_in INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (user_id, day)
);

CREATE TABLE IF NOT EXISTS daily_plans (
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    day TEXT NOT NULL,
    word_ids TEXT NOT NULL,
    is_new_flags TEXT NOT NULL,
    created_at TEXT NOT NULL,
    PRIMARY KEY (user_id, day)
);

CREATE TABLE IF NOT EXISTS workouts (
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    day TEXT NOT NULL,
    plan_id TEXT NOT NULL,
    title TEXT NOT NULL DEFAULT '',
    minutes INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL,
    PRIMARY KEY (user_id, day)
);

CREATE TABLE IF NOT EXISTS sentence_reviews (
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    sentence_id TEXT NOT NULL REFERENCES words(id) ON DELETE CASCADE,
    day TEXT NOT NULL,
    created_at TEXT NOT NULL,
    PRIMARY KEY (user_id, sentence_id, day)
);

CREATE INDEX IF NOT EXISTS idx_reviews_user_day
    ON reviews(user_id, day);

CREATE INDEX IF NOT EXISTS idx_daily_stats_user_day
    ON daily_stats(user_id, day);

CREATE INDEX IF NOT EXISTS idx_workouts_user_day
    ON workouts(user_id, day);

CREATE INDEX IF NOT EXISTS idx_sentence_reviews_user_day
    ON sentence_reviews(user_id, day);
"""


class PlanError(Exception):
    """今日词单无法按规则生成。"""

    def __init__(self, message: str, status_code: int = 409) -> None:
        super().__init__(message)
        self.message = message
        self.status_code = status_code


def connect(db_path: str | Path = DEFAULT_DB_PATH) -> sqlite3.Connection:
    path = Path(db_path)
    path.parent.mkdir(parents=True, exist_ok=True)

    conn = sqlite3.connect(str(path), timeout=10, check_same_thread=False)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON")
    conn.execute("PRAGMA journal_mode = WAL")
    return conn


def _ensure_column(
    conn: sqlite3.Connection,
    table: str,
    column: str,
    definition: str,
) -> None:
    """给旧版本数据库补上新增列。"""
    columns = {
        row["name"]
        for row in conn.execute(f"PRAGMA table_info({table})").fetchall()
    }
    if column not in columns:
        conn.execute(f"ALTER TABLE {table} ADD COLUMN {column} {definition}")


def init_db(db_path: str | Path = DEFAULT_DB_PATH) -> None:
    conn = connect(db_path)
    try:
        conn.executescript(SCHEMA)
        _ensure_column(
            conn,
            "users",
            "word_goal",
            f"INTEGER NOT NULL DEFAULT {DEFAULT_WORD_GOAL}",
        )
        _ensure_column(
            conn,
            "users",
            "sentence_goal",
            f"INTEGER NOT NULL DEFAULT {DEFAULT_SENTENCE_GOAL}",
        )
        _ensure_column(
            conn,
            "words",
            "source",
            "TEXT NOT NULL DEFAULT 'local'",
        )
        seed_words(conn)
        # 邀请/配对功能已移除，清理旧版本遗留的表。
        conn.execute("DROP TABLE IF EXISTS couples")
        # 旧版本自动创建的默认昵称统一改成中性称呼。
        conn.execute(
            "UPDATE users SET display_name = ? WHERE display_name = ?",
            ("小晴", "宝贝"),
        )
        conn.commit()
    finally:
        conn.close()


def seed_words(conn: sqlite3.Connection) -> None:
    from .seed import WORDS

    for index, word in enumerate(WORDS):
        conn.execute(
            """
            INSERT INTO words (
                id, spelling, phonetic, part_of_speech, meaning,
                example, example_translation, tag, sort_order, source
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'local')
            ON CONFLICT(id) DO UPDATE SET
                spelling = excluded.spelling,
                phonetic = excluded.phonetic,
                part_of_speech = excluded.part_of_speech,
                meaning = excluded.meaning,
                example = excluded.example,
                example_translation = excluded.example_translation,
                tag = excluded.tag,
                sort_order = excluded.sort_order,
                source = 'local'
            """,
            (
                word["id"],
                word["spelling"],
                word["phonetic"],
                word["part_of_speech"],
                word["meaning"],
                word["example"],
                word["example_translation"],
                word["tag"],
                index,
            ),
        )


def ensure_user(
    conn: sqlite3.Connection,
    device_id: str,
    display_name: str = "小晴",
) -> sqlite3.Row:
    row = conn.execute(
        "SELECT * FROM users WHERE device_id = ?",
        (device_id,),
    ).fetchone()
    if row is not None:
        return row

    try:
        conn.execute(
            """
            INSERT INTO users (
                device_id, display_name, word_goal, sentence_goal, created_at
            ) VALUES (?, ?, ?, ?, ?)
            """,
            (
                device_id,
                display_name,
                DEFAULT_WORD_GOAL,
                DEFAULT_SENTENCE_GOAL,
                utc_now(),
            ),
        )
        conn.commit()
    except sqlite3.IntegrityError:
        pass

    return conn.execute(
        "SELECT * FROM users WHERE device_id = ?",
        (device_id,),
    ).fetchone()


def user_goals(conn: sqlite3.Connection, user_id: int) -> tuple[int, int]:
    row = conn.execute(
        "SELECT word_goal, sentence_goal FROM users WHERE id = ?",
        (user_id,),
    ).fetchone()
    if row is None:
        return DEFAULT_WORD_GOAL, DEFAULT_SENTENCE_GOAL
    return (
        max(5, int(row["word_goal"])),
        max(1, int(row["sentence_goal"])),
    )


def ensure_day(conn: sqlite3.Connection, user_id: int, day: str) -> sqlite3.Row:
    conn.execute(
        "INSERT OR IGNORE INTO daily_stats (user_id, day) VALUES (?, ?)",
        (user_id, day),
    )
    return conn.execute(
        "SELECT * FROM daily_stats WHERE user_id = ? AND day = ?",
        (user_id, day),
    ).fetchone()


def learned_count(conn: sqlite3.Connection, user_id: int, day: str) -> int:
    row = conn.execute(
        "SELECT COUNT(*) AS count FROM reviews WHERE user_id = ? AND day = ?",
        (user_id, day),
    ).fetchone()
    return int(row["count"])


def reviewed_word_ids(conn: sqlite3.Connection, user_id: int, day: str) -> set[str]:
    rows = conn.execute(
        "SELECT word_id FROM reviews WHERE user_id = ? AND day = ?",
        (user_id, day),
    ).fetchall()
    return {row["word_id"] for row in rows}


def word_payload(row: sqlite3.Row, is_reviewed: bool, is_new: bool = False) -> dict:
    return {
        "id": row["id"],
        "spelling": row["spelling"],
        "phonetic": row["phonetic"],
        "part_of_speech": row["part_of_speech"],
        "meaning": row["meaning"],
        "example": row["example"],
        "example_translation": row["example_translation"],
        "tag": row["tag"],
        "is_reviewed": is_reviewed,
        "is_new": is_new,
    }


def _stable_rank(user_id: int, day: str, word_id: str) -> str:
    digest = hashlib.sha256(f"{user_id}:{day}:{word_id}".encode("utf-8")).hexdigest()
    return digest


def _history_before_day(
    conn: sqlite3.Connection,
    user_id: int,
    day: str,
) -> dict[str, str]:
    rows = conn.execute(
        """
        SELECT word_id, MAX(day) AS last_day
        FROM reviews
        WHERE user_id = ? AND day < ?
        GROUP BY word_id
        """,
        (user_id, day),
    ).fetchall()
    return {row["word_id"]: row["last_day"] for row in rows}


def _reviewed_today_in_order(
    conn: sqlite3.Connection,
    user_id: int,
    day: str,
) -> list[str]:
    rows = conn.execute(
        """
        SELECT word_id FROM reviews
        WHERE user_id = ? AND day = ?
        ORDER BY rowid
        """,
        (user_id, day),
    ).fetchall()
    return [row["word_id"] for row in rows]


def _interleave(new_ids: list[str], review_ids: list[str]) -> list[str]:
    """交错新词与巩固词，除不可避免外不出现连续 3 个同类型。"""
    news = list(new_ids)
    reviews = list(review_ids)
    result: list[str] = []
    last_is_new: bool | None = None
    run_length = 0

    while news or reviews:
        if not news:
            pick_review = True
        elif not reviews:
            pick_review = False
        elif last_is_new is None:
            pick_review = True
        elif run_length >= 2:
            pick_review = last_is_new
        else:
            pick_review = len(reviews) >= len(news)

        if pick_review:
            result.append(reviews.pop(0))
            is_new = False
        else:
            result.append(news.pop(0))
            is_new = True

        if last_is_new == is_new:
            run_length += 1
        else:
            run_length = 1
            last_is_new = is_new

    return result


def _load_plan(
    conn: sqlite3.Connection,
    user_id: int,
    day: str,
) -> tuple[list[str], list[bool]] | None:
    row = conn.execute(
        "SELECT word_ids, is_new_flags FROM daily_plans WHERE user_id = ? AND day = ?",
        (user_id, day),
    ).fetchone()
    if row is None:
        return None

    try:
        word_ids = json.loads(row["word_ids"])
        flags = [bool(value) for value in json.loads(row["is_new_flags"])]
    except (TypeError, ValueError, json.JSONDecodeError):
        return None

    if not isinstance(word_ids, list) or len(word_ids) != len(flags):
        return None

    return [str(word_id) for word_id in word_ids], flags


def _save_plan(
    conn: sqlite3.Connection,
    user_id: int,
    day: str,
    word_ids: list[str],
    is_new_flags: list[bool],
) -> None:
    conn.execute(
        """
        INSERT INTO daily_plans (user_id, day, word_ids, is_new_flags, created_at)
        VALUES (?, ?, ?, ?, ?)
        ON CONFLICT(user_id, day) DO NOTHING
        """,
        (
            user_id,
            day,
            json.dumps(word_ids, ensure_ascii=False),
            json.dumps([1 if flag else 0 for flag in is_new_flags]),
            utc_now(),
        ),
    )
    conn.commit()


def _generate_plan(
    conn: sqlite3.Connection,
    user_id: int,
    day: str,
    goal: int,
) -> tuple[list[str], list[bool]]:
    rows = conn.execute(
        "SELECT id, source FROM words ORDER BY sort_order, id"
    ).fetchall()
    all_ids = [row["id"] for row in rows]
    sources = {row["id"]: row["source"] for row in rows}
    remote_ids = {
        word_id for word_id, source in sources.items() if source == "remote"
    }
    # 联网词库足够时，整张词单都优先用 CET-6 / 雅思词；
    # 词库还没同步完整时退回本地词库，避免生成失败。
    prefer_remote = len(remote_ids) >= goal
    new_words_target = min(NEW_WORDS_TARGET, goal)
    review_words_target = max(0, goal - new_words_target)

    if len(all_ids) < goal:
        raise PlanError("词库数量不足，今天的词单还没准备好")

    history = _history_before_day(conn, user_id, day)
    known_ids = set(all_ids)
    today_ids = [
        word_id
        for word_id in _reviewed_today_in_order(conn, user_id, day)
        if word_id in known_ids
    ]
    today_set = set(today_ids)

    new_pool = [
        word_id
        for word_id in all_ids
        if word_id not in history
        and word_id not in today_set
        and (not prefer_remote or word_id in remote_ids)
    ]
    review_pool = [
        word_id
        for word_id in all_ids
        if word_id in history and word_id not in today_set
    ]
    if prefer_remote:
        review_pool = [
            word_id for word_id in review_pool if word_id in remote_ids
        ]

    new_pool.sort(key=lambda word_id: _stable_rank(user_id, day, word_id))
    review_pool.sort(
        key=lambda word_id: (history[word_id], _stable_rank(user_id, day, word_id))
    )

    selected: list[tuple[str, bool]] = [
        (word_id, word_id not in history) for word_id in today_ids[:goal]
    ]

    if len(selected) < goal:
        new_done = sum(1 for _, is_new in selected if is_new)
        review_done = len(selected) - new_done

        slots = goal - len(selected)
        need_new = min(slots, max(0, new_words_target - new_done))
        take_new = new_pool[:need_new]
        new_pool = new_pool[need_new:]

        slots -= len(take_new)
        need_review = min(slots, max(0, review_words_target - review_done))
        take_review = review_pool[:need_review]
        review_pool = review_pool[need_review:]

        selected.extend((word_id, True) for word_id in take_new)
        selected.extend((word_id, False) for word_id in take_review)

    if len(selected) < goal:
        remaining = goal - len(selected)
        fill_review = review_pool[:remaining]
        selected.extend((word_id, False) for word_id in fill_review)
        review_pool = review_pool[len(fill_review):]

    if len(selected) < goal:
        remaining = goal - len(selected)
        fill_new = new_pool[:remaining]
        selected.extend((word_id, True) for word_id in fill_new)

    if len(selected) < goal:
        raise PlanError("词库数量不足，今天的词单还没准备好")

    new_ids = [word_id for word_id, is_new in selected if is_new]
    review_ids = [word_id for word_id, is_new in selected if not is_new]
    ordered = _interleave(new_ids, review_ids)
    flags = [word_id not in history for word_id in ordered]
    return ordered, flags


def daily_plan(
    conn: sqlite3.Connection,
    user_id: int,
    day: str,
    goal: int | None = None,
) -> tuple[list[str], list[bool]]:
    plan = _load_plan(conn, user_id, day)
    if plan is not None:
        return plan

    word_goal, _ = user_goals(conn, user_id)
    plan = _generate_plan(
        conn,
        user_id,
        day,
        goal if goal is not None else word_goal,
    )
    _save_plan(conn, user_id, day, plan[0], plan[1])

    # 并发写时以最先落库的快照为准。
    stored = _load_plan(conn, user_id, day)
    return stored if stored is not None else plan


def study_plan_payload(conn: sqlite3.Connection, user_id: int) -> dict:
    word_goal, sentence_goal = user_goals(conn, user_id)
    return {
        "word_goal": word_goal,
        "sentence_goal": sentence_goal,
    }


def update_study_plan(
    conn: sqlite3.Connection,
    user_id: int,
    word_goal: int,
    sentence_goal: int,
    day: str,
) -> dict:
    """保存学习目标，并让今天的词单尽量立即调整。

    调低目标时如果今天已经学了更多，今天的词单不会缩到已学数量以下；
    新目标从下次生成词单时（通常是明天）完整生效。
    """
    plan = _load_plan(conn, user_id, day)
    replacement: tuple[list[str], list[bool]] | None = None

    if plan is not None:
        plan_ids, _ = plan
        learned_in_plan = len(
            set(plan_ids) & reviewed_word_ids(conn, user_id, day)
        )
        target = max(word_goal, learned_in_plan)
        if len(plan_ids) != target:
            replacement = _generate_plan(conn, user_id, day, target)

    conn.execute(
        "UPDATE users SET word_goal = ?, sentence_goal = ? WHERE id = ?",
        (word_goal, sentence_goal, user_id),
    )

    if plan is not None and replacement is not None:
        ordered, flags = replacement
        conn.execute(
            "DELETE FROM daily_plans WHERE user_id = ? AND day = ?",
            (user_id, day),
        )
        conn.execute(
            """
            INSERT INTO daily_plans (
                user_id, day, word_ids, is_new_flags, created_at
            ) VALUES (?, ?, ?, ?, ?)
            """,
            (
                user_id,
                day,
                json.dumps(ordered, ensure_ascii=False),
                json.dumps([1 if flag else 0 for flag in flags]),
                utc_now(),
            ),
        )

    conn.commit()
    return {
        "word_goal": word_goal,
        "sentence_goal": sentence_goal,
    }


def daily_plan_words(
    conn: sqlite3.Connection,
    user_id: int,
    day: str,
) -> list[dict]:
    word_ids, flags = daily_plan(conn, user_id, day)
    if not word_ids:
        raise PlanError("词库数量不足，今天的词单还没准备好")

    placeholders = ",".join("?" for _ in word_ids)
    rows = conn.execute(
        f"SELECT * FROM words WHERE id IN ({placeholders})",
        word_ids,
    ).fetchall()
    by_id = {row["id"]: row for row in rows}
    reviewed = reviewed_word_ids(conn, user_id, day)

    words: list[dict] = []
    for word_id, is_new in zip(word_ids, flags):
        row = by_id.get(word_id)
        if row is None:
            continue
        words.append(
            word_payload(row, word_id in reviewed, is_new=bool(is_new))
        )

    if len(words) < len(word_ids):
        raise PlanError("词单数据不完整，请稍后再试")

    return words


def extra_learn_words(
    conn: sqlite3.Connection,
    user_id: int,
    day: str,
    plan_words: list[dict],
) -> list[dict]:
    """今日词单之外、今天还没学过的词，供“继续学习”使用。"""
    plan_ids = {word["id"] for word in plan_words}
    reviewed_today = reviewed_word_ids(conn, user_id, day)
    history = _history_before_day(conn, user_id, day)

    placeholders = ",".join("?" for _ in plan_ids)
    rows = conn.execute(
        f"SELECT * FROM words WHERE id NOT IN ({placeholders})",
        tuple(plan_ids),
    ).fetchall()

    pool = list(rows)
    # 联网词库优先出现在“继续学习”里，本地词库只做兜底。
    pool.sort(
        key=lambda row: (
            0 if row["source"] == "remote" else 1,
            _stable_rank(user_id, day, row["id"]),
        )
    )

    words: list[dict] = []
    for row in pool:
        word = word_payload(
            row,
            row["id"] in reviewed_today,
            is_new=row["id"] not in history,
        )
        word["is_reviewed_today"] = row["id"] in reviewed_today
        words.append(word)
    return words


def learn_payload(
    conn: sqlite3.Connection,
    user_id: int,
    day: str,
) -> dict:
    words = daily_plan_words(conn, user_id, day)
    for word in words:
        word["is_reviewed_today"] = word["is_reviewed"]
    learned = sum(1 for word in words if word["is_reviewed"])
    new_count = sum(1 for word in words if word["is_new"])
    # 词单长度就是今天生效的目标：若调低目标前已经多学了几个，
    # 今天不会把已学的词从词单里拿掉。
    goal = len(words)
    return {
        "goal": goal,
        "words": words,
        "learned_count": min(learned, goal),
        "new_count": new_count,
        "review_count": goal - new_count,
        "extra_words": extra_learn_words(conn, user_id, day, words),
    }


def sentence_item(row: sqlite3.Row, learned: bool) -> dict:
    return {
        "id": row["id"],
        "word": row["spelling"],
        "phonetic": row["phonetic"],
        "meaning": row["meaning"],
        "sentence": row["example"],
        "translation": row["example_translation"],
        "is_learned_today": learned,
    }


def learned_sentence_ids(
    conn: sqlite3.Connection,
    user_id: int,
    day: str,
) -> set[str]:
    rows = conn.execute(
        "SELECT sentence_id FROM sentence_reviews WHERE user_id = ? AND day = ?",
        (user_id, day),
    ).fetchall()
    return {row["sentence_id"] for row in rows}


def sentence_payload(
    conn: sqlite3.Connection,
    user_id: int,
    day: str,
) -> dict:
    _, sentence_goal = user_goals(conn, user_id)
    rows = conn.execute("SELECT * FROM words ORDER BY sort_order, id").fetchall()
    remote_rows = [row for row in rows if row["source"] == "remote"]
    # 有联网词库时，例句也优先从 CET-6 / 雅思词库里选。
    pool = remote_rows if len(remote_rows) >= sentence_goal else rows
    ranked = sorted(
        pool,
        key=lambda row: _stable_rank(user_id, day, row["id"]),
    )
    selected = list(ranked[:sentence_goal])
    learned = learned_sentence_ids(conn, user_id, day)
    # 调低目标时保留今天已经读过的句子，避免进度从页面上消失。
    selected_ids = {row["id"] for row in selected}
    selected.extend(
        row
        for row in sorted(
            rows,
            key=lambda row: _stable_rank(user_id, day, row["id"]),
        )
        if row["id"] in learned and row["id"] not in selected_ids
    )
    items = [sentence_item(row, row["id"] in learned) for row in selected]
    return {
        "goal": len(selected),
        "items": items,
        "learned_count": sum(1 for item in items if item["is_learned_today"]),
    }


def learn_sentence(
    conn: sqlite3.Connection,
    user_id: int,
    sentence_id: str,
    day: str,
) -> bool:
    exists = conn.execute(
        "SELECT 1 FROM words WHERE id = ?",
        (sentence_id,),
    ).fetchone()
    if exists is None:
        return False

    conn.execute(
        """
        INSERT OR IGNORE INTO sentence_reviews (
            user_id, sentence_id, day, created_at
        ) VALUES (?, ?, ?, ?)
        """,
        (user_id, sentence_id, day, utc_now()),
    )
    conn.commit()
    return True


def learned_today_payload(
    conn: sqlite3.Connection,
    user_id: int,
    day: str,
) -> dict:
    word_rows = conn.execute(
        """
        SELECT w.*
        FROM reviews r
        JOIN words w ON w.id = r.word_id
        WHERE r.user_id = ? AND r.day = ?
        ORDER BY r.rowid
        """,
        (user_id, day),
    ).fetchall()
    sentence_rows = conn.execute(
        """
        SELECT w.*
        FROM sentence_reviews sr
        JOIN words w ON w.id = sr.sentence_id
        WHERE sr.user_id = ? AND sr.day = ?
        ORDER BY sr.rowid
        """,
        (user_id, day),
    ).fetchall()

    return {
        "day": day,
        "words": [word_payload(row, True) for row in word_rows],
        "sentences": [
            sentence_item(row, True) for row in sentence_rows
        ],
    }


def progress_payload(
    conn: sqlite3.Connection,
    user_id: int,
    day: str,
    learned_today: int | None = None,
    daily_goal: int | None = None,
) -> dict:
    stats = ensure_day(conn, user_id, day)
    if learned_today is None or daily_goal is None:
        learn = learn_payload(conn, user_id, day)
        if learned_today is None:
            learned_today = learn["learned_count"]
        if daily_goal is None:
            daily_goal = learn["goal"]

    return {
        "learned_today": learned_today,
        "learned_total_today": learned_count(conn, user_id, day),
        "daily_goal": daily_goal,
        "workout_done": bool(stats["workout_done"]),
        "checked_in": bool(stats["checked_in"]),
        "streak": calculate_streak(conn, user_id, date.fromisoformat(day)),
    }


def today_payload(conn: sqlite3.Connection, user_id: int, day: str) -> dict:
    learn = learn_payload(conn, user_id, day)
    words = learn["words"]

    first_unlearned_index = next(
        (index for index, word in enumerate(words) if not word["is_reviewed"]),
        0,
    )
    primary = words[first_unlearned_index]
    queue = [
        word
        for word in words[first_unlearned_index + 1:]
        if not word["is_reviewed"]
    ][:4]

    return {
        "day": day,
        "word": primary,
        "queue": queue,
        "learn": learn,
        "sentences": sentence_payload(conn, user_id, day),
        "progress": progress_payload(
            conn,
            user_id,
            day,
            learned_today=learn["learned_count"],
            daily_goal=learn["goal"],
        ),
    }


def add_review(
    conn: sqlite3.Connection,
    user_id: int,
    word_id: str,
    day: str,
) -> bool:
    exists = conn.execute(
        "SELECT 1 FROM words WHERE id = ?",
        (word_id,),
    ).fetchone()
    if exists is None:
        return False

    ensure_day(conn, user_id, day)
    conn.execute(
        """
        INSERT OR IGNORE INTO reviews (user_id, word_id, day, created_at)
        VALUES (?, ?, ?, ?)
        """,
        (user_id, word_id, day, utc_now()),
    )
    maybe_auto_checkin(conn, user_id, day)
    conn.commit()
    return True


def complete_workout(
    conn: sqlite3.Connection,
    user_id: int,
    day: str,
    plan_id: str = "indoor-main",
    title: str = "室内轻有氧 + 拉伸",
    minutes: int = 20,
) -> None:
    ensure_day(conn, user_id, day)

    # 一天只保留最新一次训练快照：补同步重试不会把时长越加越多。
    conn.execute(
        """
        INSERT INTO workouts (user_id, day, plan_id, title, minutes, created_at)
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(user_id, day) DO UPDATE SET
            plan_id = excluded.plan_id,
            title = excluded.title,
            minutes = excluded.minutes,
            created_at = excluded.created_at
        """,
        (user_id, day, plan_id, title, max(0, minutes), utc_now()),
    )
    conn.execute(
        "UPDATE daily_stats SET workout_done = 1 WHERE user_id = ? AND day = ?",
        (user_id, day),
    )
    maybe_auto_checkin(conn, user_id, day)
    conn.commit()


def workout_history(
    conn: sqlite3.Connection,
    user_id: int,
    limit: int = 21,
) -> list[dict]:
    rows = conn.execute(
        """
        SELECT day, plan_id, title, minutes, created_at
        FROM workouts
        WHERE user_id = ?
        ORDER BY day DESC
        LIMIT ?
        """,
        (user_id, limit),
    ).fetchall()
    return [dict(row) for row in rows]


def check_in(conn: sqlite3.Connection, user_id: int, day: str) -> None:
    ensure_day(conn, user_id, day)
    conn.execute(
        "UPDATE daily_stats SET checked_in = 1 WHERE user_id = ? AND day = ?",
        (user_id, day),
    )
    conn.commit()


def maybe_auto_checkin(conn: sqlite3.Connection, user_id: int, day: str) -> None:
    """今日既学了一个词、又完成了运动，就自动点亮打卡。"""
    stats = conn.execute(
        "SELECT workout_done, checked_in FROM daily_stats WHERE user_id = ? AND day = ?",
        (user_id, day),
    ).fetchone()
    if stats is None or not stats["workout_done"] or stats["checked_in"]:
        return
    if learned_count(conn, user_id, day) == 0:
        return

    conn.execute(
        "UPDATE daily_stats SET checked_in = 1 WHERE user_id = ? AND day = ?",
        (user_id, day),
    )


def calculate_streak(conn: sqlite3.Connection, user_id: int, today: date) -> int:
    rows = conn.execute(
        """
        SELECT day FROM daily_stats
        WHERE user_id = ? AND checked_in = 1
        ORDER BY day DESC
        """,
        (user_id,),
    ).fetchall()
    checked_days = {date.fromisoformat(row["day"]) for row in rows}

    cursor = today
    if cursor not in checked_days:
        cursor -= timedelta(days=1)

    streak = 0
    while cursor in checked_days:
        streak += 1
        cursor -= timedelta(days=1)
    return streak


def all_words(conn: sqlite3.Connection) -> list[dict]:
    rows = conn.execute("SELECT * FROM words ORDER BY sort_order, id").fetchall()
    return [word_payload(row, False) for row in rows]


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds")
