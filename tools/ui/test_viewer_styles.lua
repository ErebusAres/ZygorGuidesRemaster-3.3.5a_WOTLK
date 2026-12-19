local root = (arg and arg[1]) or "."
local function read(name)
	local f = assert(io.open(root.."/"..name, "rb"))
	local src = f:read("*a"):gsub("\r\n", "\n")
	f:close()
	return src
end
local loadchunk = loadstring or load
local main = read("ZygorGuidesViewer.lua")
local pointer = read("Pointer.lua")
local profile = {
	hideborder=false, backopacity=0.42, goalicons=true, goalbackgrounds=false,
	stepbackalpha=0.33, stepnumbers=true, hidestepborders=false, showguideprogressbar=true,
	goalbackincomplete={a=0.7}, goalbackcomplete={a=0.7},
}
local original = {}
for key,value in pairs(profile) do original[key]=value end
local viewer = {db={profile=profile}, GetColorblindPalette=function() end, DIR=""}
local L = setmetatable({}, {__index=function(_,key) return key end})
local skins = assert(main:match("(ZGV%.SkinRegistry = {}.-)ZYGORGUIDESVIEWER_COMMAND ="))
local colors = assert(main:match("(function me:GetEffectiveGoalColors%(%).-)\nend"))
assert(loadchunk("local ZGV,me,L=...\n"..skins..colors.."\nend"))(viewer,viewer,L)
for _,other in ipairs({"legacy_blue","remaster_dark"}) do
	viewer:ApplySkinFromDropdownKey("minimal_dark")
	assert(profile.hideborder and profile.backopacity==0 and not profile.goalicons)
	assert(not viewer:IsFlushLineSkin() and viewer:GetEffectiveGoalColors().goalbackincomplete.a==0)
	local accessible = {goals={}}
	function viewer:GetColorblindPalette() return accessible end
	assert(viewer:GetEffectiveGoalColors()==accessible.goals)
	function viewer:GetColorblindPalette() end
	viewer:ApplySkinFromDropdownKey("minimal_flush")
	assert(viewer:IsFlushLineSkin())
	viewer:ApplySkinFromDropdownKey(other)
	assert(not profile.template_saved_settings and not viewer:IsFlushLineSkin())
	for key,value in pairs(original) do assert(profile[key]==value, "failed to restore "..key) end
end

local arrow = {}
function viewer:GetRemasterFont() return "Remastered" end
local styles = assert(pointer:match("(local RETAIL_REMASTER_ARROW%s*=.-)local function IsCarboniteActive"))
local refresh = assert(pointer:match("(function Pointer:RefreshArrowStyle%(%).-)\nend"))
assert(loadchunk("local Pointer,ZGV,profile,L,unpack=...\n"..styles..refresh.."\nend"))(arrow,viewer,profile,L,unpack or table.unpack)
local font = assert(pointer:match("(function Pointer:SetFontSize%(size%).-)\nend"))
assert(loadchunk("local Pointer,ZGV,profile=...\n"..font.."\nend"))(arrow,viewer,profile)
assert(arrow:GetArrowSkinId()=="starlight")
viewer:ApplySkinFromDropdownKey("legacy_blue")
assert(arrow:GetArrowSkinId()=="cloqwerk")
profile.remasterpointeronlegacy=true
assert(arrow:GetArrowSkinId()=="starlight")
profile.arrowskin="unknown"
assert(arrow:GetArrowSkinId()=="starlight")

local frame = {}
arrow.ArrowFrame=frame
local changes=0
for _,layer in ipairs({"title","arrow","gem","gemhl","here","back"}) do
	local obj=setmetatable({}, {__index=function() return function() end end})
	function obj:SetTexture(path)
		changes=changes+1
		if path then assert(io.open(root..path:gsub("\\","/")..".tga","rb")):close() end
	end
	function obj:SetPoint(_,_,_,_,y) self.y=y end
	function obj:SetText(text) self.text=text end
	function obj:GetFont() return rawget(self,"font") or "Inherited" end
	function obj:SetFont(font) self.font=font return true end
	frame[layer]=obj
end
frame.desc = frame.here
for _,id in ipairs({"starlight","stealth","midnight","atlantis","jamesguides","cloqwerk"}) do
	profile.arrowskin=id
	assert(arrow.ArrowSkinNames[id] and arrow:GetArrowSkinId()==id)
	for _,offset in ipairs({-40,0,40}) do
		profile.arrowtextoffset=offset
		arrow:RefreshArrowStyle()
		local expectedFont = frame._retail_style and "Remastered" or "Inherited"
		assert(frame.title.font==expectedFont and frame.desc.font==expectedFont, "restore classic fonts on "..id)
		assert(frame.title.y==(frame._retail_style and -3 or 3)-offset)
		local previous=changes
		arrow:RefreshArrowStyle()
		assert(changes==previous, "unchanged style must not reload textures")
	end
	if frame._retail_style then
		for deg=0,359 do
			for _,v in ipairs(frame._arrow_coords[deg]) do assert(v>=0 and v<=1) end
		end
	end
end

local labels = assert(pointer:match("(disttxt = Pointer:GetDistTxt%(dist, self%.waypoint%).-)\nend\n\nfunction Pointer.ArrowFrame_OnShow"))
function arrow:GetDistTxt() return "90 yd" end
function arrow:GetETATxt() return " 15s" end
local draw = assert(loadchunk("local Pointer,profile,self,RemasterFormatTitle,title=...\nlocal disttxt,etatxt\n"..labels))
for _,sprite in ipairs({true,false}) do
	frame._retail_style=sprite
	for _,title in ipairs({true,false}) do
		for _,distance in ipairs({true,false}) do
			profile.arrowshowtitle,profile.arrowshowdistance=title,distance
			draw(arrow,profile,frame,function() return "Destination" end,"Destination")
			assert((frame.title.text~="")==title)
			assert((frame.desc.text~="")==distance)
		end
	end
end
print("PASS: Minimal presets, arrow styles, texture paths, offsets and label switches")
