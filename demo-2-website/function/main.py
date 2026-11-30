"""Demo website API (Cloud Run functions, Python).

POST /visit  {"visitorId": "<uuid>", "nick": "Ania"}  -> records a visit, returns stats
GET  /stats                                         -> {"views", "participants", "nicks"}

Stored data: nickname, a random browser ID (UUID), visit times and visit count.
Moderation: setting `hidden: true` on a participant document hides that nickname permanently.

User-facing error messages are in Polish because the participants read them.
"""

import logging
import os
import re
import threading
import time
import uuid

import functions_framework
from google.cloud import firestore

ALLOWED_ORIGIN = os.environ.get("ALLOWED_ORIGIN", "*")
DATABASE = os.environ.get("FIRESTORE_DATABASE", "(default)")
NICK_RE = re.compile(r"^[\w \-]{1,20}$")  # letters (incl. Polish), digits, _, space, -
LIST_LIMIT = 50
CACHE_SECONDS = 3  # ~50 phones poll every 5 s; the cache saves Firestore reads

PARTICIPANTS = "participants"
STATS_DOC = ("stats", "page")

_db = None
_cache = {"time": 0.0, "data": None}
_lock = threading.Lock()  # one stats read at a time per instance; other requests wait for the cache


def db():
    global _db
    if _db is None:
        _db = firestore.Client(database=DATABASE)
    return _db


def cors_headers():
    return {
        "Access-Control-Allow-Origin": ALLOWED_ORIGIN,
        "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
        "Access-Control-Allow-Headers": "Content-Type",
        "Access-Control-Max-Age": "3600",
        "Vary": "Origin",
        "Cache-Control": "no-store",
    }


def validate(data):
    """Return (visitor_id, nick) or raise ValueError with a user-facing message."""
    if not isinstance(data, dict):
        raise ValueError("Brak danych.")
    try:
        visitor_id = str(uuid.UUID(str(data.get("visitorId", ""))))
    except ValueError:
        raise ValueError("Niepoprawny identyfikator.") from None
    nick = " ".join(str(data.get("nick", "")).split())  # trim and collapse whitespace
    if not NICK_RE.fullmatch(nick):
        raise ValueError("Nick: 1–20 znaków, litery, cyfry, spacja, _ lub -.")
    return visitor_id, nick


def _cache_fresh():
    return _cache["data"] is not None and time.monotonic() - _cache["time"] < CACHE_SECONDS


def read_stats():
    with _lock:
        if _cache_fresh():
            return _cache["data"]

        client = db()
        stats = client.collection(STATS_DOC[0]).document(STATS_DOC[1]).get()
        views = (stats.to_dict() or {}).get("views", 0) if stats.exists else 0
        total = client.collection(PARTICIPANTS).count().get()[0][0].value
        hidden = client.collection(PARTICIPANTS).where(filter=firestore.FieldFilter("hidden", "==", True)).count().get()[0][0].value
        participants = total - hidden
        latest = (
            client.collection(PARTICIPANTS)
            .order_by("last_visit", direction=firestore.Query.DESCENDING)
            .limit(LIST_LIMIT + 10)  # headroom for hidden nicknames
            .stream()
        )
        nicks = [d.get("nick") for d in latest if not (d.to_dict() or {}).get("hidden")]
        data = {
            "views": int(views),
            "participants": int(participants),
            "nicks": nicks[:LIST_LIMIT],
        }
        _cache.update(time=time.monotonic(), data=data)
        return data


@firestore.transactional
def _save_in_transaction(transaction, client, visitor_id, nick):
    ref = client.collection(PARTICIPANTS).document(visitor_id)
    snap = ref.get(transaction=transaction)
    update = {"last_visit": firestore.SERVER_TIMESTAMP, "visits": firestore.Increment(1)}
    if not snap.exists:
        update["first_visit"] = firestore.SERVER_TIMESTAMP
    if not (snap.to_dict() or {}).get("hidden"):
        update["nick"] = nick  # a hidden nickname stays as it was
    transaction.set(ref, update, merge=True)


def save_visit(visitor_id, nick):
    client = db()
    _save_in_transaction(client.transaction(), client, visitor_id, nick)
    # The shared view counter is updated outside the transaction, so a burst of visits
    # doesn't make every transaction contend on the same document.
    client.collection(STATS_DOC[0]).document(STATS_DOC[1]).set({"views": firestore.Increment(1)}, merge=True)
    with _lock:
        _cache["data"] = None  # a new visit invalidates the cached stats


@functions_framework.http
def api(request):
    headers = cors_headers()
    try:
        return _route(request, headers)
    except Exception:  # keep CORS headers so the browser shows the message instead of "Failed to fetch"
        logging.exception("Request handling failed")
        return ({"error": "Serwer chwilowo nie odpowiada. Spróbuj za chwilę."}, 500, headers)


def _route(request, headers):
    if request.method == "OPTIONS":
        return ("", 204, headers)

    path = request.path.rstrip("/") or "/"

    if path == "/visit":
        if request.method != "POST":
            return ({"error": "Użyj POST."}, 405, headers)
        try:
            visitor_id, nick = validate(request.get_json(silent=True))
        except ValueError as e:
            return ({"error": str(e)}, 400, headers)
        save_visit(visitor_id, nick)
        return (read_stats(), 200, headers)

    if path == "/stats":
        if request.method != "GET":
            return ({"error": "Użyj GET."}, 405, headers)
        return (read_stats(), 200, headers)

    return ({"error": "Nie ma takiej ścieżki."}, 404, headers)
