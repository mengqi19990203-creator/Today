from __future__ import annotations

import json

from app import db, online_words

DAY = "2026-11-11"


def _record(headword: str, sentences: list[tuple[str, str]], **extra) -> dict:
    content = {
        "usphone": extra.get("usphone", "'test"),
        "trans": extra.get(
            "trans",
            [{"pos": "adj", "tranCn": "测试的；试验的"}],
        ),
        "sentence": {
            "sentences": [
                {"sContent": english, "sCn": chinese}
                for english, chinese in sentences
            ]
        },
    }
    return {
        "headWord": headword,
        "content": {"word": {"wordHead": headword, "content": content}},
    }


def _write_book(directory, book_id: str, records: list[dict]) -> None:
    directory.mkdir(parents=True, exist_ok=True)
    payload = "\n".join(
        json.dumps(record, ensure_ascii=False) for record in records
    )
    (directory / f"{book_id}.json").write_text(payload, encoding="utf-8")


def test_parse_book_extracts_bilingual_example():
    payload = json.dumps(
        _record(
            "resilient",
            [
                (
                    'He called it "the most resilient idea" he had ever seen, '
                    "and everyone in the room agreed with him.",
                    "他称之为他见过的最有韧性的想法，房间里的每个人都同意。",
                ),
                (
                    "Children are often more resilient than adults expect.",
                    "孩子往往比大人想象的更有韧性。",
                ),
            ],
            trans=[{"pos": "adj", "tranCn": "有弹性的；能恢复的"}],
        ),
        ensure_ascii=False,
    ).encode("utf-8")

    entries = online_words.parse_book(payload, "CET-6")

    assert len(entries) == 1
    entry = entries[0]
    assert entry["id"] == "resilient"
    assert entry["phonetic"] == "/ˈtest/"
    assert entry["part_of_speech"] == "adj."
    assert entry["meaning"] == "有弹性的；能恢复的"
    # 优先选不带引号、长度适中的例句。
    assert entry["example"] == "Children are often more resilient than adults expect."
    assert entry["levels"] == ["CET-6"]


def test_parse_book_skips_phrases_and_entries_without_sentences():
    payload = "\n".join(
        json.dumps(record, ensure_ascii=False)
        for record in [
            _record("in comparison with", [("It is useful.", "这很有用。")]),
            _record("silent", []),
            _record(
                "meadow",
                [("The meadow is quiet in the morning.", "清晨的草地很安静。")],
            ),
        ]
    ).encode("utf-8")

    entries = online_words.parse_book(payload, "雅思")

    assert [entry["id"] for entry in entries] == ["meadow"]


def test_merge_entries_deduplicates_and_combines_levels():
    shared = {
        "id": "resilient",
        "spelling": "resilient",
        "phonetic": "/rɪˈzɪliənt/",
        "part_of_speech": "adj.",
        "meaning": "有韧性的",
        "example": "She is resilient.",
        "example_translation": "她很有韧性。",
        "levels": ["CET-6"],
    }
    other = {**shared, "levels": ["雅思"]}
    extra = {
        **shared,
        "id": "biodiversity",
        "spelling": "biodiversity",
        "levels": ["雅思"],
    }

    merged = online_words.merge_entries(
        [("CET-6", [shared]), ("雅思", [other, extra])]
    )
    by_id = {entry["id"]: entry for entry in merged}

    assert len(merged) == 2
    assert by_id["resilient"]["tag"] == "CET-6 · 雅思"
    assert by_id["biodiversity"]["tag"] == "雅思"


