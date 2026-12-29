local _, ns = ...

-- The windows of a loot roll (need, greed, pass). Edit Mode's box "Loot" is the window of a corpse only: these are stacked
-- by the game over the bars, and it has no box for them. They get one of ours there, with magnets and Reset Position. Until
-- it is dragged somewhere they stay where the game has them.
--
-- The game lays out everything that stands over the bars in one go, protected things among them, and reads its own notes on
-- these windows as it does. So nothing is noted on them here: after each time it is done their holder is hung on our box.
local W, H = 277, 100 -- one of the windows, with the room the game gives it

local lem, box
local home = { point = "BOTTOMLEFT", x = 0, y = 0 } -- where the game has them: Reset Position goes there
local games                                          -- the point it gave their holder last
local moved = false                                  -- does the holder hang on our box

local function place()
	local layout = ns.db and lem:GetActiveLayoutName()
	return layout and ns.db.rollPlaces[layout] or nil
end

local function put()
	local at = place() or home
	box:ClearAllPoints()
	box:SetPoint(at.point, UIParent, at.point, at.x, at.y)
end

-- In the upper half of the screen the next one comes under the first, not over it: they stay on the screen, and none
-- moves away under the mouse.
local function high()
	local _, y = box:GetCenter()
	return y ~= nil and y > UIParent:GetHeight() / 2
end

local function arrange()
	local holder = GroupLootContainer
	if not holder:IsShown() then
		moved = false
		return
	end
	local at = place()
	if not at and not moved then return end
	if InCombatLockdown() and holder:IsProtected() then return end
	local down = at ~= nil and high()
	local side = down and "TOP" or "BOTTOM"
	holder:ClearAllPoints()
	if at then
		holder:SetPoint(side, box, side, 0, 0)
	elseif games then
		holder:SetPoint(unpack(games, 1, 5))
	end
	moved = at ~= nil
	local step = holder.reservedSize or H
	for i, f in pairs(holder.rollFrames or {}) do
		f:ClearAllPoints()
		f:SetPoint("CENTER", holder, side, 0, (down and -1 or 1) * step * (i - 0.5))
	end
end

-- Where the game would have them now, for Reset Position. What stands over the bars has a size only while something is there.
local function measure()
	local row = GetBottomManagedFrameContainer()
	local x, y = row:GetCenter(), row:GetBottom()
	local k = row:GetEffectiveScale() / UIParent:GetEffectiveScale()
	if ns.secret(x) or ns.secret(y) then x, y = nil, nil end
	home.x = (x and x * k or UIParent:GetWidth() / 2) - W / 2
	home.y = y and y * k or 250
end

local function lay()
	put()
	box:SetShown(lem:IsInEditMode())
	arrange()
end

local function dropped(_, layout, point, x, y)
	layout = layout or lem:GetActiveLayoutName()
	if not layout then return end
	local left, bottom = box:GetLeft(), box:GetBottom()
	local back = left and bottom and math.abs(left - home.x) < 0.5 and math.abs(bottom - home.y) < 0.5
	ns.db.rollPlaces[layout] = not back and { point = point, x = x, y = y } or nil
	arrange()
end

-- What comes here: a window as the game draws it, without an item.
local function example()
	local back = box:CreateTexture(nil, "BACKGROUND")
	back:SetTexture("Interface\\LootFrame\\LootToast")
	back:SetTexCoord(0.28222656, 0.55273438, 0.30859375, 0.57031250)
	back:SetSize(277, 67)
	back:SetPoint("CENTER")
	ns.Skin.dark(back, "hud")
	for i, file in ipairs({ "Dice", "Coin", "Pass" }) do -- need, greed, pass
		local mark = box:CreateTexture(nil, "ARTWORK")
		mark:SetTexture("Interface\\Buttons\\UI-GroupLoot-" .. file .. "-Up")
		mark:SetSize(26, 26)
		mark:SetPoint("CENTER", box, "CENTER", 26 + i * 28, 0)
	end
end

local function setup()
	local mode = ns.EditMode
	if not (mode and mode.ready) or type(GroupLootContainer) ~= "table" or type(GetBottomManagedFrameContainer) ~= "function" then return end
	local row = GetBottomManagedFrameContainer()
	if type(row) ~= "table" or type(row.Layout) ~= "function" then return end
	lem = ns.LibEditMode
	box = CreateFrame("Frame", "PWuiForeverLootRollBox", UIParent)
	box:SetSize(W, H)
	box:SetFrameStrata("MEDIUM")
	box:SetClampedToScreen(true)
	if box.SetDontSavePosition then box:SetDontSavePosition(true) end
	box:Hide()
	example()
	measure()
	lem:AddFrame(box, dropped, home, "PWui · " .. ns.T(ns.L("Ganimet zarları", "Loot rolls")))
	if ns.Snap then pcall(ns.Snap.attach, lem, box) end
	lem:RegisterCallback("enter", function()
		measure()
		lay()
	end)
	lem:RegisterCallback("exit", lay)
	lem:RegisterCallback("layout", lay)
	mode.kept("rollPlaces", lay)

	local told
	hooksecurefunc(row, "Layout", function()
		if not ns.db then return end
		local point = { GroupLootContainer:GetPoint(1) }
		if point[1] and point[2] ~= box then games = point end
		local ok, err = pcall(arrange)
		if not ok and not told then
			told = true
			ns.Print("Error (LootRolls): " .. tostring(err))
		end
	end)
end

ns.module("LootRolls", {
	setup = setup,
	apply = function()
		if box then lay() end
	end,
})
