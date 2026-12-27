assert (ZygorGuidesViewer,"Zygor Guides Viewer not loaded properly!")

local ZGV=ZygorGuidesViewer
local Pointer = {}
ZGV.Pointer = Pointer

local _G,assert,table,string,tinsert,tonumber,tostring,type,ipairs,pairs,setmetatable,math,wipe = _G,assert,table,string,tinsert,tonumber,tostring,type,ipairs,pairs,setmetatable,math,wipe

local L=ZGV.L

Pointer.Debug = ZGV.Debug

Pointer.waypoints = {}


local scarlet_cont = 5
local scarlet_zone = 1


local Astrolabe = DongleStub("Astrolabe-0.4-Zygor")
local function GetMinimapMarkerParent()
	return UIParent or Minimap
end

local unusedMarkers = {}


local last_distance=0
local speed=0
local last_speed=0

local initialdist=nil

local lastminimapdist=99999
local minimapcontrol_suspension=0
local minimap_lastset = 0

local cuedinged=nil

local profile={}

local RETAIL_REMASTER_ARROW = {
	dir = "\\Skin\\remaster_arrow\\",
	spr_w = 102,
	spr_h = 68,
	img_w = 1024,
	img_h = 1024,
	spritecount = 150,
	mirror = true,
}

local RETAIL_REMASTER_ARROW_STEP = 360 / (RETAIL_REMASTER_ARROW.spritecount * 2 - 2)
local RETAIL_REMASTER_ARROW_DEG_COORDS = {}
local DEFAULT_ARROW_BAD = {1,0,0}
local DEFAULT_ARROW_MID = {0.8,0.7,0}
local DEFAULT_ARROW_GOOD = {0,1,0}
local DEFAULT_DIST_BAD = {1.0,0.5,0.4}
local DEFAULT_DIST_MID = {1.0,0.9,0.5}
local DEFAULT_DIST_GOOD = {0.7,1.0,0.6}

do
	-- Build sprite coords exactly like retail CreateSprite + SetBounce + ConvertSpritesForArrows.
	local base = {}
	local w = RETAIL_REMASTER_ARROW.spr_w / RETAIL_REMASTER_ARROW.img_w
	local h = RETAIL_REMASTER_ARROW.spr_h / RETAIL_REMASTER_ARROW.img_h
	local inrow = math.floor(RETAIL_REMASTER_ARROW.img_w / RETAIL_REMASTER_ARROW.spr_w)

	for num = 1, RETAIL_REMASTER_ARROW.spritecount do
		local row = math.floor((num - 1) / inrow)
		local col = (num - 1) % inrow
		local x1,x2,y1,y2 = col * w, (col + 1) * w, row * h, (row + 1) * h
		base[num] = {x1,x2,y1,y2}
	end

	local count = #base
	for numextra = 1, count - 2 do
		local truenum = count - numextra
		local x1,x2,y1,y2 = unpack(base[truenum])
		base[count + numextra] = {x2,x1,y1,y2}
	end

	for deg = 0,359 do
		local spriteNum = math.floor(deg / RETAIL_REMASTER_ARROW_STEP) + 1
		RETAIL_REMASTER_ARROW_DEG_COORDS[deg] = base[spriteNum]
	end
end

-- Selectable arrow skins (profile.arrowskin). "auto" keeps the old behaviour: Starlight
-- (the remaster sprite arrow) on remaster skins or with remasterpointeronlegacy, otherwise
-- the classic gem arrow. Sprite skins use a sheet of pre-turned frames; legacy skins use one
-- image that gets rotated with texcoords.
local STEALTH_ARROW_DEG_COORDS = {}
do
	-- Stealth (Zygor 3.x): 150 frames over the full 360 degrees, 10 per row, not mirrored.
	local w,h,inrow,total = 102/1024, 68/1024, 10, 150
	local step = 360/total
	for deg = 0,359 do
		local num = math.floor(deg/step + 0.5) % total
		local row,col = math.floor(num/inrow), num%inrow
		STEALTH_ARROW_DEG_COORDS[deg] = {col*w,(col+1)*w,row*h,(row+1)*h}
	end
end

-- dir: folder inside the addon. Sprite skins: coords (degree -> texcoords), here/herecoords
-- (arrival icon on the specials sheet). Legacy skins: file (arrow image, default "arrow"),
-- here (arrival icon, default "arrow-here"), back (false = no background), gem (has gem
-- layers), spinback (the background wheel turns with the arrow), tint (draw the arrow again
-- on the gem layer, so a white arrow takes the arrow colour).
local ARROW_SKINS = {
	starlight = { sprite=true, dir=RETAIL_REMASTER_ARROW.dir, coords=RETAIL_REMASTER_ARROW_DEG_COORDS,
		here="specials", herecoords={0,1/8,0,1/2} },
	stealth   = { sprite=true, dir="\\Arrows\\Stealth\\", coords=STEALTH_ARROW_DEG_COORDS,
		here="specials", herecoords={0,0.5,0,0.5} },
	cloqwerk  = { dir="\\Skin\\", gem=true, spinback=true },
	midnight  = { dir="\\Arrows\\Midnight\\" },
	atlantis  = { dir="\\Skin\\arrow_atlantis\\" },
	-- From Jame's Guides (GPL-3.0-or-later), see Arrows\JamesGuides\NOTICE.txt.
	jamesguides = { dir="\\Arrows\\JamesGuides\\", file="Arrow", here="Arrived", back=false, tint=true },
}
Pointer.ArrowSkinNames = { auto=L["opt_arrowskin_auto"], starlight="Starlight", stealth="Stealth", cloqwerk="Cloqwerk", midnight="Midnight", atlantis="Atlantis", jamesguides="Jame's Guides" }

function Pointer:GetArrowSkinId()
	local p = ZGV and ZGV.db and ZGV.db.profile
	if not p then return "cloqwerk" end
	local s = p.arrowskin
	if s and s~="auto" and ARROW_SKINS[s] then return s end
	return (ZGV:IsRemasterSkin() or p.remasterpointeronlegacy) and "starlight" or "cloqwerk"
end

function Pointer:IsRetailRemasterArrowEnabled()
	return ZGV and ZGV.db and ZGV.db.profile and ARROW_SKINS[self:GetArrowSkinId()].sprite and true or false
end

local function IsCarboniteActive()
	return _G.Nx ~= nil
end

local function ShouldUseCarboniteMapTarget()
	return false
end

local function ApplyMinimapMarkerVisualState(frame)
	if not frame then return end
	local blend = IsCarboniteActive() and "ADD" or "BLEND"
	frame:SetFrameStrata("HIGH")
	frame:SetFrameLevel((Minimap:GetFrameLevel() or 0) + 8)
	frame:SetScale(1)
	frame:SetAlpha(1)
	if frame.icon then
		frame.icon:SetDrawLayer("OVERLAY",7)
		frame.icon:SetVertexColor(1,1,1,1)
		frame.icon:SetAlpha(1)
		frame.icon:SetBlendMode(blend)
		if frame.icon.SetDesaturated then frame.icon:SetDesaturated(false) end
	end
	if frame.arrow then
		frame.arrow:SetDrawLayer("OVERLAY",7)
		frame.arrow:SetVertexColor(1,1,1,1)
		frame.arrow:SetAlpha(1)
		frame.arrow:SetBlendMode(blend)
		if frame.arrow.SetDesaturated then frame.arrow:SetDesaturated(false) end
	end
end

local function WaypointsShareMinimapTarget(a,b)
	if not a or not b or a == b then return false end
	if a.c ~= b.c or a.z ~= b.z then return false end
	if not a.x or not a.y or not b.x or not b.y then return false end
	return math.abs(a.x - b.x) <= 0.0025 and math.abs(a.y - b.y) <= 0.0025
end

function Pointer:CarbonitePruneManagedButtons()
	local Nx = _G.Nx
	local map = Nx and Nx.Map
	local doc = map and map.Doc
	if not (map and doc) then return end

	-- Remove our waypoint frames from Carbonite's managed minimap button list.
	local list = doc.MMF1
	if type(list)=="table" then
		for i=#list,1,-1 do
			local f = list[i]
			if f and f.isZygorWaypoint then
				table.remove(list,i)
			end
		end
	end

	-- Mark our frames as already managed so Carbonite skips re-adding them.
	local mmof = map.MMOF
	if type(mmof)=="table" then
		for way in pairs(self.waypoints) do
			if way.minimapFrame then
				mmof[way.minimapFrame] = 1
				ApplyMinimapMarkerVisualState(way.minimapFrame)
			end
		end
		for _,way in ipairs(unusedMarkers) do
			if way.minimapFrame then
				mmof[way.minimapFrame] = 1
				ApplyMinimapMarkerVisualState(way.minimapFrame)
			end
		end
	end
end

function Pointer:RefreshWorldMapMarkers()
	local c,z = GetCurrentMapContinentAndZone()
	for way in pairs(self.waypoints) do
		if way.UpdateWorldMapIcon then
			way:UpdateWorldMapIcon(c,z)
		end
	end
end

function Pointer:ClearCarboniteMapTarget()
	if not self.carbTargetId then return end
	local Nx = _G.Nx
	if Nx and Nx.TTRW then
		pcall(Nx.TTRW, Nx, self.carbTargetId)
	end
	self.carbTargetId = nil
	self.carbTargetWaypoint = nil
end

function Pointer:SyncCarboniteMapTarget(waypoint)
	if not ShouldUseCarboniteMapTarget() then
		self:ClearCarboniteMapTarget()
		return
	end

	if not waypoint or waypoint.hidden then
		self:ClearCarboniteMapTarget()
		return
	end

	local Nx = _G.Nx
	if not (Nx and Nx.TTSTCZXY) then
		self:ClearCarboniteMapTarget()
		return
	end

	if self.carbTargetWaypoint == waypoint and self.carbTargetId then
		return
	end

	self:ClearCarboniteMapTarget()
	local title = waypoint.t or waypoint.title or "Waypoint"
	local ok, id = pcall(Nx.TTSTCZXY, Nx, waypoint.c, waypoint.z, waypoint.x * 100, waypoint.y * 100, title)
	if ok and id then
		self.carbTargetId = id
		self.carbTargetWaypoint = waypoint
	end
end

function Pointer:SetupCarboniteHooks()
	if self._carboniteHooksInstalled then return end
	local Nx = _G.Nx
	if not (Nx and Nx.Map and Nx.Map.Doc) then return end

	if Nx.Map.Doc.MOI then
		hooksecurefunc(Nx.Map.Doc, "MOI", function()
			Pointer:CarbonitePruneManagedButtons()
			Pointer:RefreshWorldMapMarkers()
		end)
	end
	if Nx.Map.MDF1 then
		hooksecurefunc(Nx.Map, "MDF1", function()
			Pointer:CarbonitePruneManagedButtons()
			Pointer:RefreshWorldMapMarkers()
		end)
	end
	if Nx.Map.MBSU then
		hooksecurefunc(Nx.Map, "MBSU", function()
			Pointer:CarbonitePruneManagedButtons()
			Pointer:RefreshWorldMapMarkers()
		end)
	end

	self._carboniteHooksInstalled = true
	self:CarbonitePruneManagedButtons()
	self:RefreshWorldMapMarkers()
end

function Pointer:EnsureQuestPOICompatPatch()
	if self._questPOIPatched then return true end
	local orig = _G.QuestPOI_HideButtons
	if type(orig)~="function" then return false end

	self._origQuestPOI_HideButtons = orig
	_G.QuestPOI_HideButtons = function(parentName,buttonType,numButtons)
		local safeNum = tonumber(numButtons) or 0
		local buttonName = "poi"..tostring(parentName or "")..tostring(buttonType or "").."_"
		local ok,ret = pcall(orig,parentName,buttonType,safeNum)
		if ok then return ret end

		for i=1,safeNum do
			local poiButton = _G[buttonName..i]
			if poiButton then
				poiButton:Hide()
			end
		end
	end

	self._questPOIPatched = true
	return true
end

function Pointer:SetupQuestPOICompatEvents()
	if self:EnsureQuestPOICompatPatch() then return end
	if self.QuestPOICompatEventFrame then return end

	local ef = CreateFrame("Frame")
	ef:RegisterEvent("ADDON_LOADED")
	ef:RegisterEvent("PLAYER_LOGIN")
	ef:SetScript("OnEvent", function(frame,event,addon)
		if Pointer._questPOIPatched then
			frame:UnregisterAllEvents()
			return
		end
		if event=="ADDON_LOADED" and addon and addon~="Blizzard_WorldMap" then return end
		if Pointer:EnsureQuestPOICompatPatch() then
			frame:UnregisterAllEvents()
		end
	end)
	self.QuestPOICompatEventFrame = ef
end

function Pointer:DetachMarkerFromCarboniteDock(markerFrame)
	if not markerFrame then return end
	local Nx = _G.Nx
	local list = Nx and Nx.Map and Nx.Map.Doc and Nx.Map.Doc.MMF1
	if type(list)=="table" then
		for i=#list,1,-1 do
			if list[i]==markerFrame then
				table.remove(list,i)
			end
		end
	end
	local markerParent = GetMinimapMarkerParent()
	if markerFrame:GetParent() ~= markerParent then
		markerFrame:SetParent(markerParent)
	end
	local mmof = Nx and Nx.Map and Nx.Map.MMOF
	if type(mmof)=="table" then
		mmof[markerFrame] = 1
	end
	ApplyMinimapMarkerVisualState(markerFrame)
end

local function RemasterProgressSuffix(goal)
	if not goal or not goal.action then return "" end
	if goal.action~="kill" and goal.action~="get" and goal.action~="collect" and goal.action~="goal" then return "" end
	local count = tonumber(goal.count)
	if not count or count<=0 then return "" end
	local complete,_,progress = goal:IsComplete()
	local left
	if complete then
		left = 0
	elseif type(progress)=="number" then
		local done = math.floor(count * progress + 0.0001)
		if done<0 then done=0 elseif done>count then done=count end
		left = count - done
		if left<0 then left=0 end
	else
		return ""
	end
	local perc = count>0 and (1-(left/count)) or 1
	local dgrad = ZGV.GetDistanceColorGradient and ZGV:GetDistanceColorGradient() or nil
	local bad = (dgrad and dgrad.bad) or {1.0,0.5,0.4}
	local mid = (dgrad and dgrad.mid) or {1.0,0.9,0.5}
	local good = (dgrad and dgrad.good) or {0.7,1.0,0.6}
	local r,g,b = ZGV.gradient3(perc, bad[1],bad[2],bad[3], mid[1],mid[2],mid[3], good[1],good[2],good[3], 0.7)
	return (" |cff%02x%02x%02x(%d left)|r"):format(r*255,g*255,b*255,left)
end

