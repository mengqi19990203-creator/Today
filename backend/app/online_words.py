"""从网络同步 CET-6 / 雅思词库。

数据源是 GitHub 上的 kajweb/dict 词书仓库，里面的 CET6_3 与 IELTS_3
包含单词、音标、中文释义和带中文翻译的例句。同步结果写入 SQLite，
之后每天出词单时直接从本地数据库取，断网也能继续使用上一次的词库。

网络请求只在后台或首次建库时发生，不会阻塞普通接口。
"""

from __future__ import annotations

import io
import json
import logging
import os
import re
import sqlite3
import threading
import urllib.request
import zipfile
from concurrent.futures import ThreadPoolExecutor, as_completed
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from pathlib import Path

LOGGER = logging.getLogger("today.words")

SOURCE_LABEL = "kajweb/dict · CET6_3 / IELTS_3"
USER_AGENT = "TodayBackend/0.2 (personal vocabulary app)"

MAX_ARCHIVE_BYTES = 8 * 1024 * 1024
MAX_JSON_BYTES = 32 * 1024 * 1024


@dataclass(frozen=True)
class RemoteBook:
    book_id: str
    level: str
    path: str


BOOKS = (
    RemoteBook("CET6_3", "CET-6", "book/1521164633851_CET6_3.zip"),
    RemoteBook("IELTS_3", "雅思", "book/1521164666922_IELTS_3.zip"),
)

# jsDelivr 在国内通常更快；失败后再回退到 GitHub Raw。
SOURCE_BASES = (
    "https://cdn.jsdelivr.net/gh/kajweb/dict@master",
    "https://raw.githubusercontent.com/kajweb/dict/master",
)

_WORD_RE = re.compile(r"[A-Za-z][A-Za-z'\-]*")
_SYNC_LOCK = threading.Lock()
_SCHEDULE_LOCK = threading.Lock()
_SYNC_SCHEDULED = False


def sync_enabled() -> bool:
    value = os.environ.get("TODAY_REMOTE_SYNC", "1").strip().lower()
    return value not in {"0", "false", "off", "no"}


def _ttl_hours() -> float:
    try:
        return max(0.0, float(os.environ.get("TODAY_REMOTE_TTL_HOURS", "12")))
    except ValueError:
        return 12.0


def _http_timeout() -> float:
    try:
        return max(2.0, float(os.environ.get("TODAY_REMOTE_TIMEOUT_SECONDS", "8")))
    except ValueError:
        return 8.0


def _now() -> datetime:
    return datetime.now(timezone.utc)


def _parse_time(value: str | None) -> datetime | None:
    if not value:
        return None
    try:
        parsed = datetime.fromisoformat(value)
    except ValueError:
        return None
    if parsed.tzinfo is None:
        return parsed.replace(tzinfo=timezone.utc)
    return parsed


def _meta(conn: sqlite3.Connection) -> dict[str, str]:
    rows = conn.execute("SELECT key, value FROM remote_meta").fetchall()
    return {row["key"]: row["value"] for row in rows}


def _set_meta(conn: sqlite3.Connection, key: str, value: str) -> None:
    conn.execute(
        """
        INSERT INTO remote_meta (key, value) VALUES (?, ?)
        ON CONFLICT(key) DO UPDATE SET value = excluded.value
        """,
        (key, value),
    )


def remote_word_count(conn: sqlite3.Connection) -> int:
    row = conn.execute(
        "SELECT COUNT(*) AS count FROM words WHERE source = 'remote'"
    ).fetchone()
    return int(row["count"])


def remote_status(conn: sqlite3.Connection) -> dict:
    meta = _meta(conn)
    return {
        "word_count": remote_word_count(conn),
        "last_sync_at": meta.get("last_sync_at"),
        "last_error": meta.get("last_error", ""),
        "source": meta.get("source", SOURCE_LABEL),
        "ttl_hours": _ttl_hours(),
        "enabled": sync_enabled(),
    }


def sync_due(conn: sqlite3.Connection) -> bool:
    last_sync = _parse_time(_meta(conn).get("last_sync_at"))
    if last_sync is None:
        return True
    return _now() - last_sync >= timedelta(hours=_ttl_hours())


def _download(url: str, timeout: float) -> bytes:
    request = urllib.request.Request(
        url,
        headers={
            "User-Agent": USER_AGENT,
            "Accept": "application/zip, application/json",
        },
    )
    with urllib.request.urlopen(request, timeout=timeout) as response:
        content_length = response.headers.get("Content-Length")
        if content_length:
            try:
                declared = int(content_length)
            except ValueError:
                declared = 0
            if declared > MAX_ARCHIVE_BYTES:
                raise ValueError("远程词库文件过大")
        payload = response.read(MAX_ARCHIVE_BYTES + 1)
        if len(payload) > MAX_ARCHIVE_BYTES:
            raise ValueError("远程词库文件过大")
        return payload


