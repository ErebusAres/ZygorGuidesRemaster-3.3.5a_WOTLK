-- Regression: changing the arrow scale must not move the waypoint arrow.
-- Usage: lua tools/pointer/test_arrow_scale.lua <addon directory>
local addon = assert(arg[1], "pass the addon directory")
local file = assert(io.open(addon.."/Pointer.lua","rb"))
local source = file:read("*a"):gsub("\r\n","\n")
file:close()

-- Only the scale/anchor functions are needed, not the whole pointer.
local first = assert(source:find("function Pointer:SetScale(scale)",1,true))
local last = assert(source:find("function GetCurrentMapContinentAndZone()",1,true))
local load_chunk = loadstring or load
local chunk = assert(load_chunk("local Pointer,profile,UIParent=...\n"..source:sub(first,last-1),"Pointer.lua"))

local W,H = 1600,900
local UIParent = { GetWidth=function() return W end, GetHeight=function() return H end }

-- Like the client: anchor offsets and GetCenter are in the frame's own scaled units.
local function setup(profile)
	local frame = { scale=1 }
	function frame:SetScale(s) self.scale=s end
	function frame:GetScale() return self.scale end
	function frame:ClearAllPoints() self.x,self.y=nil,nil end
	function frame:SetPoint(point,parent,relPoint,x,y)
		assert(point=="CENTER" and parent==UIParent and relPoint=="BOTTOMLEFT")
		self.x,self.y=x,y
	end
	function frame:GetCenter() return self.x,self.y end
	function frame:DragTo(x,y) self.x,self.y=x/self.scale,y/self.scale end
	local Pointer = { ArrowFrame=frame }
	chunk(Pointer,profile,UIParent)
	Pointer:ApplyArrowAnchor()
	Pointer:SetScale(profile.arrowscale)
	return Pointer,frame
end
local function expect(frame,x,y,what)
	local sx,sy = frame.x*frame.scale,frame.y*frame.scale
	assert(math.abs(sx-x)<0.001 and math.abs(sy-y)<0.001,
		("%s: expected %.1f,%.1f on screen, got %.1f,%.1f"):format(what,x,y,sx,sy))
end
local function rescale(Pointer,profile,scale)
	profile.arrowscale=scale
	Pointer:SetScale(scale)
end

-- Scaling keeps the default position.
local profile = { arrowscale=1 }
local Pointer,frame = setup(profile)
for _,scale in ipairs{0.5,1.3,2,0.7,1} do
	rescale(Pointer,profile,scale)
	expect(frame,W*0.5,H*0.7,"default position at scale "..scale)
end

-- Dragging at one scale, then scaling and reloading, keeps the dragged position (also near the far corner).
for _,scale in ipairs{0.5,1.5} do
	rescale(Pointer,profile,scale)
	frame:DragTo(1500,850)
	Pointer:SaveArrowAnchor(frame)
	expect(frame,1500,850,"drag at scale "..scale)
	rescale(Pointer,profile,2)
	expect(frame,1500,850,"rescale after drag at "..scale)
	Pointer,frame = setup(profile)
	expect(frame,1500,850,"reload after drag at "..scale)
end

-- Reset goes to the default position at any scale.
Pointer:ResetArrowAnchorToDefault()
expect(frame,W*0.5,H*0.7,"reset at scale 2")

-- Positions saved by older versions (scaled units) stay where they were on screen, and are converted once.
for _,old in ipairs{
	{ arrowscale=1.5, anchor_arrow={ point="CENTER", relPoint="BOTTOMLEFT", x=400, y=200 } },
	{ arrowscale=1.5, arrowposx=400, arrowposy=200 },
} do
	for load=1,2 do
		Pointer,frame = setup(old)
		expect(frame,600,300,"old saved position, load "..load)
	end
	rescale(Pointer,old,0.8)
	expect(frame,600,300,"old saved position after rescale")
end

print("Arrow scale regression passed")
