local layout=require('layout')
local notation=require('notation')
local parser=require('musicxml')
local file=assert(io.open('Euterpe/Estudo de técnicas.musicxml','rb'))
local score=notation.prepare(assert(parser.parse(file:read('*a')))); file:close()
local pages=layout.paginate(score,600,800,25,true,'tab_rhythm')
local original={}
for _,page in ipairs(pages) do for _,line in ipairs(page) do original[#original+1]=line end end
local windows=layout.continuous(pages,800-25*10)
assert(#windows==#original)
for i,window in ipairs(windows) do
 assert(window[1][1].measure==original[i][1].measure)
 local used=0
 for _,line in ipairs(window) do
  assert(line.y==used+line.y_offset)
  used=used+line.row_height
 end
 assert(used<=550 or #window==1)
end
print('Rolagem por linhas completas e posições passaram')
