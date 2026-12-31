local ADDON, ns = ...

-- The game's bars: the action bars, the bag bar and the micro menu.
--   theme      the buttons' edges, the bars' art, their dividers and the end caps follow the theme
--   ground     the game's picture in the empty boxes of an action bar, a stone background behind the whole bar and the
--              gap between its boxes: settings of each bar's own (db.bars)
--   quest list Questie's list of quests steps aside where it would lie on a bar
--   skins      another frame for the buttons, a gryphon or a wyvern at the ends: all of it art the game has
--   buttons    red as a whole while the target is out of range; macro and key names can be hidden
-- Hiding the bar's art and the end caps, the number of buttons, their size and place are Edit Mode's own settings and
-- stay there.
--
-- Only how the buttons look is touched (colours and alpha of their textures and texts), never their attributes or
-- parents. The one thing that moves them is a gap of the player's own, and that waits for the end of a fight.
local Skin = ns.Skin
local path = Skin.path

local BARS = {
	{ "ActionButton", 12 }, { "MultiBarBottomLeftButton", 12 }, { "MultiBarBottomRightButton", 12 },
	{ "MultiBarLeftButton", 12 }, { "MultiBarRightButton", 12 },
	{ "MultiBar5Button", 12 }, { "MultiBar6Button", 12 }, { "MultiBar7Button", 12 },
	{ "PetActionButton", 10 }, { "StanceButton", 10 }, { "PossessButton", 2 },
	{ "OverrideActionBarButton", 6, plain = true }, -- a vehicle's bar has art of its own: no other frame on its buttons
}
local RED = { 0.9, 0.15, 0.15 }

local buttons = {}                               -- every button found, in order
local known = setmetatable({}, { __mode = "k" }) -- button -> true for those
local far = setmetatable({}, { __mode = "k" })   -- button -> true while its target is out of range
local red = setmetatable({}, { __mode = "k" })   -- button -> true while we made its icon red

-- The colour the game itself gives the icon (ActionBarActionButtonMixin:UpdateUsable).
local function usableColor(button)
	local action = button.action
	local ask = (C_ActionBar and C_ActionBar.IsUsableAction) or IsUsableAction
	if not action or not ask then return 1, 1, 1 end
	local usable, noMana = ask(action)
	if usable then return 1, 1, 1 end
	if noMana then return 0.5, 0.5, 1 end
	return 0.4, 0.4, 0.4
end

-- Is this button's action out of range right now? nil where the game cannot say (no target, no range).
local function outOfRange(button)
	local ask = (C_ActionBar and C_ActionBar.IsActionInRange) or IsActionInRange
	local action = button.action
	if not ask or not action then return nil end
	local inRange = ask(action)
	return (inRange == false or inRange == 0) and true or nil
end

local function tint(button)
	local icon = button.icon
	if type(icon) ~= "table" then return end
	if far[button] and ns.db.rangeTint then
		red[button] = true
		icon:SetVertexColor(RED[1], RED[2], RED[3])
	elseif red[button] then
		red[button] = nil
		local ok, r, g, b = pcall(usableColor, button)
		if ok then icon:SetVertexColor(r, g, b) else icon:SetVertexColor(1, 1, 1) end
	end
end

local function texts(button)
	local db = ns.db
	local name, key = path(button, "Name"), path(button, "HotKey")
	if name and name.SetAlpha then name:SetAlpha(db.hideMacroNames and 0 or 1) end
	if key and key.SetAlpha then key:SetAlpha(db.hideHotkeys and 0 or 1) end
end

local entries = {} -- an action bar -> its line in ns.BARS
local function settingsOf(bar)
	local entry = entries[bar]
	return entry and ns.db and ns.db.bars[entry.key]
end

-- The lines between the buttons of a bar (the main bar's, the bag bar's). They come from a pool, new ones with every
-- layout. They are as wide as the game's smallest gap: with a wider one of the player's own they go, as the game does it.
local function dividers(bar)
	local cfg = settingsOf(bar)
	local wide = cfg and cfg.ownGap and cfg.gap > 2 or false
	for _, key in ipairs({ "HorizontalDividersPool", "VerticalDividersPool" }) do
		local pool = path(bar, key)
		if pool and type(pool.EnumerateActive) == "function" then
			for divider in pool:EnumerateActive() do
				Skin.darkRegions(divider, "bars")
				Skin.fade(divider, wide)
			end
		end
	end
end

