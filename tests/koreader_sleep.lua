require('setupkoenv')
G_defaults=require('luadefaults'):open()
G_reader_settings=require('luasettings'):open('/tmp/euterpe-sleep-settings.lua')
G_reader_settings:saveSetting('screensaver_type','disable')
G_reader_settings:saveSetting('screensaver_delay','disable')
package.path=assert(os.getenv('EUTERPE_PLUGIN_PATH'))..'/?.lua;'..package.path
local Device=require('device')
require('document/canvascontext'):init(Device)
local UIManager=require('ui/uimanager')
local Screensaver=require('ui/screensaver')
local original=Screensaver.setup
local app=require('main'):new{ui={menu={registerToMainMenu=function() end}}}
app:library()
local library=UIManager._window_stack[#UIManager._window_stack].widget
Device:simulateSuspend()
assert(Screensaver.image_file:match('euterpe.jpg$'))
assert(Screensaver.screensaver_widget)
Device:simulateResume()
assert(G_reader_settings:readSetting('screensaver_type')=='disable')
UIManager:close(library)
assert(Screensaver.setup==original)
Screensaver:setup()
assert(Screensaver.screensaver_type=='disable')
print('Suspensão, retomada e restauração das preferências passaram')
