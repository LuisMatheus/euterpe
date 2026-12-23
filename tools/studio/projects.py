"""Durable local projects, stored outside the image in a Docker volume."""
import json
import os
import sqlite3
import time
import uuid
from pathlib import Path
from studio import StudioError

def _connection():
    path=Path(os.environ.get('EUTERPE_STUDIO_DATA','/data'));path.mkdir(parents=True,exist_ok=True)
    conn=sqlite3.connect(path/'projects.sqlite3',timeout=15)
    conn.execute('CREATE TABLE IF NOT EXISTS projects (id TEXT PRIMARY KEY, name TEXT NOT NULL, content TEXT NOT NULL, updated INTEGER NOT NULL)')
    return conn

def save(project,project_id=None):
    if not isinstance(project,dict) or 'measures' not in project: raise StudioError('Projeto inválido.')
    name=str(project.get('title') or 'Sem título')[:200]
    content=json.dumps(project,ensure_ascii=False,separators=(',',':'))
    if len(content)>150*1024*1024: raise StudioError('Projeto excede 150 MiB.')
    project_id=project_id or uuid.uuid4().hex
    if not all(x in '0123456789abcdef' for x in project_id) or len(project_id)!=32: raise StudioError('Identificador de projeto inválido.')
    with _connection() as db:
        db.execute('INSERT INTO projects(id,name,content,updated) VALUES(?,?,?,?) ON CONFLICT(id) DO UPDATE SET name=excluded.name,content=excluded.content,updated=excluded.updated',(project_id,name,content,time.time_ns()))
    return project_id

def list_projects():
    with _connection() as db:
        return [{'id':a,'name':b,'updated':c} for a,b,c in db.execute('SELECT id,name,updated FROM projects ORDER BY updated DESC')]

def load(project_id):
    with _connection() as db:
        row=db.execute('SELECT content FROM projects WHERE id=?',(project_id,)).fetchone()
    if not row: raise StudioError('Projeto não encontrado.')
    return json.loads(row[0])

def delete(project_id):
    with _connection() as db:
        cursor=db.execute('DELETE FROM projects WHERE id=?',(project_id,))
        if not cursor.rowcount: raise StudioError('Projeto não encontrado.')
