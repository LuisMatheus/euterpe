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
local queue={}
local schedule,unschedule,nowfn=UIManager.schedule,UIManager.unschedule,require("ui/time").now
local clock=require("ui/time")
local now=100
clock.now=function() return clock.s(now) end
UIManager.schedule=function(_,deadline,task) queue[#queue+1]={deadline=deadline,task=task} end
UIManager.unschedule=function(_,task) for i=#queue,1,-1 do if queue[i].task==task then table.remove(queue,i) end end end
viewer.reading_options.bpm=120
viewer.reading_options.count_in=1
viewer:startAutoturn()
assert(viewer.autoturn_active and viewer.autoturn_count.beat==1 and #queue==1)
assert(math.abs(clock.to_number(queue[1].deadline-clock.now())-.5)<.001)
now=100.25
viewer:pauseAutoturn()
assert(not viewer.autoturn_active and #queue==0)
viewer:startAutoturn()
assert(viewer.autoturn_active and #queue==1 and math.abs(clock.to_number(queue[1].deadline-clock.now())-.25)<.001)
for i=1,4 do now=now+.5; local entry=table.remove(queue,1);entry.task() end
assert(viewer.autoturn_cursor and not viewer.autoturn_count)
viewer:turn(1)
assert(not viewer.autoturn_active and #queue==0)
viewer:startAutoturn(); viewer:onSuspend()
assert(not viewer.autoturn_active and #queue==0)
UIManager.schedule,UIManager.unschedule,clock.now=schedule,unschedule,nowfn
viewer:chooseInstrument()
local menu=UIManager._window_stack[#UIManager._window_stack].widget
assert(#menu.item_table==2)
menu.item_table[2].callback()
assert(viewer.score.part_id=='P2' and viewer.score.measures[1].events[1].fret==5)
viewer:onClose()
print('Troca de instrumentos na interface passou')
