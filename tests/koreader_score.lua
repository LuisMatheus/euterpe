-- Run using KOReader v2025.04 and its SDL dummy driver.
require("setupkoenv")
G_defaults=require("luadefaults"):open()
G_reader_settings=require("luasettings"):open("/tmp/km-score-settings.lua")
package.path=assert(os.getenv("EUTERPE_PLUGIN_PATH")).."/?.lua;"..package.path
local Device=require("device")
require("document/canvascontext"):init(Device)
local UIManager=require("ui/uimanager")
local shown
UIManager.show=function(_,widget) shown=widget end
UIManager.setDirty=function() end
UIManager.close=function() end
local App=require("main")
local app=App:new{ui={menu={registerToMainMenu=function() end}}}
app:open(assert(os.getenv("EUTERPE_DEMO")))
local viewer=assert(shown)
assert(viewer.score.is_tab)
for _,mode in ipairs({"both","score","tab_rhythm","tab"}) do
    viewer:setMode(mode)
    for _,font in ipairs({viewer.minfont,math.floor((viewer.minfont+viewer.maxfont)/2),viewer.maxfont}) do
        viewer.font=font
        viewer:repaginate(1)
        for page=1,#viewer.pages do
            viewer.page=page
            viewer:paintTo(Device.screen.bb,0,0)
            Device.screen.bb:writePNG("/tmp/km-score-"..mode.."-"..font.."-"..page..".png")
        end
    end
end
viewer:chooseMode()
assert(shown.title=="Exibição" and #shown.item_table==4)
app:open(assert(os.getenv("EUTERPE_SCORE_DEMO")))
local scoreviewer=assert(shown)
assert(not scoreviewer.score.is_tab and scoreviewer.mode=="score")
for page=1,#scoreviewer.pages do
    scoreviewer.page=page
    scoreviewer:paintTo(Device.screen.bb,0,0)
    Device.screen.bb:writePNG("/tmp/km-score-only-demo-"..page..".png")
end
scoreviewer:chooseMode()
assert(#shown.item_table==1)
print("Quatro modos em três tamanhos e partitura sem TAB renderizados")
