-- Run with the LuaJIT and libraries from the matching KOReader release.
require("setupkoenv")
G_defaults = require("luadefaults"):open()
G_reader_settings = require("luasettings"):open("/tmp/euterpe-test-settings.lua")
package.path = assert(os.getenv("EUTERPE_PLUGIN_PATH")) .. "/?.lua;" .. package.path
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
assert(menu.euterpe and menu.euterpe.sorting_hint=="more_tools")
app:library()
assert(shown and shown.title == "Euterpe — Biblioteca")
local item
for _, candidate in ipairs(shown.item_table) do
    if candidate.entry and candidate.entry.name == "Estudo em Mi menor.musicxml" then item = candidate end
end
assert(item and item.callback, "a demonstração não aparece na biblioteca")
item.callback()
local viewer = shown
assert(viewer and viewer.score and viewer.score.title=="Estudo em Mi menor")
viewer:paintTo(Device.screen.bb,0,0)
Device.screen.bb:writePNG("/tmp/euterpe-preview.png")
local initial_font=viewer.font
viewer:resize(1)
assert(viewer.font>initial_font)
viewer._zones.km_next.handler()
viewer:paintTo(Device.screen.bb,0,0)
Device.screen.bb:writePNG("/tmp/euterpe-preview-large.png")
assert(viewer:onClose())
print("KOReader: biblioteca, abertura, desenho, tamanho, navegação e saída passaram")
