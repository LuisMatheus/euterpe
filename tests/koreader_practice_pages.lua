require('setupkoenv')
G_defaults=require('luadefaults'):open()
G_reader_settings=require('luasettings'):open('/tmp/euterpe-practice-pages-settings.lua')
package.path=assert(os.getenv('EUTERPE_PLUGIN_PATH'))..'/?.lua;'..package.path
local device=require('device')
require('document/canvascontext'):init(device)
local ui=require('ui/uimanager')
local app=require('main'):new{ui={menu={registerToMainMenu=function() end}}}
local path=assert(os.getenv('EUTERPE_DEMO'))
app:open(path)
local viewer=ui._window_stack[#ui._window_stack].widget
assert(#viewer.pages>1)
viewer:paintTo(device.screen.bb,0,0)
local a=viewer.practice_points[1]
viewer.practice_select='a'
assert(viewer:selectPractice({x=a.x,y=(a.y1+a.y2)/2}))
local first=viewer:practiceState().a.measure
viewer._zones.km_next_footer.handler()
assert(viewer.page==2)
viewer:paintTo(device.screen.bb,0,0)
local b=viewer.practice_points[#viewer.practice_points]
viewer.practice_select='b'
assert(viewer:selectPractice({x=b.x,y=(b.y1+b.y2)/2}))
local state=viewer:practiceState()
assert(state.b and state.b.measure>first)
state.percent=65
viewer:savePractice()
local last=state.b.measure
viewer:resize(1)
assert(viewer:practiceState().a.measure==first and viewer:practiceState().b.measure==last)
viewer:onClose()
app:open(path)
viewer=ui._window_stack[#ui._window_stack].widget
state=viewer:practiceState()
assert(state.a.measure==first and state.b.measure==last and state.percent==65 and not viewer.practice_active)
viewer:onClose()
print('Seleção entre páginas, mudança da fonte e persistência passaram')
