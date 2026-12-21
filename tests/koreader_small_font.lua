require('setupkoenv')
G_defaults=require('luadefaults'):open()
G_reader_settings=require('luasettings'):open('/tmp/euterpe-small-settings.lua')
G_reader_settings:saveSetting('sdl_window',{width=1264,height=1680})
package.path=assert(os.getenv('EUTERPE_PLUGIN_PATH'))..'/?.lua;'..package.path
local Device=require('device')
require('document/canvascontext'):init(Device)
local UIManager=require('ui/uimanager')
local app=require('main'):new{ui={menu={registerToMainMenu=function() end}}}
app:open(assert(os.getenv('EUTERPE_DEMO')))
local viewer=UIManager._window_stack[#UIManager._window_stack].widget
while viewer.font>viewer.minfont do viewer:resize(-1) end
assert(viewer.minfont==Device.screen:scaleBySize(9))
viewer:paintTo(Device.screen.bb,0,0)
for _,point in ipairs(viewer.practice_points) do assert(point.y1>=viewer.dimen.h*.09, 'área musical invade o menu') end
Device.screen.bb:writePNG('/tmp/euterpe-small-preview.png')
viewer:onClose()
print('Fonte mínima e área de toque passaram')