def fetch_book(book: RemoteBook, timeout: float | None = None) -> bytes:
    """下载一本词书；支持用 TODAY_WORDS_SOURCE_DIR 指向本地副本。"""
    local_dir = os.environ.get("TODAY_WORDS_SOURCE_DIR", "").strip()
    if local_dir:
        base = Path(local_dir)
        for suffix in (".zip", ".json", ".jsonl"):
            candidate = base / f"{book.book_id}{suffix}"
            if candidate.is_file():
                return candidate.read_bytes()
        raise FileNotFoundError(f"{base} 下没有 {book.book_id}.zip/.json/.jsonl")

    timeout = timeout or _http_timeout()
    errors: list[str] = []
    for base in SOURCE_BASES:
        url = f"{base.rstrip('/')}/{book.path}"
        try:
            return _download(url, timeout)
        except Exception as error:  # noqa: BLE001 - 逐个源尝试并汇总原因
            errors.append(f"{url} -> {error}")
    raise RuntimeError("；".join(errors))


def _read_archive(payload: bytes) -> bytes:
    stripped = payload.lstrip()
    if stripped[:1] in (b"{", b"["):
        return payload

    if not payload.startswith(b"PK"):
        raise ValueError("无法识别的词库格式")

    with zipfile.ZipFile(io.BytesIO(payload)) as archive:
        for info in archive.infolist():
            if info.is_dir():
                continue
            if not info.filename.lower().endswith((".json", ".jsonl")):
                continue
            with archive.open(info) as handle:
                data = handle.read(MAX_JSON_BYTES + 1)
            if len(data) > MAX_JSON_BYTES:
                raise ValueError("词库 JSON 过大")
            return data
    raise ValueError("压缩包里没有词库 JSON")


def _iter_records(payload: bytes):
    text = payload.decode("utf-8-sig")
    stripped = text.lstrip()
    if stripped.startswith("["):
        data = json.loads(stripped)
        if isinstance(data, list):
            for item in data:
                if isinstance(item, dict):
                    yield item
        return

    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        try:
            record = json.loads(line)
        except json.JSONDecodeError:
            continue
        if isinstance(record, dict):
            yield record


def _clean(value) -> str:
    return " ".join(str(value or "").split())


def _phonetic(raw) -> str:
    text = _clean(raw).strip("/[]")
    if not text:
        return ""
    text = text.replace("'", "ˈ").replace("ˈˈ", "ˈ")
    return f"/{text}/"


def _meaning(trans: list) -> str:
    values: list[str] = []
    for item in trans:
        if not isinstance(item, dict):
            continue
        chinese = _clean(item.get("tranCn"))
        if not chinese:
            continue
        chinese = re.sub(r"\s*([，,；;])\s*", r"\1", chinese)
        if chinese not in values:
            values.append(chinese)
    return "；".join(values)


def _part_of_speech(trans: list) -> str:
    parts: list[str] = []
    for item in trans:
        if not isinstance(item, dict):
            continue
        raw = _clean(item.get("pos")).lower()
        if not raw:
            continue
        for part in re.split(r"[/,，;；]", raw):
            part = part.strip().strip(".")
            if part and part not in parts:
                parts.append(part)
    return "/".join(f"{part}." for part in parts) or "n."


def _mentions_word(text: str, headword: str) -> bool:
    pattern = rf"(?<![A-Za-z]){re.escape(headword)}(?![A-Za-z])"
    return re.search(pattern, text, flags=re.IGNORECASE) is not None


def _sentence_like(text: str) -> bool:
    """过滤“a heart surgeon.”这类短语片段，只保留完整句子。"""
    if not text or text.startswith(("...", "…")):
        return False
    if not re.match(r"^[A-Z0-9\"'“‘]", text):
        return False
    if not re.search(r"[.!?][\"'”’]?$", text):
        return False
    return True


