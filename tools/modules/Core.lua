-- Core has no Ace dependency. Settings are committed only when a reload is safe.
local M = { loaded={}, errors={}, pending={}, bodies={}, packs={}, features={} }
ZygorRM = M
local prefix = "ZygorGuidesViewerRM"
M.assetRoot=prefix
local ids = {"Guides","Gear","Talents","Gold","Travel"}
local labels = {Guides="Guide Viewer", Gear="Gear Progression / ItemScore / Gear Finder",
	Talents="Talent Builds", Gold="Gold / Auction House", Travel="Travel / Waypoints"}

function M:Enabled(id)
	local config = ZygorRMSettings
	if not config or config.master == false or config[id] == false then return false end
	if self.packs[id] then return config.Guides ~= false end
	if id:match("^Items%d+$") then return config.Gear ~= false end
	return true
end

function M:Available(id)
	if not self:Enabled(id) then return false end
	local name = prefix.."_"..id
	if IsAddOnLoaded(name) then return true end
	local found,_,_,enabled,_,reason = GetAddOnInfo(name)
	return found and enabled and enabled ~= 0 and (not reason or reason=="DEMAND_LOADED")
end

function M:Load(id)
	if not self:Enabled(id) then return false end
	if self.loaded[id] then return true end
	if self.errors[id] then return false end
	if not self:Available(id) then
		self.errors[id]="Missing or disabled"
		return false
	end
	if InCombatLockdown() then
		self.pending[id]=true
		self.frame:RegisterEvent("PLAYER_REGEN_ENABLED")
		return false
	end
	if self.loading == id then return false end
	local previous=self.loading
	self.loading=id
	local ok,loaded,reason=pcall(LoadAddOn,prefix.."_"..id)
	self.loading=previous
	if not ok or not loaded or not self.loaded[id] then
		self.errors[id]=tostring(not ok and loaded or reason or "Incomplete load")
		print("Zygor: "..id.." - "..self.errors[id])
		return false
	end
	if self.started and not self.starting then self:StartNew(ZygorGuidesViewer) end
	return true
end

-- Each addon ends with a receipt, so a failed request cannot count as a load.
function M:Loaded(id)
	self.loaded[id]=true
end

function M:StartNew(viewer)
	if self.starting then return end
	self.starting=true
	self.started = true
	self.cursor = self.cursor or 0
	while self.cursor < #viewer.startups do
		self.cursor = self.cursor + 1
		local entry = viewer.startups[self.cursor]
		local fn = type(entry)=="table" and entry[2] or entry
		if type(fn)=="function" then fn(viewer) end
	end
	self.starting=nil
end

function M:LoadFeatures(viewer)
	for _,id in ipairs({"Travel","Gear","Talents","Gold","Guides"}) do
		if self:Available(id) then self:Load(id) end
	end
	if self.loaded.Travel then
		viewer.LibTaxi=LibStub("LibTaxi-1.0",true)
		viewer.LibRover=_G.LibRover
	end
end

function M:Ref(pack,index,header,retail)
	return {pack=pack,index=index,header=header,retail=retail}
end

function M:Resolve(guide)
	local ref=guide.moduleRef
	if not ref then return true end
	if not self.loaded.Guides or not self:Load(ref.pack) then return false end
	local body=self.bodies[ref.pack] and self.bodies[ref.pack][ref.index]
	if not body then return false end
	guide.rawdata,guide.moduleRef=body,nil
	return true
end

function M:AfterCombat()
	if InCombatLockdown() then return end
	self.frame:UnregisterEvent("PLAYER_REGEN_ENABLED")
	local pending=self.pending
	self.pending={}
	for id in pairs(pending) do self:Load(id) end
	local viewer=ZygorGuidesViewer
	if self.deferredGuide and viewer then
		local args=self.deferredGuide
		self.deferredGuide=nil
		viewer:SetGuide(args[1],args[2],args[3])
	end
	if viewer and viewer.ItemScore and viewer.ItemScore.DelayedRefreshUserData then
		for id in pairs(pending) do
			if id:match("^Items%d+$") then viewer.ItemScore:DelayedRefreshUserData() break end
		end
	end
end

function M:Boot()
	if self.booted then return end
	self.booted=true
	ZygorRMSettings=ZygorRMSettings or {}
	for _,id in ipairs(ids) do
		if self:Available(id) then self:Load("Runtime") break end
	end
end

