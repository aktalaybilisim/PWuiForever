-- A scenario for sim.lua: the minimap button. Paste it in, put the addon's names in place of MyAddon and MYADDON, and
-- isOpen() in place of what says that the window is open.
local cursor = { 0, 0 }
Minimap.GetCenter = function() return 500, 500 end
Minimap.GetEffectiveScale = function() return 1 end
GetCursorPosition = function() return cursor[1], cursor[2] end
math.atan2 = math.atan2 or math.atan -- the game's Lua 5.1 has it
do
	local b, db = MyAddonMinimapButton, MyAddonDB
	expect(b and b:GetParent() == Minimap and b:IsShown(), "there is a button at the minimap")
	b._OnClick(b, "LeftButton")
	expect(isOpen(), "a click opens the window")
	b._OnClick(b, "LeftButton")
	expect(not isOpen(), "and closes it")
	local tip, old = {}, GameTooltip
	GameTooltip = setmetatable({ AddLine = function(_, s) tip[#tip + 1] = s end }, { __index = function() return function() end end })
	b._OnEnter(b)
	GameTooltip = old
	expect(table.concat(tip, "\n"):find("Shift + left click: hide this button", 1, true) ~= nil, "its tooltip says how to hide it")
	cursor[1], cursor[2] = 500, 900
	b._OnDragStart(b); b._OnUpdate(b); b._OnDragStop(b)
	local _, _, _, x, y = b:GetPoint()
	expect(math.abs(db.minimapAngle - 90) < 0.01 and math.abs(x) < 0.01 and y > 50 and b._OnUpdate == nil, "dragged, it stays there")
	local isShift = IsShiftKeyDown
	IsShiftKeyDown = function() return true end
	b._OnClick(b, "LeftButton")
	IsShiftKeyDown = isShift
	expect(not b:IsShown() and not isOpen() and db.minimap == false, "Shift + left click hides it and opens nothing")
	SlashCmdList.MYADDON("minimap")
	expect(b:IsShown() and db.minimap == true, "the slash command brings it back")
end
