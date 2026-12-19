local root = (arg and arg[1]) or "."

local function read(path)
	local file = assert(io.open(root.."/"..path, "rb"))
	local text = file:read("*a")
	file:close()
	return text
end

local function loadlocal(source, signature, parameters, label)
	local body = assert(source:match("local function "..signature.."(.-)\n\tend"), "missing "..label)
	local loader = loadstring or load
	return assert(loader("return function"..parameters..body.."\nend", label))()
end

local main = read("ZygorGuidesViewer.lua")
local safename = loadlocal(main, "AB_SafeName%(name%)", "(name)", "AB_SafeName")
local buildtargetmacro = loadlocal(main, "AB_BuildTargetMacro%(name, marker%)", "(name, marker)", "AB_BuildTargetMacro")

local quoted = '"Little" Logok'
assert(safename(quoted) == quoted, "literal quotes in NPC names must be preserved")
assert(safename("|cffffffffQuoted|r\r\nName") == "Quoted  Name", "unsafe formatting must still be removed")

local macro = buildtargetmacro(safename(quoted))
assert(macro:find('/targetexact "Little" Logok', 1, true), "exact-target macro must retain NPC quotes")
assert(macro:find('/target [noexists] "Little" Logok', 1, true), "fallback target macro must retain NPC quotes")

print("PASS: action target macros preserve literal quotes in NPC names")

local actions = assert(main:match("(local ACTION_BAR_MAX_BUTTONS .-)\n\tfunction me:ShowActionButtonTooltip"))
local viewer = { DIR = "" }
local loader = loadstring or load
assert(loader("local me, ZGV = ...; local AB_SetInlineVisualShown\n"..actions, "action buttons"))(viewer, viewer)

local bear = { action = "kill", target = "Rabid Thistle Bear", questid = 2138, objnum = 1 }
local moonstalker = { action = "from", mobs = { { name = "Moonstalker" } } }
local step = { goals = { bear, moonstalker, { action = "get", target = "Moonstalker Fang" } } }
bear.parentStep, bear.num = step, 1
local spec = viewer:GetGoalActionSpec(bear)
assert(spec.target == bear.target, "the bear kill must not target the source of the fangs")
assert(spec.macrotext:find("/targetexact Rabid Thistle Bear", 1, true))
assert(viewer:GetGoalActionSpec(moonstalker).target == "Moonstalker")

local guide = read("Guides/Leveling/ZygorGuidesAlliance.lua")
local bearId = assert(guide:match("kill 20 Rabid Thistle Bear##(%d+)|q 2138/1"))
function viewer:GetTranslatedNPC(id)
	assert(id == 2164)
	return "Ours enrage"
end
bear.actiontarget, bear.target, bear.targetid = bear.target, "Rabid Thistle Bear slain", tonumber(bearId)
assert(viewer:GetGoalActionSpec(bear).target == "Ours enrage", "use the localized NPC, not objective text or an unrelated source")
bear.actiontarget, bear.targetid = nil, nil

local group = { action = "kill", target = "Icecrown Scourge", num = 2 }
local sources = { action = "from", mobs = { { name = "Vrykul Necrolord" }, { name = "Frostbrood Whelp" } } }
group.parentStep = { goals = { sources, group } }
assert(viewer:GetGoalActionSpec(group).targetaliases[2] == "Frostbrood Whelp", "keep preceding source lists")

bear.target, bear.actionselectable = "quest mobs", false
assert(viewer:GetGoalActionSpec(bear).target == "Moonstalker", "generic kills still need a source")
print("PASS: named kills keep their target next to a loot source")

-- The independent secure overlay must not remain clickable when Minimal hides icons.
local combat = false
InCombatLockdown = function() return combat end
local button = {actionSpec=spec, previewSubject=spec, Hide=function() end,
	ClearAllPoints=function() end, SetAttribute=function() end}
local overlay = {buttons={button}, shown=true}
function overlay:Hide() self.shown=false end
function overlay:IsShown() return self.shown end
viewer.InlineSecureOverlayRoot = overlay
function viewer:InlineButtonsEnabled() return false end
local update = assert(main:match("(if self:InlineButtonsEnabled%(%) and not nonsecure_only then.-)self.inlineRenderedStepNum ="))
local regen = assert(main:match("function me:PLAYER_REGEN_ENABLED%(%).-self:ActionButtons_Refresh%(true%)%s+end%s+(.-)if self.hiddenincombat then"))
local refresh = assert(loader("local self=...\n"..update))
local resume = assert(loader("local self=...\n"..regen))
combat = true
refresh(viewer)
assert(overlay.shown and button.actionSpec, "never modify protected overlays in combat")
combat = false
resume(viewer)
assert(not overlay.shown and not button.actionSpec and not button.previewSubject, "clear disabled overlays after combat")
overlay.shown = true
refresh(viewer)
assert(not overlay.shown, "clear disabled overlays immediately out of combat")
print("PASS: hidden goal icons do not leave clickable overlays")
