require('setupkoenv')
G_defaults=require('luadefaults'):open()
G_reader_settings=require('luasettings'):open('/tmp/euterpe-band-settings.lua')
package.path=assert(os.getenv('EUTERPE_PLUGIN_PATH'))..'/?.lua;'..package.path
local Device=require('device')
require('document/canvascontext'):init(Device)
local UIManager=require('ui/uimanager')
local app=require('main'):new{ui={menu={registerToMainMenu=function() end}}}
local path='/tmp/euterpe-work/Euterpe/Estudo de banda.musicxml'
app:open(path)
local viewer=UIManager._window_stack[#UIManager._window_stack].widget
assert(viewer.score.part_id=='lead')
viewer:chooseInstrument()
local menu=UIManager._window_stack[#UIManager._window_stack].widget
assert(#menu.item_table==4)
menu.item_table[3].callback()
assert(viewer.score.part_id=='bass' and viewer.score.string_count==4)
viewer:paintTo(Device.screen.bb,0,0)
Device.screen.bb:writePNG('/tmp/euterpe-band-bass.png')
local region=viewer.bookmark_regions[2]
assert(region and region.measure==2)
local called
local addBookmark=viewer.addBookmark
viewer.addBookmark=function(_,measure,time) called={measure,time} end
assert(viewer._zones.euterpe_bookmark_hold.handler({pos={x=(region.x1+region.x2)/2,y=(region.y1+region.y2)/2}}))
assert(called[1]==2)
viewer.addBookmark=addBookmark
viewer:chooseInstrument()
menu=UIManager._window_stack[#UIManager._window_stack].widget
menu.item_table[4].callback()
assert(viewer.score.part_id=='voice' and viewer.mode=='score')
viewer:paintTo(Device.screen.bb,0,0)
Device.screen.bb:writePNG('/tmp/euterpe-band-voice.png')
viewer:onClose()
app:open(path)
viewer=UIManager._window_stack[#UIManager._window_stack].widget
assert(viewer.score.part_id=='voice')
viewer:onClose()
print('Banda, baixo, voz e instrumento persistente passaram')
