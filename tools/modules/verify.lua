-- Lua 5.1/5.4 offline smoke test. Measures retained data, NOT client RAM.
local src=(arg[1] or "ZygorGuidesViewerRM").."/"
local packageRoot="candidate/AddOns/"
local base="ZygorGuidesViewerRM"
local function dir(id) return packageRoot..base..(id and "_"..id or "").."/" end
local function read(path)
	local f=assert(io.open(path,"rb"))
	local text=f:read("*a"):gsub("\r\n","\n"):gsub("^\239\187\191","")
	f:close()
	return text
end
local function run(path) return assert((loadstring or load)(read(path),"@"..path))() end
local function snippet(file,pattern)
	return assert(read(src..file):match(pattern),file)
end
local function noop() end
local blocked,combat,requests,now
SlashCmdList={}
ERR_QUEST_COMPLETE_S="%s completed."
LibStub=noop
function CreateFrame() return {RegisterEvent=noop,UnregisterEvent=noop,SetScript=noop} end
function InCombatLockdown() return combat end
function GetAddOnInfo(name) return name,nil,nil,not blocked[name],true,"DEMAND_LOADED" end
function IsAddOnLoaded() return false end
function GetTime() return now end
function GetQuestLogTitle() end
function UnitClass() return "Warrior","WARRIOR" end
function UnitRace() return "Human","Human" end
function UnitLevel() return 80 end
function GetLocale() return "enUS" end
function UnitFactionGroup() return "Alliance" end
function tinsert(...) return table.insert(...) end
function table.wipe(t) for k in pairs(t) do t[k]=nil end end
local function newViewer()
	local v={Gold={},registeredguides={},registered_groups={},startups={},includes={},IMAGESDIR="images/",
		GuideRealmMatches=function() return true end, DoMutex=function() return false end,
		RegisterGuideSorting=noop,RegisterGuidePlaceholder=noop,GetTranslatedNPC=noop,Debug=noop}
	function v:RegisterInclude(key,text) self.includes[key]=text end
	ZGV,ZygorGuidesViewer=v,v
	local register=snippet("ZygorGuidesViewer.lua","(function me:RegisterGuide%(title,data,extra%).-)\nend")
	local header=snippet("Parser.lua","(function me:ParseHeader%(text%).-)\nend")
	assert((loadstring or load)("local me=...; local function FindGroup() return {guides={}} end\n"..header.."\nend\n"..register.."\nend"))(v)
	return v
end
local function catalog(v,original)
	local root=original and src or dir("Guides")
	local toc=read(dir("Guides")..base.."_Guides.toc")
	for file in toc:gmatch("[^\n]+") do
		if file:match("^Guides\\.*%.lua$") then
			file=file:gsub("\\","/")
			if not (original and file:match("Guide%d%d%.lua$") and not file:match("Guide01%.lua$")) then run(root..file) end
		end
	end
end
function LoadAddOn(name)
	local id=assert(name:match("^"..base.."_(.+)$"))
	assert(not blocked[name] and ZygorRM:Enabled(id),name)
	requests[id]=(requests[id] or 0)+1
	assert(requests[id]==1,"duplicate load "..id)
	if id=="Runtime" then
		local v=newViewer()
		run(dir("Runtime").."QuestTracking.lua")
		ZygorRM:LoadFeatures(v)
	elseif id=="Guides" then catalog(ZGV,false)
	elseif id=="Gear" then run(dir(id).."ItemIndex.lua")
	elseif id:match("^Items%d+$") then run(dir(id).."Items.lua")
	elseif ZygorRM.packs[id] then run(dir(id).."Bodies.lua") end
	run(dir(id).."Loaded.lua")
	return true
end
local function reset()
	ZGV,ZygorGuidesViewer,ZygorRM,ZygorItemDB=nil,nil,nil,nil
	SlashCmdList={}
	blocked,combat,requests,now={},false,{},0
end
local function boot(settings,disabled)
	reset()
	ZygorRMSettings=settings
	if disabled then blocked[base.."_"..disabled]=true end
	run(dir().."Core.lua")
	run(dir().."Packs.lua")
	ZygorRM:Boot()
	assert(not next(ZygorRM.errors),next(ZygorRM.errors))
end
local function off()
	return {Gear=false,Travel=false,Guides=false,Talents=false,Gold=false}
end
local function kb()
	collectgarbage("collect")
	collectgarbage("collect")
	return collectgarbage("count")
