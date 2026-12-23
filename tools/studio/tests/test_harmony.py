import unittest
from harmony import analyse,accept
from studio import StudioError
import xml.etree.ElementTree as ET

XML='''<score-partwise><part-list><score-part id="P1"><part-name>Solo</part-name></score-part><score-part id="P2"><part-name>Base</part-name></score-part></part-list><part id="P1"><measure number="1"><attributes><divisions>1</divisions><clef><sign>TAB</sign></clef></attributes><note><pitch><step>G</step><octave>4</octave></pitch><duration>1</duration><notations><technical><string>1</string><fret>3</fret></technical></notations></note></measure></part><part id="P2"><measure number="1"><attributes><divisions>1</divisions></attributes><note><pitch><step>C</step><octave>3</octave></pitch><duration>1</duration></note><note><chord/><pitch><step>E</step><octave>3</octave></pitch><duration>1</duration></note></measure></part></score-partwise>'''
class TestHarmony(unittest.TestCase):
    def test_concurrent_instruments_and_idempotence(self):
        xml,report=analyse(XML,insert=True)
        self.assertEqual(report[0]['parts'],['P1','P2'])
        self.assertEqual(report[0]['kind'],'major')
        self.assertTrue(report[0]['inserted'])
        self.assertEqual(ET.fromstring(xml).findtext('./part/measure/harmony/root/root-step'),'C')
        again,_=analyse(xml,insert=True)
        self.assertEqual(len(ET.fromstring(again).findall('.//harmony')),1)
    def test_arpeggio_is_suggested_not_automatically_added(self):
        root=ET.fromstring(XML); root.remove(root.findall('part')[1]); measure=root.find('./part/measure'); measure.clear();measure.set('number','1')
        a=ET.SubElement(measure,'attributes');ET.SubElement(a,'divisions').text='2';ET.SubElement(ET.SubElement(a,'clef'),'sign').text='TAB'
        for step in ('C','E','G'):
            n=ET.SubElement(measure,'note');pitch=ET.SubElement(n,'pitch');ET.SubElement(pitch,'step').text=step;ET.SubElement(pitch,'octave').text='4';ET.SubElement(n,'duration').text='1'
        xml,report=analyse(ET.tostring(root,encoding='unicode'),insert=True)
        self.assertTrue(any(c['evidence']=='arpejo' for c in report))
        self.assertIsNone(ET.fromstring(xml).find('.//harmony'))

    def test_manually_accept_and_preserve_existing(self):
        candidate={'part':'P1','measure_index':0,'root':'C','alter':0,'kind':'major','onset_q':'0'}
        xml=accept(XML,candidate)
        self.assertEqual(ET.fromstring(xml).findtext('./part/measure/harmony/root/root-step'),'C')
        with self.assertRaises(StudioError):accept(xml,candidate)

    def test_melody_alone_no_insertion(self):
        root=ET.fromstring(XML); root.remove(root.findall('part')[1])
        xml,report=analyse(ET.tostring(root,encoding='unicode'),insert=True)
        self.assertIsNone(ET.fromstring(xml).find('.//harmony'))

if __name__=='__main__': unittest.main()
