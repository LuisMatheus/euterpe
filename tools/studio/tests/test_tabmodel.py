import base64,importlib.util,io,json,unittest
from pathlib import Path
from unittest.mock import patch
from PIL import Image
from fastapi import HTTPException
from studio import StudioError,export_project
from tabmodel import predictions_to_project
import app as studio_app

spec=importlib.util.spec_from_file_location('guitar_worker',Path(__file__).resolve().parent.parent/'guitar'/'worker.py')
worker=importlib.util.module_from_spec(spec);spec.loader.exec_module(worker)

def source():
    out=io.BytesIO();Image.new('RGB',(400,260),'white').save(out,format='PNG')
    return {'title':'Teste','strings':6,'tuning':[64,59,55,50,45,40],'tuning_confirmed':False,'capo':0,'pages':[{'number':1,'width':400,'height':260,'image':'data:image/png;base64,'+base64.b64encode(out.getvalue()).decode(),'systems':[{'x0':20,'x1':380,'lines':[100,120,140,160,180,200],'cuts':[20,200,380]}]}]}

class TestTabModel(unittest.TestCase):
    def test_tokens_are_reviewable_and_preserve_string_order(self):
        tokens=['TS_4_4','CAPO_2','BAR','BEAT','DUR_8','N_S6_F0','N_S2_F4','NTECH_TIE_START','BEAT','DUR_8','REST','END_BAR','BAR','BEAT','DUR_4','DOTS_1','TUPLET_3_2','N_S3_F7','NTECH_VIBRATO_1','END_BAR']
        p=predictions_to_project([{'system':0,'tokens':tokens}],source(),1)
        self.assertEqual(p['capo_suggestion'],2);self.assertEqual(p['measures'][0]['meter_suggestion'],[4,4])
        first=p['measures'][0]['events'][0];self.assertEqual([(n['string'],n['fret']) for n in first['notes']],[(1,0),(5,4)])
        self.assertTrue(all(n['needs_review'] for n in first['notes']));self.assertEqual(first['notes'][1]['tie_suggestion'],'start')
        self.assertIsNone(first['duration']);self.assertEqual(first['rhythm_guess']['duration'],.5)
        self.assertTrue(p['measures'][0]['events'][1]['rest']);self.assertEqual(p['measures'][1]['events'][0]['rhythm_guess']['duration'],1.0)
        self.assertIn('bbox',p['measures'][0]);self.assertFalse(p['tuning_confirmed'])
        with self.assertRaises(StudioError):export_project(p)

    def test_unknown_notation_is_not_silently_lost(self):
        p=predictions_to_project([{'system':0,'tokens':['BAR','BEAT','DUR_4','N_S1_FX','NTECH_BEND_2','REPEAT_START','END_BAR']}],source(),1)
        n=p['measures'][0]['events'][0]['notes'][0]
        self.assertTrue(n['muted']);self.assertIsNone(n['fret']);self.assertEqual(n['model_techniques'],['BEND_2'])
        self.assertTrue(any('REPEAT_START' in w for w in p['warnings']))
        self.assertNotIn('bbox',p['measures'][0])

    def test_conflicting_rest_and_notes_require_explicit_choice(self):
        p=predictions_to_project([{'system':0,'tokens':['BAR','BEAT','DUR_4','REST','N_S6_F0','END_BAR']}],source(),1)
        e=p['measures'][0]['events'][0];self.assertTrue(e['rest_conflict']);self.assertEqual(len(e['notes']),1)
        p['tuning_confirmed']=True;e['duration']=1;e['notes'][0]['needs_review']=False
        with self.assertRaises(StudioError):export_project(p)
        e['rest_conflict']=False;e['rest']=False
        self.assertIn('<fret>0</fret>',export_project(p))

    def test_overfull_model_measure_is_flagged_and_blocked(self):
        tokens=['TS_4_4','BAR']+sum((['BEAT','DUR_4','N_S6_F0'] for _ in range(5)),[])+['END_BAR']
        p=predictions_to_project([{'system':0,'tokens':tokens}],source(),1);m=p['measures'][0]
        self.assertIn('ultrapassam',m['rhythm_issue']);p['tuning_confirmed']=True
        for e in m['events']:e['duration']=1;e['notes'][0]['needs_review']=False
        with self.assertRaisesRegex(StudioError,'fórmula de compasso'):export_project(p)
        m['meter']=m.pop('meter_suggestion')
        with self.assertRaisesRegex(StudioError,'ultrapassa'):export_project(p)
        m['events'].pop()
        self.assertIn('<fret>0</fret>',export_project(p))

    def test_accepted_dotted_tuplet_keeps_its_written_figure(self):
        import xml.etree.ElementTree as ET
        from studio import validate
        p=predictions_to_project([{'system':0,'tokens':['BAR','BEAT','DUR_4','DOTS_1','TUPLET_3_2','N_S6_F0','END_BAR']}],source(),1)
        event=p['measures'][0]['events'][0];event['duration']=event['rhythm_guess']['duration'];event['rhythm_notation']=event['rhythm_guess']['notation'];event['notes'][0]['needs_review']=False;p['tuning_confirmed']=True
        xml=export_project(p);note=ET.fromstring(xml).find('.//note')
        self.assertEqual(note.findtext('type'),'quarter');self.assertIsNotNone(note.find('dot'))
        self.assertEqual(note.findtext('time-modification/actual-notes'),'3');self.assertEqual(note.findtext('time-modification/normal-notes'),'2')
        self.assertEqual(validate(xml),[])
        event['duration']=.5
        with self.assertRaises(StudioError):export_project(p)

    def test_worker_runs_one_offline_subprocess_for_all_clips(self):
        clip=source()['pages'][0]['image'].split(',',1)[1]
        def fake(command,**kwargs):
            target=Path(command[command.index('--output-json')+1]);target.write_text(json.dumps({'predictions':[{'clipId':'0','tokens':['BAR','END_BAR'],'warnings':[]}]}))
            self.assertIn('--constrained',command)
            return type('Run',(),{'returncode':0,'stderr':'','stdout':''})()
        with patch.object(worker.subprocess,'run',side_effect=fake) as run:
            result=worker.recognize(worker.Request(clips=[worker.Clip(system=0,image=clip)]))
        run.assert_called_once();self.assertEqual(result['predictions'][0]['system'],0)

    def test_api_crops_system_and_requires_six_strings(self):
        p=source();data={'predictions':[{'system':0,'tokens':['BAR','BEAT','DUR_4','N_S6_F0','END_BAR']}],'warnings':[]}
        class Response:
            def __enter__(self):return io.BytesIO(json.dumps(data).encode())
            def __exit__(self,*args):pass
        class Opener:
            def open(self,request,timeout):
                self_test.assertEqual(len(json.loads(request.data)['clips']),1);return Response()
        self_test=self
        with patch.object(studio_app.urllib.request,'build_opener',return_value=Opener()):
            result=studio_app.guitar_model(studio_app.Request(project=p,page=1))
        self.assertEqual(result['project']['measures'][0]['events'][0]['notes'][0]['string'],1)
        p['strings']=4
        with self.assertRaises(HTTPException):studio_app.guitar_model(studio_app.Request(project=p,page=1))

    def test_disabled_optional_service_explains_how_to_enable_it(self):
        from urllib.error import URLError
        class Opener:
            def open(self,request,timeout):raise URLError('not running')
        with patch.object(studio_app.urllib.request,'build_opener',return_value=Opener()):
            with self.assertRaises(HTTPException) as failure:
                studio_app.guitar_model(studio_app.Request(project=source(),page=1))
        self.assertIn('guitar-model',failure.exception.detail)
if __name__=='__main__':unittest.main()