local function RemasterPickDisplayGoal(baseGoal,step)
	local function isNavOnly(g) return g and g.action=="goto" and not g.npc end
	local displayActions = {
		accept=true, turnin=true, talk=true, ["goto"]=true, use=true, buy=true,
		get=true, collect=true, goal=true, kill=true, from=true,
	}
	local function isActionable(g)
		if not g or not g.action or g.force_noway then return false end
		if isNavOnly(g) then return false end
		return not not displayActions[g.action]
	end
	if not baseGoal then return nil end
	if isActionable(baseGoal) then return baseGoal end
	if not (step and step.goals and type(step.goals)=="table") then return baseGoal end

	local firstIncomplete
	local lastAny
	for _,g in ipairs(step.goals) do
		if isActionable(g) then
			local complete,possible = g:IsComplete()
			if not complete and possible then return g end
			if not complete and not firstIncomplete then firstIncomplete = g end
			lastAny = g
		end
	end
	return firstIncomplete or lastAny or baseGoal
end

local function RemasterFormatGoTo(goal,title)
	local locColor = "|cff7fc8ff"
	local coordColor = "|cffffd166"
	local reset = "|r"
	local map = goal and goal.map
	local x = goal and goal.x
	local y = goal and goal.y

	if map and x and y then
		return ("|cffffffffGo to |r%s%s%s %s%.1f,%.1f%s"):format(
			locColor,map,reset,coordColor,x,y,reset
		)
	end
	if x and y then
		return ("|cffffffffGo to |r%s%.1f,%.1f%s"):format(coordColor,x,y,reset)
	end
	if map then
		return ("|cffffffffGo to |r%s%s%s"):format(locColor,map,reset)
	end

	-- Fallback: parse a raw title like "Go to Terokkar Forest 30.1,42.5".
	if title then
		local prefix,rest = title:match("^(Go to%s+)(.+)$")
		if prefix and rest then
			local base,cx,cy,tail = rest:match("^(.-)(%d+%.?%d*)[,; ]+(%d+%.?%d*)(.-)$")
			if cx and cy then
				return "|cffffffff"..prefix.."|r"..locColor..(base or "").."|r"..coordColor..cx..","..cy..(tail or "").."|r"
			end
			return "|cffffffff"..prefix.."|r"..locColor..rest.."|r"
		end
	end
	return nil
end

local function RemasterUseSimplifiedNounColors()
	if not (ZGV and ZGV.db and ZGV.db.profile) then return false end
	local mode = ZGV.db.profile.colorblindmode
	if mode=="protan" or mode=="deutan" or mode=="tritan" or mode=="global" then return true end
	return ZGV.db.profile.simplifyarrownouncolors
end

local function RemasterNounColor(kind)
	local mode = ZGV and ZGV.GetColorblindMode and ZGV:GetColorblindMode() or "off"
	if RemasterUseSimplifiedNounColors() then
		-- Force a single high-contrast noun color per colorblind mode.
		if mode=="protan" then return "|cff63d7ff" end   -- bright cyan
		if mode=="deutan" then return "|cff7fa8ff" end   -- vivid blue
		if mode=="tritan" then return "|cffff7ccf" end   -- bright pink
		if mode=="global" then return "|cff63d7ff" end   -- bright cyan
		return "|cffbb99ff"
	end
	if kind=="quest" then return "|cffbb99ff" end
	if kind=="location" then return "|cff6fa8ff" end
	if kind=="coord" then return "|cffffd166" end
	if kind=="enemy" then return "|cffff6f6f" end
	if kind=="npc" then return "|cff66e6ff" end
	return "|cffbb99ff"
end

local function RemasterFormatGoToColored(goal,title)
	local locColor = RemasterNounColor("location")
	local coordColor = RemasterNounColor("coord")
	local reset = "|r"
	local map = goal and goal.map
	local x = goal and goal.x
	local y = goal and goal.y

	if map and x and y then
		return ("|cffffffffGo to |r%s%s%s %s%.1f,%.1f%s"):format(
			locColor,map,reset,coordColor,x,y,reset
		)
	end
	if x and y then
		return ("|cffffffffGo to |r%s%.1f,%.1f%s"):format(coordColor,x,y,reset)
	end
	if map then
		return ("|cffffffffGo to |r%s%s%s"):format(locColor,map,reset)
	end
	return RemasterFormatGoTo(goal,title)
end

local function RemasterFormatFromGoalText(goal)
	if not (goal and goal.GetText) then return nil end
	local raw = goal:GetText(true)
	if not raw or raw=="" then return nil end
	-- Strip WoW color codes/markup and progress suffixes to get a stable action prefix.
	raw = raw:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
	raw = raw:gsub("%s+%(%d+/%d+%)$","")
	raw = raw:gsub("%s+%d+%%$","")
	local p,s = raw:match("^(Kill%s+)(.+)$")
	if p and s then return "|cffffffffKill |r"..RemasterNounColor("enemy")..s.."|r"..RemasterProgressSuffix(goal) end
	p,s = raw:match("^(Get%s+)(.+)$")
	if p and s then return "|cffffffffCollect |r"..RemasterNounColor("quest")..s.."|r"..RemasterProgressSuffix(goal) end
	p,s = raw:match("^(Collect%s+)(.+)$")
	if p and s then return "|cffffffffCollect |r"..RemasterNounColor("quest")..s.."|r"..RemasterProgressSuffix(goal) end
	p,s = raw:match("^(Talk to%s+)(.+)$")
	if p and s then return "|cffffffffTalk to |r"..RemasterNounColor("npc")..s.."|r" end
	p,s = raw:match("^(Turn in%s+)(.+)$")
	if p and s then return "|cffffffffTurn in |r"..RemasterNounColor("quest")..s.."|r" end
	p,s = raw:match("^(Accept%s+)(.+)$")
	if p and s then return "|cffffffffAccept |r"..RemasterNounColor("quest")..s.."|r" end
	return nil
end

local function RemasterFormatTitle(title,waypoint)
	if not title then return nil end
	-- Preserve existing explicit color formatting from guide text if present.
	if title:find("|c%x%x%x%x%x%x%x%x") then return title end
	-- Corpse waypoints carry their own label and must not inherit the active guide goal.
	if waypoint and waypoint.type=="corpse" then return "|cffffffff"..title.."|r" end
	if waypoint and waypoint.travelTitle then
		local prefix,place = title:match("^(Fly to%s+)(.+)$")
		if prefix and place then
			return "|cffffffff"..prefix.."|r"..RemasterNounColor("location")..place.."|r"
		end
		prefix,place = title:match("^(Travel to%s+)(.+)$")
		if prefix and place then
			return "|cffffffff"..prefix.."|r"..RemasterNounColor("location")..place.."|r"
		end
		return "|cffffffff"..title.."|r"
	end

	local step = ZGV and ZGV.CurrentStep
	local goal = waypoint and waypoint.goal
	goal = RemasterPickDisplayGoal(goal,step)
	if goal and goal.action then
		if goal.action=="accept" and goal.quest and (not title or title == goal.npc or title == goal.quest) then
			return "|cffffffffAccept |r"..RemasterNounColor("quest").."'"..goal.quest.."'|r"
		end
		if goal.action=="turnin" and goal.quest and (not title or title == goal.npc or title == goal.quest) then
			return "|cffffffffTurn in |r"..RemasterNounColor("quest").."'"..goal.quest.."'|r"
		end
		if goal.action=="kill" and goal.target then
			return "|cffffffffKill |r"..RemasterNounColor("enemy")..goal.target.."|r"..RemasterProgressSuffix(goal)
		end
		if (goal.action=="get" or goal.action=="collect") and goal.target then
			return "|cffffffffCollect |r"..RemasterNounColor("quest")..goal.target.."|r"..RemasterProgressSuffix(goal)
		end
		if goal.action=="goto" and (goal.map or goal.x or goal.y) and not goal.npc then
			return RemasterFormatGoToColored(goal,title) or "|cffffffffGo to|r"
		end
		if (goal.action=="talk" or goal.action=="goto") and goal.npc and (not title or title == goal.npc or title == goal.quest) then
			return "|cffffffffTalk to |r"..RemasterNounColor("npc")..goal.npc.."|r"
		end
		local fromText = RemasterFormatFromGoalText(goal)
		if fromText then return fromText end
	end

	-- Fallback: if the waypoint only carries NPC/quest text, infer action from current step goals.
	if step and step.goals and type(step.goals)=="table" then
		-- Prefer turnin/accept context over generic talk when both share the same NPC in a step.
		for _,g in ipairs(step.goals) do
			if g and g.action=="turnin" and g.quest and (title==g.quest or title==g.npc) then
				return "|cffffffffTurn in |r"..RemasterNounColor("quest").."'"..g.quest.."'|r"
			end
		end
		for _,g in ipairs(step.goals) do
			if g and g.action=="accept" and g.quest and (title==g.quest or title==g.npc) then
				return "|cffffffffAccept |r"..RemasterNounColor("quest").."'"..g.quest.."'|r"
			end
		end
		for _,g in ipairs(step.goals) do
			if g and g.action=="kill" and g.target and (title==g.target or title==g.npc) then
				return "|cffffffffKill |r"..RemasterNounColor("enemy")..g.target.."|r"..RemasterProgressSuffix(g)
			end
		end
		for _,g in ipairs(step.goals) do
			if g and g.action=="kill" and g.target and g.quest and title==g.quest then
				return "|cffffffffKill |r"..RemasterNounColor("enemy")..g.target.."|r"..RemasterProgressSuffix(g)
			end
		end
		for _,g in ipairs(step.goals) do
			if g and (g.action=="get" or g.action=="collect") and g.target and (title==g.target or title==g.quest) then
				return "|cffffffffCollect |r"..RemasterNounColor("quest")..g.target.."|r"..RemasterProgressSuffix(g)
			end
		end
		for _,g in ipairs(step.goals) do
			if g and g.action=="goto" and not g.npc and (title==g.map or title==g.autotitle or title==g.title or title==g.text or title==g.quest) then
				return RemasterFormatGoToColored(g,title) or "|cffffffffGo to|r"
			end
		end
		for _,g in ipairs(step.goals) do
			if g and (g.action=="talk" or g.action=="goto") and g.npc and title==g.npc then
				return "|cffffffffTalk to |r"..RemasterNounColor("npc")..g.npc.."|r"
			end
		end
	end

	local prefix,quest = title:match("^(Accept%s+)(.+)$")
	if prefix and quest then
		return "|cffffffff"..prefix.."|r"..RemasterNounColor("quest")..quest.."|r"
	end
	prefix,quest = title:match("^(Turn in%s+)(.+)$")
	if prefix and quest then
		return "|cffffffff"..prefix.."|r"..RemasterNounColor("quest")..quest.."|r"
	end
	prefix,quest = title:match("^(Talk to%s+)(.+)$")
	if prefix and quest then
		return "|cffffffff"..prefix.."|r"..RemasterNounColor("npc")..quest.."|r"
	end
	prefix,quest = title:match("^(Go to%s+)(.+)$")
	if prefix and quest then
		local out = RemasterFormatGoToColored(goal,title)
		if out then return out end
		return "|cffffffff"..prefix.."|r"..RemasterNounColor("location")..quest.."|r"
	end
	prefix,quest = title:match("^(Kill%s+)(.+)$")
	if prefix and quest then
		return "|cffffffff"..prefix.."|r"..RemasterNounColor("enemy")..quest.."|r"
	end
	prefix,quest = title:match("^(Get%s+)(.+)$")
	if prefix and quest then
		return "|cffffffffCollect |r"..RemasterNounColor("quest")..quest.."|r"
	end
	prefix,quest = title:match("^(Collect%s+)(.+)$")
	if prefix and quest then
		return "|cffffffff"..prefix.."|r"..RemasterNounColor("quest")..quest.."|r"
	end
	prefix,quest = title:match("^(Gather%s+)(.+)$")
	if prefix and quest then
		return "|cffffffffCollect |r"..RemasterNounColor("quest")..quest.."|r"
	end
	prefix,quest = title:match("^(Loot%s+)(.+)$")
	if prefix and quest then
		return "|cffffffffCollect |r"..RemasterNounColor("quest")..quest.."|r"
	end
	prefix,quest = title:match("^(Obtain%s+)(.+)$")
	if prefix and quest then
		return "|cffffffffCollect |r"..RemasterNounColor("quest")..quest.."|r"
	end
	prefix,quest = title:match("^(Acquire%s+)(.+)$")
	if prefix and quest then
		return "|cffffffffCollect |r"..RemasterNounColor("quest")..quest.."|r"
	end
	prefix,quest = title:match("^(Recover%s+)(.+)$")
	if prefix and quest then
		return "|cffffffffCollect |r"..RemasterNounColor("quest")..quest.."|r"
	end
	prefix,quest = title:match("^(Defeat%s+)(.+)$")
	if prefix and quest then
		return "|cffffffffKill |r"..RemasterNounColor("enemy")..quest.."|r"
	end
	prefix,quest = title:match("^(Slay%s+)(.+)$")
	if prefix and quest then
		return "|cffffffffKill |r"..RemasterNounColor("enemy")..quest.."|r"
	end
	prefix,quest = title:match("^(Eliminate%s+)(.+)$")
	if prefix and quest then
		return "|cffffffffKill |r"..RemasterNounColor("enemy")..quest.."|r"
	end
	prefix,quest = title:match("^(Speak with%s+)(.+)$")
	if prefix and quest then
		return "|cffffffffTalk to |r"..RemasterNounColor("npc")..quest.."|r"
	end
	prefix,quest = title:match("^(Buy%s+)(.+)$")
	if prefix and quest then
		return "|cffffffffBuy |r"..RemasterNounColor("quest")..quest.."|r"
	end
	prefix,quest = title:match("^(Use%s+)(.+)$")
	if prefix and quest then
		return "|cffffffffUse |r"..RemasterNounColor("quest")..quest.."|r"
	end
	-- Generic quoted quest title fallback.
	local before,quoted,after = title:match("^(.-)('.*')(.-)$")
	if quoted then
		return "|cffffffff"..before.."|r"..RemasterNounColor("quest")..quoted.."|r|cffffffff"..after.."|r"
	end
	return "|cffffffff"..title.."|r"
end

