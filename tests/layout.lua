local layout=dofile("koreader/plugins/kindlemusic.koplugin/layout.lua")
local score={measures={}}
for m=1,20 do
  local events={}
  for n=1,8 do events[#events+1]={time=n/2,string=1,fret=n} end
  score.measures[m]={number=tostring(m),duration=4,events=events}
end
for _,size in ipairs({20,30,40,50}) do
  local pages=layout.paginate(score,1264,1680,size)
  local count=0
  for _,page in ipairs(pages) do for _,line in ipairs(page) do for _,measure in ipairs(line) do count=count+#measure.groups end end end
  assert(count==160)
  assert(#pages>=1)
end
print("Layout: notas preservadas em quatro tamanhos")
