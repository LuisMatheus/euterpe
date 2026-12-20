local parser=require('musicxml')
local notation=require('notation')
local layout=require('layout')
local f=assert(io.open('KindleMusic/Estudo de compassos, andamento e letra.musicxml','rb'))
local score=notation.prepare(assert(parser.parse(f:read('*a')))); f:close()
local meters={{'4','4',4},{'5','4',5},{'5','8',2.5},{'12','8',6},{'4','4',4}}
for i,m in ipairs(score.measures) do
 assert(m.time_signature.beats==meters[i][1] and m.time_signature.beat_type==meters[i][2])
 assert(m.duration==meters[i][3],'duração do compasso '..i)
end
for _,mode in ipairs({'tab','tab_rhythm','both','score'}) do
 for _,size in ipairs({28,46,64}) do
  local pages=layout.paginate(score,1264,1680,size,mode=='tab_rhythm',mode)
  local seen,labels={},{}
  for _,page in ipairs(pages) do for _,line in ipairs(page) do
   for _,fragment in ipairs(line) do if fragment.show_tab_time then seen[fragment.measure]=true end end
   for _,a in ipairs(line.annotations) do labels[#labels+1]=a.text end
  end end
  if mode~='score' then for i=1,5 do assert(seen[i],mode..' sem fórmula '..i) end end
  local s=table.concat(labels,'|'); for _,bpm in ipairs({'212','140','70'}) do assert(s:find(bpm,1,true),mode..' sem andamento '..bpm) end
 end
end
local source=[[<score-partwise><part id="P"><measure number="1"><attributes><divisions>1</divisions><time><beats>4</beats><beat-type>4</beat-type></time><clef><sign>TAB</sign></clef></attributes><sound tempo="120"/><note><duration>1</duration><type>quarter</type><notations><technical><string>1</string><fret>0</fret></technical></notations></note></measure><measure number="2"><attributes><time><beats>4</beats><beat-type>4</beat-type></time></attributes><sound tempo="120"/><note><duration>1</duration><type>quarter</type><notations><technical><string>1</string><fret>0</fret></technical></notations></note></measure></part></score-partwise>]]
local simple=notation.prepare(assert(parser.parse(source)))
assert(not simple.measures[2].time_change)
local pages=layout.paginate(simple,1264,1680,46,true,'tab_rhythm')
local count=0
for _,page in ipairs(pages) do for _,line in ipairs(page) do for _,a in ipairs(line.annotations) do if a.text:find('120',1,true) then count=count+1 end end end end
assert(count==1,'andamento repetido deve aparecer uma vez')
print('Fórmulas, duração, andamento, repetição e quatro modos passaram')
