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
local schedule,unschedule,elapsed=UIManager.scheduleIn,UIManager.unschedule,UIManager.getElapsedTimeSinceBoot
local clock=require("ui/time")
local now=100
UIManager.getElapsedTimeSinceBoot=function() return clock.s(now) end
UIManager.scheduleIn=function(_,delay,task) queue[#queue+1]={delay=delay,task=task} end
UIManager.unschedule=function(_,task) for i=#queue,1,-1 do if queue[i].task==task then table.remove(queue,i) end end end
viewer.reading_options.bpm=120
viewer.reading_options.count_in=1
viewer:startAutoturn()
assert(viewer.autoturn_active and #queue==1 and queue[1].delay==2)
now=101
viewer:pauseAutoturn()
assert(not viewer.autoturn_active and #queue==0)
viewer:startAutoturn()
assert(viewer.autoturn_active and #queue==1 and math.abs(queue[1].delay-1)<.001)
now=102
local first=table.remove(queue,1); first.task()
assert(#queue==1 and queue[1].delay==.5)
viewer:turn(1)
assert(not viewer.autoturn_active and #queue==0)
viewer:startAutoturn(); viewer:onSuspend()
assert(not viewer.autoturn_active and #queue==0)
UIManager.scheduleIn,UIManager.unschedule,UIManager.getElapsedTimeSinceBoot=schedule,unschedule,elapsed
viewer:chooseInstrument()
local menu=UIManager._window_stack[#UIManager._window_stack].widget
assert(#menu.item_table==2)
menu.item_table[2].callback()
assert(viewer.score.part_id=='P2' and viewer.score.measures[1].events[1].fret==5)
viewer:onClose()
print('Troca de instrumentos na interface passou')