local frame=CreateFrame("Frame")
M.frame=frame
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent",function(_,event,addon)
	if event=="PLAYER_REGEN_ENABLED" then return M:AfterCombat() end
	if addon==prefix then
		frame:UnregisterEvent("ADDON_LOADED")
		M:Boot()
	end
end)

local function refreshRows()
	local staged={}
	for _,row in ipairs(M.panel.rows) do staged[row.id]=not not row:GetChecked() end
	for _,row in ipairs(M.panel.rows) do
		local id=row.id
		local enabled=M:Enabled(id)
		local parent=staged.master and (not M.packs[id] or staged.Guides)
		local nextEnabled=staged[id] and parent
		local loaded=id=="master" or M.loaded[id]
		local status=not enabled and "Disabled" or M.errors[id] or
			(loaded and "Enabled / loaded" or (M:Available(id) and "Enabled / not loaded" or "Unavailable"))
		if enabled~=nextEnabled or staged[id]~=(ZygorRMSettings[id]~=false) then
			status=nextEnabled and "Pending: on" or (staged[id] and "Pending: parent off" or "Pending: off")
		end
		row.status:SetText(status)
	end
end

local function show()
	if not M.panel then
		local p=CreateFrame("Frame","ZygorRMModulePanel",UIParent)
		M.panel=p
		p:SetFrameStrata("FULLSCREEN_DIALOG")
		p:EnableMouse(true)
		p:SetWidth(490)
		p:SetPoint("CENTER")
		p:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"})
		p:SetBackdropColor(0.04,0.05,0.07,1)
		local close=CreateFrame("Button",nil,p,"UIPanelCloseButton")
		close:SetPoint("TOPRIGHT")
		local title=p:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
		title:SetPoint("TOPLEFT",18,-14)
		title:SetText("Zygor modules  /zgmodules")
		p.rows={}
		local function add(id,label)
			local b=CreateFrame("CheckButton",nil,p,"UICheckButtonTemplate")
			b:SetPoint("TOPLEFT",14,-40-25*#p.rows)
			b.id=id
			b:SetScript("OnClick",refreshRows)
			local text=b:CreateFontString(nil,"OVERLAY","GameFontHighlight")
			text:SetPoint("LEFT",b,"RIGHT",3,0)
			text:SetText(label)
			b.status=b:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
			b.status:SetPoint("RIGHT",b,"LEFT",450,0)
			p.rows[#p.rows+1]=b
		end
		add("master","Enable Zygor")
		for _,id in ipairs(ids) do add(id,labels[id]) end
		for _,id in ipairs(M.packOrder) do add(id,"   Guides: "..M.packs[id]) end
		p:SetHeight(115+25*#p.rows)
		local apply=CreateFrame("Button",nil,p,"UIPanelButtonTemplate")
		apply:SetPoint("BOTTOM",0,17)
		apply:SetWidth(380)
		apply:SetHeight(26)
		apply:SetText("Apply and reload UI to reclaim memory")
		apply:SetScript("OnClick",function()
			if InCombatLockdown() then print("Zygor: wait until combat ends.") return end
			for _,row in ipairs(p.rows) do ZygorRMSettings[row.id]=not not row:GetChecked() end
			ReloadUI()
		end)
	end
	for _,row in ipairs(M.panel.rows) do
		row:SetChecked(ZygorRMSettings[row.id]~=false)
	end
	refreshRows()
	M.panel:Show()
end
SLASH_ZYGORRMMODULES1="/zgmodules"
SLASH_ZYGORRMMODULES2="/zygormodules"
SlashCmdList.ZYGORRMMODULES=show

-- Opt-in samples only. Never collect or profile on a timer.
local previous
SLASH_ZYGORRMMEMORY1="/zgmemory"
SlashCmdList.ZYGORRMMEMORY=function(mode)
	if InCombatLockdown() then print("Zygor: sample outside combat.") return end
	if mode=="gc" then collectgarbage("collect") end
	UpdateAddOnMemoryUsage()
	local total,count=0,0
	for i=1,GetNumAddOns() do
		local name=GetAddOnInfo(i)
		if name and (name==prefix or name:sub(1,#prefix+1)==prefix.."_") then
			total=total+(GetAddOnMemoryUsage(i) or 0)
			if IsAddOnLoaded(i) then count=count+1 end
		end
	end
	local now=GetTime()
	local delta=""
	if previous and now>previous.time and mode~="gc" then
		delta=("; net %.2f KiB/s"):format((total-previous.total)/(now-previous.time))
	end
	print(("Zygor: %d loaded, %.1f KiB total%s"):format(count,total,delta))
	previous={time=now,total=total}
end
