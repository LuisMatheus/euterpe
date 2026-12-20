require('setupkoenv')
G_defaults=require('luadefaults'):open()
G_reader_settings=require('luasettings'):open('/tmp/euterpe-parts-settings.lua')
package.path=assert(os.getenv('EUTERPE_PLUGIN_PATH'))..'/?.lua;'..package.path
local Device=require('device')
require('document/canvascontext'):init(Device)
local UIManager=require('ui/uimanager')
local xml=[[<score-partwise><part-list><score-part id="P1"><part-name>Solo</part-name></score-part><score-part id="P2"><part-name>Base</part-name></score-part></part-list><part id="P1"><measure number="1"><attributes><divisions>1</divisions><clef><sign>TAB</sign></clef></attributes><note><duration>1</duration><notations><technical><string>1</string><fret>3</fret></technical></notations></note></measure></part><part id="P2"><measure number="1"><attributes><divisions>1</divisions><clef><sign>TAB</sign></clef></attributes><note><duration>1</duration><notations><technical><string>1</string><fret>5</fret></technical></notations></note></measure></part></score-partwise>]]
local path='/tmp/euterpe-parts-test.musicxml'
local f=assert(io.open(path,'w')); f:write(xml); f:close()
local app=require('main'):new{ui={menu={registerToMainMenu=function() end}}}
app:open(path)
local viewer=UIManager._window_stack[#UIManager._window_stack].widget
assert(viewer.score.part_id=='P1')
viewer:showSettings()
assert(viewer.settings_container)
local panel=viewer.settings_container[1]
for i=1,4 do
 panel:switchMenuTab(i)
 UIManager:forceRePaint()
end
panel:switchMenuTab(1)
UIManager:forceRePaint()
Device.screen.bb:writePNG('/tmp/euterpe-settings.png')
viewer.settings_container[1]:closeMenu()
assert(not viewer.settings_container)
viewer:showSettings()
local rotation
for _,item in ipairs(viewer.settings_container[1].tab_item_table[2]) do if item.text=="Orientação" then rotation=item end end
assert(rotation)
local original_broadcast,original_next=UIManager.broadcastEvent,UIManager.nextTick
UIManager.broadcastEvent=function(_,event) Device.screen:setRotationMode(event.args[1]) end
UIManager.nextTick=function(_,fn) fn() end
local mode=require('ui/data/optionsutil').rotation_modes[3]
rotation.sub_item_table[3].callback()
assert(Device.screen:getRotationMode()==mode)
assert(viewer.dimen.w==Device.screen:getWidth() and viewer.dimen.h==Device.screen:getHeight())
assert(not viewer.settings_container)
UIManager.broadcastEvent,UIManager.nextTick=original_broadcast,original_next
viewer:chooseInstrument()
local menu=UIManager._window_stack[#UIManager._window_stack].widget
assert(#menu.item_table==2)
menu.item_table[2].callback()
assert(viewer.score.part_id=='P2' and viewer.score.measures[1].events[1].fret==5)
viewer:onClose()
print('Troca de instrumentos na interface passou')