function Pointer:RefreshArrowStyle()
	local frame = self.ArrowFrame
	if not frame then return end

	-- Gap between the arrow and its text (profile.arrowtextoffset, pixels; positive = further away).
	local textoff = tonumber(ZGV and ZGV.db and ZGV.db.profile and ZGV.db.profile.arrowtextoffset) or 0
	local skin = self:GetArrowSkinId()
	if frame._retail_skin == skin and frame._arrow_text_offset == textoff then return end
	local askin = ARROW_SKINS[skin]
	local useRetail = askin.sprite == true
	frame._arrow_text_offset = textoff
	frame._arrow_coords = askin.coords

	if useRetail then
		local dir = ZGV.DIR .. askin.dir
		frame.arrow:SetTexture(dir .. "arrow")
		frame.gem:SetTexture(dir .. "arrow-specular")
		frame.gem:SetBlendMode("BLEND")
		frame.gem:SetAlpha(0.6)
		frame.gemhl:Hide()
		frame.back:Hide()
		frame.arrow:SetSize(60,40)
		frame.gem:SetSize(60,40)

		frame.here:SetTexture(dir .. askin.here)
		frame.here:SetTexCoord(unpack(askin.herecoords))
		frame.here:SetSize(50,50)
		frame.title:ClearAllPoints()
		-- Increase gap below the arrow (negative Y moves text farther down).
		frame.title:SetPoint("TOP",frame.arrow,"BOTTOM",0,-3 - textoff)
		if frame.title.SetSpacing then frame.title:SetSpacing(0) end
	else
		local dir = ZGV.DIR .. askin.dir
		frame._back_spin = askin.spinback and true or false -- only the Cloqwerk wheel turns
		frame.back:SetTexture(askin.back ~= false and (dir .. "arrow-back") or nil)
		frame.back:SetTexCoord(0,1,0,1)
		frame.arrow:SetTexture(dir .. (askin.file or "arrow"))
		frame.gem:SetTexture(askin.gem and (dir .. "arrow-gem") or (askin.tint and (dir .. (askin.file or "arrow"))) or nil)
		frame.gemhl:SetTexture(askin.gem and (dir .. "arrow-gemhl") or nil)
		frame.gem:SetBlendMode("BLEND")
		frame.gem:SetAlpha(1)
		frame.gemhl:Show()
		frame.back:Show()
		frame.arrow:SetSize(60,60)
		frame.gem:SetSize(60,60)
		frame.here:SetTexture(dir .. (askin.here or "arrow-here"))
		frame.here:SetTexCoord(0,1,0,1)
		frame.here:SetSize(50,50)
		frame.title:ClearAllPoints()
		frame.title:SetPoint("TOP",frame.arrow,"BOTTOM",0,3 - textoff)
		if frame.title.SetSpacing then frame.title:SetSpacing(0) end
	end

	self:SetFontSize(profile and profile.arrowfontsize or 10)
	frame._retail_style = useRetail
	frame._retail_skin = skin
end

function Pointer:Startup()
	profile = ZGV.db.profile

	self:CreateArrowFrame()

	profile.arrowsmooth = true

	--[[
	self.EventFrame = CreateFrame("FRAME")
	self.EventFrame:Show()
	self.EventFrame:SetScript("OnEvent",PointerEventFrame_OnEvent)
	self.EventFrame:RegisterEvent("WORLD_MAP_UPDATE")
	--]]

	local overlay = CreateFrame("FRAME","ZygorGuidesViewerPointerOverlay",WorldMapButton)
	self.OverlayFrame = overlay
	overlay:SetAllPoints(true)
	overlay:SetWidth(1002)
	overlay:SetHeight(668)
	--overlay:SetFrameStrata("DIALOG")
	--overlay:SetFrameLevel(WorldMapButton:GetFrameLevel()+1)
	overlay:SetScript("OnEvent",self.Overlay_OnEvent)
	overlay:RegisterEvent("PLAYER_ENTERING_WORLD")
	overlay:RegisterEvent("PLAYER_DEAD")
	overlay:RegisterEvent("PLAYER_ALIVE")
	overlay:RegisterEvent("PLAYER_UNGHOST")
	overlay:RegisterEvent("ZONE_CHANGED_NEW_AREA")
	overlay:RegisterEvent("WORLD_MAP_UPDATE")
	--overlay:EnableMouse(true)
	--overlay:SetScript("OnMouseUp",self.Overlay_OnClick)
	overlay:SetScript("OnUpdate",self.Overlay_OnUpdate)
	--hooksecurefunc("WorldMapButton_OnClick",ZGV.Pointer.hook_WorldMapButton_OnClick)

	local texture = overlay:CreateTexture("ZygorGuidesViewerPointerOverlayTexture","OVERLAY")
	texture:SetAllPoints(true)
	--texture:SetTexture(ZGV.DIR .. "\\Maps\\deadmines")
	texture:SetTexCoord(0,0.975,0,0.65)
	texture:Hide()
	overlay.texture = texture

	local youarehere = overlay:CreateTexture("ZygorGuidesViewerPointerOverlayYouarehere","OVERLAY")
	youarehere:SetTexture(ZGV.DIR .. "\\Skin\\minimaparrow-green-dot")
	overlay.youarehere = youarehere


	--hooksecurefunc("WorldMapFrame_OnShow",ZGV.Pointer.hook_WorldMapFrame_OnShow)


	--WorldMapFrame.PlayerCoord = WorldMapFrame:CreateFontString(nil,"ARTWORK","GameFontHighlightSmall")
	--WorldMapFrame.CursorCoord = WorldMapFrame:CreateFontString(nil,"ARTWORK","GameFontHighlightSmall")
	
	--WorldMapFrame.PlayerCoord:SetText("Player")
	--WorldMapFrame.CursorCoord:SetText("Cursor")

	--ZGV.ScheduleRepeatingTimer(self,"FixMapLevel", 1.0)

	Pointer.ready = true
	self:SetupQuestPOICompatEvents()
	self:SetupCarboniteHooks()
	if not self.CarboniteCompatEventFrame then
		local ef = CreateFrame("Frame")
		ef:RegisterEvent("ADDON_LOADED")
		ef:RegisterEvent("PLAYER_ENTERING_WORLD")
		ef:SetScript("OnEvent", function(_,event,addon)
			if event=="ADDON_LOADED" then
				if type(addon)=="string" and addon:find("^Carbonite") then
					Pointer:SetupCarboniteHooks()
				end
			else
				Pointer:SetupCarboniteHooks()
			end
		end)
		self.CarboniteCompatEventFrame = ef
	end

	self:HandleCamRegistration()

	-- Ensure saved scale/font settings apply on startup (after profile is ready).
	self:SetScale(profile.arrowscale)
	self:SetFontSize(profile.arrowfontsize)
end

local is_moving=false
function Pointer:HandleCamRegistration()
	local LibCamera = LibStub.libs["LibCamera-1.0"]
	if not LibCamera then profile.arrowcam = false return end
	if profile.arrowcam then
		local CallbackHandler = LibStub:GetLibrary("CallbackHandler-1.0")
		if not CallbackHandler then profile.arrowcam = false end
		if not self.callbacks then
			self.callbacks = CallbackHandler:New(self)
		end
		LibCamera.RegisterCallback(self,"LibCamera_Update")
		--[[
		hooksecurefunc("TurnOrActionStart",function() is_moving=true print("toastart") end)
		hooksecurefunc("TurnOrActionStop",function() is_moving=false print("toastop") end)
		hooksecurefunc("CameraOrSelectOrMoveStart",function() is_moving=true print("cosomstart") end)
		hooksecurefunc("CameraOrSelectOrMoveStop",function() is_moving=false print("cosomstop") end)
		hooksecurefunc("MoveForwardStart",function() is_moving=true print("mfstart") end)
		hooksecurefunc("MoveForwardStop",function() is_moving=false print("mfstop") end)
		hooksecurefunc("MoveAndSteerStart",function() is_moving=true print("masstart") end)
		hooksecurefunc("MoveAndSteerStop",function() is_moving=false print("masstop") end)
		--]]
	else
		LibCamera.UnregisterCallback(self,"LibCamera_Update")
	end
end

local cam_yaw=0
function Pointer:LibCamera_Update(target,p,y,d)
	cam_yaw=y
	--print (p.." "..y.." "..d)
end



--[[
local numlevels=0
local oldlevel=1
function Pointer.FixMapLevel()
	local x,y = GetPlayerMapPosition("player")
	if x<=0 and y<=0 then
		-- perhaps wrong floor indeed.
		numlevels = GetNumDungeonMapLevels()
		if numlevels>1 then
			oldlevel = GetCurrentMapDungeonLevel()
			for lev=1,numlevels do
				if lev~=oldlevel and GetPlayerMapPosition("player")>0 then
					GetCurrentMapDungeonLevel()
			end
		end
end
--]]

--[[
	data elements:
	title - guess
	type - 'way' 'poi' 'manual' 'corpse'
	icon - texture path
	onminimap - 'always' 'zone'
	overworld - show on world map
	persistent - don't hide when arrived at
--]]
function Pointer:SetWaypoint (c,z,x,y,data)
	if not data then data={} end
	if not data.title then data.title="Waypoint" end
	if not data.type then data.type="way" end
	if data.type~="corpse" and UnitIsDeadOrGhost("player") then
		self:SetCorpseArrow()
		if type(self.corpsearrow)=="table" and self.waypoints[self.corpsearrow] then
			self:ShowArrow(self.corpsearrow)
		end
		return self.corpsearrow
	end
	if not data.icon then data.icon=ZGV.DIR .. "\\Skin\\minimaparrow-green-dot" end
	if not data.edgeicon then data.edgeicon=ZGV.DIR .. "\\Skin\\minimaparrow-green-edge" end

	local waypoint = self:CreateMapMarker (c,z,x,y,data)

	--ZGV:Debug("Adding waypoint type "..data.type.." in "..c..","..z..","..x..","..y)

	if not waypoint then return end

	waypoint.t=data.title
	waypoint.type=data.type

	waypoint.minimapFrame.icon:SetTexture(data.icon)
	waypoint.worldmapFrame.icon:SetTexture(data.icon)
	waypoint.minimapFrame.arrow:SetTexture(data.edgeicon)

	Pointer.MinimapButton_OnUpdate(waypoint.minimapFrame,1000)

	if waypoint.type~="poi" then
		self:ShowArrow(waypoint)
	end

	self.waypoints[waypoint]=1

	return waypoint
end

function Pointer:CreateMapMarker (c,z,x,y,data)
	--ZGV:Debug("Internal CreateMapMarker: "..tostring(c).." "..tostring(z).." "..tostring(x).." "..tostring(y).." "..tostring(title))
	if not c and type(z)=="string" then
		c,z = ZGV:GetMapZoneNumbers(z)
	end
	if not c and not z then
		c,z = GetCurrentMapContinentAndZone()
	end
	--ZGV:Debug("Internal CreateMapMarker nums: "..tostring(c).." "..tostring(z).." "..tostring(x).." "..tostring(y).." "..tostring(title))

	--[[
	if c==-1 and z==0 and GetMapInfo()=="ScarletEnclave" then
		c,z = scarlet_cont,scarlet_zone
	end
	--]]

	if not c or not z or not x or x<0 or not y or y<0 then
		--ZGV:Print("Invalid zone, or what?")
		return
	end

	if x>1 or y>1 then
		x=x/100
		y=y/100
	end

	local waypoint = self:GetMarker()
	table.zygor_join(waypoint,{ c=c,z=z,x=x,y=y })
	table.zygor_join(waypoint,data)
	-- TODO: add callbacks for distance detection

	waypoint.minimapFrame.waypoint = waypoint
	waypoint.worldmapFrame.waypoint = waypoint

	waypoint.minimapFrame:EnableMouse(true)
	waypoint.worldmapFrame:EnableMouse(true)

	local lc,lz = GetCurrentMapContinentAndZone()
	waypoint:UpdateWorldMapIcon(lc,lz)
	waypoint:UpdateMiniMapIcon(lc,lz)

	--if lc==c and lz==z then Astrolabe:PlaceIconOnMinimap(waypoint.minimapFrame, c, z, x, y) end
	
	return waypoint
end

function Pointer:ClearWaypoints (waytype)
	local n=0
	for way,w in pairs(self.waypoints) do
		if not waytype or way.type==waytype then
			n=n+1
			self:RemoveWaypoint(way)
		end
	end
	if self.ClearAnts then self:ClearAnts() end
	return n
end

function Pointer:RemoveWaypoint(waypoint)
	if self.carbTargetWaypoint == waypoint then
		self:ClearCarboniteMapTarget()
	end
	Astrolabe:RemoveIconFromMinimap(waypoint.minimapFrame)
	waypoint.minimapFrame:Hide()
	waypoint.minimapFrame.waypoint=nil
	waypoint.worldmapFrame:Hide()
	waypoint.worldmapFrame.waypoint=nil

	if self.ArrowFrame.waypoint==waypoint then self:HideArrow() end
	table.insert(unusedMarkers, waypoint)
	self.waypoints[waypoint]=nil
end

function Pointer:HideArrow()
	self.ArrowFrame.waypoint = nil
	self:ResetMinimapZoom() -- to perhaps reset the zoom
	self:ClearCarboniteMapTarget()
	--self.ArrowFrame:Hide()
end

function Pointer:ShowArrow(waypoint)
	if waypoint.type~="manual" then self:ClearWaypoints("manual") end

	if waypoint.localmap then
		Astrolabe:RemoveIconFromMinimap(waypoint.minimapFrame)
		waypoint.minimapFrame:Hide()
	else
		Astrolabe:PlaceIconOnMinimap(waypoint.minimapFrame, waypoint.c, waypoint.z, waypoint.x, waypoint.y) -- if it's not already there, place it
	end

	self.ArrowFrame.waypoint = waypoint

	last_distance=0
	speed=0
	lastbeeptime=GetTime()+3
	cuedinged=nil
	etaval=nil
	etatxt=nil

	initialdist = nil
	lastminimapdist=99999
	self:SyncCarboniteMapTarget(waypoint)

	--self.ArrowFrame.temporarilyhidden = true
	--self.ArrowFrame:Show()
end

--[[
function Pointer:GetWaypointBearings(way)
	--local dx,dy = 
	if type(way)==number then way=self.waypoints[way] end

end
--]]

local markerproto = {}
local markermeta = {__index=markerproto}
local nummarkers=0

function Pointer:GetMarker()
	local marker = table.remove(unusedMarkers)
	if marker then return marker end

	-- create a new marker
	marker = {visible=true}
	setmetatable(marker,markermeta)

	nummarkers=nummarkers+1
	marker.minimapFrame = CreateFrame("Button", "ZGVMarker"..nummarkers.."Mini", GetMinimapMarkerParent(), "ZygorGuidesViewerPointerMinimapMarker")
	marker.worldmapFrame = CreateFrame("Button", "ZGVMarker"..nummarkers.."World", self.OverlayFrame, "ZygorGuidesViewerPointerWorldMapMarker")
	marker.minimapFrame.isZygorWaypoint = true
	ApplyMinimapMarkerVisualState(marker.minimapFrame)
	if IsCarboniteActive() then
		self:DetachMarkerFromCarboniteDock(marker.minimapFrame)
		self:CarbonitePruneManagedButtons()
	end

	return marker
end

function markerproto:Hide(c,z)
	self.minimapFrame:Hide()
	self.worldmapFrame:Hide()
	self.visible = false
end

function markerproto:Show()
	self.minimapFrame:Show()
	self.worldmapFrame:Show()
	self.visible = true
end

