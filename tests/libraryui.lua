require('setupkoenv')
G_defaults=require('luadefaults'):open()
G_reader_settings=require('luasettings'):open('/tmp/euterpe-ui-new-settings.lua')
package.path=assert(os.getenv('EUTERPE_PLUGIN_PATH'))..'/?.lua;'..package.path
local Device=require('device');require('document/canvascontext'):init(Device)
local UIManager=require('ui/uimanager')
local lfs=require('libs/libkoreader-lfs')
local root='/tmp/euterpe-ui-test-'..os.time();assert(lfs.mkdir(root));assert(lfs.mkdir(root..'/sub'))
local f=assert(io.open(root..'/sub/test.musicxml','w'));f:write('demo');f:close()
local opened
require('libraryui').show(root,function(path) opened=path end,function() end,function() end)
local menu=UIManager._window_stack[#UIManager._window_stack].widget
local folder=menu.item_table[2];assert(folder.entry and folder.entry.kind=='directory');folder.callback()
assert(G_reader_settings:readSetting('euterpe_last_folder')==root..'/sub')
local file=menu.item_table[3];assert(file.entry and file.entry.kind=='file');file.callback();assert(opened==root..'/sub/test.musicxml')
menu:onClose();assert(G_reader_settings:readSetting('euterpe_last_folder')==root)
UIManager:close(menu)
print('Navegação, abertura e retorno passaram')