local function framed(bar)
	if type(bar) ~= "table" then return end
	Skin.dark(path(bar, "BorderArt"), "bars")
	dividers(bar)
	if type(bar.UpdateDividers) == "function" then hooksecurefunc(bar, "UpdateDividers", dividers) end
end

-- ---------------------------------------------------------------------------------------------
-- The bag bar and the micro menu: their frames follow the theme, the pictures in them stay.

local BAGS = { "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot",
	"CharacterReagentBag0Slot", "KeyRingButton" }
local MICRO = { "Character", "Profession", "PlayerSpells", "Talent", "Spellbook", "Achievement", "Legacy", "QuestLog", "Housing",
	"Guild", "LFD", "Collections", "EJ", "Help", "Store", "MainMenu" }

local function otherBars()
	framed(BagsBar)
	for _, name in ipairs(BAGS) do
		local button = _G[name]
		if type(button) == "table" then
			if type(button.GetNormalTexture) == "function" then Skin.dark(button:GetNormalTexture(), "bars") end
			if type(button.GetPushedTexture) == "function" then Skin.dark(button:GetPushedTexture(), "bars") end
		end
	end
	framed(MicroMenu)
	Skin.dark(path(MicroMenu, "BackgroundArt"), "bars")
	for _, name in ipairs(MICRO) do
		-- a micro button's normal and pushed textures are its picture; its frame is these two
		local button = _G[name .. "MicroButton"]
		Skin.dark(path(button, "Background"), "bars")
		Skin.dark(path(button, "PushedBackground"), "bars")
	end
	-- the bar of a vehicle
	Skin.darkRegions(OverrideActionBar, "bars")
	Skin.darkRegions(path(OverrideActionBar, "leaveFrame"), "bars")
	Skin.darkRegions(path(OverrideActionBar, "pitchFrame"), "bars")
end

-- ---------------------------------------------------------------------------------------------
-- Skins: another frame for the buttons, other end caps. The frames are measured on the game's own bars of their time:
-- how large they are next to the button (45 px here, 36 in 2004) and how far off its middle.

local STYLES = {
	classic = { file = "Interface\\Buttons\\UI-Quickslot2", down = "Interface\\Buttons\\UI-Quickslot-Depress", size = 66 / 36, x = 0,
		y = -1 / 36, square = true },
	plunder = { atlas = "plunderstorm-actionbar-slot-border", size = 60 / 45, x = -0.5 / 45, y = 0.5 / 45 },
	none = { clear = true },
}
local CAPS = {
	gryphon = { "ui-hud-actionbar-gryphon-left", "ui-hud-actionbar-gryphon-right" },
	wyvern = { "ui-hud-actionbar-wyvern-left", "ui-hud-actionbar-wyvern-right" },
}

local styled = setmetatable({}, { __mode = "k" }) -- button -> the style it carries; nil: the game's
local points = setmetatable({}, { __mode = "k" }) -- texture -> the point the game gave it
local plain = setmetatable({}, { __mode = "k" })  -- button -> true: never another frame
local giving = false
local capped = false

local function edges(button)
	return path(button, "NormalTexture") or (button.GetNormalTexture and button:GetNormalTexture()),
		path(button, "PushedTexture") or (button.GetPushedTexture and button:GetPushedTexture())
end

local function fit(tex, button, style, file)
	if type(tex) ~= "table" or type(tex.SetTexture) ~= "function" then return end
	if not points[tex] then points[tex] = { tex:GetPoint(1) } end
	local w, h = button:GetWidth(), button:GetHeight()
	if type(w) ~= "number" or type(h) ~= "number" or ns.secret(w) or ns.secret(h) then return end
	tex:SetTexCoord(0, 1, 0, 1)
	if style.atlas then tex:SetAtlas(style.atlas) else tex:SetTexture(file) end
	local size = (file and file == style.down) and 1 or style.size -- the pressed picture is as large as the button
	tex:ClearAllPoints()
	tex:SetPoint("CENTER", button, "CENTER", size == 1 and 0 or style.x * w, size == 1 and 0 or style.y * h)
	tex:SetSize(w * size, h * size)
end

local function mask(button, on)
	local icon, round = path(button, "icon"), path(button, "IconMask")
	if not icon or not round or type(icon.AddMaskTexture) ~= "function" then return end
	if on then icon:AddMaskTexture(round) else icon:RemoveMaskTexture(round) end
	-- The picture of the empty box is in the icon's own layer and made after it: over an icon without its mask. One up.
	icon:SetDrawLayer("BACKGROUND", on and 0 or 1)
