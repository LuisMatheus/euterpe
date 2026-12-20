local parser=require('musicxml')
local notation=require('notation')
local layout=require('layout')
local f=assert(io.open('KindleMusic/Estudo de letra e tablatura.musicxml','rb'))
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
