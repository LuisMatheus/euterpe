require('setupkoenv')
G_defaults=require('luadefaults'):open()
G_reader_settings=require('luasettings'):open('/tmp/euterpe-exit-settings.lua')
package.path=assert(os.getenv('EUTERPE_PLUGIN_PATH'))..'/?.lua;'..package.path
local Device=require('device')
require('document/canvascontext'):init(Device)
local UIManager=require('ui/uimanager')
local app=require('main'):new{ui={menu={registerToMainMenu=function() end}}}
local library,viewer
local count=0
local pending={}
UIManager.nextTick=function(_,f) pending[#pending+1]=f end
local WidgetContainer=require('ui/widget/container/widgetcontainer')
local host=WidgetContainer:extend{ name='host' }
function host:onExit()
 for _,window in ipairs(UIManager._window_stack) do assert(window.widget~=viewer and window.widget~=library, 'telas do Euterpe devem fechar antes da saída') end
 count=count+1;return true
end
UIManager:show(host:new{})
app:library()
library=UIManager._window_stack[#UIManager._window_stack].widget
local item=library.item_table[2]
item.callback()
viewer=UIManager._window_stack[#UIManager._window_stack].widget
assert(count==0)
viewer:showMenu()
local menu=viewer.menu_container[1]
menu:onMenuSelect(menu.item_table[4])
pending[1]()
assert(count==1)
print('Saída transmite evento nativo uma vez')