def _prepare(db_path, directory, monkeypatch):
    monkeypatch.setenv("TODAY_REMOTE_SYNC", "1")
    monkeypatch.setenv("TODAY_WORDS_SOURCE_DIR", str(directory))

    cet6 = [
        _record(
            word,
            [(f"The {word} example is clear enough.", f"{word} 的例句很清楚。")],
        )
        for word in [
            "resilient",
            "meticulous",
            "ambiguous",
            "profound",
            "versatile",
            "compelling",
        ]
    ]
    ielts = [
        _record(
            word,
            [(f"We discussed {word} during the seminar.", f"我们在研讨会上讨论了 {word}。")],
        )
        for word in ["biodiversity", "infrastructure", "sustainable"]
    ]
    # 与本地种子词重名，联网词库不能覆盖精心写的本地内容。
    ielts.append(
        _record(
            "bloom",
            [("The garden will bloom again.", "花园会再次开花。")],
            trans=[{"pos": "v", "tranCn": "联网覆盖测试"}],
        )
    )
    _write_book(directory, "CET6_3", cet6)
    _write_book(directory, "IELTS_3", ielts)

    db.init_db(db_path)


def test_sync_imports_remote_words_and_preserves_local_seed(tmp_path, monkeypatch):
    conn = db.connect(tmp_path / "test.db")
    try:
        _prepare(tmp_path / "test.db", tmp_path / "source", monkeypatch)
        result = online_words.sync_remote_words(conn, force=True)

        assert result["status"] == "updated"
        assert result["word_count"] == 9
        assert set(result["levels"]) == {"CET-6", "雅思"}

        remote = conn.execute(
            "SELECT * FROM words WHERE id = 'resilient'"
        ).fetchone()
        assert remote["source"] == "remote"
        assert remote["tag"] == "CET-6"
        assert remote["example"]

        local = conn.execute(
            "SELECT * FROM words WHERE id = 'bloom'"
        ).fetchone()
        assert local["source"] == "local"
        assert local["meaning"] != "联网覆盖测试"

        status = online_words.remote_status(conn)
        assert status["word_count"] == 9
        assert status["last_sync_at"]
        assert status["last_error"] == ""
    finally:
        conn.close()


def test_daily_plan_and_sentences_prefer_remote_words(tmp_path, monkeypatch):
    conn = db.connect(tmp_path / "test.db")
    try:
        _prepare(tmp_path / "test.db", tmp_path / "source", monkeypatch)
        online_words.sync_remote_words(conn, force=True)

        user = db.ensure_user(conn, "device-plan-0001")
        db.update_study_plan(conn, user["id"], 5, 5, DAY)

        learn = db.learn_payload(conn, user["id"], DAY)
        assert learn["goal"] == 5
        ids = {word["id"] for word in learn["words"]}
        remote_ids = {
            row["id"]
            for row in conn.execute(
                "SELECT id FROM words WHERE source = 'remote'"
            ).fetchall()
        }
        assert ids <= remote_ids

        sentences = db.sentence_payload(conn, user["id"], DAY)
        assert sentences["goal"] == 5
        assert {item["id"] for item in sentences["items"]} <= remote_ids
    finally:
        conn.close()


def test_failed_sync_keeps_previous_remote_words(tmp_path, monkeypatch):
    conn = db.connect(tmp_path / "test.db")
    try:
        _prepare(tmp_path / "test.db", tmp_path / "source", monkeypatch)
        assert online_words.sync_remote_words(conn, force=True)["word_count"] == 9

        empty = tmp_path / "empty"
        empty.mkdir()
        monkeypatch.setenv("TODAY_WORDS_SOURCE_DIR", str(empty))
        result = online_words.sync_remote_words(conn, force=True)

        assert result["status"] == "error"
        assert online_words.remote_word_count(conn) == 9
        assert online_words.remote_status(conn)["last_error"]
    finally:
        conn.close()


def test_background_sync_can_be_disabled(tmp_path, monkeypatch):
    monkeypatch.setenv("TODAY_REMOTE_SYNC", "0")
    monkeypatch.setenv("TODAY_WORDS_SOURCE_DIR", str(tmp_path / "source"))

    conn = db.connect(tmp_path / "test.db")
    try:
        db.init_db(tmp_path / "test.db")
        assert online_words.sync_remote_words(conn, force=True)["status"] == "disabled"
        assert online_words.initial_sync(tmp_path / "test.db") is None
        assert online_words.schedule_remote_sync(tmp_path / "test.db") is False
    finally:
        conn.close()