end

-- The game's own frame again: its function for it draws it, only the place is ours to give back.
local function giveBack(button)
	local old = STYLES[styled[button]]
	styled[button] = nil
	local normal, pushed = edges(button)
	Skin.fade(normal, false)
	if old and old.clear then return end
	if old and old.square then mask(button, true) end
	for _, tex in pairs({ normal, pushed }) do
		local p = type(tex) == "table" and points[tex]
		if p then
			tex:ClearAllPoints()
			tex:SetPoint(unpack(p, 1, 5))
		end
	end
	if type(button.UpdateButtonArt) == "function" then
		giving = true
		pcall(button.UpdateButtonArt, button)
		giving = false
	end
end

local function dressButton(button)
	if giving or plain[button] or not ns.db then return end
	local name = ns.db.buttonFrame
	local style = STYLES[name]
	if styled[button] and styled[button] ~= name then giveBack(button) end
	if not style then return end
	local normal, pushed = edges(button)
	if style.clear then
		Skin.fade(normal, true)
	else
		if style.square and styled[button] ~= name then mask(button, false) end
		fit(normal, button, style, style.file)
		fit(pushed, button, style, style.down or style.file)
	end
	styled[button] = name
end

local function caps()
	if not ns.db then return end
	local want = CAPS[ns.db.endCaps]
	if not want and capped then
		-- the game's own rule for them (MainActionBarMixin:UpdateEndCaps)
		local faction = UnitFactionGroup and UnitFactionGroup("player")
		want = faction == "Horde" and CAPS.wyvern or CAPS.gryphon
		capped = false
	elseif want then
		capped = true
	end
	if not want then return end
	local left, right = path(MainActionBar, "EndCaps", "LeftEndCap", "Texture"), path(MainActionBar, "EndCaps", "RightEndCap", "Texture")
	if left then left:SetAtlas(want[1]) end
	if right then right:SetAtlas(want[2]) end
end

-- ---------------------------------------------------------------------------------------------
-- The ground: the game's picture in the empty boxes of a bar, the stone of the game's windows behind the whole bar, in
-- the frame of the main bar, and how far its boxes stand from each other. Settings of each bar's own (db.bars[key]).
--
-- The stone is on a frame of our own that only stands where the bar stands. Nothing is added to the bar itself: the game
-- lays its children out in a fight too, and must not meet anything of ours there.

local grounds = {} -- bar -> { back = frame, rock = textures, edge = texture }
local spaced = {}  -- bar -> true while its boxes stand as the player wants them
local later = {}   -- bar -> true: its boxes wait for the end of the fight
local lay

local function newGround(bar)
	local back = CreateFrame("Frame", nil, UIParent)
	back:SetFrameStrata("BACKGROUND")
	back:SetAllPoints(bar)
	back:Hide()
	local rock, edge = Skin.ground(back, "bars")
	grounds[bar] = { back = back, rock = rock, edge = edge }
	return grounds[bar]
end

local function stone(bar, cfg, list)
	local g = grounds[bar]
	if not g then
		if not cfg.stone then return end
		g = newGround(bar)
	end
	g.back:SetShown(cfg.stone and bar:IsVisible() and true or false)
	g.back:SetAlpha(cfg.stoneAlpha)
	-- The icon size of Edit Mode: the game's own frame round the main bar grows with it.
	local first = type(list) == "table" and path(list[1], "container")
	local k = first and type(first.GetScale) == "function" and first:GetScale() or 1
	if type(k) ~= "number" or ns.secret(k) or k <= 0 then k = 1 end
	-- And the bar's own: the two on the right are made smaller when they are higher than their room.
	local whole = bar:GetScale()
	if type(whole) == "number" and not ns.secret(whole) and whole > 0 then k = k * whole end
	for i = 1, #g.rock do g.rock[i]:SetScale(k) end
	g.edge:SetScale(k)
	-- The main bar has this frame itself unless its art is hidden in Edit Mode.
	local own = path(bar, "BorderArt")
	g.edge:SetShown(not (own and own:IsShown()))
end

