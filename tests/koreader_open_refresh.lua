require('setupkoenv')
G_defaults=require('luadefaults'):open()
G_reader_settings=require('luasettings'):open('/tmp/km-refresh-test-settings.lua')
package.path=assert(os.getenv('EUTERPE_PLUGIN_PATH'))..'/?.lua;'..package.path
local Device=require('device')
require('document/canvascontext'):init(Device)
local UIManager=require('ui/uimanager')
local App=require('main')
local app=App:new{ui={menu={registerToMainMenu=function() end}}}
local regions={}
local refresh=UIManager._refresh
UIManager._refresh=function(self,mode,region,...)
 if mode then regions[#regions+1]={mode=mode,region=region and region:copy()} end
 return refresh(self,mode,region,...)
end
for _,flash in ipairs({true,false}) do
 G_reader_settings:saveSetting('flash_ui',flash)
 app:library()
 UIManager:forceRePaint()
 local menu=UIManager._window_stack[#UIManager._window_stack].widget
 local item=assert(menu.item_group[2])
 local d=assert(item[1].dimen)
 regions={}
 item:onTapSelect(nil,{pos={x=d.x+d.w/2,y=d.y+d.h/2}})
 UIManager:forceRePaint()
 local viewer=UIManager._window_stack[#UIManager._window_stack].widget
 assert(viewer.name=='euterpe_viewer' and viewer.page==1)
 local full=false
 for _,r in ipairs(regions) do
  if not r.region or (r.region.x==0 and r.region.y==0 and r.region.w==Device.screen:getWidth() and r.region.h==Device.screen:getHeight()) then full=true end
 end
 assert(full,'a primeira página precisa atualizar a tela inteira')
 UIManager:close(viewer); UIManager:close(menu); UIManager:forceRePaint()
end
print('Abertura da primeira página atualiza a tela com destaque ligado e desligado')
