import unittest
import xml.etree.ElementTree as ET
from harmony import analyse
from studio import STEPS

class TestHarmonyBenchmark(unittest.TestCase):
    def test_known_concurrent_chords(self):
        total=correct=0
        for root in range(12):
            for kind,intervals in [('major',(0,4,7)),('minor',(0,3,7)),('dominant',(0,4,7,10)),('minor-seventh',(0,3,7,10))]:
                xml=ET.Element('score-partwise'); plist=ET.SubElement(xml,'part-list')
                for part_id,notes in [('P1',[60+root+intervals[-1]]),('P2',[48+root+i for i in intervals[:-1]])]:
                    part=ET.SubElement(xml,'part',id=part_id); measure=ET.SubElement(part,'measure',number='1'); attrs=ET.SubElement(measure,'attributes');ET.SubElement(attrs,'divisions').text='1'
                    if part_id=='P1': ET.SubElement(ET.SubElement(attrs,'clef'),'sign').text='TAB'
                    for i,midi in enumerate(notes):
                        n=ET.SubElement(measure,'note')
                        if i: ET.SubElement(n,'chord')
                        pitch=ET.SubElement(n,'pitch');step,alter=STEPS[midi%12];ET.SubElement(pitch,'step').text=step
                        if alter: ET.SubElement(pitch,'alter').text=str(alter)
                        ET.SubElement(pitch,'octave').text=str(midi//12-1);ET.SubElement(n,'duration').text='1'
                _,report=analyse(ET.tostring(xml,encoding='unicode'),insert=True)
                for entry in report:
                    if entry['inserted']:
                        total+=1
                        if entry['root']==STEPS[root][0] and entry['alter']==STEPS[root][1] and entry['kind']==kind:correct+=1
        self.assertGreaterEqual(total,24)
        self.assertGreaterEqual(correct/total,.95,(correct,total))

if __name__=='__main__':unittest.main()