-- The game stacks the bars that stand in their first place (never dragged in Edit Mode) by their height, and the two on
-- the right by their width, and does so with the size it gave them. Where ours is another one, those that come after the
-- bar are moved by the difference. SetPointBase is the frame's plain SetPoint: the one of Edit Mode takes notes on the bar.
local function restack(bar, dw, dh)
	if math.abs(dw) < 0.01 and math.abs(dh) < 0.01 then return end
	local manager = EditModeManagerFrame
	if type(EditModeUtil) ~= "table" or type(manager) ~= "table" then return end
	local function first(frame) -- shown, in its first place, and with one point to move
		return type(frame) == "table" and type(frame.IsInDefaultPosition) == "function" and frame:IsShown() and frame:IsInDefaultPosition()
			and type(frame.SetPointBase) == "function" and frame:GetNumPoints() == 1
	end
	local function after(list, dx, dy)
		if type(list) ~= "table" then return end
		local passed, stands = false, first(bar)
		for i, other in ipairs(list) do
			if other == bar then
				passed = true
				local ok, anchor = pcall(manager.GetDefaultAnchor, manager, bar)
				if ok and type(anchor) == "table" and anchor.bottomBarExcludeFromStackIncrement then return end
			elseif passed and first(other) and not other.skipAutomaticPositioning then
				local p, rel, rp, x, y = other:GetPoint(1)
				if stands or (list[1] == bar and rel == bar) then
					other:ClearAllPointsBase()
					other:SetPointBase(p, rel, rp, (x or 0) + dx, (y or 0) + dy)
				end
			end
		end
	end
	if type(EditModeUtil.GetBottomActionBars) == "function" then after(EditModeUtil:GetBottomActionBars(), 0, dh) end
	if type(manager.GetRightActionBars) ~= "function" then return end
	local right = manager:GetRightActionBars()
	after(right, -dw, 0)
	-- The two on the right get the scale at which the first one fits between the minimap and the bags, from the height it had
	-- before ours: once more with this one, as the game would do it at its next chance.
	if type(right) ~= "table" or bar ~= right[1] or not first(bar) or type(manager.GetRightActionBarTopLimit) ~= "function" then return end
	local room, high = manager:GetRightActionBarTopLimit() - manager:GetRightActionBarBottomLimit(), bar:GetHeight()
	if room <= 0 then return end
	for _, one in ipairs(right) do
		if first(one) then
			(one.SetScaleBase or one.SetScale)(one, high > room and room / high or 1)
			if one ~= bar and grounds[one] then stone(one, settingsOf(one), path(one, "actionButtons")) end
		end
	end
end

-- The gap between the boxes. The game keeps a bar's own in Edit Mode, 2 to 10. Its field for it is not written: the bar
-- would carry our mark into a fight and be blocked there. Its boxes are put in the same grid again after the game did it
-- (ActionBarMixin:UpdateGridLayout), only further apart or closer, and the bar gets the size that goes with it.
local function spread(bar, cfg)
	if not cfg.ownGap and not spaced[bar] then return end
	if InCombatLockdown() then
		if not later[bar] then
			later[bar] = true
			ns.afterCombat(function()
				later[bar] = nil
				lay(bar)
			end)
		end
		return
	end
	local boxes = path(bar, "shownButtonContainers")
	local count = boxes and #boxes or 0
	if count == 0 then return end
	local w, h, k = boxes[1]:GetWidth(), boxes[1]:GetHeight(), boxes[1]:GetScale()
	if type(w) ~= "number" or type(h) ~= "number" or type(k) ~= "number" or ns.secret(w) or ns.secret(h) or ns.secret(k) then return end
	local gap = cfg.ownGap and cfg.gap or math.max(bar.minButtonPadding or 2, bar.buttonPadding or 2)
	local rows = math.max(1, tonumber(bar.numRows) or 1) -- of a bar that stands: its columns
	local along = math.ceil(count / rows)
	local up, right = bar.addButtonsToTop, bar.addButtonsToRight
	local corner = bar.addButtonsToLeft and "LEFT" or (up and "BOTTOM" or "TOP") .. (right and "LEFT" or "RIGHT")
	for i = 1, count do
		local x, y = (i - 1) % along, math.floor((i - 1) / along)
		if not bar.isHorizontal then x, y = y, x end
		boxes[i]:ClearAllPoints()
		boxes[i]:SetPoint(corner, bar, corner, x * (w + gap) * (right and 1 or -1), y * (h + gap) * (up and 1 or -1))
	end
	local wide, high = along, math.ceil(count / along)
	if not bar.isHorizontal then wide, high = high, wide end
	local width, height = bar:GetWidth(), bar:GetHeight()
	local newWidth = (wide * (w + gap) - gap) * k + (tonumber(bar.widthPadding) or 0)
	local newHeight = (high * (h + gap) - gap) * k + (tonumber(bar.heightPadding) or 0)
	bar:SetSize(newWidth, newHeight)
	spaced[bar] = cfg.ownGap or nil
	dividers(bar)
	if type(width) == "number" and type(height) == "number" and not ns.secret(width) and not ns.secret(height) then
		pcall(restack, bar, newWidth - width, newHeight - height)
	end
