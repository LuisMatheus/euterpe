require('setupkoenv')
G_defaults=require('luadefaults'):open()
G_reader_settings=require('luasettings'):open('/tmp/euterpe-141-touch-settings.lua')
package.path=assert(os.getenv('EUTERPE_PLUGIN_PATH'))..'/?.lua;'..package.path
local Device=require('device')
require('document/canvascontext'):init(Device)
local UIManager=require('ui/uimanager')
local Event=require('ui/event')
local Geom=require('ui/geometry')
local app=require('main'):new{ui={menu={registerToMainMenu=function() end}}}
app:open(assert(os.getenv('EUTERPE_DEMO')))
local viewer=UIManager._window_stack[#UIManager._window_stack].widget
local w,h=viewer.dimen.w,viewer.dimen.h
local function tap(x,y)
 UIManager:sendEvent(Event:new('Gesture',{ges='tap',pos=Geom:new{x=math.floor(x),y=math.floor(y),w=0,h=0}}))
 UIManager:forceRePaint()
end
UIManager:forceRePaint()
tap(w*.75,h*.95)
assert(viewer.practice_bar and not viewer.menu_container)
tap(w*.1,h*.83)
assert(viewer.practice_select=='a')
local a=viewer.practice_points[1]
tap(a.x,(a.y1+a.y2)/2)
assert(viewer:practiceState().a and not viewer.practice_select)
tap(w*.35,h*.83)
assert(viewer.practice_select=='b')
local b=viewer.practice_points[2]
tap(b.x,(b.y1+b.y2)/2)
assert(viewer:practiceState().b and not viewer.practice_select)
viewer.reading_options.bpm=120
viewer.reading_options.count_in=0
tap(w*.4,h*.88)
assert(viewer.practice_active)
viewer:paintTo(Device.screen.bb,0,0)
Device.screen.bb:writePNG('/tmp/euterpe-141-touch.png')
viewer:onClose()
print('Fluxo de treino com toques reais passou')
