import unittest
from studio import import_ascii, export_project, validate, compare

TAB='e|--0--2--|\nB|--0-----|\nG|--0-----|\nD|--2-----|\nA|--2-----|\nE|--0-----|'
def sample():
    p=import_ascii(TAB); p['tuning_confirmed']=True; p['meter']=[4,4]; p['tempo']=120
    for e in p['measures'][0]['events']: e['duration']=1
    p['measures'][0]['comment']='Verso';p['measures'][0]['harmony']='Em'
    return p

class TestValidation(unittest.TestCase):
    def test_musicxml_schema_rest_and_technique(self):
        p=sample(); p['measures'][0]['events'][0]['notes'][0]['technique']='hammer-on-start';p['measures'][0]['events'][1]['notes'][0]['technique']='hammer-on-stop'
        p['measures'][0]['events'].append({'rest':True,'notes':[],'duration':2})
        self.assertEqual(validate(export_project(p)),[])
    def test_each_supported_technique_uses_valid_musicxml(self):
        from lxml import etree
        from pathlib import Path
        schema=etree.XMLSchema(etree.parse(str(Path(__file__).resolve().parent.parent/'schema/musicxml.xsd')))
        for technique in ('tap','pick-up','pick-down','harmonic','vibrato','palm-mute','bend'):
            p=sample();note=p['measures'][0]['events'][0]['notes'][0];note['technique']=technique
            if technique=='bend':note['bend_alter']=.5
            self.assertTrue(schema.validate(etree.fromstring(export_project(p).encode())),(technique,schema.error_log))

    def test_dotted_and_triplet_notation_match_durations(self):
        import xml.etree.ElementTree as ET
        p=sample();p['measures'][0]['events'][0]['duration']=0.75;p['measures'][0]['events'][1]['duration']=1/3
        root=ET.fromstring(export_project(p));notes=root.findall('./part/measure/note')
        self.assertEqual(notes[0].findtext('type'),'eighth');self.assertIsNotNone(notes[0].find('dot'))
        self.assertEqual(notes[-1].findtext('type'),'eighth');self.assertEqual(notes[-1].findtext('time-modification/actual-notes'),'3');self.assertEqual(notes[-1].findtext('time-modification/normal-notes'),'2')
        self.assertEqual(validate(export_project(p)),[])

    def test_tie_between_same_pitch_notes_is_valid_musicxml(self):
        import xml.etree.ElementTree as ET
        p=sample();first=p['measures'][0]['events'][0]['notes'][0]
        second=p['measures'][0]['events'][1]['notes'][0];second['fret']=first['fret']
        first['tie']='start';second['tie']='stop'
        xml=export_project(p);root=ET.fromstring(xml);notes=root.findall('./part/measure/note')
        self.assertEqual(notes[0].find('tie').get('type'),'start')
        self.assertEqual(notes[0].find('notations/tied').get('type'),'start')
        self.assertEqual(notes[-1].find('tie').get('type'),'stop')
        self.assertEqual(validate(xml),[])

    def test_unsupported_duration_rejected(self):
        from studio import StudioError
        p=sample();p['measures'][0]['events'][0]['duration']=1.25
        with self.assertRaises(StudioError):export_project(p)

    def test_meter_and_tempo_changes(self):
        import xml.etree.ElementTree as ET
        p=sample();p['measures'].append({'number':'2','meter':[5,8],'tempo':212,'events':[{'duration':1,'notes':[{'string':1,'fret':3}]}]})
        xml=export_project(p);root=ET.fromstring(xml);second=root.findall('./part/measure')[1]
        self.assertEqual((second.findtext('attributes/time/beats'),second.findtext('attributes/time/beat-type')),('5','8'))
        self.assertEqual(second.find('direction/sound').get('tempo'),'212');self.assertEqual(validate(xml),[])

    def test_compare_identifies_changes(self):
        p=sample(); original=export_project(p)
        p['measures'][0]['events'][1]['duration']=.5
        changes=compare(original,export_project(p))
        self.assertIn('ritmo',changes[0]['categories'])
        self.assertNotIn('notas',changes[0]['categories'])
    def test_fret_pitch_conflict(self):
        xml=export_project(sample()).replace('<fret>2</fret>','<fret>3</fret>',1)
        self.assertTrue(any('Altura declarada' in x['message'] for x in validate(xml)))
    def test_unclosed_technique(self):
        p=sample();p['measures'][0]['events'][0]['notes'][0]['technique']='slide-start'
        self.assertTrue(any('sem término' in x['message'] for x in validate(export_project(p))))

if __name__=='__main__':unittest.main()
