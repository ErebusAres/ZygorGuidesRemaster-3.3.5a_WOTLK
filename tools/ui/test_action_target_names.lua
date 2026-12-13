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

local group = { action = "kill", target = "Icecrown Scourge", num = 2 }
local sources = { action = "from", mobs = { { name = "Vrykul Necrolord" }, { name = "Frostbrood Whelp" } } }
group.parentStep = { goals = { sources, group } }
assert(viewer:GetGoalActionSpec(group).targetaliases[2] == "Frostbrood Whelp", "keep preceding source lists")

bear.target, bear.actionselectable = "quest mobs", false
assert(viewer:GetGoalActionSpec(bear).target == "Moonstalker", "generic kills still need a source")
print("PASS: named kills keep their target next to a loot source")