end

function lay(bar)
	local cfg = settingsOf(bar)
	if not cfg then return end
	local list = path(bar, "actionButtons")
	spread(bar, cfg)
	stone(bar, cfg, list)
	if list then
		local share = cfg.slots and cfg.slotsAlpha or 0
		for _, button in pairs(list) do
			if type(button) == "table" then
				Skin.fade(path(button, "SlotArt"), share)
				Skin.fade(path(button, "SlotBackground"), share)
			end
		end
	end
	ns.ActionBars.moved()
end

-- After these the bar has other places, another icon size, or other frames round its buttons.
local CHANGES = { "UpdateShownButtons", "UpdateGridLayout", "UpdateSystemSettingIconSize", "UpdateSystemSettingHideBarArt" }

local function groundSetup()
	for _, entry in ipairs(ns.BARS) do
		local bar = _G[entry.frame]
		if type(bar) == "table" and type(bar.HookScript) == "function" then
			entries[bar] = entry
			bar:HookScript("OnShow", lay)
			bar:HookScript("OnHide", lay)
			for _, name in ipairs(CHANGES) do
				if type(bar[name]) == "function" then hooksecurefunc(bar, name, lay) end
			end
			local own = path(bar, "BorderArt")
			if own then hooksecurefunc(own, "SetShown", function() lay(bar) end) end
		end
	end
end

local function groundApply()
	for bar in pairs(entries) do lay(bar) end
end

-- ---------------------------------------------------------------------------------------------
-- Questie's list of quests is as wide as its longest line and grows to one side, over the bars beside it. Where it would
-- lie on one it is moved aside by as much as that takes, and back when it is narrow again. The place Questie gave it is
-- kept in `home`, and we only add to it. A click on the list makes Questie read its place from the screen and set it
-- again: that is ours then, and known by its edge being where we put it.

local AWAY = 8       -- pixels left free between the list and a bar
local home           -- the points Questie gave the list
local shift = 0      -- how far we moved it, in pixels of the screen; less than 0: to the left
local put            -- its left edge after we did
local shifting, asked, listLater = false, false, false

local function edgesOf(frame)
	local l, b, w, h = frame:GetRect()
	local s = frame:GetEffectiveScale()
	if type(l) ~= "number" or type(w) ~= "number" or type(s) ~= "number" or ns.secret(l) or ns.secret(w) or ns.secret(s) then return end
	return l * s, (l + w) * s, b * s, (b + h) * s
end

-- How far something at l, r, b, t has to go to one side (-1 or 1) until it lies on no bar.
local function clearance(l, r, b, t, side)
	local by = 0
	for _ = 1, #ns.BARS do
		local hit = false
		for bar in pairs(entries) do
			if bar:IsVisible() then
				local bl, br, bb, bt = edgesOf(bar)
				if bl and l + by < br and r + by > bl and b < bt and t > bb then
					by = side < 0 and bl - AWAY - r or br + AWAY - l
					hit = true
				end
			end
		end
		if not hit then break end
	end
	return by
end

local lookAtList
local function listAside(again)
	asked = false
	local list = Questie_BaseFrame
	if not home or not list:IsVisible() or list.isMoving or list.isSizing then return end
	if InCombatLockdown() then -- it holds buttons for quest items
		if not listLater then
			listLater = true
			ns.afterCombat(function()
				listLater = false
				listAside()
			end)
		end
		return
	end
	local l, r, b, t = edgesOf(list)
	if not l then return end
	l, r = l - shift, r - shift -- where it is without us
	local by = 0
	if ns.db.questListClear then
		local width = UIParent:GetWidth() * UIParent:GetEffectiveScale()
		local left, right = clearance(l, r, b, t, -1), clearance(l, r, b, t, 1)
		local fitsLeft, fitsRight = l + left >= 0, r + right <= width
		if fitsLeft and (not fitsRight or -left <= right) then by = left elseif fitsRight then by = right end
	end
	if math.abs(by - shift) < 1 then return end
	shift = by
	local scale = list:GetEffectiveScale()
	shifting = true
	pcall(function()
		list:ClearAllPoints()
		for _, p in ipairs(home) do list:SetPoint(p[1], p[2], p[3], (p[4] or 0) + by / scale, p[5] or 0) end
	end)
	shifting = false
	put = edgesOf(list)
	-- The screen's edge may have held it back before: once more from where it is now.
	again = type(again) == "number" and again or 2
	if again > 0 then
		asked = true
		C_Timer.After(0, function() listAside(again - 1) end)
	end
