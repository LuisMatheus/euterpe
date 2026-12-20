-- Run with the LuaJIT and libraries from the matching KOReader release.
require("setupkoenv")
G_defaults = require("luadefaults"):open()
G_reader_settings = require("luasettings"):open("/tmp/kindlemusic-test-settings.lua")
package.path = assert(os.getenv("KM_PLUGIN_PATH")) .. "/?.lua;" .. package.path
local Device = require("device")
require("document/canvascontext"):init(Device)
local UIManager = require("ui/uimanager")
local shown
UIManager.show = function(_, widget) shown = widget end
UIManager.setDirty = function() end
UIManager.close = function() end
local App = require("main")
local app = App:new{ui={menu={registerToMainMenu=function() end}}}
local menu={}
app:addToMainMenu(menu)
assert(menu.kindlemusic and menu.kindlemusic.sorting_hint=="more_tools")
app:library()
assert(shown and shown.title == "Kindle Music — Biblioteca")
local item
for _, candidate in ipairs(shown.item_table) do
    if candidate.text == "Estudo em Mi menor.musicxml" then item = candidate end
end
assert(item and item.callback, "a demonstração não aparece na biblioteca")
item.callback()
local viewer = shown
assert(viewer and viewer.score and viewer.score.title=="Estudo em Mi menor")
viewer:paintTo(Device.screen.bb,0,0)
Device.screen.bb:writePNG("/tmp/kindlemusic-preview.png")
local initial_font=viewer.font
viewer._zones.km_larger.handler()
assert(viewer.font>initial_font)
viewer._zones.km_next.handler()
viewer:paintTo(Device.screen.bb,0,0)
Device.screen.bb:writePNG("/tmp/kindlemusic-preview-large.png")
assert(viewer._zones.km_back.handler())
print("KOReader: biblioteca, abertura, desenho, tamanho, navegação e saída passaram")