function markerproto:UpdateWorldMapIcon(c,z)
	if self.localmap then
		self.worldmapFrame:Hide()
		return
	end
	local show=true
	if not ZGV.Pointer.OverlayFrame:IsShown() or self.hidden then show=false end
	if ZGV.Pointer.carbTargetId and ZGV.Pointer.carbTargetWaypoint == self and ZGV.Pointer.ArrowFrame and ZGV.Pointer.ArrowFrame.waypoint == self then
		show = false
	end

	if show and not self.overworld then
		if not c then c,z=GetCurrentMapContinentAndZone() end
		if self.c~=c or self.z~=z then show=false end
	end
	
	if show then
		local x,y = Astrolabe:PlaceIconOnWorldMap(ZGV.Pointer.OverlayFrame, self.worldmapFrame, self.c, self.z, self.x, self.y)
		if not x or not y or x<0 or y<0 or x>1 or y>1 then
			show=false
		end
	end

	if show then
		self.worldmapFrame:Show()
		self.worldmapFrame.icon:ClearAllPoints()
		self.worldmapFrame.icon:SetAllPoints()
		--ZGV:Print("Showing "..way.title)
	else
		self.worldmapFrame:Hide()
	end
end

function markerproto:UpdateMiniMapIcon(c,z)
	if self.localmap then
		Astrolabe:RemoveIconFromMinimap(self.minimapFrame)
		self.minimapFrame:Hide()
		return
	end
	if not c then c,z=GetCurrentMapContinentAndZone() end
	if profile.minicons and not self.hidden and not ZGV.Pointer:IsWaypointSuppressedOnMinimap(self) and 
	(
	 self.onminimap=="always" or 
	 ZGV.Pointer.ArrowFrame.waypoint==self or
	 ((self.onminimap=="zone" or self.onminimap=="zonedistance") and c==self.c and z==self.z)
	) then
		Astrolabe:PlaceIconOnMinimap(self.minimapFrame, self.c, self.z, self.x, self.y)
	else
		Astrolabe:RemoveIconFromMinimap(self.minimapFrame)
	end
end



-----------------------------------------------------------------------
--[[
do
	local lastx,lasty
	local x,y,zone
	function Pointer:GetPlayerPosition()
		local x,y = GetPlayerMapPosition("player")
	end
end

function Pointer:GetDistFromPlayer(c,z,x,y)
	local pc,pz,px,py

	local px, py = GetPlayerMapPosition("player")
	px, py, pzone = self:GetCurrentPlayerPosition()
	if pzone then
		pzone = BZL[pzone]
	end

	if px == 0 or py == 0 or not px or not py then
		return nil
	end
	if pzone and BZH[pzone] then
		pzone = BZL[pzone]
	end
	if zone and BZH[zone] then
		zone = BZL[zone]
	end
	if not zone then
		zone = GetRealZoneText()
	end
	if not pzone then
		pzone = zone
	end
	local dist = Tourist:GetYardDistance(zone, x, y, pzone, px, py)
	return dist
end
--]]


-- Code taken from HandyNotes, thanks Xinhuan
---------------------------------------------------------
-- Public functions for plugins to convert between MapFile <-> C,Z
--

--[[
local continentMapFile = {
	[WORLDMAP_COSMIC_ID] = "Cosmic", -- That constant is -1
	[0] = "World",
	[1] = "Kalimdor",
	[2] = "Azeroth",
	[3] = "Expansion01",
	[scarlet_cont] = "ScarletEnclave",
}
local reverseMapFileC = {}
local reverseMapFileZ = {}
for C in pairs(Astrolabe.ContinentList) do
	for Z = 1, #Astrolabe.ContinentList[C] do
		local mapFile = Astrolabe.ContinentList[C][Z]
		reverseMapFileC[mapFile] = C
		reverseMapFileZ[mapFile] = Z
	end
end
for C = -1, 3 do
	local mapFile = continentMapFile[C]
	reverseMapFileC[mapFile] = C
	reverseMapFileZ[mapFile] = 0
end
--]]

--[[
function Pointer:GetMapFile(C, Z)
	if type(C)=="string" then return end
	if not C or not Z then return end
	if Z == 0 then
		return continentMapFile[C]
	elseif C > 0 then
		return Astrolabe.ContinentList[C][Z]
	end
end
function Pointer:GetCZ(mapFile)
	return reverseMapFileC[mapFile], reverseMapFileZ[mapFile]
end
--]]

local function FormatDistance(dist)
	if profile.arrowmeters then
		local mdist = dist * 0.9144
		if mdist>1000 then
			return ("%.1f km"):format(mdist/1000)
		else
			return ("%d m"):format(mdist)
		end
	else
		if dist>1760 then
			return ("%.1f mil"):format(dist/1760)
		else
			return ("%d yd"):format(dist)
		end
	end
end
ZGV.FormatDistance=FormatDistance

local function FormatETASeconds(eta)
	if not eta then return nil end
	if eta<0 then eta = 0 end
	local mins = math.floor(eta / 60)
	local secs = math.floor(eta % 60)
	return ("%01d:%02d"):format(mins, secs)
end

function Pointer:GetFarText(waypoint)
	if not waypoint then return nil end
	if waypoint.c and waypoint.c > 0 then
		return select(waypoint.c, GetMapContinents())
	end
	return nil
end

function Pointer:GetDistTxt(dist, waypoint)
	if not dist or dist=="far" or ((tonumber(dist or 0) or 0)>9999998) then
		return self:GetFarText(waypoint)
	elseif type(dist)=="string" then
		return dist
	else
		return FormatDistance(dist)
	end
end

function Pointer:GetETATxt(eta)
	if eta and tonumber(eta) and eta<7200 and eta>0 then
		local subsec = GetTime()%1
		local etacolor = (eta<10 and GetUnitSpeed("player")>0 and subsec>0.7) and "ffff7700" or "ffffbb00"
		return ("  |c".. etacolor .. FormatETASeconds(eta) .. "|r")
	elseif type(eta)=="string" then
		return eta
	end
	return nil
end

---------------
function Pointer:CreateArrowFrame()
	self.ArrowFrame = CreateFrame("Frame","ZygorGuidesViewerPointerArrowFrame",UIParent,"ZygorGuidesViewerFloatingArrow")

	local tex = self.ArrowFrame.arrow:GetTexture()
	self.ArrowFrame.arrow:SetTexture(true)
	self.ArrowFrame.arrow:SetTexture(tex,false)
	self.ArrowFrame:Hide()
	self:RefreshArrowStyle()
	self.ArrowFrame:SetMovable(true)
	self.ArrowFrame:SetClampedToScreen(false)

	self:ApplyArrowAnchor()
	self.ArrowFrame:SetScript("OnDragStart", function(frame)
		if profile.arrowfreeze then return end
		frame:StartMoving()
		frame.dragging = true
	end)
	self.ArrowFrame:SetScript("OnDragStop", function(frame)
		frame:StopMovingOrSizing()
		frame.dragging = nil
		Pointer:SaveArrowAnchor(frame)
	end)

	if not self.ArrowFrameCtrl then
		self.ArrowFrameCtrl = CreateFrame("Frame",nil,UIParent,nil)
	end
	self.ArrowFrameCtrl:SetScript("OnUpdate",self.ArrowFrameControl_OnUpdate)
	self.ArrowFrameCtrl:Show()

	self:SetupArrowFreeze()
	self:SetScale(profile.arrowscale)
end

function Pointer:SetupArrowFreeze()
	self.ArrowFrame:EnableMouse(not profile.arrowfreeze)
	if profile.arrowfreeze then
		self.ArrowFrame:RegisterForDrag()
	else
		self.ArrowFrame:RegisterForDrag("LeftButton")
	end
end

function Pointer:UpdateWaypoints()
	-- worldmap updates only, so far
	for way,w in pairs(self.waypoints) do
		Astrolabe:PlaceIconOnWorldMap(WorldMapFrame, way.worldmapFrame, way.c, way.z, way.x, way.y )
	end
end

function Pointer:SetScale(scale)
	if not scale then return end
	self.ArrowFrame:SetScale(scale)
	self:ApplyArrowAnchor()
end

function Pointer:GetDefaultArrowAnchor()
	local w,h = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
	return {
		point = "CENTER",
		relPoint = "BOTTOMLEFT",
		x = w * 0.5,
		y = h * 0.70,
	}
end

-- Arrow anchors are stored in UIParent units (units="UIParent"), so they don't depend on the arrow scale.
-- SetPoint offsets and GetCenter use the frame's own scaled units: divide or multiply by its scale there.
function Pointer:NormalizeArrowAnchor(anchor)
	local a = anchor or self:GetDefaultArrowAnchor()
	local x = tonumber(a.x)
	local y = tonumber(a.y)
	local w,h = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
	if not x or x~=x or x==math.huge or x==-math.huge then x = w*0.5 end
	if not y or y~=y or y==math.huge or y==-math.huge then y = h*0.5 end
	if w>0 then
		if x<0 then x=0 elseif x>w then x=w end
	end
	if h>0 then
		if y<0 then y=0 elseif y>h then y=h end
	end
	return { point="CENTER", relPoint="BOTTOMLEFT", x=x, y=y, units="UIParent" }
end

function Pointer:EnsureArrowAnchorProfile()
	if not profile then return end
	local a = profile.anchor_arrow
	if type(a)~="table" or not tonumber(a.x) or not tonumber(a.y) then
		if tonumber(profile.arrowposx) and tonumber(profile.arrowposy) then
			a = { point="CENTER", relPoint="BOTTOMLEFT", x=profile.arrowposx, y=profile.arrowposy }
		else
			a = self:GetDefaultArrowAnchor()
			a.units = "UIParent"
		end
	end
	if a.units~="UIParent" then
		-- Older versions saved the position in the arrow's scaled units: convert once, so it stays where it was.
		local scale = tonumber(profile.arrowscale) or 1
		a = { x=tonumber(a.x)*scale, y=tonumber(a.y)*scale }
	end
	a = self:NormalizeArrowAnchor(a)
	profile.anchor_arrow = a
	-- Keep legacy fields synced for compatibility with older saves/code paths.
	profile.arrowposx,profile.arrowposy = a.x,a.y
end

function Pointer:ResetArrowAnchorToDefault()
	if not profile then return end
	local a = self:NormalizeArrowAnchor(self:GetDefaultArrowAnchor())
	profile.anchor_arrow = a
	profile.arrowposx,profile.arrowposy = a.x,a.y
	self:ApplyArrowAnchor()
end

function Pointer:SetFontSize(size)
	if not size then size = profile and profile.arrowfontsize or 10 end
	-- Remember the inherited font before a sprite skin replaces it.
	local frame = self.ArrowFrame
	frame._classicFont = frame._classicFont or frame.title:GetFont() or STANDARD_TEXT_FONT
	local font = frame._classicFont
	-- Outline modes: reduced, default, strong. Fall back to legacy bool if needed.
	local outlineMode = profile and profile.arrowoutlinemode or nil
	if outlineMode~="reduced" and outlineMode~="default" and outlineMode~="strong" then
		outlineMode = (profile and profile.arrowoutline) and "strong" or "default"
	end
	local flags = nil
	if outlineMode=="strong" then
		flags = "OUTLINE"
	else
		flags = nil
	end
	if self:IsRetailRemasterArrowEnabled() then
		font = (ZGV and ZGV.GetRemasterFont and ZGV:GetRemasterFont("arrow")) or STANDARD_TEXT_FONT
		if not self.ArrowFrame.title:SetFont(font,size,flags) then
			-- Fallback if explicit retail font path fails on a given client setup.
			font = STANDARD_TEXT_FONT
			self.ArrowFrame.title:SetFont(font,size,flags)
		end
		if self.ArrowFrame.desc then
			self.ArrowFrame.desc:SetFont(font,size,flags)
		end
		local shadowAlpha = (outlineMode=="strong" and 0.88) or (outlineMode=="reduced" and 0.24) or 0.86
		self.ArrowFrame.title:SetShadowColor(0,0,0,shadowAlpha)
		self.ArrowFrame.title:SetShadowOffset((outlineMode=="reduced" and 0) or 1, (outlineMode=="reduced" and 0) or -1)
		if self.ArrowFrame.desc then
			self.ArrowFrame.desc:SetShadowColor(0,0,0,shadowAlpha)
			self.ArrowFrame.desc:SetShadowOffset((outlineMode=="reduced" and 0) or 1, (outlineMode=="reduced" and 0) or -1)
		end
	else
		self.ArrowFrame.title:SetFont(font,size,flags)
		if self.ArrowFrame.desc then
			self.ArrowFrame.desc:SetFont(font,size,flags)
		end
		local shadowAlpha = (outlineMode=="strong" and 0.79) or (outlineMode=="reduced" and 0.22) or 0.76
		self.ArrowFrame.title:SetShadowColor(0,0,0,shadowAlpha)
		self.ArrowFrame.title:SetShadowOffset((outlineMode=="reduced" and 0) or 1, (outlineMode=="reduced" and 0) or -1)
		if self.ArrowFrame.desc then
			self.ArrowFrame.desc:SetShadowColor(0,0,0,shadowAlpha)
			self.ArrowFrame.desc:SetShadowOffset((outlineMode=="reduced" and 0) or 1, (outlineMode=="reduced" and 0) or -1)
		end
	end
	--[[
	self.ArrowFrame.dist:SetFont(f,size)
	self.ArrowFrame.eta:SetFont(f,size)

	self.ArrowFrame.title:SetHeight(size)
	self.ArrowFrame.dist:SetHeight(size)
	self.ArrowFrame.eta:SetHeight(size)
	--]]
end

function Pointer:SaveArrowAnchor(frame)
	frame = frame or self.ArrowFrame
	if not frame then return end
	local cx,cy = frame:GetCenter()
	if not cx or not cy then return end
	local scale = frame:GetScale()
	-- Normalize anchor point after dragging; corner anchors cause diagonal drift on scale.
	frame:ClearAllPoints()
	frame:SetPoint("CENTER",UIParent,"BOTTOMLEFT",cx,cy)
	local a = self:NormalizeArrowAnchor({ x=cx*scale, y=cy*scale })
	profile.anchor_arrow = a
	profile.arrowposx,profile.arrowposy = a.x,a.y
end

function Pointer:ApplyArrowAnchor()
	local frame = self.ArrowFrame
	if not frame then return end
	self:EnsureArrowAnchorProfile()
	local a = profile and profile.anchor_arrow or self:GetDefaultArrowAnchor()
	frame:ClearAllPoints()
	a = self:NormalizeArrowAnchor(a)
	local scale = frame:GetScale()
	frame:SetPoint(a.point,UIParent,a.relPoint,a.x/scale,a.y/scale)
	profile.anchor_arrow = a
	profile.arrowposx,profile.arrowposy = a.x,a.y
end

function GetCurrentMapContinentAndZone()
	local c,z = GetCurrentMapContinent(), GetCurrentMapZone()
	if c==-1 and z==0 and GetMapInfo()=="ScarletEnclave" then c,z=5,1 end
	return c,z
end


function Pointer:MinimapZoomChanged()
	minimap_lastset = Minimap:GetZoom() or 0
	minimapcontrol_suspension = 0
end

function Pointer:ResetMinimapZoom()
	minimap_lastset = Minimap:GetZoom() or 0
	minimapcontrol_suspension = 0
	lastminimapdist = 99999