end

function lookAtList()
	if asked or not home then return end
	asked = true
	C_Timer.After(0, function() listAside() end)
end

local function questie(tries)
	local list = Questie_BaseFrame
	if type(list) ~= "table" or type(list.GetRect) ~= "function" then
		-- it is made some seconds after the login
		local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
		if tries > 0 and type(loaded) == "function" and loaded("Questie") then C_Timer.After(2, function() questie(tries - 1) end) end
		return
	end
	if home then return end
	local function read()
		if shifting then return end
		local by = 0
		if shift ~= 0 and put then
			local l = edgesOf(list)
			if l and math.abs(l - put) < 2 then by = shift end
		end
		home, shift = {}, by
		for i = 1, list:GetNumPoints() or 0 do
			home[i] = { list:GetPoint(i) }
			home[i][4] = (home[i][4] or 0) - by / list:GetEffectiveScale()
		end
		lookAtList()
	end
	read()
	hooksecurefunc(list, "SetPoint", read)
	for _, name in ipairs({ "SetWidth", "SetHeight", "SetSize" }) do hooksecurefunc(list, name, lookAtList) end
	list:HookScript("OnShow", lookAtList)
end

-- ---------------------------------------------------------------------------------------------

local function setup()
	for _, bar in ipairs(BARS) do
		for i = 1, bar[2] do
			local button = _G[bar[1] .. i]
			if type(button) == "table" then
				buttons[#buttons + 1] = button
				known[button] = true
				plain[button] = bar.plain
				Skin.dark(path(button, "NormalTexture") or (button.GetNormalTexture and button:GetNormalTexture()), "bars")
				Skin.dark(path(button, "PushedTexture") or (button.GetPushedTexture and button:GetPushedTexture()), "bars")
				Skin.dark(path(button, "SlotArt"), "bars", false, true)
				Skin.dark(path(button, "SlotBackground"), "bars", false, true)
				-- The game paints the icon by "usable" again: while the target is still out of range, and when the
				-- button gets another action (a stance, another page). The range is the action's, so ask for this one.
				if type(button.UpdateUsable) == "function" then
					hooksecurefunc(button, "UpdateUsable", function(self)
						local ok, out = pcall(outOfRange, self)
						if ok then far[self] = out end
						if far[self] or red[self] then tint(self) end
					end)
				end
				-- The game draws the frame again when the bar's art is shown or hidden: the player's frame over it.
				if not bar.plain and type(button.UpdateButtonArt) == "function" then
					hooksecurefunc(button, "UpdateButtonArt", dressButton)
				end
			end
		end
	end

	framed(MainActionBar)
	Skin.dark(path(MainActionBar, "EndCaps", "LeftEndCap", "Texture"), "bars")
	Skin.dark(path(MainActionBar, "EndCaps", "RightEndCap", "Texture"), "bars")
	if type(MainActionBar) == "table" and type(MainActionBar.UpdateEndCaps) == "function" then
		hooksecurefunc(MainActionBar, "UpdateEndCaps", caps)
	end
	otherBars()
	groundSetup()
	questie(20)

	if type(ActionButton_UpdateRangeIndicator) == "function" then
		hooksecurefunc("ActionButton_UpdateRangeIndicator", function(button, checksRange, inRange)
			if not known[button] or button.action == nil then return end -- pet, totem and flyout buttons: the game's way
			local ok, out = pcall(function() return (checksRange and not inRange) and true or false end)
			if not ok then return end
			far[button] = out or nil
			tint(button)
		end)
	end
end

ns.ActionBars = ns.module("ActionBars", {
	setup = setup,
	apply = function()
		for i = 1, #buttons do
			texts(buttons[i])
			tint(buttons[i])
			dressButton(buttons[i])
		end
		caps()
		groundApply()
	end,
	styles = STYLES,    -- for the pictures in the settings window
	moved = lookAtList, -- a bar came, went, or has another size
})
