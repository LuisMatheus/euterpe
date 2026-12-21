require('setupkoenv')
G_defaults=require('luadefaults'):open()
G_reader_settings=require('luasettings'):open('/tmp/euterpe-chords-settings.lua')
package.path=assert(os.getenv('EUTERPE_PLUGIN_PATH'))..'/?.lua;'..package.path
local Device=require('device')
require('document/canvascontext'):init(Device)
local UIManager=require('ui/uimanager')
local Event=require('ui/event')
local Geom=require('ui/geometry')
local app=require('main'):new{ui={menu={registerToMainMenu=function() end}}}
app:open(assert(os.getenv('EUTERPE_DEMO')))
local viewer=UIManager._window_stack[#UIManager._window_stack].widget
UIManager:forceRePaint()
while #viewer.chord_regions==0 and viewer.page<#viewer.pages do viewer:turn(1);viewer:paintTo(Device.screen.bb,0,0) end
assert(#viewer.chord_regions>0,'nenhum acorde exibido')
Device.screen.bb:writePNG('/tmp/euterpe-chords-preview.png')
local r=viewer.chord_regions[1]
UIManager:sendEvent(Event:new('Gesture',{ges='hold',pos=Geom:new{x=math.floor((r.x1+r.x2)/2),y=math.floor((r.y1+r.y2)/2),w=0,h=0}}))
local diagram=UIManager._window_stack[#UIManager._window_stack].widget
assert(diagram.name=='euterpe_chord_diagram' and diagram.label)
UIManager:forceRePaint()
Device.screen.bb:writePNG('/tmp/euterpe-diagram-preview.png')
UIManager:close(diagram)
viewer.reading_options.chords=false
viewer:repaginate()
viewer:paintTo(Device.screen.bb,0,0)
for _,region in ipairs(viewer.chord_regions) do assert(not region.is_label) end
viewer:onClose()
print('Cifras, toque longo e opção de ocultar passaram')
local xml=[[<score-partwise><part-list><score-part id="P"><part-name>Guitarra</part-name></score-part></part-list><part id="P"><measure number="1"><attributes><divisions>1</divisions><clef><sign>TAB</sign></clef></attributes><harmony><root><root-step>E</root-step></root><kind>power</kind></harmony><note><duration>1</duration><notations><technical><string>6</string><fret>0</fret></technical></notations></note><note><chord/><duration>1</duration><notations><technical><string>5</string><fret>2</fret><fingering>2</fingering></technical></notations></note></measure></part></score-partwise>]]
local path='/tmp/euterpe-chord-ui-fixture.musicxml'
local f=assert(io.open(path,'w'));f:write(xml);f:close()
app:open(path)
viewer=UIManager._window_stack[#UIManager._window_stack].widget
viewer.reading_options.chords=false
viewer:repaginate();viewer:paintTo(Device.screen.bb,0,0)
local note_region
for _,region in ipairs(viewer.chord_regions) do if not region.is_label then note_region=region;break end end
assert(note_region,'deve ser possível abrir o diagrama com as cifras ocultas')
local gesture={pos={x=(note_region.x1+note_region.x2)/2,y=(note_region.y1+note_region.y2)/2}}
assert(viewer._zones.euterpe_bookmark_hold.handler(gesture))
diagram=UIManager._window_stack[#UIManager._window_stack].widget
assert(diagram.name=='euterpe_chord_diagram' and diagram.shape.positions[6].fret==0 and diagram.shape.positions[5].fret==2 and diagram.shape.positions[5].fingering=='2')
UIManager:close(diagram)
local region=viewer.bookmark_regions[1]
local called=false
viewer.addBookmark=function() called=true end
assert(viewer._zones.euterpe_bookmark_hold.handler({pos={x=region.x1+1,y=region.y2-1}}))
assert(called,'toque longo fora do acorde deve manter o marcador')
viewer:onClose()
print('Forma tocada, cifras ocultas e marcadores passaram')
