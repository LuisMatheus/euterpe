-- Visual check using KOReader's actual framebuffer and fonts.
require("setupkoenv")
G_defaults=require("luadefaults"):open()
G_reader_settings=require("luasettings"):open("/tmp/km-02-settings.lua")
package.path=assert(os.getenv("EUTERPE_PLUGIN_PATH")).."/?.lua;"..package.path
local Device=require("device")
require("document/canvascontext"):init(Device)
local Font=require("ui/font")
local TW=require("ui/widget/textwidget")
local BB=require("ffi/blitbuffer")
local symbols=require("symbols")
local bb=Device.screen.bb
bb:paintRect(0,0,bb:getWidth(),bb:getHeight(),BB.COLOR_WHITE)
local function write(label,size,x,y)
 local w=TW:new{text=label,face=Font:getFace("cfont",size),padding=0}
 w:paintTo(bb,math.floor(x),math.floor(y)); w:free()
end
local kinds={"whole","half","quarter","eighth","16th","32nd","64th"}
write("Figuras e pausas",18,40,40)
for i,k in ipairs(kinds) do
 local x=100+(i-1)*160
 write(k,12,x-35,110)
 symbols.rhythm(bb,{duration=1,rhythm={type=k,dots=0,beams={},voice="1"}},x,200,64,write)
 symbols.rhythm(bb,{duration=1,is_rest=true,rhythm={type=k,dots=0,beams={},voice="1"}},x,360,64,write)
end
bb:writePNG("/tmp/km-rhythm-matrix.png")
print("Sete figuras e pausas renderizadas")
