"""Offline Oemer worker, isolated from the main editor and the internet."""
import base64
import io
import subprocess
import tempfile
import threading
from pathlib import Path
from fastapi import FastAPI, HTTPException
from PIL import Image
from pydantic import BaseModel

app=FastAPI(docs_url=None,redoc_url=None)
lock=threading.Lock()
class Request(BaseModel):
    image:str
    deskew:bool=False

@app.post('/recognize')
def recognize(req:Request):
    try:
        data=base64.b64decode(req.image,validate=True)
        if len(data)>16*1024*1024:raise ValueError('Imagem excede 16 MiB.')
        with Image.open(io.BytesIO(data)) as image:
            if image.width*image.height>24_000_000:raise ValueError('Imagem excede 24 megapixels.')
            with tempfile.TemporaryDirectory() as temp:
                source=Path(temp)/'pagina.png'; output=Path(temp)/'saida.musicxml'
                image.convert('RGB').save(source)
                command=['oemer',str(source),'-o',str(output)]
                if not req.deskew:command.append('--without-deskew')
                with lock:
                    run=subprocess.run(command,capture_output=True,text=True,timeout=1200)
                if run.returncode or not output.exists():
                    detail=(run.stderr or run.stdout)[-1200:]
                    raise RuntimeError('Oemer não conseguiu reconhecer a página. '+detail)
                xml=output.read_text(encoding='utf-8')
                if len(xml)>16*1024*1024:raise ValueError('MusicXML excede 16 MiB.')
                return {'xml':xml}
    except (ValueError,OSError,RuntimeError,subprocess.SubprocessError) as exc:
        raise HTTPException(400,str(exc)) from exc
