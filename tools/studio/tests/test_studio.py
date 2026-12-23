import unittest
import xml.etree.ElementTree as ET
from studio import StudioError, import_ascii, export_project, analyse_chords, compare, validate

TAB='''e|--0--12--|\nB|--0------|\nG|--0------|\nD|--2------|\nA|--2------|\nE|--0------|'''

class TestStudio(unittest.TestCase):
    def test_ascii_and_explicit_rhythm(self):
        p=import_ascii(TAB)
        self.assertEqual(len(p['measures'][0]['events']),2)
        self.assertEqual(p['measures'][0]['events'][1]['notes'][0]['fret'],12)
        with self.assertRaises(StudioError): export_project(p)
        p['tuning_confirmed']=True
        for event in p['measures'][0]['events']: event['duration']=1
        xml=export_project(p); root=ET.fromstring(xml)
        self.assertEqual(len(root.findall('.//note')),7)
        self.assertEqual(root.findtext('.//staff-tuning/tuning-step'),'E')
        self.assertEqual(validate(xml),[])

    def test_existing_chords_and_idempotence(self):
        p=import_ascii(TAB); p['tuning_confirmed']=True
        for event in p['measures'][0]['events']: event['duration']=1
        xml=export_project(p)
        result,report=analyse_chords(xml,insert=True)
        self.assertTrue(report)
        again,_=analyse_chords(result,insert=True)
        self.assertEqual(len(ET.fromstring(again).findall('.//harmony')),len(ET.fromstring(result).findall('.//harmony')))

    def test_difference_and_invalid_xml(self):
        p=import_ascii(TAB); p['tuning_confirmed']=True
        for event in p['measures'][0]['events']: event['duration']=1
        xml=export_project(p)
        self.assertEqual(compare(xml,xml),[])
        p['measures'][0]['events'][1]['notes'][0]['fret']=13
        self.assertEqual(compare(xml,export_project(p))[0]['change'],'alterado')
        with self.assertRaises(StudioError): validate('<!DOCTYPE score-partwise [<!ENTITY x "oops">]><score-partwise/>')

if __name__=='__main__': unittest.main()