end

function Pointer:IsWaypointSuppressedOnMinimap(waypoint)
	if not waypoint or not waypoint.spot then return false end
	local active = self.ArrowFrame and self.ArrowFrame.waypoint
	if not active or active == waypoint then return false end
	if active.spot then return false end
	if active.hidden or active.hideminimap then return false end
	return WaypointsShareMinimapTarget(waypoint, active)
end

local function ShowTooltip(button,tooltip)
	if not button.waypoint or not button.waypoint.t then return end
	tooltip:SetOwner(button,"ANCHOR_BOTTOM")
	tooltip:ClearLines()
	tooltip:SetText(button.waypoint.t)
	if button.waypoint.titleloc and button.waypoint.titleloc ~= button.waypoint.t then
		tooltip:AddLine(button.waypoint.titleloc, 0.85, 0.85, 0.85)
	end
	if button.waypoint.OnEnter then
		local r = button.waypoint:OnEnter(tooltip)
		if r==false then return end
	end
	--GameTooltip:SetFrameStrata("TOOLTIP")
	tooltip:Show()
end

function Pointer.MinimapButton_OnEnter(self,arg)
	if self.waypoint and (self.icon:IsVisible() or self.arrow:IsVisible()) then
		ShowTooltip(self,GameTooltip)
		GameTooltip:AddLine(("Distance: %s"):format(FormatDistance(self.dist)))
		GameTooltip:Show()
		self.hastooltip=true
	end
end

function Pointer.WorldmapButton_OnEnter(self,arg)
	if self.waypoint and (self.icon:IsVisible() or self.arrow:IsVisible()) then
		WorldMapPOIFrame.old_allowBlobTooltip = WorldMapPOIFrame.allowBlobTooltip
		WorldMapPOIFrame.allowBlobTooltip = false

		ShowTooltip(self,WorldMapTooltip)
	end
end

function Pointer.MinimapButton_OnLeave(self)
	GameTooltip:Hide()
	self.hastooltip=false
end

function Pointer.WorldmapButton_OnLeave(self)
	WorldMapTooltip:Hide()

	WorldMapPOIFrame.allowBlobTooltip = WorldMapPOIFrame.old_allowBlobTooltip
	WorldMapPOIFrame.old_allowBlobTooltip = nil
end


function Pointer.MinimapButton_OnUpdate(self,elapsed)
	local c = self.minimap_count
	if not c then c=0 end
	c = c + elapsed
	if c < 0.1 then
		self.minimap_count = c
		return
	end
	elapsed = c
	self.minimap_count = 0

	if not profile.minicons then self.icon:Hide() self.arrow:Hide() return end
	if IsCarboniteActive() and WorldMapFrame and WorldMapFrame:IsVisible() then
		self.icon:Hide()
		self.arrow:Hide()
		return
	end
	local waypoint = self.waypoint
	if not waypoint then
		self.icon:Hide()
		self.arrow:Hide()
		return
	end
	if waypoint.localmap then
		self.icon:Hide()
		self.arrow:Hide()
		return
	end
	local markerParent = GetMinimapMarkerParent()
	if self:GetParent() ~= markerParent or self:GetScale() < 0.99 or self:GetAlpha() < 0.99 then
		self:SetParent(markerParent)
	end
	ApplyMinimapMarkerVisualState(self)
	if IsCarboniteActive() then
		self._carbonite_detach_elapsed = (self._carbonite_detach_elapsed or 0) + elapsed
		if self._carbonite_detach_elapsed > 0.5 then
			self._carbonite_detach_elapsed = 0
			Pointer:SetupCarboniteHooks()
			Pointer:CarbonitePruneManagedButtons()
			Pointer:DetachMarkerFromCarboniteDock(self)
		end
	else
		self._carbonite_detach_elapsed = 0
	end

	local dist,x,y = Astrolabe:GetDistanceToIcon(self)

	if not dist or IsInInstance() then self.icon:Hide() self.arrow:Hide() return end

	self.lastdist=self.dist
	self.dist = dist
	if waypoint.OnUpdate then
		waypoint:OnUpdate()
		if self.waypoint ~= waypoint then
			self.icon:Hide()
			self.arrow:Hide()
			return
		end
	end

	if waypoint.hidden or waypoint.hideminimap then
		self.icon:Hide()
		self.arrow:Hide()
		return
	end

	if Pointer:IsWaypointSuppressedOnMinimap(waypoint) then
		self.icon:Hide()
		self.arrow:Hide()
		return
	end

	local edge = Astrolabe:IsIconOnEdge(self)

	if edge then
		self.icon:Hide()
		self.arrow:Show()

		local angle = Astrolabe:GetDirectionToIcon(self)
		angle = angle + 2.356194  -- rad(135)

		if GetCVar("rotateMinimap") == "1" then
			angle = angle - GetPlayerFacing()
		end

		local sin,cos = math.sin(angle)*0.71, math.cos(angle) * 0.71
		self.arrow:SetTexCoord(0.5-sin, 0.5+cos, 0.5+cos, 0.5+sin, 0.5-cos, 0.5-sin, 0.5+sin, 0.5-cos)
	else
		self.icon:Show()
		self.arrow:Hide()
	end

	-- handle tooltip distance updates
	if self.lastdist~=self.dist and self.hastooltip then
		ZGV.Pointer.MinimapButton_OnEnter(self)
	end

end

function Pointer.MinimapButton_OnClick(self,button)
	if button=="RightButton" then
		if ZGV.Pointer.ArrowFrame.waypoint==self.waypoint then ZGV.Pointer:HideArrow() end
		if self.waypoint.type=="manual" then ZGV.Pointer:RemoveWaypoint(self.waypoint) end
		ZGV:SetWaypoint()
	else
		ZGV.Pointer:ShowArrow(self.waypoint)
	end
end

function Pointer.MinimapButton_OnEvent(self,event,...)
	-- temporarily unused
	ZGV:Print("MINIMAP ONEVENT "..event)
	if not self.waypoint then self:Hide() return end
	
	if event == "PLAYER_ENTERING_WORLD" then
		local way = self.waypoint

		if way then
			way:UpdateMiniMapIcon()
		end
	end
end

function Pointer.WorldMapButton_OnEvent(self,event,...)
	local way = self.waypoint
	
	--ZGV:Print("WORLDMAP ONEVENT "..event)
	if event == "WORLD_MAP_UPDATE" then
		--[[
		local show=true
		if not way.showinallzones then
			local c,z = GetCurrentMapContinentAndZone()
			if way.c~=c or way.z~=z then show=false end
		end

		if way and way.OnEvent then way:OnEvent(event,...) end
		if not way or way.hidden then self:Hide() return end
		
		local x,y = Astrolabe:PlaceIconOnWorldMap(ZGV.Pointer.OverlayFrame, self, self.waypoint.c, self.waypoint.z, self.waypoint.x, self.waypoint.y)
		if (x and y and (0 < x and x <= 1) and (0 < y and y <= 1)) then
			self:Show()
		else
			self:Hide()
		end

		self.icon:ClearAllPoints()
		self.icon:SetAllPoints()
		--]]

		--[[
		if GetCurrentMapZone()==0 then
			self:SetWidth(10)
			self:SetHeight(10)
		else
		end
		--]]

		--[[
		self:SetWidth(25)
		self:SetHeight(25)
		--]]

	elseif event == "PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" then
		if way then way:UpdateMiniMapIcon() end
	end
end

local instancemaps = {
	["Deadmines"] = {
		map="deadmines"
	},
	["Sethekk Halls"] = {
		map="sethekkhalls"
	},
	["Mana-Tombs"] = {
		map="manatombs",
		rooms={
			["Ravaged Crypt"]	= {x=459/1000,y=214/667},
			["Crescent Hall"]	= {x=581/1000,y=421/667},
			["Hall of Twilight"]	= {x=381/1000,y=444/667},
		}
	},
}
if not ZGV_DEV then instancemaps={} end

-- DUNGEON MAPS

local dungeons = {
	[1] = {
		['Blackfathom Deeps']={
			l1=21,l2=24,type='D',
			floors={
				{
					map='blackfathomdeeps',
					rooms={
					}
				}
			}
		},
		['Dire Maul']={
			l1=55,l2=65,type='D',floors={
			{map='diremaul',rooms={}} }},
		['Maraudon']={
			l1=45,l2=48,type='D',floors={{map='maraudon',rooms={}}} },
		['Ragefire Chasm']={
			l1=15,l2=16,type='D',floors={{map='ragefirechasm',rooms={}}} },
		['Razorfen Downs']={
			l1=34,l2=37,type='D',floors={{map='razorfendowns',rooms={}}} },
		['Razorfen Kraul']={
			l1=24,l2=27,type='D',floors={{map='razorfenkraul',rooms={}}} },
		['Wailing Caverns']={
			l1=17,l2=20,type='D',floors={{map='wailingcaverns',rooms={}}} },
		['Zul\'Farrak']={
			l1=43,l2=46,type='D',floors={{map='zulfarrak',rooms={}}} },
		['Ahn\'Qiraj']={
			l1=60,l2=63,type='R',floors={{map='ahnqiraj',rooms={}}} },
		['Ruins of Ahn\'Qiraj']={
			l1=60,l2=63,type='R',floors={{map='ruinsofahnqiraj',rooms={}}} },
		['Onyxia\'s Lair']={
			l1=80,l2=83,type='R',floors={{map='onyxiaslair',rooms={}}} },
	},
	[2] = {
		['Blackrock Depths']={
			l1=53,l2=56,type='D',floors={{map='blackrockdepths',rooms={}}} },
		['Blackrock Spire']={
			l1=57,l2=63,type='D',floors={{map='blackrockspire',rooms={}}} },
		['Gnomeregan']={
			l1=25,l2=28,type='D',floors={{map='gnomeregan',rooms={}}} },
		['Scarlet Monastery']={
			l1=32,l2=35,type='D',floors={{map='scarletmonastery',rooms={}}} },
		['Scholomance']={
			l1=55,l2=65,type='D',floors={{map='scholomance',rooms={}}} },
		['Shadowfang Keep']={
			l1=18,l2=21,type='D',floors={{map='shadowfangkeep',rooms={}}} },
		['Stratholme']={
			l1=55,l2=65,type='D',floors={{map='stratholme',rooms={}}} },
		['Sunken Temple']={
			l1=55,l2=65,type='D',floors={{map='sunkentemple',rooms={}}} },
		['The Deadmines']={
			l1=17,l2=20,type='D',floors={{map='deadmines',rooms={}}} },
		['The Stockade']={
			l1=22,l2=25,type='D',floors={{map='stockade',rooms={}}} },
		['Uldaman']={
			l1=37,l2=40,type='D',floors={{map='uldaman',rooms={}}} },
		['Blackwing Lair']={
			l1=60,l2=63,type='R',floors={{map='blackwinglair',rooms={}}} },
		['Molten Core']={
			l1=60,l2=63,type='R',floors={{map='moltencore',rooms={}}} },
		['Zul\'Gurub']={
			l1=57,l2=63,type='R',floors={{map='zulgurub',rooms={}}} },
		['Zul\'Aman']={
			l1=70,l2=73,type='R',floors={{map='zulaman',rooms={}}} },
	},
	[3] = {
		['Auchindoun: Auchenai Crypts']={
			l1=65,l2=67,type='D',floors={{map='auchenaicrypts',rooms={}}} },
		['Auchindoun: Mana-Tombs']={
			l1=64,l2=66,type='D',floors={{map='manatombs',rooms={}}} },
		['Auchindoun: Sethekk Halls']={
			l1=67,l2=68,type='D',floors={{map='sethekkhalls',rooms={}}} },
		['Auchindoun: Shadow Labyrinth']={
			l1=67,l2=75,type='D',floors={{map='shadowlabyrinth',rooms={}}} },
		['Caverns of Time: Old Hillsbrad Foothills']={
			l1=66,l2=68,type='D',floors={{map='oldhillsbrad',rooms={}}} },
		['Caverns of Time: The Black Morass']={
			l1=68,l2=75,type='D',floors={{map='blackmorass',rooms={}}} },
		['Coilfang Reservoir: The Slave Pens']={
			l1=62,l2=64,type='D',floors={{map='slavepens',rooms={}}} },
		['Coilfang Reservoir: The Steamvault']={
			l1=67,l2=75,type='D',floors={{map='steamvault',rooms={}}} },
		['Coilfang Reservoir: The Underbog']={
			l1=63,l2=65,type='D',floors={{map='underbog',rooms={}}} },
		['Hellfire Citadel: Hellfire Ramparts']={
			l1=59,l2=62,type='D',floors={{map='hellfireramparts',rooms={}}} },
		['Hellfire Citadel: The Blood Furnace']={
			l1=61,l2=63,type='D',floors={{map='bloodfurnace',rooms={}}} },
		['Hellfire Citadel: The Shattered Halls']={
			l1=67,l2=75,type='D',floors={{map='shatteredhalls',rooms={}}} },
		['Magisters\' Terrace']={
			l1=68,l2=75,type='D',floors={{map='magistersterrace',rooms={}}} },
		['The Eye: The Arcatraz']={
			l1=68,l2=75,type='D',floors={{map='arcatraz',rooms={}}} },
		['The Eye: The Botanica']={
			l1=67,l2=75,type='D',floors={{map='botanica',rooms={}}} },
		['The Eye: The Mechanar']={
			l1=67,l2=75,type='D',floors={{map='mechanar',rooms={}}} },

		['Black Temple']={
			l1=70,l2=73,type='R',floors={{map='blacktemple',rooms={}}} },
		['Coilfang Reservoir: Serpentshrine Cavern']={
			l1=70,l2=73,type='R',floors={{map='serpentshrinecavern',rooms={}}} },
		['Hellfire Citadel: Magtheridon\'s Lair']={
			l1=70,l2=73,type='R',floors={{map='magtheridonslair',rooms={}}} },
		['Karazhan']={
			l1=70,l2=73,type='R',floors={{map='karazhan',rooms={}}} },
		['Sunwell Plateau']={
			l1=70,l2=73,type='R',floors={{map='sunwellplateau',rooms={}}} },
		['Tempest Keep: Tempest Keep']={
			l1=70,l2=73,type='R',floors={{map='tempestkeep',rooms={}}} },
 	},
	[4] = {
		['Ahn\'kahet: The Old Kingdom']={ l1=73,l2=75,type='D',builtin=true},
		['Azjol-Nerub']={ l1=72,l2=74,type='D',builtin=true},
		['The Culling of Stratholme']={ l1=79,l2=80,type='D',builtin=true},
		['Trial of the Champion']={ l1=79,l2=80,type='D',builtin=true},
		['Trial of the Crusader']={ l1=80,l2=83,type='R',builtin=true},
		['Drak\'Tharon Keep']={ l1=74,l2=76,type='D',builtin=true},
		['Gundrak']={ l1=76,l2=78,type='D',builtin=true},
		['Icecrown Citadel: Halls of Reflection']={ l1=79,l2=80,type='D',builtin=true},
		['Icecrown Citadel: Pit of Saron']={ l1=79,l2=80,type='D',builtin=true},
		['Icecrown Citadel: The Forge of Souls']={ l1=79,l2=80,type='D',builtin=true},
		['The Nexus']={ l1=71,l2=73,type='D',builtin=true},
		['The Oculus']={ l1=79,l2=80,type='D',builtin=true},
		['The Violet Hold']={ l1=75,l2=77,type='D',builtin=true},
		['Ulduar: Halls of Lightning']={ l1=79,l2=80,type='D',builtin=true},
		['Ulduar: Halls of Stone']={ l1=77,l2=79,type='D',builtin=true},
		['Utgarde Keep: Utgarde Keep']={ l1=69,l2=72,type='D',builtin=true},
		['Utgarde Keep: Utgarde Pinnacle']={ l1=79,l2=80,type='D',builtin=true},
		['Icecrown Citadel']={ l1=80,l2=83,type='R',builtin=true},
		['Naxxramas']={ l1=80,l2=83,type='R',builtin=true},
		['The Nexus: The Eye of Eternity']={ l1=80,l2=83,type='R',builtin=true},
		['Ulduar']={ l1=80,l2=83,type='R',builtin=true},
		['Vault of Archavon']={ l1=80,l2=83,type='R',builtin=true},
		['Wyrmrest Temple: The Obsidian Sanctum']={ l1=80,l2=83,type='R',builtin=true},
		['Wyrmrest Temple: The Ruby Sanctum']={ l1=80,l2=83,type='R',builtin=true}
	},
}

