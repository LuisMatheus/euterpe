local parser=require('musicxml')
local notation=require('notation')
local layout=require('layout')
local f=assert(io.open('Euterpe/Estudo de letra e tablatura.musicxml','rb'))
local score=notation.prepare(assert(parser.parse(f:read('*a')))); f:close()
assert(score.measures[1].events[1].lyrics[1].text=='No')
assert(score.measures[1].events[1].lyrics[1].syllabic=='begin')
assert(score.measures[2].events[1].lyrics[2].verse=='2')
for _,mode in ipairs({'tab','tab_rhythm','both'}) do
 for _,font in ipairs({28,46,64}) do
  local pages=layout.paginate(score,1264,1680,font,mode=='tab_rhythm',mode)
  local first,second
  for _,page in ipairs(pages) do for _,line in ipairs(page) do
   for _,part in ipairs(line) do
    if part.measure==1 then first=line end
    if part.measure==2 then second=line end
   end
  end end
  assert(first and #first.lyric_verses>=1)
  assert(second and #second.lyric_verses==2)
 end
end
local xml=[[<score-partwise><part id="P1"><measure number="1"><attributes><divisions>1</divisions><clef><sign>G</sign></clef></attributes><note><pitch><step>E</step><octave>4</octave></pitch><duration>1</duration><type>quarter</type><lyric number="1"><syllabic>single</syllabic><text>Olá</text></lyric></note></measure></part><part id="P2"><measure number="1"><attributes><divisions>1</divisions><clef><sign>TAB</sign></clef></attributes><note><pitch><step>E</step><octave>4</octave></pitch><duration>1</duration><type>quarter</type><notations><technical><string>1</string><fret>0</fret></technical></notations></note></measure></part></score-partwise>]]
local pair=assert(parser.parse(xml))
assert(pair.score_staff and pair.measures[1].events[1].lyrics[1].text=='Olá','letra da partitura pareada deve acompanhar a TAB')
print('Sílabas, versos, TAB pareada e paginação passaram')
local multi=[[<score-partwise><part-list><score-part id="voice"><part-name>Voz</part-name></score-part><score-part id="guitar"><part-name>Guitarra</part-name></score-part></part-list><part id="voice"><measure number="1"><attributes><divisions>1</divisions><clef><sign>G</sign></clef></attributes><note><rest/><duration>1</duration></note><note><pitch><step>F</step><octave>4</octave></pitch><duration>1</duration><lyric><text>Olá</text></lyric></note></measure></part><part id="guitar"><measure number="1"><attributes><divisions>1</divisions><clef><sign>TAB</sign></clef></attributes><note><duration>2</duration><notations><technical><string>1</string><fret>0</fret></technical></notations></note></measure></part></score-partwise>]]
local vocal=notation.prepare(assert(parser.parse(multi,'guitar')))
assert(vocal.measures[1].vocal_lyrics[1].time==1)
local pages=layout.paginate(vocal,1264,1680,28,false,'tab',nil,{lyrics=true})
local group=pages[1][1][1].groups[2]
assert(group.time==1 and group.vocal_lyrics[1].text=='Olá' and #group.notes==0)
local hidden=layout.paginate(vocal,1264,1680,28,false,'tab',nil,{lyrics=false})
assert(#hidden[1][1][1].groups==1)
print('Letra de outra parte alinhada e ocultação passaram')
local tempo_voice=multi:gsub('<part id="voice"><measure number="1">','<part id="voice"><measure number="1"><sound tempo="110"/>')
local combined=assert(parser.parse(tempo_voice,'guitar'))
assert(combined.measures[1].score_metadata.directions[1].tempo==110)
print('Andamento compartilhado entre partes passou')
