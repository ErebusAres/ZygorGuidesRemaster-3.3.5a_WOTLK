local root = (arg and arg[1]) or "."
local viewer = { startups = {} }
ZygorGuidesViewer = viewer
tinsert = table.insert
hooksecurefunc = function() end
assert(loadfile(root.."/TargetPreview.lua"))()

local step = { goals = {} }
viewer.CurrentStep = step
local specs = {}
function viewer:GetCurrentStepActionSpecs() return specs end

local function add(action, target)
	local goal = { action = action, parentStep = step, num = #step.goals + 1 }
	function goal:IsComplete() return self.done end
	step.goals[goal.num] = goal
	if target then
		specs[#specs + 1] = { kind = "kill", target = target, signature = target, goal = goal }
	end
	return goal
end

add("from", "Webwood Lurker")
local silk = add("get")
add("from", "Nightsaber")
local fang = add("get")
local hide = add("collect")
local kill = add("kill", "Timberling")

assert(viewer:TargetPreview_GetCurrentSubject() == specs[1])
silk.done = true
assert(viewer:TargetPreview_GetCurrentSubject() == specs[2], "advance past the completed silk objective")
viewer.targetPreviewSelectedSignature = specs[1].signature
assert(viewer:TargetPreview_GetCurrentSubject() == specs[1], "respect selection")
viewer.targetPreviewHoveredSignature = specs[3].signature
assert(viewer:TargetPreview_GetCurrentSubject() == specs[3], "hover takes priority")
viewer.targetPreviewHoveredSignature, viewer.targetPreviewSelectedSignature = nil, nil

fang.done = true
assert(viewer:TargetPreview_GetCurrentSubject() == specs[2], "the hide is still needed")
function hide:IsVisible() return false end
assert(viewer:TargetPreview_GetCurrentSubject() == specs[3], "hidden objectives do not block progress")
hide.IsVisible, hide.done = nil, true
assert(viewer:TargetPreview_GetCurrentSubject() == specs[3], "the next kill has its own target")
kill.done = true
assert(viewer:TargetPreview_GetCurrentSubject() == specs[1], "fall back to the first target when all done")
add("from", "Untracked source")
assert(viewer:TargetPreview_GetCurrentSubject() == specs[4], "a source without objectives has unknown progress")
print("PASS: target preview follows unfinished objectives")

-- Multiple adjacent sources can drop the same quest item (e.g. quest 899).
step.goals, specs = {}, {}
add("from", "Bristleback Thornweaver")
add("from", "Bristleback Water Seeker")
local tusks = add("get")
add("from", "Sunscale Scytheclaw")
add("collect")
assert(viewer:TargetPreview_GetCurrentSubject() == specs[1])
tusks.done = true
assert(viewer:TargetPreview_GetCurrentSubject() == specs[3], "advance past every source of a completed drop")
print("PASS: consecutive loot sources share progress")