function Pointer:QueueGuideWaypointZoneRefresh()
	if self.zoneWaypointRefreshPending or not ZGV or not ZGV.CurrentGuide or not ZGV.CurrentStep
		or not ZGV.ScheduleTimer or UnitIsDeadOrGhost("player") then return end
	local waypoint = self.ArrowFrame and self.ArrowFrame.waypoint
	if not waypoint or waypoint.type=="manual" or waypoint.type=="corpse"
		or not (waypoint.goal or waypoint.travelDestZone) then return end
	self.zoneWaypointRefreshPending = true
	ZGV:ScheduleTimer(function()
		self.zoneWaypointRefreshPending = nil
		local active = self.ArrowFrame and self.ArrowFrame.waypoint
		if ZGV.CurrentGuide and ZGV.CurrentStep and not UnitIsDeadOrGhost("player")
			and active and active.type~="manual" and active.type~="corpse"
			and (active.goal or active.travelDestZone) then
			ZGV:SetWaypoint()
		end
	end, 0.2)
end

function Pointer.Overlay_OnEvent(self,event,...)
	if event == "WORLD_MAP_UPDATE" then
		if not WorldMapFrame:IsVisible() then
			return

		elseif IsInInstance() and GetPlayerMapPosition("player")==0 then
			--magic!
			local inst = instancemaps[GetZoneText()]
			if inst then
				ZGV.Pointer.OverlayFrame.texture:SetTexture(ZGV.DIR .. "\\Maps\\" ..inst.map)
				ZGV.Pointer.OverlayFrame.texture:Show()
				ZGV.Pointer.OverlayFrame:EnableMouse(true)

				local room = inst.rooms and inst.rooms[GetMinimapZoneText()]
				if room then
					--ZGV:Print("room")
					self.youarehere:SetPoint("CENTER",self,"TOPLEFT",room.x*self:GetWidth(),-room.y*self:GetHeight())
					self.youarehere:Show()
				else
					self.youarehere:Hide()
				end

				WorldMapFrameTitle:SetText(GetZoneText())
				WorldMapFrameAreaLabel:SetAlpha(0)
			end

			for way,w in pairs(ZGV.Pointer.waypoints) do
				way:Hide()
			end

		else
			--magic!
			-- hide instance overlay
			ZGV.Pointer.OverlayFrame.texture:Hide()
			ZGV.Pointer.OverlayFrame:EnableMouse(false)
			WorldMapFrameAreaLabel:SetAlpha(1)

			--ZGV:Print("showing...")
			local c,z = GetCurrentMapContinentAndZone()
			local count=0
			for way,w in pairs(ZGV.Pointer.waypoints) do
				way:UpdateWorldMapIcon(c,z)
				if way.worldmapFrame:IsShown() and way.OnEvent then way:OnEvent(event,...) end
			end
		end
	elseif event=="PLAYER_DEAD" or event=="PLAYER_ALIVE" or event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" then
		ZGV:Debug(event.." (dead?)")
		if UnitIsDeadOrGhost("player") and select(2, IsInInstance()) ~= "pvp" and not IsActiveBattlefieldArena() then
			ZGV:Debug("Player dead!")
			local internalWaypointer = ZGV.WaypointFunctions and ZGV.WaypointFunctions.internal
			if ZGV.ConnectedWaypointer and ZGV.ConnectedWaypointer ~= internalWaypointer and ZGV.ConnectedWaypointer.setwaypoint then
				ZGV.ConnectedWaypointer.setwaypoint(ZGV,false)
			end
			-- corpse arrow
			ZGV.Pointer:SetCorpseArrow()
		else
			ZGV.Pointer.corpsearrow = nil
			local n=ZGV.Pointer:ClearWaypoints("corpse")
			if n>0 then ZGV:SetWaypoint() end
			if event=="ZONE_CHANGED_NEW_AREA" and n==0 then
				ZGV.Pointer:QueueGuideWaypointZoneRefresh()
			end
		end

		--[[
		for way,w in pairs(ZGV.Pointer.waypoints) do
			way:UpdateMinimapIcon()
		end
		--]]

	elseif event=="PLAYER_UNGHOST" then
		ZGV:Debug("Player unghosted!")
		ZGV.Pointer:ClearWaypoints("corpse")
		ZGV.Pointer.corpsearrow = nil
		ZGV:SetWaypoint()
	end
end
------------------------------------------- ARROW -----------------


--[[
function Pointer.ArrowFrame_OnEvent(self,event,...)
	if event=="WORLD_MAP_UPDATE" then
		ZGV.Pointer:UpdateWaypoints()
	end
end
--]]



local oldangle = 0


local arrowctrl_elapsed=0
local corpse_retry_elapsed=0

function Pointer:UpdateCorpseArrowPriority(elapsed)
	local _,instanceType = IsInInstance()
	local shouldShow = UnitIsDeadOrGhost("player")
		and instanceType ~= "pvp"
		and not IsActiveBattlefieldArena()
	if not shouldShow then
		corpse_retry_elapsed = 0
		return
	end

	local corpse = self.corpsearrow
	local validCorpse = type(corpse)=="table" and self.waypoints[corpse]
	if validCorpse and self.ArrowFrame and self.ArrowFrame.waypoint==corpse then
		corpse_retry_elapsed = 0
		return corpse
	end

	corpse_retry_elapsed = corpse_retry_elapsed + (elapsed or 0)
	if corpse_retry_elapsed < 0.5 then return end
	corpse_retry_elapsed = 0
	return self:SetCorpseArrow()
end

function Pointer:GetArrowRefreshRate()
	local profile = ZGV and ZGV.db and ZGV.db.profile
	return (profile and profile.arrow_refresh_rate) or 20
end

function Pointer:GetArrowRefreshInterval()
	local rate = self:GetArrowRefreshRate()
	if rate == 0 then return 0 end
	if rate == 60 then return 1/60 end
	if rate == 30 then return 1/30 end
	if rate == 10 then return 0.1 end
	return 0.05
end

function Pointer:ResetArrowRefreshThrottle()
	arrowctrl_elapsed = 0
	if self.ArrowFrame then
		self.ArrowFrame._labelElapsed = nil
		self.ArrowFrame._lastLabelWaypoint = nil
		self.ArrowFrame._lastTitleText = nil
		self.ArrowFrame._lastDescText = nil
	end
end

function Pointer.ArrowFrameControl_OnUpdate(self,elapsed)
	Pointer:UpdateCorpseArrowPriority(elapsed)
	local interval = Pointer:GetArrowRefreshInterval()
	if interval <= 0 then
		Pointer.ArrowFrame_OnUpdate(Pointer.ArrowFrame,elapsed)
		return
	end
	arrowctrl_elapsed = arrowctrl_elapsed + elapsed
	if arrowctrl_elapsed >= interval then
		Pointer.ArrowFrame_OnUpdate(Pointer.ArrowFrame,arrowctrl_elapsed)
		arrowctrl_elapsed = 0
	end
end

-- And we have an onupdating frame even if hidden. Yay!

local title,disttxt,etatxt,etaval

local speeds={}
local stoptime=0
local avgspeed=0

local eta_elapsed=0
local etadisp_elapsed=0

local lastbeeptime=GetTime()
local lastturntime=lastbeeptime
local laststoptime=lastbeeptime
local lastmovetime=lastbeeptime

local function IsWorldMapVisible()
	return WorldMapFrame and WorldMapFrame.IsVisible and WorldMapFrame:IsVisible()
end

local function GetLocalWaypointMetrics(waypoint)
	if not waypoint then return nil end
	local px, py = GetPlayerMapPosition("player")
	if (not px or not py or (px==0 and py==0)) and SetMapToCurrentZone and not IsWorldMapVisible() then
		SetMapToCurrentZone()
		px, py = GetPlayerMapPosition("player")
	end
	if not px or not py or (px==0 and py==0) then return nil end
	local dx = (waypoint.x or 0) - px
	local dy = (waypoint.y or 0) - py
	local dist = math.sqrt(dx*dx + dy*dy) * 10000
	local atan2 = math.atan2 or math.atan
	local angle = atan2(dx, -dy)
	if angle and angle > 0 then
		angle = 6.283185307179586 - angle
	elseif angle then
		angle = -angle
	end
	return dist, dx, dy, angle
end