def _pick_sentence(headword: str, sentences: list) -> tuple[str, str]:
    """选一句长度适中、包含该词、中文翻译完整的完整句子。"""
    candidates: list[tuple[tuple[int, int, int], str, str]] = []
    stem = headword.lower().rstrip("e")

    for item in sentences:
        if not isinstance(item, dict):
            continue
        english = _clean(item.get("sContent"))
        chinese = _clean(item.get("sCn"))
        if not english or not chinese or not _sentence_like(english):
            continue

        word_count = len(_WORD_RE.findall(english))
        if word_count < 4 or len(english) > 200:
            continue

        exact = _mentions_word(english, headword)
        stem_hit = bool(stem) and stem in english.lower()
        penalty = 0
        if any(character in english for character in '"“”'):
            penalty += 5
        if english.count(",") > 2:
            penalty += 2
        if "..." in english or "…" in english:
            penalty += 2

        score = (
            0 if exact else 1 if stem_hit else 2,
            abs(word_count - 9) + penalty,
            len(english),
        )
        candidates.append((score, english, chinese))

    if not candidates:
        return "", ""
    candidates.sort(key=lambda item: item[0])
    return candidates[0][1], candidates[0][2]


def parse_book(payload: bytes, level: str) -> list[dict]:
    entries: list[dict] = []
    seen: set[str] = set()

    for record in _iter_records(payload):
        word = record.get("content", {}).get("word", {})
        if not isinstance(word, dict):
            continue
        content = word.get("content")
        if not isinstance(content, dict):
            continue

        headword = _clean(word.get("wordHead") or record.get("headWord"))
        if not _WORD_RE.fullmatch(headword):
            continue

        word_id = headword.lower()
        if word_id in seen:
            continue

        trans = content.get("trans")
        if not isinstance(trans, list):
            continue
        meaning = _meaning(trans)
        if not meaning:
            continue

        sentence_block = content.get("sentence")
        sentences = (
            sentence_block.get("sentences")
            if isinstance(sentence_block, dict)
            else None
        )
        if not isinstance(sentences, list):
            continue
        example, example_translation = _pick_sentence(headword, sentences)
        if not example or not example_translation:
            continue

        entries.append(
            {
                "id": word_id,
                "spelling": headword,
                "phonetic": _phonetic(
                    content.get("usphone") or content.get("ukphone")
                ),
                "part_of_speech": _part_of_speech(trans),
                "meaning": meaning,
                "example": example,
                "example_translation": example_translation,
                "levels": [level],
            }
        )
        seen.add(word_id)

    return entries


def merge_entries(book_entries: list[tuple[str, list[dict]]]) -> list[dict]:
    merged: dict[str, dict] = {}
    for level, entries in book_entries:
        for entry in entries:
            existing = merged.get(entry["id"])
            if existing is None:
                merged[entry["id"]] = {**entry, "levels": [level]}
            elif level not in existing["levels"]:
                existing["levels"].append(level)

    for entry in merged.values():
        entry["tag"] = " · ".join(entry["levels"])
    return list(merged.values())


def _upsert_entries(conn: sqlite3.Connection, entries: list[dict]) -> None:
    for index, entry in enumerate(entries):
        conn.execute(
            """
            INSERT INTO words (
                id, spelling, phonetic, part_of_speech, meaning,
                example, example_translation, tag, sort_order, source
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'remote')
            ON CONFLICT(id) DO UPDATE SET
                spelling = excluded.spelling,
                phonetic = excluded.phonetic,
                part_of_speech = excluded.part_of_speech,
                meaning = excluded.meaning,
                example = excluded.example,
                example_translation = excluded.example_translation,
                tag = excluded.tag,
                sort_order = excluded.sort_order,
                source = 'remote'
            WHERE words.source = 'remote'
            """,
            (
                entry["id"],
                entry["spelling"],
                entry["phonetic"],
                entry["part_of_speech"],
                entry["meaning"],
                entry["example"],
                entry["example_translation"],
                entry["tag"],
                1000 + index,
            ),
        )