end
local function profile(name,settings)
	reset()
	local before=kb()
	boot(settings)
	local retained=kb()-before
	local m=ZygorRM
	local v=ZGV
	local timers=0
	if v then
		v.AddEvent,v.QueryQuests,v.TryToCompleteStep=noop,noop,noop
		v.ScheduleRepeatingTimer=function() timers=timers+1 end
		m:StartNew(v)
		m:StartNew(v)
		assert(timers==(m.loaded.Guides and 2 or 0))
	end
	kb()
	collectgarbage("stop")
	local start=collectgarbage("count")
	for sec=1,120 do
		now=sec
		if timers>0 and sec%2==0 then v:QuestTracking_SafetyPoll() end
	end
	local allocated=collectgarbage("count")-start
	collectgarbage("restart")
	print(("%s: %.1f KiB retained (mock + data), %.2f KiB/120s quest poll allocations, %d catalog entries"):format(name,retained,allocated,v and #v.registeredguides or 0))
	assert(not next(m.bodies))
	if not v then assert(not next(requests)) end
end

profile("master off",{master=false})
profile("core only",off())
for _,id in ipairs({"Gear","Guides","Talents","Gold","Travel"}) do
	local s=off()
	s[id]=true
	profile(id.." only",s)
	assert(requests[id] and requests.Runtime)
	for requested in pairs(requests) do assert(requested==id or requested=="Runtime") end
	boot({},id)
	assert(not requests[id])
end
profile("all enabled",{})
-- Cold catalog vs. eager registrations under the same Lua runtime and faction.
local function compareCatalog(faction)
	UnitFactionGroup=function() return faction end
	boot({})
	local v,m=ZGV,ZygorRM
	assert(not next(m.bodies))
	local before=kb()
	assert(v.registeredguides[1])
	local original=newViewer()
	catalog(original,true)
	local eager=kb()-before
	assert(#original.registeredguides==#v.registeredguides)
	for k,t in pairs(original.includes) do assert(v.includes[k]==t,k) end
	local count=0
	for i,g in ipairs(v.registeredguides) do
		local o=original.registeredguides[i]
		for _,field in ipairs({"title","author","startlevel","endlevel","next","defaultfor","faction","type","lfgid","mapid"}) do
			assert(g[field]==o[field],g.title.." "..field)
		end
		if g.moduleRef then
			count=count+1
			if count==1 then
				combat=true
				assert(not m:Resolve(g) and not next(m.bodies))
				combat=false
				m:AfterCombat()
			end
			assert(m:Resolve(g),g.title)
		end
		assert(g.rawdata==o.rawdata,g.title)
	end
	print(("%s: %d guides, %d resolved byte-for-byte, %.1f KiB additional eager catalog"):format(faction,#v.registeredguides,count,eager))
end
compareCatalog("Alliance")
compareCatalog("Horde")
UnitFactionGroup=function() return "Alliance" end
boot({Dungeons=false})
for _,g in ipairs(ZGV.registeredguides) do assert(not g.moduleRef or g.moduleRef.pack~="Dungeons") end
assert(not ZygorRM:Load("Dungeons"))
boot({})
local function equal(a,b)
	if type(a)~="table" then return a==b end
	if type(b)~="table" then return false end
	for k,x in pairs(a) do if not equal(x,b[k]) then return false end end
	for k in pairs(b) do if a[k]==nil then return false end end
	return true
end
local split=ZygorItemDB
assert(not next(split.items))
ZygorItemDB=nil
local before=kb()
run(src.."ZygorItemDB.lua")
local expected=ZygorItemDB.items
local eager=kb()-before
ZygorItemDB=split
combat=true
assert(not split.items[33425] and not requests.Items8)
combat=false
ZygorRM:AfterCombat()
assert(equal(split.items[33425],expected[33425]))
local count=0
for id,row in pairs(expected) do
	assert(equal(row,split.items[id]),id)
	count=count+1
end
assert(count==25525)
print(("ItemDB: %d exact matches, %.1f KiB retained eager table"):format(count,eager))

-- Startup callbacks appended after enable run once, even on repeated drains.
local calls=0
ZGV.AddEvent,ZGV.QueryQuests,ZGV.ScheduleRepeatingTimer=noop,noop,noop
local m=ZygorRM
m:StartNew(ZGV)
table.insert(ZGV.startups,{"late",function() calls=calls+1 end})
m:StartNew(ZGV)
m:StartNew(ZGV)
assert(calls==1)
local find=snippet("Item-GearFinder.lua","(local function find_dungeon_guide%(ident%).-)\nend")
local lookup=assert((loadstring or load)("local function GF_GetDungeonData() return {id=718} end\n"..find.."\nend\nreturn find_dungeon_guide"))()
local dungeon=assert(lookup(718))
assert(dungeon.moduleRef and dungeon.moduleRef.pack=="Dungeons")
boot({Guides=false})
assert(not lookup(718) and not requests.Dungeons and not requests.Guides)
print("PASS: late startup and dungeon lookup without hidden loads")

-- Saved character data survives a master-off boot and a subsequent re-enable.
local saved={char={guidename="fixture",step=9}}
ZygorGuidesViewerSettings=saved
boot({master=false})
assert(not ZygorRM:Load("Gear") and not next(requests))
boot({})
assert(ZygorGuidesViewerSettings==saved and saved.char.step==9)
local guide=ZGV.registeredguides[1]
assert(guide.moduleRef and ZygorRM:Resolve(guide))
assert(guide.rawdata:find("step",1,true))
local startup=snippet("ZygorGuidesViewer.lua","(function me:OnGuidesLoaded%(%).-)%s*\nend")
assert((loadstring or load)("local me,L=...\n"..startup.."\nend"))(ZGV,{welcome_guides="%d"})
local timerCount,refreshes=0,0
ZGV.Log={Add=noop}
ZGV.db=saved
ZGV.QueryQuests,ZGV.Print,ZGV.UpdateFrame,ZGV.OnFirstQuestLogUpdate=noop,noop,noop,noop
ZGV.ScheduleRepeatingTimer=function() timerCount=timerCount+1 return true end
ZGV.ListMentionedQuests=function() refreshes=refreshes+1 end
ZGV.CacheMentionedFollowups=noop
ZGV:OnGuidesLoaded()
ZGV:OnGuidesLoaded()
assert(timerCount==1 and refreshes==2)
print("PASS: saved state, master switch and single completion timer")

-- Compare actual crafted-source filters before equipment/score checks. Start
-- cold each time: iterating the lazy DB itself would silently miss candidates.
local function crafted(lazy,skill,mine)
	local config=off()
	config.Gear=true
	boot(config)
	local root=lazy and dir("Gear") or src
	if not lazy then ZygorItemDB={items=expected} end
	ZGV.db={profile={gear_crafted_my_professions=mine}}
	ZGV.ItemScore={playerlevel=80,playerclass="PRIEST"}
	run(root.."Data-WOTLK/GearFinderCraftedSources.lua")
	run(root.."Data-WOTLK/GearFinderCraftedExpanded.lua")
	local finder=read(root.."Item-GearFinder.lua")
	local code="local ItemScore,GearFinder=...; local function GF_IsPhaseActive() return true end\n"
		..assert(finder:match("(local function GF_NormalizeProfessionName.-)local function GF_CompactMapKeys"))
		..assert(finder:match("(local CRAFTED_EXPANSION_SETTING.-)local function GF_HasAnySourceEnabled"))
		.."return GF_IsValidCraftedSource,GF_IsValidCraftedItem"
	local sourceOK,itemOK=assert((loadstring or load)(code))(ZGV.ItemScore,
		{CurrentExpansion=2,PlayerProfessionSkills={alchemy=skill},PlayerProfessionSpecializations={}})
	local rows,n={},0
	for _,source in pairs(ZGV.ItemScore.GearFinderCraftedSources) do
		if sourceOK(source) then
			for id,item in pairs(source.items) do
				if itemOK(source,item) then
					rows[id]=ZygorItemDB.items[id] or false
					n=n+1
				end
			end
		end
	end
	assert(not requests.Guides and (not not rows[44322])==(skill>=400))
	return rows,n
end
for _,case in ipairs({{0,false},{450,false},{450,true}}) do
	local orig,n=crafted(false,case[1],case[2])
	local lazy,total=crafted(true,case[1],case[2])
	assert(n>0 and n==total and equal(orig,lazy))
	print(("Crafted parity: %d candidates, Alchemy %d, own only %s"):format(n,case[1],tostring(case[2])))
end

-- Real panel callbacks with a 3.3.5-style 1/nil checked state.
boot({Gear=false})
local widget={RegisterEvent=noop,UnregisterEvent=noop,SetPoint=noop,SetHeight=noop,SetWidth=noop,
	SetBackdrop=noop,SetBackdropColor=noop,Show=noop}
function widget:SetText(s) self.text=s end
function widget:SetScript(k,v) self[k]=v end
function widget:Hide() self.hidden=true end
function widget:SetChecked(v) self.checked=v and 1 or nil end
function widget:GetChecked() return self.checked end
function widget:SetFrameStrata(v) self.layer=v end
function widget:EnableMouse(v) self.mouse=v end
function CreateFrame() return setmetatable({},{__index=widget}) end
widget.CreateFontString=CreateFrame
SlashCmdList.ZYGORRMMODULES()
local panel=ZygorRM.panel
assert(panel.mouse and panel.layer=="FULLSCREEN_DIALOG")
local rows={}
for _,row in ipairs(panel.rows) do rows[row.id]=row end
rows.Gear:SetChecked(true)
rows.Gear:OnClick()
assert(rows.Gear.status.text=="Pending: on" and not ZygorRMSettings.Gear and not requests.Gear)
rows.master:SetChecked(false)
rows.master:OnClick()
assert(rows.master.status.text=="Pending: off" and rows.Dungeons.status.text=="Pending: parent off")
SlashCmdList.ZYGORRMMODULES()
assert(rows.Gear.status.text=="Disabled" and rows.master:GetChecked())
local view=read(dir("Gold").."GoldUI/Goldguide-View.lua")
local init=assert(view:match("function Goldguide:MakeTable_Crafting%(%).-([^\n]*for _,row in pairs.-)\n%s*container.ModeDropdown"))
local setup=assert((loadstring or load)("local container=...\n"..init))
for _,enabled in ipairs({false,true}) do
	boot({Guides=enabled})
	local row=CreateFrame()
	row.loadbutton=CreateFrame()
	row.chore={GenerateGuide=function(self) self.clicked=true end}
	setup({Entries={rows={row}}})
	if enabled then
		assert(not row.loadbutton.hidden)
		row.loadbutton:OnClick()
		assert(row.chore.clicked)
	else
		assert(row.loadbutton.hidden and not row.loadbutton.OnClick and not requests.Guides)
	end
end
print("PASS: staged panel settings and crafting actions")
