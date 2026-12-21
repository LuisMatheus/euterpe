local parser=require('musicxml')
local xml=[[<score-partwise><part-list><score-part id="P"><part-name>Guitarra</part-name></score-part></part-list><part id="P"><measure number="1"><attributes><divisions>48</divisions><time><beats>5</beats><beat-type>4</beat-type></time><clef><sign>TAB</sign></clef></attributes><note><duration>48</duration><notations><technical><string>1</string><fret>0</fret></technical></notations></note></measure><measure number="2"><forward><duration>216</duration></forward><note><rest measure="yes"/><duration>240</duration></note><backup><duration>216</duration></backup></measure></part></score-partwise>]]
local score=assert(parser.parse(xml))
local m=score.measures[2]
assert(m.duration==5 and m.rests[1].time==0)
assert(m.score_metadata.duration==5 and m.score_metadata.rests[1].time==0)
print('Pausa de compasso inteiro passou')
