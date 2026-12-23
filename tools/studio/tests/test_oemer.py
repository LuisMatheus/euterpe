import base64,importlib.util,io,json,unittest
from pathlib import Path
from unittest.mock import patch
import fitz
from PIL import Image
from fastapi import HTTPException
import app as studio_app
from studio import normalize_oemer,validate

spec=importlib.util.spec_from_file_location('oemer_worker',Path(__file__).resolve().parent.parent/'oemer'/'worker.py')
worker=importlib.util.module_from_spec(spec);spec.loader.exec_module(worker)
XML='<?xml version="1.0"?><score-partwise version="4.0"><part-list><score-part id="P1"><part-name>Partitura</part-name></score-part></part-list><part id="P1"><measure number="1"/></part></score-partwise>'
class TestOemer(unittest.TestCase):
    def image(self):
        out=io.BytesIO();Image.new('RGB',(40,40),'white').save(out,format='PNG');return base64.b64encode(out.getvalue()).decode()
    def test_worker_runs_offline_and_reads_result(self):
        def fake(command,**kwargs):
            Path(command[command.index('-o')+1]).write_text(XML)
            self.assertIn('--without-deskew',command)
            return type('Run',(),{'returncode':0,'stdout':'','stderr':''})()
        with patch.object(worker.subprocess,'run',side_effect=fake):
            result=worker.recognize(worker.Request(image=self.image()))
        self.assertEqual(result['xml'],XML)
    def test_pdf_page_is_converted_and_sent_to_worker(self):
        doc=fitz.open();doc.new_page();doc.new_page();data=base64.b64encode(doc.tobytes()).decode()
        class Response:
            def __enter__(self):return io.BytesIO(json.dumps({'xml':XML}).encode())
            def __exit__(self,*args):pass
        class Opener:
            def open(self,request,timeout):
                payload=json.loads(request.data);self_test.assertTrue(payload['image']);self_test.assertTrue(payload['deskew']);return Response()
        self_test=self
        with patch.object(studio_app.urllib.request,'build_opener',return_value=Opener()):
            result=studio_app.score_ocr(studio_app.Request(filename='exemplo.pdf',data=data,page=2,deskew=True))
        self.assertEqual(result['xml'],normalize_oemer(XML))
    def test_bad_pdf_page_does_not_call_worker(self):
        doc=fitz.open();doc.new_page();data=base64.b64encode(doc.tobytes()).decode()
        with patch.object(studio_app.urllib.request,'build_opener') as opener:
            with self.assertRaises(HTTPException):studio_app.score_ocr(studio_app.Request(filename='a.pdf',data=data,page=2))
            opener.assert_not_called()
    def test_repairs_oemer_default_tempo_and_voice_order(self):
        import xml.etree.ElementTree as ET
        xml='''<score-partwise version="4.0"><part-list><score-part id="P1"><part-name>Partitura</part-name></score-part></part-list><part id="P1"><sound tempo="90"/><measure number="1"><attributes><divisions>1</divisions></attributes><note><pitch><step>C</step><octave>4</octave></pitch><duration>1</duration><type>quarter</type><stem>up</stem><staff>1</staff><voice>1</voice></note></measure></part></score-partwise>'''
        corrected=normalize_oemer(xml);root=ET.fromstring(corrected);note=root.find('.//note')
        self.assertIsNone(root.find('.//sound'))
        self.assertLess([n.tag for n in note].index('voice'),[n.tag for n in note].index('type'))
        self.assertEqual(validate(corrected),[])
if __name__=='__main__':unittest.main()