function Pointer.ArrowFrame_OnUpdate(self,elapsed)

	--[[
	arrow_throttle = arrow_throttle + elapsed
	if arrow_throttle < 0.05 then return end
	elapsed = arrow_throttle
	arrow_throttle = 0
	--]]

	if not self.waypoint then self:Hide() return end
	if profile and profile.arrowshow==false then self:Hide() return end
	if profile.hidearrowwithguide and self.waypoint.type=="way" and not ZGV.Frame:IsVisible() then self:Hide() return end
	if self.waypoint.type=="route" and self.waypoint.travelDestZone and GetRealZoneText()==self.waypoint.travelDestZone then
		ZGV.Pointer:RemoveWaypoint(self.waypoint)
		ZGV:SetWaypoint()
		return
	end
	--if GetCurrentMapContinentAndZone()~=self.waypoint.c then end

	if IsInInstance() then self:Hide() return end

	local dist,x,y
	local cc,cz = GetCurrentMapContinentAndZone()

	local localAngle
	if self.waypoint.localmap then
		dist,x,y,localAngle = GetLocalWaypointMetrics(self.waypoint)
	elseif self.waypoint.c~=cc then
		dist,x,y = 9999999,0,1000
	else
		dist,x,y = Astrolabe:GetDistanceToIcon(self.waypoint.minimapFrame)
	end

	if not dist then dist,x,y = 9999999,0,1000 end

	-- okay, we're live. 3, 2, 1, action!

	self:Show()
	Pointer:RefreshArrowStyle()
	if self._lastLabelWaypoint ~= self.waypoint then
		self._lastLabelWaypoint = self.waypoint
		self._labelElapsed = 999
		self._lastTitleText = nil
		self._lastDescText = nil
	end

	local msin,mcos,mabs=math.sin,math.cos,math.abs

	local playerangle = GetPlayerFacing()
	local angle=0

	local arriveDist = self.waypoint.localmap and (((self.waypoint.goal and self.waypoint.goal.dist) or 0.2) * 100) or 10.0
	if dist <= arriveDist then
		self.arrow:Hide()
		self.gem:Hide()
		self.gemhl:Hide()
		--self.eta:Hide()
		--self.dist:Hide()

		if not self.heretime then self.heretime=0 end
		self.heretime = self.heretime + elapsed
		if self.heretime>1 and self.waypoint.clearonarrival then
			ZGV.Pointer:RemoveWaypoint(self.waypoint)
			ZGV:SetWaypoint()
			return
		end

		self.here:Show()
		self.here.zoomy:Play()
		--self.back.turny:Play()
		self.back:SetTexCoord(0,0,0,1,1,0,1,1)

		--[[
			oldangle = oldangle + elapsed * 3
			while oldangle>6.28319 do oldangle = oldangle - 6.28319 end
			local sin,cos = msin(oldangle + 2.356194)*0.71, mcos(oldangle + 2.356194)*0.71
			self.back:SetTexCoord(0.5-sin, 0.5+cos, 0.5+cos, 0.5+sin, 0.5-cos, 0.5-sin, 0.5+sin, 0.5-cos)
			--]]

			--[[
			count = count + 1
			if count >= 55 then
				count = 0
			end

			cell = count
			local column = cell % 9
			local row = floor(cell / 9)

			local xstart = (column * 53) / 512
			local ystart = (row * 70) / 512
			local xend = ((column + 1) * 53) / 512
			local yend = ((row + 1) * 70) / 512
			arrow:SetTexCoord(xstart,xend,ystart,yend)
		--]]
	else
		self.here:Hide()
		self.back.turny:Stop()
		self.here.zoomy:Stop()
		self.heretime=0

		self.arrow:Show()
		self.gem:Show()
		if not self._retail_style then self.gemhl:Show() end
		self.title:Show()
		--self.eta:Show()
		--self.dist:Show()


		------------- angle
		angle = self.waypoint.localmap and localAngle or Astrolabe:GetDirectionToIcon(self.waypoint.minimapFrame)
		if not angle or dist>9999998 then
			angle=3.1415
		else
			--local player = profile.arrowcam and cam_yaw - (is_moving and GetPlayerFacing() or 0) or GetPlayerFacing()
			angle = angle - (profile.arrowcam and cam_yaw or playerangle)
		end

		------------ color
		local grad = ZGV.GetArrowColorGradient and ZGV:GetArrowColorGradient() or nil
		local ar,ag,ab = unpack((grad and grad.bad) or DEFAULT_ARROW_BAD)
		local br,bg,bb = unpack((grad and grad.mid) or DEFAULT_ARROW_MID)
		local cr,cg,cb = unpack((grad and grad.good) or DEFAULT_ARROW_GOOD)

		local perc

		while angle<0 do angle=angle+6.28319 end
		local colorByDirection
		if profile.arrowcolormode=="direction" then
			colorByDirection = true
		elseif profile.arrowcolormode=="distance" then
			colorByDirection = false
		else
			-- Backward compatibility for older profiles.
			colorByDirection = profile.arrowcolordir
		end
		if colorByDirection then
			perc = mabs(1-angle*0.3183)  -- 1/pi
		else
			if not initialdist then initialdist=dist end
			if initialdist>500 then initialdist=500 end
			if initialdist<100 then initialdist=100 end
			perc=1-(dist/initialdist)
			if perc<0 then perc=0 end
		end
		local r,g,b = ZGV.gradient3(perc, ar,ag,ab, br,bg,bb, cr,cg,cb, 0.8)
		self.gem:SetVertexColor(r,g,b)

		--angle = angle + 2.356194  -- rad(135)

		if profile.arrowsmooth then
			local dif = angle-oldangle
			if dif>0.001 or dif<0.001 then
				while dif>3.14159 do dif=dif-6.28319 end
				while dif<-3.14159 do dif=dif+6.28319 end

				angle = angle-dif/(1+elapsed*10)

				--local newdif = newangle-oldangle
				--while newdif>3.14159 do newdif=newdif-6.28319 end
				--while newdif<-3.14159 do newdif=newdif+6.28319 end

				--if newdif*dif>0 then  -- no jittering
				--	angle=newangle
				while angle>6.28319 do angle=angle-6.28319 end
				while angle<0 do angle=angle+6.28319 end
				--end
			end
			oldangle=angle
		end

	
		if self._retail_style then
			local deg = math.floor((angle * 57.295779513082) + 0.5) % 360
			local coords = (self._arrow_coords or RETAIL_REMASTER_ARROW_DEG_COORDS)[deg]
			local x1,x2,y1,y2 = coords[1],coords[2],coords[3],coords[4]
			self.arrow:SetTexCoord(x1,x2,y1,y2)
			self.gem:SetTexCoord(x1,x2,y1,y2)
			self.gemhl:Hide()
			if profile.arrowpulse == false then
				self.gem:SetAlpha(0.57)
			else
				self.gem:SetAlpha(0.45 + (msin(GetTime() * 4) + 1) * 0.12)
			end
		else
			local sin,cos = msin(angle + 2.356194)*0.85, mcos(angle + 2.356194)*0.85
			self.arrow:SetTexCoord(0.5-sin, 0.5+cos, 0.5+cos, 0.5+sin, 0.5-cos, 0.5-sin, 0.5+sin, 0.5-cos)
			self.gem:SetTexCoord(0.5-sin, 0.5+cos, 0.5+cos, 0.5+sin, 0.5-cos, 0.5-sin, 0.5+sin, 0.5-cos)
			self.gemhl:SetTexCoord(0.5-sin, 0.5+cos, 0.5+cos, 0.5+sin, 0.5-cos, 0.5-sin, 0.5+sin, 0.5-cos)
			self.gem:SetAlpha(1)
		end


		------------- background

		if not self._retail_style and self._back_spin ~= false then
			local wheelangle = angle*16
			local sin,cos = msin(wheelangle + 2.356194)*0.71, mcos(wheelangle + 2.356194)*0.71
			self.back:SetTexCoord(0.5-sin, 0.5+cos, 0.5+cos, 0.5+sin, 0.5-cos, 0.5-sin, 0.5+sin, 0.5-cos)
		end

		--[[
		local cell

		local perc = math.abs((math.pi - math.abs(angle)) / math.pi)

		local gr,gg,gb = unpack(TomTom.db.profile.arrow.goodcolor)
		local mr,mg,mb = unpack(TomTom.db.profile.arrow.middlecolor)
		local br,bg,bb = unpack(TomTom.db.profile.arrow.badcolor)
		local r,g,b = ColorGradient(perc, br, bg, bb, mr, mg, mb, gr, gg, gb)		
		arrow:SetVertexColor(r,g,b)

		cell = floor(angle / twopi * 108 + 0.5) % 108
		local column = cell % 9
		local row = floor(cell / 9)

		local xstart = (column * 56) / 512
		local ystart = (row * 42) / 512
		local xend = ((column + 1) * 56) / 512
		local yend = ((row + 1) * 42) / 512
		arrow:SetTexCoord(xstart,xend,ystart,yend)
		--]]
	end

	-- labels

	if self.waypoint.t then
		title=self.waypoint.t
	else
		title=nil
	end

	--ZGV:Debug(("dist %.2f  chg %.2f  speed %.2f  ela %.2f"):format(dist,last_distance-dist,speed,eta_elapsed))
	
	local limit,minlimit=30,5

	eta_elapsed = eta_elapsed + elapsed
	if eta_elapsed >= 0.2 then

		speed = (last_distance-dist) / eta_elapsed

		if last_distance == 0 then speed = 0 end

		if last_distance==dist then stoptime=stoptime+eta_elapsed else stoptime=0 end

		--speed=tonumber(("%.2f"):format(speed))
		--ZGV:Print(("dist %.2f  chg %.2f  speed %.2f  thr %.2f"):format(dist,last_distance-dist,speed,eta_elapsed))


		--ZGV:Debug(stoptime)

		if speed>=0 and stoptime<2 then
			table.insert(speeds,1,speed)
			if #speeds>limit then table.remove(speeds) end
		else
			--if stoptime>=10 then
			speed=0
			wipe(speeds)
			--end
		end

		-- Speed meter. Perhaps one day.
		--[[
		profile.arrowshowspeed = true
		if profile.arrowshowspeed then
			local spd
			if profile.arrowmeters then
				spd=("%.02f km/h"):format(speed) --*3.6
			else
				spd=("%.02f mph"):format(speed) --*2.0454
			end
			self.eta:SetText(spd)
		end
		--]]
		--ZGV:Print(eta_elapsed)
		
		--ZGV:Print(("elapsed %.2f  mov %.2f  speed %.2f  thr %.2f"):format(elapsed,last_distance-dist,speed,eta_elapsed))

		--ZGV:Debug(("%d stops, %.2f straight"):format(stoptime,t-lastturntime))
		if ZGV.db.profile.audiocues and IsFlying() then
			local t=GetTime()
			if lastplayerangle~=playerangle then lastturntime=t end
			if last_distance==dist then laststoptime=t else lastmovetime=t end
			if t-lastmovetime<=1 and t-laststoptime>3 and t-lastturntime>5 then
				-- if flying, basically.
				-- and beelining for the last 3 seconds.

				-- ZGV:Debug(("will cue; dist=%d initial=%d lastbeep=%d"):format(dist,initialdist,GetTime()-lastbeeptime))
				if dist<=100 and not cuedinged then
					PlaySoundFile("Sound\\Doodad\\BoatDockedWarning.wav")
					-- lastwayding=self.waypoint  -- DO NOT COMPARE WAYPOINTS. They come from a POOL and are REUSED!
					cuedinged=true
					--ZGV:Debug("dinging")
				else
					--ZGV:Debug("not dinging, dist="..dist..", lastway="..(lastwayding and lastwayding.t or "nil"))
				end
				--ZGV:Debug("cuedinged "..tostring(cuedinged))

				-- warning beeps
				if self.gem:IsVisible()  then
					local perc = mabs(1-angle*0.3183)  -- 1/pi
					if perc<=0.9 then
						if t-lastbeeptime>2 then
							PlaySoundFile( [[Sound\Item\Weapons\Ethereal\Ethereal2H3.wav]] )

							UIFrameFlash(self.gem,0.2,0.2,0.2, true,0,0)
							lastbeeptime=t
						end
					end
				end
			end
			lastplayerangle=playerangle
		end



		last_distance = dist
		eta_elapsed = 0
	end

	--ZGV:Print(table.concat(speeds,"  "))

	etadisp_elapsed = etadisp_elapsed + elapsed
	if etadisp_elapsed >= 0.9 then

		--ZGV:Debug("eta: #speeds="..#speeds)
		if #speeds>=minlimit then
			local avg=speed
			for i=2,#speeds do avg=avg+speeds[i] end
			avg=avg/#speeds
			if avg>0 then
				local eta = math.abs(dist / avg)
				if eta<7200 and eta>0 then
					etaval = eta
				else
					etaval = nil
				end
			else
				etaval = nil
			end
		else
			etaval = nil
		end
		etadisp_elapsed = 0
	end

	-- spew it out.
	local textRefresh = (profile and tonumber(profile.arrow_text_refresh_rate)) or 1.0
	if textRefresh < 0 then textRefresh = 0 end
	self._labelElapsed = (self._labelElapsed or 0) + elapsed
	if textRefresh > 0 and self._labelElapsed < textRefresh then return end
	self._labelElapsed = 0

	disttxt = Pointer:GetDistTxt(dist, self.waypoint)
	etatxt = Pointer:GetETATxt(etaval)
	-- Options to hide the waypoint text and/or the distance/time line under the arrow.
	local hideTitle = profile and profile.arrowshowtitle == false
	if profile and profile.arrowshowdistance == false then disttxt, etatxt = nil, nil end
	local visibleTitle = not hideTitle and title or nil
	if self._retail_style then
		local showTitle = (not hideTitle) and RemasterFormatTitle(title,self.waypoint) or nil
		local desc = ""
		local distcolor = "|cffffff00"
		if type(dist)=="number" then
			local perc = math.max(0,1-(dist/math.min(math.max(100,initialdist or 0),500)))
			local dgrad = ZGV.GetDistanceColorGradient and ZGV:GetDistanceColorGradient() or nil
			local bad = (dgrad and dgrad.bad) or DEFAULT_DIST_BAD
			local mid = (dgrad and dgrad.mid) or DEFAULT_DIST_MID
			local good = (dgrad and dgrad.good) or DEFAULT_DIST_GOOD
			local r,g,b = ZGV.gradient3(perc, bad[1],bad[2],bad[3], mid[1],mid[2],mid[3], good[1],good[2],good[3], 0.7)
			distcolor = ("|cff%02x%02x%02x"):format(r*255,g*255,b*255)
		end
		if disttxt then desc = desc .. distcolor .. disttxt .. "|r" end
		if etatxt and etatxt ~= "" then desc = desc .. etatxt end
		showTitle = showTitle or ""
		if self._lastTitleText ~= showTitle then
			self.title:SetText(showTitle)
			self._lastTitleText = showTitle
		end
		if self.desc then
			if self._lastDescText ~= desc then
				self.desc:SetText(desc)
				self._lastDescText = desc
			end
		else
			local combined = (showTitle ~= "" and (showTitle.."\n") or "") .. desc
			if self._lastTitleText ~= combined then
				self.title:SetText(combined)
				self._lastTitleText = combined
			end
		end
	else
		local legacyDistHex = "ffcc00"
		if type(dist)=="number" then
			local perc = math.max(0,1-(dist/math.min(math.max(100,initialdist or 0),500)))
			local dgrad = ZGV.GetDistanceColorGradient and ZGV:GetDistanceColorGradient() or nil
			local bad = (dgrad and dgrad.bad) or DEFAULT_DIST_BAD
			local mid = (dgrad and dgrad.mid) or DEFAULT_DIST_MID
			local good = (dgrad and dgrad.good) or DEFAULT_DIST_GOOD
			local r,g,b = ZGV.gradient3(perc, bad[1],bad[2],bad[3], mid[1],mid[2],mid[3], good[1],good[2],good[3], 0.7)
			legacyDistHex = ("%02x%02x%02x"):format(r*255,g*255,b*255)
		end
		local legacyTitle = visibleTitle and ("|cffffffff"..visibleTitle.."|r") or ""
		local legacyDesc = (disttxt and ("|cff"..legacyDistHex..disttxt.."|r") or "") .. (etatxt or "")
		if self._lastTitleText ~= legacyTitle then
			self.title:SetText(legacyTitle)
			self._lastTitleText = legacyTitle
		end
		if self.desc then
			if self._lastDescText ~= legacyDesc then
				self.desc:SetText(legacyDesc)
				self._lastDescText = legacyDesc
			end
		elseif legacyDesc~="" then
			-- Legacy fallback if desc fontstring is unavailable in a custom skin.
			local combined = (legacyTitle ~= "" and (legacyTitle.."\n") or "") .. legacyDesc
			if self._lastTitleText ~= combined then
				self.title:SetText(combined)
				self._lastTitleText = combined
			end
		end
	end

end

function Pointer.ArrowFrame_OnShow(frame)
	Pointer:RefreshArrowStyle()
	lastturntime=GetTime()
end

local leftbutdown
local rightbutdown
local old_c,old_z
local zonechangecount=0
function Pointer.Overlay_OnUpdate(frame,but,...)
	local c,z = GetCurrentMapContinentAndZone()
	
	-- zone change behaviour is out
	
	--[[
	local zonechanged
	if c~=old_c or z~=old_z then zonechangecount=1 end
	old_c,old_z=c,z
	if zonechangecount>0 then
		if not IsMouseButtonDown("LeftButton") then leftbutdown=false end
		if not IsMouseButtonDown("RightButton") then rightbutdown=false end
		zonechangecount=zonechangecount-1
		return
	end
	--]]

	if IsMouseButtonDown("LeftButton") and IsShiftKeyDown() then
		leftbutdown=true
	else
		if leftbutdown then
			leftbutdown=nil
			-- left click

			-- these are processed AFTER click procs. Necessary to IGNORE (not DELAY) clicks.
			local foc,foundWF=GetMouseFocus(),nil
			while foc do if foc==WorldMapButton then foundWF=true end foc=foc:GetParent() end
			if not foundWF then return end
			
			local mapframe = frame:GetParent()

			local x,y=GetCursorPosition()
			--ZGV:Print(x.." "..y)
			x=(x-(frame:GetLeft()*frame:GetEffectiveScale()))/(frame:GetWidth()*frame:GetEffectiveScale())
			y=(y-(frame:GetBottom()*frame:GetEffectiveScale()))/(frame:GetHeight()*frame:GetEffectiveScale())
			y=1-y
			--ZGV:Print(x.." "..y)
			if (x>0 and x<1 and y>0 and y<1) then
				ZGV.Pointer:ClearWaypoints("manual")
				ZGV.Pointer:SetWaypoint(nil,nil,x*100,y*100,{title=WorldMapFrameAreaLabel:GetText(),type="manual",clearonarrival=true,overworld=true,onminimap="always"})
			end
		end
	end
end

function Pointer:SetCorpseArrow()

	if type(self.corpsearrow)=="table" and self.waypoints[self.corpsearrow] then
		self:ShowArrow(self.corpsearrow)
		return self.corpsearrow
	end
	self.corpsearrow = nil
	if not UnitIsDeadOrGhost("player") then ZGV:Debug("Pointer.SetCorpseArrow: not dead!") return end
	if not self.ready or not self.OverlayFrame or not self.ArrowFrame then
		ZGV:Debug("Pointer.SetCorpseArrow: pointer UI not ready yet")
		return
	end

	local x=0
	local y=0

	-- Login/reload can retain the selected guide's map while the player is already dead.
	-- Refresh hidden map context before asking the client for corpse coordinates.
	if SetMapToCurrentZone and not IsWorldMapVisible() then SetMapToCurrentZone() end
	local mc,mz=GetCurrentMapContinent(),GetCurrentMapZone()
	-- some magic here...
	local c,z=0,0

	ZGV:Debug("SetCorpseArrow, mc/mz="..mc.."/"..mz)

	x,y = GetCorpseMapPosition()
	if x>0 and y>0 and mc>0 and mz>0 then
		c=mc
		z=mz
	else
		-- Different zone, or the client has not initialized the current zone yet.
		-- A dead-on-login client can return continent-level corpse coordinates
		-- while GetCurrentMapZone() is still 0, so resolve the actual zone before
		-- trying to create a waypoint.
		ZGV:Debug("SetCorpseArrow, seeking corpse")

		for i=1,select("#",GetMapContinents()) do
			SetMapZoom(i)
			x,y = GetCorpseMapPosition()

			ZGV:Debug("SetCorpseArrow, corpse on c="..tostring(i).."? "..x..":"..y)

			if x>0 and y>0 then c=i break end
		end

		ZGV:Debug("SetCorpseArrow, corpse on cont "..tostring(c))

		if c>0 then
			for oz=1,select("#",GetMapZones(c)) do
				SetMapZoom(c,oz)
				x,y = GetCorpseMapPosition()

				ZGV:Debug("SetCorpseArrow, corpse on z="..tostring(z).."? "..x..":"..y)
				if x>0 and y>0 then z=oz break end
			end
		end

		--[[
		if not c then
			-- failed! set a flag
			self.corpsewait=true
		end
		--]]
		SetMapZoom(mc,mz)
	end

	if x>0 and y>0 and c>0 and z>0 then
		self:ClearWaypoints("corpse")
		local corpseTitle
		if profile and profile.corpsejokes then
			corpseTitle = L["pointer_corpselabel"..math.random(5)]
		else
			corpseTitle = _G.CORPSE or L["pointer_corpselabel"] or "Your Corpse"
		end
		self.corpsearrow = self:SetWaypoint(c,z,x,y,{title=corpseTitle,type="corpse"})
	end
	return self.corpsearrow
end

-- ===== ANT TRAIL SYSTEM =====
-- Draws animated dot trails between route/path waypoints on the minimap and world map.

do
	local ANT_SPACING = 0.012 -- spacing in zone-fraction units (0-1 scale)
	local ANT_SIZE_MINI = 18
	local ANT_SIZE_WORLD = 18
	local ANT_ALPHA = 0.56
	local ANT_MOVE_SPEED = 0.25 -- phase cycles per second
	local ANT_COLOR = {1.00, 0.78, 0.12, 1}
	local ANT_ACTIVE_COLOR = {1.00, 0.90, 0.30, 1}
	local ANT_TEXTURE = "Interface\\AddOns\\ZygorGuidesViewerRM\\Skins\\minimaparrow-ant.tga"
	local ANT_MAX = 300

	-- Travel mode colors for LibRover multi-hop paths
	local ANT_MODE_COLORS = {
		walk     = {1.0, 1.0, 1.0, 1},       -- white
		fly      = {0.6, 0.8, 1.0, 1},       -- light blue
		taxi     = {0.2, 1.0, 0.2, 1},       -- green
		ship     = {0.3, 0.5, 1.0, 1},       -- blue
		zeppelin = {0.3, 0.5, 1.0, 1},       -- blue
		portal   = {0.7, 0.3, 1.0, 1},       -- purple
		teleport = {0.7, 0.3, 1.0, 1},       -- purple
		hearth   = {1.0, 0.8, 0.2, 1},       -- gold
	}

	local antFrames = {} -- pool of ant minimap frames
	local antWorldFrames = {} -- pool of ant world map frames
	local antActiveCount = 0
	local antPoints = {} -- computed interpolated positions {c,z,x,y}

	local function GetOrCreateAntFrame(index)
		if not antFrames[index] then
			local f = CreateFrame("Frame", nil, GetMinimapMarkerParent())
			f:SetSize(ANT_SIZE_MINI, ANT_SIZE_MINI)
			f:SetFrameStrata("HIGH")
			f:SetFrameLevel(Minimap:GetFrameLevel() + 5)
			f.icon = f:CreateTexture(nil, "OVERLAY")
			f.icon:SetAllPoints()
			f.icon:SetTexture(ANT_TEXTURE)
			f.icon:SetVertexColor(1,1,1,1)
			f.icon:SetAlpha(ANT_ALPHA)
			f.icon:SetBlendMode("BLEND")
			f:Hide()
			f.isZygorAnt = true
			antFrames[index] = f
		end
		if not antWorldFrames[index] then
			local wf = CreateFrame("Frame", nil, ZGV.Pointer.OverlayFrame or WorldMapButton or WorldMapFrame)
			wf:SetSize(ANT_SIZE_WORLD, ANT_SIZE_WORLD)
			wf:SetFrameLevel(WorldMapFrame:GetFrameLevel() + 5)
			wf.icon = wf:CreateTexture(nil, "OVERLAY")
			wf.icon:SetAllPoints()
			wf.icon:SetTexture(ANT_TEXTURE)
			wf.icon:SetVertexColor(1,1,1,1)
			wf.icon:SetAlpha(ANT_ALPHA)
			wf.icon:SetBlendMode("BLEND")
			wf:Hide()
			antWorldFrames[index] = wf
		end
		return antFrames[index], antWorldFrames[index]
	end

	local function HideAllAnts()
		for i = 1, antActiveCount do
			if antFrames[i] then
				Astrolabe:RemoveIconFromMinimap(antFrames[i])
				antFrames[i]:Hide()
			end
			if antWorldFrames[i] then
				antWorldFrames[i]:Hide()
			end
		end
		antActiveCount = 0
		wipe(antPoints)
	end

	-- segmentModes: optional table mapping segment index -> mode string for coloring
	local function InterpolateRouteAnts(waypoints, loop, phase, segmentModes)
		wipe(antPoints)
		if not waypoints or #waypoints < 2 then return end
		local densityPct = (ZGV and ZGV.db and ZGV.db.profile and ZGV.db.profile.routeantdensity) or 100
		if densityPct < 1 then densityPct = 1 end
		local spacing = ANT_SPACING * (100 / densityPct)
		if spacing < 0.001 then spacing = 0.001 end

		local count = 0
		local nw = #waypoints
		local segments = loop and nw or (nw - 1)

		for i = 1, segments do
			local w1 = waypoints[i]
			local w2 = waypoints[(i % nw) + 1]
			if not w1 or not w2 or not w1.c or not w1.z or not w1.x or not w1.y then break end
			if not w2.c or not w2.z or not w2.x or not w2.y then break end
			if w1.c ~= w2.c or w1.z ~= w2.z then break end -- skip cross-zone segments

			local dx = w2.x - w1.x
			local dy = w2.y - w1.y
			local dist = math.sqrt(dx * dx + dy * dy)
			if dist < 0.001 then dist = 0.001 end

			local nAnts = math.floor(dist / spacing)
			if nAnts < 1 then nAnts = 1 end
			if nAnts > 40 then nAnts = 40 end

			local mode = segmentModes and segmentModes[i]

			-- phase offsets the starting position within each segment for marching effect
			local stepT = 1 / nAnts
			for j = 0, nAnts - 1 do
				if count >= ANT_MAX then return end
				local t = (j + phase) * stepT
				if t >= 1 then t = t - 1 end
				count = count + 1
				antPoints[count] = {
					c = w1.c,
					z = w1.z,
					x = w1.x + t * dx,
					y = w1.y + t * dy,
					mode = mode,
					segment = i,
				}
			end
		end
	end

	function Pointer:UpdateAnts()
		if not self.ready then return end

		-- Gather route waypoints from the current step
		local step = ZGV.CurrentStep
		if not step or not step.goals then
			HideAllAnts()
			return
		end

		-- Collect route-group goto goals
		local routeWaypoints = {}
		local isLoop = step._pathopts and step._pathopts.loop
		local activeRouteIndex
		local routeGoalCount = 0
		for _, goal in ipairs(step.goals) do
			if goal.routegroup and goal.x and goal.y then
				routeGoalCount = routeGoalCount + 1
				local gmap = goal.map or step.map
				local c, z
				if gmap then
					c, z = ZGV:GetMapZoneNumbers(gmap)
				end
				if c and z and c > 0 then
					tinsert(routeWaypoints, {c = c, z = z, x = goal.x / 100, y = goal.y / 100})
					if not activeRouteIndex then
						local complete, possible = goal:IsComplete()
						if not complete and possible then
							activeRouteIndex = routeGoalCount
						end
					end
				end
			end
		end

		-- Also check for LibRover multi-hop path
		local lrPath = ZGV.GetLibRoverPath and ZGV:GetLibRoverPath()
		local hasLibRoverPath = lrPath and #lrPath >= 2
		local libRoverWaypoints = {}
		local libRoverSegmentModes = {} -- mode string per segment index

		if hasLibRoverPath then
			for i, wp in ipairs(lrPath) do
				local mapID = wp.m or wp.map
				local x, y = wp.x, wp.y
				if mapID and x and y then
					local c, z
					if ZGV.MapCoords and ZGV.MapCoords.GetAstrolabeCoords then
						c, z = ZGV.MapCoords:GetAstrolabeCoords(mapID)
					end
					if not c and wp.mapname then
						c, z = ZGV:GetMapZoneNumbers(wp.mapname)
					end
					if c and c > 0 then
						tinsert(libRoverWaypoints, {c = c, z = z or 0, x = x, y = y})
						-- Store the travel mode for this segment
						local mode = (wp.type == "taxi" and "taxi")
							or (wp.type == "portal" and "portal")
							or (wp.type == "portalauto" and "portal")
							or (wp.type == "ship" and "ship")
							or (wp.type == "zeppelin" and "zeppelin")
							or (wp.type == "hearth" and "hearth")
							or (wp.type == "teleport" and "teleport")
							or (wp.mode == "fly" and "fly")
							or "walk"
						libRoverSegmentModes[#libRoverWaypoints] = mode
					end
				end
			end
		end

		-- Use LibRover path if available and has more waypoints, otherwise use route goals
		local useLibRover = #libRoverWaypoints >= 2

		if #routeWaypoints < 2 and not useLibRover then
			HideAllAnts()
			return
		end

		-- Compute ant positions with animated phase offset
		local phase = (GetTime() * ANT_MOVE_SPEED) % 1
		if useLibRover then
			InterpolateRouteAnts(libRoverWaypoints, false, phase, libRoverSegmentModes)
		else
			InterpolateRouteAnts(routeWaypoints, isLoop, phase)
		end

		-- On the minimap, keep only the local segment around the active route point:
		-- previous -> current and current -> next. The world map can still show the full loop.
		local minimapMode = (ZGV and ZGV.db and ZGV.db.profile and ZGV.db.profile.routeantminimapmode) or "local"
		local minimapSegments
		local activeSegmentIndex
		if not useLibRover and activeRouteIndex and #routeWaypoints >= 2 then
			minimapSegments = {}
			if minimapMode == "local" then
				local nw = #routeWaypoints
				local prevIndex = activeRouteIndex - 1
				local nextIndex = activeRouteIndex
				if isLoop then
					if prevIndex < 1 then prevIndex = nw end
				else
					if prevIndex < 1 then prevIndex = nil end
					if nextIndex >= nw then nextIndex = nil end
				end
				if prevIndex then minimapSegments[prevIndex] = true end
				if nextIndex then minimapSegments[nextIndex] = true end
				activeSegmentIndex = nextIndex or prevIndex
			elseif minimapMode == "all" then
				minimapSegments = nil
				activeSegmentIndex = activeRouteIndex
			elseif minimapMode == "none" then
				minimapSegments = false
			end
		elseif minimapMode == "none" then
			minimapSegments = false
		end

		-- Place ant frames
		local lc, lz = GetCurrentMapContinentAndZone()
		for i = 1, #antPoints do
			local pt = antPoints[i]
			local mf, wf = GetOrCreateAntFrame(i)

			-- Apply travel mode color if available, otherwise default orange
			local color = (pt.mode and ANT_MODE_COLORS[pt.mode]) or ANT_COLOR
			local isActiveSegment = activeSegmentIndex and pt.segment == activeSegmentIndex
			mf.icon:SetTexture(ANT_TEXTURE)
			wf.icon:SetTexture(ANT_TEXTURE)
			if pt.mode then
				mf.icon:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
				wf.icon:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
			elseif isActiveSegment then
				mf.icon:SetVertexColor(ANT_ACTIVE_COLOR[1], ANT_ACTIVE_COLOR[2], ANT_ACTIVE_COLOR[3], ANT_ACTIVE_COLOR[4])
				wf.icon:SetVertexColor(ANT_ACTIVE_COLOR[1], ANT_ACTIVE_COLOR[2], ANT_ACTIVE_COLOR[3], ANT_ACTIVE_COLOR[4])
			else
				mf.icon:SetVertexColor(ANT_COLOR[1], ANT_COLOR[2], ANT_COLOR[3], ANT_COLOR[4])
				wf.icon:SetVertexColor(ANT_COLOR[1], ANT_COLOR[2], ANT_COLOR[3], ANT_COLOR[4])
			end
			mf.icon:SetAlpha(isActiveSegment and 0.68 or ANT_ALPHA)
			wf.icon:SetAlpha(isActiveSegment and 0.62 or ANT_ALPHA)

			-- Minimap: place via Astrolabe
			if pt.c == lc and pt.z == lz and minimapSegments ~= false and (not minimapSegments or minimapSegments[pt.segment]) then
				Astrolabe:PlaceIconOnMinimap(mf, pt.c, pt.z, pt.x, pt.y)
				mf:Show()
			else
				Astrolabe:RemoveIconFromMinimap(mf)
				mf:Hide()
			end

			-- World map: place if overlay is showing
			if ZGV.Pointer.OverlayFrame and ZGV.Pointer.OverlayFrame:IsShown() then
				local wx, wy = Astrolabe:PlaceIconOnWorldMap(ZGV.Pointer.OverlayFrame, wf, pt.c, pt.z, pt.x, pt.y)
				if wx and wy and wx >= 0 and wx <= 1 and wy >= 0 and wy <= 1 then
					wf:Show()
				else
					wf:Hide()
				end
			else
				wf:Hide()
			end
		end

		-- Hide excess ants from previous frame
		for i = #antPoints + 1, antActiveCount do
			if antFrames[i] then
				Astrolabe:RemoveIconFromMinimap(antFrames[i])
				antFrames[i]:Hide()
			end
			if antWorldFrames[i] then
				antWorldFrames[i]:Hide()
			end
		end
		antActiveCount = #antPoints
	end

	function Pointer:ClearAnts()
		HideAllAnts()
	end

	-- Hook into the existing update loop
	local antUpdateFrame = CreateFrame("Frame")
	local antElapsed = 0
	antUpdateFrame:SetScript("OnUpdate", function(self, elapsed)
		antElapsed = antElapsed + elapsed
		if antElapsed < 0.15 then return end -- ~7 FPS for ants
		antElapsed = 0
		if ZGV.Pointer and ZGV.Pointer.ready then
			ZGV.Pointer:UpdateAnts()
		end
	end)
end
-- ===== END ANT TRAIL SYSTEM =====
