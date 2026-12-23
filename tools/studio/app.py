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
from studio import StudioError, import_ascii, export_project, analyse_chords, validate, compare, unpack_mxl, normalize_oemer
from visualocr import scan_document
import fitz
from PIL import Image, ImageOps
import projects
from enhance import merge_candidates
from guided import recover_frets
from tabmodel import predictions_to_project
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
    deskew:bool=False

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

@app.post('/api/oemer')
def score_ocr(req:Request):
    def process():
        raw=base64.b64decode(req.data,validate=True)
        if len(raw)>16*1024*1024:raise StudioError('Arquivo excede 16 MiB.')
        ext=Path(req.filename).suffix.lower()
        if ext=='.pdf':
            doc=fitz.open(stream=raw,filetype='pdf')
            if doc.needs_pass:raise StudioError('PDF protegido por senha não é suportado.')
            if doc.page_count>40 or not 1<=req.page<=doc.page_count:raise StudioError('Página inválida ou PDF excede 40 páginas.')
            page=doc[req.page-1];scale=2.5
            if page.rect.width*scale*page.rect.height*scale>24_000_000:raise StudioError('Página excede 24 megapixels.')
            image=page.get_pixmap(matrix=fitz.Matrix(scale,scale),alpha=False).tobytes('png')
        elif ext in ('.png','.jpg','.jpeg'):
            if req.page!=1:raise StudioError('Imagens têm apenas uma página.')
            with Image.open(io.BytesIO(raw)) as source:
                if source.width*source.height>24_000_000:raise StudioError('Imagem excede 24 megapixels.')
                output=io.BytesIO();ImageOps.exif_transpose(source).convert('RGB').save(output,format='PNG');image=output.getvalue()
        else:raise StudioError('Use PDF, PNG ou JPEG.')
        payload=json.dumps({'image':base64.b64encode(image).decode(),'deskew':req.deskew}).encode()
        request=urllib.request.Request('http://oemer:8000/recognize',data=payload,headers={'Content-Type':'application/json'})
        try:
            opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
            with opener.open(request,timeout=1230) as response:result=json.load(response)
        except urllib.error.HTTPError as exc:
            try:detail=json.loads(exc.read(65536)).get('detail','Erro no Oemer.')
            except (ValueError,OSError):detail='Erro no Oemer.'
            raise StudioError(str(detail)) from exc
        except (urllib.error.URLError,TimeoutError) as exc:raise StudioError('O serviço Oemer não está disponível: '+str(exc)) from exc
        xml=normalize_oemer(result.get('xml',''))
        return {'xml':xml}
    return run(process)

@app.post('/api/guitar-model')
def guitar_model(req:Request):
    def process():
        project=req.project
        if project.get('strings')!=6:raise StudioError('O modelo de guitarra aceita seis cordas.')
        page=next((p for p in project.get('pages',[]) if p.get('number')==req.page),None)
        if not page or not page.get('image','').startswith('data:image/png;base64,'):raise StudioError('Página de imagem inválida.')
        systems=page.get('systems',[])
        if not 1<=len(systems)<=20:raise StudioError('Use uma página com até 20 sistemas de tablatura.')
        raw=base64.b64decode(page['image'].split(',',1)[1],validate=True)
        if len(raw)>16*1024*1024:raise StudioError('Imagem excede 16 MiB.')
        clips=[]
        with Image.open(io.BytesIO(raw)) as image:
            if image.width*image.height>24_000_000:raise StudioError('Imagem excede 24 megapixels.')
            for i,system in enumerate(systems):
                lines=system.get('lines',[])
                if len(lines)!=6:raise StudioError('Sistema de tablatura inválido.')
                sp=abs(lines[1]-lines[0])
                if sp<=0:raise StudioError('Sistema de tablatura inválido.')
                # Keep the complete standard staff and its stems above TAB.
                top=max(0,int(lines[0]-14*sp))
                if i:top=max(top,int(systems[i-1]['lines'][-1]+sp))
                bottom=min(image.height,int(lines[-1]+3*sp))
                left=max(0,int(system['x0']-6*sp));right=min(image.width,int(system['x1']+3*sp))
                if right<=left or bottom<=top:raise StudioError('Recorte inválido da tablatura.')
                output=io.BytesIO();image.crop((left,top,right,bottom)).save(output,format='PNG')
                clips.append({'system':i,'image':base64.b64encode(output.getvalue()).decode()})
        request=urllib.request.Request('http://guitar:8000/recognize',data=json.dumps({'clips':clips}).encode(),headers={'Content-Type':'application/json'})
        try:
            opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
            with opener.open(request,timeout=1230) as response:result=json.load(response)
        except urllib.error.HTTPError as exc:
            try:detail=json.loads(exc.read(65536)).get('detail','Erro no modelo de guitarra.')
            except (ValueError,OSError):detail='Erro no modelo de guitarra.'
            raise StudioError(str(detail)) from exc
        except (urllib.error.URLError,TimeoutError) as exc:raise StudioError('Modelo de guitarra indisponível. Execute docker compose --profile guitar-model up -d --build. '+str(exc)) from exc
        draft=predictions_to_project(result.get('predictions',[]),project,req.page)
        draft['warnings'].extend(str(w) for w in result.get('warnings',[]))
        return {'project':draft}
    return run(process)
