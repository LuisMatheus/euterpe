require('setupkoenv')
G_defaults=require('luadefaults'):open()
G_reader_settings=require('luasettings'):open('/tmp/euterpe141-layout.lua')
G_reader_settings:saveSetting('sdl_window',{width=1264,height=1680})
package.path=assert(os.getenv('EUTERPE_PLUGIN_PATH'))..'/?.lua;'..package.path
local Device=require('device')
require('document/canvascontext'):init(Device)
local UIManager=require('ui/uimanager')
local app=require('main'):new{ui={menu={registerToMainMenu=function() end}}}
app:open(assert(os.getenv('EUTERPE_DEMO')))
local viewer=UIManager._window_stack[#UIManager._window_stack].widget
viewer:togglePracticeBar()
for _,rotation in ipairs({0,1}) do
 Device.screen:setRotationMode(rotation)
 viewer.dimen=require('ui/geometry'):new{x=0,y=0,w=Device.screen:getWidth(),h=Device.screen:getHeight()}
 viewer:updateTouchZonesOnScreenResize(viewer.dimen)
for _,mode in ipairs({'tab','tab_rhythm','score','both'}) do
 viewer.mode=mode;viewer.show_rhythm=mode=='tab_rhythm'
for _,font in ipairs({viewer.minfont,math.floor((viewer.minfont+viewer.maxfont)/2),viewer.maxfont}) do
 viewer.font=font;viewer:repaginate()
 for page=1,#viewer.pages do
  viewer.page=page;viewer:paintTo(Device.screen.bb,0,0)
  for _,p in ipairs(viewer.practice_points) do assert(p.y2<=viewer.dimen.h*.72,'Área de notas encobre a barra rot='..rotation..' modo='..mode..' fonte='..font..' página='..page..' y='..p.y2..' limite='..viewer.dimen.h*.72) end
 end
end
end
end
viewer:onClose()
print('Espaço para barra em três tamanhos passou')
