local parser=require('musicxml')
local layout=require('layout')
local notation=require('notation')
local f=assert(io.open('Euterpe/Estudo de ritmo e comentários.musicxml','rb'))
local score=notation.prepare(assert(parser.parse(f:read('*a')))); f:close()
local pages=layout.paginate(score,1264,1680,46,true,'tab_rhythm')
assert(pages[1][1][1].show_tab_time, 'a fórmula deve aparecer na tablatura inicial')
local score_pages=layout.paginate(score,1264,1680,46,false,'score')
assert(not score_pages[1][1][1].show_tab_time, 'a partitura não usa a fórmula da TAB')
pages=layout.paginate(score,1264,1680,46,true,'tab_rhythm')
local implicit=score.measures[1].events
assert(implicit[1].rhythm.inferred_beams[1].value=='begin')
assert(implicit[2].rhythm.inferred_beams[1].value=='continue')
assert(implicit[2].rhythm.inferred_beams[2].value=='begin')
assert(implicit[3].rhythm.inferred_beams[1].value=='end')
assert(implicit[3].rhythm.inferred_beams[2].value=='end')
assert(not score.measures[2].events[1].rhythm.inferred_beams)
local labels={}
for _,page in ipairs(pages) do for _,line in ipairs(page) do
 for _,a in ipairs(line.annotations) do labels[#labels+1]=a.text end
 for _,fragment in ipairs(line) do for _,group in ipairs(fragment.groups) do for _,chord in ipairs(group.chords or {}) do labels[#labels+1]=chord.label end end end
end end
local combined=table.concat(labels,'|')
assert(combined:find('Ritmo e articulação',1,true))
assert(combined:find('Deixe a nota soar',1,true))
assert(combined:find('E5',1,true))
print('Barras explícitas e inferidas, seções, comentários e cifras passaram')
