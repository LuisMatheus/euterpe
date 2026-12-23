import base64
import io
import json
import os
import subprocess
import tempfile
from pathlib import Path
from fastapi import FastAPI, HTTPException
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel
from studio import StudioError, import_ascii, export_project, analyse_chords, validate, compare, unpack_mxl
from visualocr import scan_document
import projects
from enhance import merge_candidates
from guided import recover_frets
from harmony import accept as accept_chord
import urllib.request
import urllib.error

app=FastAPI(title='Euterpe Studio', docs_url=None, redoc_url=None)
app.mount('/static',StaticFiles(directory=Path(__file__).parent/'static'),name='static')
class Request(BaseModel):
    text:str=''
    other:str=''
    project:dict={}
    threshold:float=.90
    filename:str=''
    data:str=''
    strings:int=6
    project_id:str=''
    page:int=1
    candidate:dict={}

def run(fn):
    try: return fn()
    except (StudioError, ValueError, OSError, RuntimeError, subprocess.SubprocessError) as exc: raise HTTPException(400,str(exc)) from exc

@app.get('/')
def home(): return FileResponse(Path(__file__).parent/'static/index.html')
@app.post('/api/import')
def ascii_import(req:Request): return run(lambda:import_ascii(req.text))
@app.post('/api/export')
def xml_export(req:Request): return run(lambda:{'xml':export_project(req.project)})
@app.post('/api/chords')
def chords(req:Request):
    def process():
        if not .7<=req.threshold<=1: raise StudioError('O limite deve estar entre 0,70 e 1.')
        xml,report=analyse_chords(req.text,req.threshold,True); return {'xml':xml,'report':report}
    return run(process)
@app.post('/api/validate')
def validation(req:Request): return run(lambda:validate(req.text))
@app.post('/api/diff')
def diff(req:Request): return run(lambda:compare(req.text,req.other))
@app.post('/api/ocr')
def ocr(req:Request):
    def process():
        raw=base64.b64decode(req.data,validate=True)
        return scan_document(raw,req.filename,req.strings)
    return run(process)

@app.post('/api/unpack')
def unpack(req:Request): return run(lambda:{'xml':unpack_mxl(base64.b64decode(req.data,validate=True))})

@app.get('/api/projects')
def list_projects(): return run(projects.list_projects)
@app.get('/api/projects/{project_id}')
def get_project(project_id:str): return run(lambda:projects.load(project_id))
@app.post('/api/projects')
def save_project(req:Request): return run(lambda:{'id':projects.save(req.project,req.project_id or None)})
@app.delete('/api/projects/{project_id}')
def delete_project(project_id:str): return run(lambda:projects.delete(project_id))

@app.post('/api/enhance')
def enhance(req:Request):
    def process():
        if req.project.get('strings') not in (6,7): raise StudioError('A análise avançada aceita tablaturas de seis ou sete cordas.')
        page=next((p for p in req.project.get('pages',[]) if p.get('number')==req.page),None)
        if page is None or not page.get('image','').startswith('data:image/png;base64,'): raise StudioError('Página de imagem inválida.')
        payload=json.dumps({'image':page['image'].split(',',1)[1]}).encode()
        request=urllib.request.Request('http://advanced:8000/recognize',data=payload,headers={'Content-Type':'application/json'})
        try:
            opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
            with opener.open(request,timeout=600) as response: result=json.load(response)
        except urllib.error.HTTPError as exc:
            try: detail=json.loads(exc.read(65536)).get('detail','Erro no reconhecimento avançado.')
            except (ValueError,OSError): detail='Erro no reconhecimento avançado.'
            raise StudioError(str(detail)) from exc
        except (urllib.error.URLError,TimeoutError) as exc: raise StudioError('O serviço de reconhecimento avançado não está disponível: '+str(exc)) from exc
        result=recover_frets(req.project,req.page,result)
        project,matched=merge_candidates(req.project,req.page,result)
        return {'project':project,'matched':matched,'warnings':result.get('warnings',[])}
    return run(process)

@app.post('/api/accept-chord')
def accept_suggestion(req:Request): return run(lambda:{'xml':accept_chord(req.text,req.candidate)})
