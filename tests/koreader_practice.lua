require('setupkoenv')
G_defaults=require('luadefaults'):open()
G_reader_settings=require('luasettings'):open('/tmp/euterpe-practice-settings.lua')
package.path=assert(os.getenv('EUTERPE_PLUGIN_PATH'))..'/?.lua;'..package.path
local Device=require('device')
require('document/canvascontext'):init(Device)
local UIManager=require('ui/uimanager')
local app=require('main'):new{ui={menu={registerToMainMenu=function() end}}}
app:open(assert(os.getenv('EUTERPE_DEMO')))
local viewer=UIManager._window_stack[#UIManager._window_stack].widget
viewer:paintTo(Device.screen.bb,0,0)
local ordering={}
for i,zone in ipairs(viewer._ordered_touch_zones) do ordering[zone.def.id]=i end
assert(ordering.euterpe_practice_bar<ordering.km_prev and ordering.euterpe_practice_bar<ordering.km_next)
assert(#viewer.practice_points>1)
viewer.practice_select='a'
local a=viewer.practice_points[1]
assert(viewer:selectPractice({x=a.x,y=(a.y1+a.y2)/2}))
viewer.practice_select='b'
local b=viewer.practice_points[2]
assert(viewer:selectPractice({x=b.x,y=(b.y1+b.y2)/2}))
local state=viewer:practiceState()
assert(state.a and state.b)
viewer.reading_options.bpm=120
viewer.reading_options.count_in=0
local queue={}
local schedule,unschedule=UIManager.schedule,UIManager.unschedule
UIManager.schedule=function(_,when,task) queue[#queue+1]=task end
UIManager.unschedule=function(_,task) for i=#queue,1,-1 do if queue[i]==task then table.remove(queue,i) end end end
viewer:startPractice()
assert(viewer.practice_active and viewer.practice_cursor and #queue==1)
viewer:paintTo(Device.screen.bb,0,0)
Device.screen.bb:writePNG('/tmp/euterpe-practice-preview.png')
for i=1,5 do local task=table.remove(queue,1);assert(task);task() end
assert(viewer.practice_turns>=1)
viewer:pausePractice()
assert(not viewer.practice_active and #queue==0 and viewer.practice_resume)
viewer:startPractice()
assert(viewer.practice_active and #queue==1)
viewer:onSuspend()
assert(not viewer.practice_active and #queue==0)
viewer:pausePractice(true)
viewer.reading_options.count_in=1
viewer:startPractice()
assert(viewer.practice_count and viewer.practice_count.beat==1)
for i=1,4 do local task=table.remove(queue,1);assert(task);task() end
assert(not viewer.practice_count and viewer.practice_cursor)
for i=1,2 do local task=table.remove(queue,1);assert(task);task() end
assert(viewer.practice_count and viewer.practice_count.beat==1 and viewer.practice_turns==1)
viewer:pausePractice(true)
UIManager.schedule,UIManager.unschedule=schedule,unschedule
viewer:showPractice()
viewer:onClose()
print('Treino na interface passou')
