require('setupkoenv');G_defaults=require('luadefaults'):open();G_reader_settings=require('luasettings'):open('/tmp/euterpe-actions-settings.lua')
package.path=assert(os.getenv('EUTERPE_PLUGIN_PATH'))..'/?.lua;'..package.path
local Device=require('device');require('document/canvascontext'):init(Device)
local UIManager=require('ui/uimanager');local lfs=require('libs/libkoreader-lfs')
local root='/tmp/euterpe-actions-'..os.time();assert(lfs.mkdir(root));assert(lfs.mkdir(root..'/destino'))
for _,name in ipairs({'a.musicxml','b.musicxml'}) do local f=assert(io.open(root..'/'..name,'w'));f:write(name);f:close() end
require('libraryui').show(root,function() end,function() end,function() end)
local menu=UIManager._window_stack[#UIManager._window_stack].widget
menu.item_table[1].callback();local options=UIManager._window_stack[#UIManager._window_stack].widget;options.buttons[2][1].callback()
menu.item_table[4].callback();menu.item_table[5].callback()
menu.item_table[3].callback()
menu.item_table[3].callback()
assert(lfs.attributes(root..'/destino/a.musicxml') and lfs.attributes(root..'/destino/b.musicxml'))
print('Seleção múltipla e movimento em lote passaram')
