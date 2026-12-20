local parser=require('musicxml')
local scorexml=require('scorexml')
local layout=require('layout')
local notation=require('notation')
for _,count in ipairs({4,5,6}) do
 local xml=('<score-partwise><part id="B"><measure number="1"><attributes><divisions>1</divisions><clef><sign>TAB</sign></clef><staff-details><staff-lines>%d</staff-lines><staff-tuning line="1"><tuning-step>D</tuning-step><tuning-octave>1</tuning-octave></staff-tuning></staff-details></attributes><note><duration>1</duration><notations><technical><string>%d</string><fret>0</fret></technical></notations></note></measure></part></score-partwise>'):format(count,count)
 local score=assert(parser.parse(xml))
 assert(score.string_count==count)
 assert(scorexml.string_name(score.measures[1].tab_tuning,count)=='D')
 assert(score.measures[1].events[1].written_pitch.step=='D')
 local pages=layout.paginate(notation.prepare(score),1264,1680,28,true,'tab_rhythm')
 assert(#pages>0 and #pages[1]>0)
end
print('Baixo e guitarra com quatro a seis cordas passaram')
