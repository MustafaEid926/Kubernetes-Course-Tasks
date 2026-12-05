import os
import pymysql
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel

app = FastAPI(title="webapp-stack API (Task 3)")

WRITE_HOST = os.environ["WRITE_HOST"]   # from ConfigMap: Service mysql-write
READ_HOST = os.environ["READ_HOST"]     # from ConfigMap: Service mysql-read
DB_NAME = os.environ["DB_NAME"]
DB_USER = os.environ["DB_USER"]
DB_PASSWORD = os.environ["DB_PASSWORD"]  # from Secret


def connect(host):
    return pymysql.connect(host=host, user=DB_USER, password=DB_PASSWORD,
                           database=DB_NAME, connect_timeout=5,
                           cursorclass=pymysql.cursors.DictCursor, autocommit=True)


class Note(BaseModel):
    text: str


@app.get("/health")
def health():
    return {"status": "ok"}


@app.post("/notes")
def add_note(note: Note):
    """Writes always go to mysql-write."""
    try:
        with connect(WRITE_HOST) as conn, conn.cursor() as cur:
            cur.execute("INSERT INTO notes (text) VALUES (%s)", (note.text,))
            cur.execute("SELECT @@hostname AS served_by")
            return {"id": cur.lastrowid, "written_via": WRITE_HOST,
                    "served_by": cur.fetchone()["served_by"]}
    except pymysql.MySQLError as e:
        raise HTTPException(status_code=503, detail=str(e))


@app.get("/notes")
def list_notes():
    """Reads always go to mysql-read (2 replicas behind one Service)."""
    try:
        with connect(READ_HOST) as conn, conn.cursor() as cur:
            cur.execute("SELECT id, text, created_at FROM notes ORDER BY id")
            rows = cur.fetchall()
            cur.execute("SELECT @@hostname AS served_by")
            return {"read_via": READ_HOST, "served_by": cur.fetchone()["served_by"],
                    "notes": rows}
    except pymysql.MySQLError as e:
        raise HTTPException(status_code=503, detail=str(e))