def sync_remote_words(
    conn: sqlite3.Connection,
    force: bool = False,
    timeout: float | None = None,
) -> dict:
    """按 TTL 从网络同步 CET-6 / 雅思词库。

    成功时只更新 source='remote' 的词，不碰本地种子词和用户进度。
    失败时保留上一次成功的词库，并在 remote_meta 里记录错误。
    """
    if not sync_enabled():
        return {
            "status": "disabled",
            "word_count": remote_word_count(conn),
        }

    if not force and not sync_due(conn):
        return {
            "status": "fresh",
            "word_count": remote_word_count(conn),
            "last_sync_at": _meta(conn).get("last_sync_at"),
        }

    if not _SYNC_LOCK.acquire(blocking=False):
        return {
            "status": "running",
            "word_count": remote_word_count(conn),
        }

    try:
        timeout = timeout or _http_timeout()
        payloads: dict[str, bytes] = {}
        errors: dict[str, str] = {}

        with ThreadPoolExecutor(max_workers=len(BOOKS)) as executor:
            futures = {
                executor.submit(fetch_book, book, timeout): book for book in BOOKS
            }
            for future in as_completed(futures):
                book = futures[future]
                try:
                    payloads[book.book_id] = future.result()
                except Exception as error:  # noqa: BLE001 - 单本失败不影响其他词书
                    errors[book.book_id] = str(error)
                    LOGGER.warning("同步 %s 词库失败：%s", book.level, error)

        parsed: list[tuple[str, list[dict]]] = []
        for book in BOOKS:
            payload = payloads.get(book.book_id)
            if payload is None:
                continue
            try:
                entries = parse_book(_read_archive(payload), book.level)
            except Exception as error:  # noqa: BLE001 - 解析失败保留旧词库
                errors[book.book_id] = f"解析失败：{error}"
                LOGGER.warning("解析 %s 词库失败：%s", book.level, error)
                continue
            if entries:
                parsed.append((book.level, entries))

        if not parsed:
            message = "；".join(errors.values()) or "没有拿到可用的联网词库"
            _set_meta(conn, "last_error", message)
            conn.commit()
            return {
                "status": "error",
                "error": message,
                "word_count": remote_word_count(conn),
            }

        merged = merge_entries(parsed)
        local_ids = {
            row["id"]
            for row in conn.execute(
                "SELECT id FROM words WHERE source = 'local'"
            ).fetchall()
        }
        usable = [entry for entry in merged if entry["id"] not in local_ids]
        _upsert_entries(conn, usable)

        synced_at = _now().isoformat(timespec="seconds")
        _set_meta(conn, "last_sync_at", synced_at)
        _set_meta(conn, "source", SOURCE_LABEL)
        _set_meta(conn, "last_error", "；".join(errors.values()))
        conn.commit()

        return {
            "status": "updated",
            "word_count": remote_word_count(conn),
            "imported": len(usable),
            "levels": [level for level, _ in parsed],
            "errors": errors,
            "last_sync_at": synced_at,
        }
    except Exception as error:  # noqa: BLE001 - 网络同步失败不能影响主流程
        conn.rollback()
        try:
            _set_meta(conn, "last_error", str(error))
            conn.commit()
        except sqlite3.Error:
            pass
        LOGGER.warning("联网词库同步失败：%s", error)
        return {
            "status": "error",
            "error": str(error),
            "word_count": remote_word_count(conn),
        }
    finally:
        _SYNC_LOCK.release()


def _needs_sync(db_path: str | Path) -> bool:
    from . import db as db_module

    conn = db_module.connect(db_path)
    try:
        return sync_due(conn)
    finally:
        conn.close()


def _sync_worker(db_path: str) -> None:
    global _SYNC_SCHEDULED
    from . import db as db_module

    try:
        conn = db_module.connect(db_path)
        try:
            sync_remote_words(conn)
        finally:
            conn.close()
    except Exception as error:  # noqa: BLE001 - 后台线程不能把异常抛给主进程
        LOGGER.warning("后台同步联网词库失败：%s", error)
    finally:
        with _SCHEDULE_LOCK:
            _SYNC_SCHEDULED = False


def schedule_remote_sync(db_path: str | Path) -> bool:
    """如果到了刷新时间，就在后台同步一次；不会阻塞接口。"""
    global _SYNC_SCHEDULED

    if not sync_enabled():
        return False

    with _SCHEDULE_LOCK:
        if _SYNC_SCHEDULED:
            return False
        _SYNC_SCHEDULED = True

    try:
        if not _needs_sync(db_path):
            with _SCHEDULE_LOCK:
                _SYNC_SCHEDULED = False
            return False
        thread = threading.Thread(
            target=_sync_worker,
            args=(str(db_path),),
            name="today-remote-words",
            daemon=True,
        )
        thread.start()
        return True
    except Exception as error:  # noqa: BLE001
        with _SCHEDULE_LOCK:
            _SYNC_SCHEDULED = False
        LOGGER.warning("安排联网词库同步失败：%s", error)
        return False


def initial_sync(db_path: str | Path) -> dict | None:
    """首次建库时阻塞同步一次，保证打开 App 就能看到联网词库。

    之后启动只在后台按 TTL 刷新，避免每次启动都等待网络。
    """
    if not sync_enabled():
        return None

    from . import db as db_module

    conn = db_module.connect(db_path)
    try:
        if remote_word_count(conn) == 0:
            return sync_remote_words(conn, force=True)
        schedule_remote_sync(db_path)
        return None
    finally:
        conn.close()
