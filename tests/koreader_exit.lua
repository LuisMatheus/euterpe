require('setupkoenv')
G_defaults=require('luadefaults'):open()
G_reader_settings=require('luasettings'):open('/tmp/euterpe-exit-settings.lua')
package.path=assert(os.getenv('EUTERPE_PLUGIN_PATH'))..'/?.lua;'..package.path
local Device=require('device')
require('document/canvascontext'):init(Device)
local UIManager=require('ui/uimanager')
local app=require('main'):new{ui={menu={registerToMainMenu=function() end}}}
local count=0
local pending={}
UIManager.nextTick=function(_,f) pending[#pending+1]=f end
UIManager.broadcastEvent=function(_,event) if event and event.handler=='onExit' then count=count+1 end end
app:library()
local library=UIManager._window_stack[#UIManager._window_stack].widget
local item=library.item_table[1]
item.callback()
local viewer=UIManager._window_stack[#UIManager._window_stack].widget
assert(count==0)
viewer:showMenu()
local menu=viewer.menu_container[1]
menu:onMenuSelect(menu.item_table[4])
for _,f in ipairs(pending) do f() end
assert(count==1)
print('Saída transmite evento nativo uma vez')
