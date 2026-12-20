-- Run from a KOReader 2025.04 installation with the SDL dummy driver.
require("setupkoenv")
G_defaults=require("luadefaults"):open()
G_reader_settings=require("luasettings"):open("/tmp/km-02-settings.lua")
package.path=assert(os.getenv("KM_PLUGIN_PATH")).."/?.lua;"..package.path
local Device=require("device")
require("document/canvascontext"):init(Device)
local UIManager=require("ui/uimanager")
local shown,closed
UIManager.show=function(_,widget) shown=widget end
UIManager.setDirty=function() end
UIManager.close=function(_,widget) closed=widget end
local App=require("main")
local app=App:new{ui={menu={registerToMainMenu=function() end}}}
app:open(assert(os.getenv("KM_DEMO")))
local viewer=shown
assert(viewer and viewer.score and #viewer.score.spans==5)
assert(viewer.show_rhythm)
-- Two bends on one note, a common export pattern, must both be drawn.
local symbols=require("symbols")
local bend_func=symbols.bend
local drawn={}
symbols.bend=function(bb,x,y,size,release)
    drawn[#drawn+1]=release and "release" or "bend"
    return bend_func(bb,x,y,size,release)
end
local notes=viewer.score.measures[3].events
notes[1].techniques.bends[2]={alter=-2,release=true}
notes[#notes+1]={time=notes[1].time,duration=notes[1].duration,string=3,fret=5,staff=1,
    rhythm={voice="1",type="quarter",beams={}},
    techniques={marks={},links={},bends={{alter=1,release=false}}}}
viewer:repaginate(1)
viewer:paintTo(Device.screen.bb,0,0)
symbols.bend=bend_func
assert(drawn[1]=="bend" and drawn[2]=="release" and drawn[3]=="bend",
    "bends em cordas distintas e release não foram desenhados")
local oldpage=viewer.page
viewer._zones.km_legend.handler()
assert(shown~=viewer and shown.title=="Legenda — Kindle Music")
shown:paintTo(Device.screen.bb,0,0)
Device.screen.bb:writePNG("/tmp/km-legend.png")
assert(viewer.page==oldpage)
local minimum,maximum=viewer.minfont,viewer.maxfont
for _,font in ipairs({minimum,math.floor((minimum+maximum)/2),maximum}) do
    for _,visible in ipairs({true,false}) do
        viewer.font=font
        viewer.show_rhythm=visible
        viewer:repaginate(1)
        for page=1,#viewer.pages do
            viewer.page=page
            local last=viewer.pages[page]
            local m=viewer.metrics
            local top=font*4.8+m.top_space+(#last-1)*m.lineheight
            local bottom=top+5*m.gap+m.rhythm_space+font*.4
            assert(bottom < viewer.dimen.h-font, "linha ultrapassou a tela")
            viewer:paintTo(Device.screen.bb,0,0)
            Device.screen.bb:writePNG("/tmp/km-tech-"..font.."-"..tostring(visible).."-"..page..".png")
        end
    end
end
-- A slide split between pages must remain visible on both sides of the break.
local notation=require("notation")
local symbols=require("symbols")
local notes={}
for i=1,12 do
    notes[i]={time=i-1,duration=1,string=1,fret=i,staff=1,
        rhythm={voice="1",type="quarter",beams={}},techniques={marks={},bends={},links={}}}
end
notes[6].techniques.links={{kind="slide",type="start",number="1"}}
notes[7].techniques.links={{kind="slide",type="stop",number="1"}}
viewer.score=notation.prepare{title="Quebra",staff=1,measures={{number="1",duration=12,events=notes,rests={}}}}
viewer.font=maximum; viewer.show_rhythm=false; viewer:repaginate(1)
local first,last
for page,lines in ipairs(viewer.pages) do
    for _,line in ipairs(lines) do for _,part in ipairs(line) do
        for _,group in ipairs(part.groups) do
            if group.notes[1]==notes[6] then first=page end
            if group.notes[1]==notes[7] then last=page end
        end
    end end
end
assert(first and last and first~=last,"teste precisa dividir a ligação entre páginas")
local drawline=symbols.line
for _,page in ipairs({first,last}) do
    local count=0
    symbols.line=function(...) count=count+1; return drawline(...) end
    viewer.page=page; viewer:paintTo(Device.screen.bb,0,0)
    assert(count>0,"continuação do slide não foi desenhada")
end
symbols.line=drawline
viewer.show_rhythm=true
viewer.font=minimum
viewer:repaginate(1)
viewer._zones.km_rhythm.handler()
assert(viewer.show_rhythm==false)
viewer._zones.km_rhythm.handler()
assert(viewer.show_rhythm==true)
viewer._zones.km_back.handler()
assert(closed==viewer)
print("Interface v0.2: legenda, tamanho, ritmo, paginação, dimensões e saída passaram")
