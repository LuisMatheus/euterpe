import unittest
from enhance import merge_candidates

PROJECT={'tuning':[64,59,55,50,45,40],'capo':0,'pages':[{'number':1,'width':1000,'height':1000,'systems':[{'x0':0,'x1':1000,'lines':[100,120,140,160,180,200]}]}],'measures':[{'page':1,'events':[{'notes':[{'string':3,'fret':3,'bbox':[95,135,105,145]}],'duration':None}]}]}
class TestEnhance(unittest.TestCase):
    def test_merges_only_matching_position_and_pitch(self):
        model={'width':2000,'height':2000,'events':[{'x':200,'y':280,'midi':58,'startBeat':0,'durationBeats':.5,'durationFallback':False,'guitarEffect':{'type':'bend','semitones':1}},{'x':200,'y':280,'midi':61,'startBeat':0,'durationBeats':1,'durationFallback':False}]}
        p,count=merge_candidates(PROJECT,1,model);self.assertEqual(count,1)
        event=p['measures'][0]['events'][0];self.assertEqual(event['rhythm_guess']['duration'],.5)
        self.assertIsNone(event['duration']);self.assertEqual(event['notes'][0]['technique_suggestion']['bend_alter'],1)
        self.assertNotIn('rhythm_guess',PROJECT['measures'][0]['events'][0])
    def test_aligns_standard_notation_above_tab_by_pitch_and_position(self):
        model={'width':1000,'height':1000,'events':[{'x':100,'y':20,'midi':58,'startBeat':0,'durationBeats':.5,'durationFallback':False}]}
        p,count=merge_candidates(PROJECT,1,model);self.assertEqual(count,1)
        self.assertEqual(p['measures'][0]['events'][0]['rhythm_guess']['duration'],.5)

    def test_meter_and_tempo_suggestions_require_aligned_measures(self):
        model={'width':1000,'height':1000,'events':[],'measureCount':1,
               'meterChanges':[{'measureIndex':0,'numerator':5,'denominator':8}],
               'tempoChanges':[{'measureIndex':0,'bpm':212,'positionInMeasure':0}]}
        p,_=merge_candidates(PROJECT,1,model)
        self.assertEqual(p['measures'][0]['meter_suggestion'],[5,8]);self.assertEqual(p['measures'][0]['tempo_suggestion'],212)
        self.assertNotIn('meter',p['measures'][0]);self.assertNotIn('tempo',p['measures'][0])
        model['measureCount']=2;p,_=merge_candidates(PROJECT,1,model)
        self.assertNotIn('meter_suggestion',p['measures'][0])

    def test_guided_recovery_stays_unconfirmed(self):
        project={'tuning':[64,59,55,50,45,40],'capo':0,'pages':[{'number':1,'width':1000,'height':1000,'systems':[{'x0':0,'x1':1000,'lines':[100,120,140,160,180,200]}]}],'measures':[{'page':1,'system':0,'bbox':[0,80,1000,220],'events':[]}]}
        model={'width':1000,'height':1000,'events':[{'x':100,'y':20,'midi':58,'guidedString':3,'guidedFret':3}]}
        p,count=merge_candidates(project,1,model);self.assertEqual(count,1)
        note=p['measures'][0]['events'][0]['notes'][0];self.assertEqual((note['string'],note['fret']),(3,3));self.assertTrue(note['needs_review'])

    def test_standard_score_unmatched_note_keeps_string_unknown(self):
        project={'tuning':[64,59,55,50,45,40],'capo':0,'pages':[{'number':1,'width':1000,'height':1000,'systems':[{'x0':0,'x1':1000,'lines':[100,120,140,160,180,200]}]}],'measures':[{'page':1,'system':0,'bbox':[0,80,1000,220],'events':[]}]}
        model={'width':1000,'height':1000,'events':[{'x':100,'y':20,'midi':58,'startBeat':0,'durationBeats':.5,'durationFallback':False}]}
        p,count=merge_candidates(project,1,model);self.assertEqual(count,1)
        note=p['measures'][0]['events'][0]['notes'][0];self.assertIsNone(note['string']);self.assertIsNone(note['fret']);self.assertTrue(note['needs_review'])

    def test_adds_missing_note_but_requires_review(self):
        project={'tuning':[64,59,55,50,45,40],'capo':0,'pages':[{'number':1,'width':1000,'height':1000,'systems':[{'x0':0,'x1':1000,'lines':[100,120,140,160,180,200]}]}],'measures':[{'page':1,'bbox':[0,80,1000,220],'events':[]}]}
        model={'width':1000,'height':1000,'events':[{'x':100,'y':140,'midi':58,'startBeat':0,'durationBeats':.5,'durationFallback':False}]}
        p,count=merge_candidates(project,1,model);self.assertEqual(count,1)
        note=p['measures'][0]['events'][0]['notes'][0];self.assertEqual((note['string'],note['fret']),(3,3));self.assertTrue(note['needs_review'])

    def test_estimated_durations_are_not_suggested(self):
        model={'width':1000,'height':1000,'events':[{'x':100,'y':140,'midi':58,'startBeat':0,'durationBeats':.5,'durationFallback':True}]}
        p,count=merge_candidates(PROJECT,1,model);self.assertEqual(count,1);self.assertNotIn('rhythm_guess',p['measures'][0]['events'][0])
if __name__=='__main__':unittest.main()
