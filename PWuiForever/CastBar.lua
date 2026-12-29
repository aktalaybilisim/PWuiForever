local ADDON, ns = ...

-- What is being cast: the icon of the spell left of a cast bar and the time that is left at its right. Yours, your target's
-- and your focus's; each has settings of its own (the `cast` options of ns.FRAME_OPTIONS, in db.frames[key]).
--
-- The bars stay the game's. Each has an icon already: on yours the game shows it only while the bar hangs under your frame,
-- on the others it is small and bare. It is made as big as the bar and the strip with the spell's name are together, in the
-- frame of the action buttons. The time is a line of ours that the game's own timer writes, so it also works where a cast's
-- times are hidden from addons (a target in a fight).
local Skin = ns.Skin
local path = Skin.path

local FRAME, MASK = "UI-HUD-ActionBar-IconFrame", "UI-HUD-ActionBar-IconFrame-Mask"
local SAMPLE = "Interface\\Icons\\Spell_Fire_FlameBolt" -- in Edit Mode, where nothing is cast

local bars = {} -- key -> { bar, icon, shield, edge, mask, time, timer, home = the icon's own size and place, ours = it is as we want it }

-- As big as what it stands beside: { size, x, y } from the middle of the bar's left end.
local function room(b)
	if b.key ~= "player" then return 22, -4, -6 end
	if b.bar.look == "UNITFRAME" then return 20, -5, 0 end -- under your frame: the name is written over the bar
	return 26, -5, -6
end

local function placesOf(region)
	local list = {}
	for i = 1, region:GetNumPoints() do list[i] = { region:GetPoint(i) } end
	return { w = region:GetWidth(), h = region:GetHeight(), points = list }
end

local function putBack(region, home)
	region:ClearAllPoints()
	region:SetSize(home.w, home.h)
	for _, p in ipairs(home.points) do region:SetPoint(unpack(p, 1, 5)) end
end

local function dress(b)
	local cfg = ns.db.frames[b.key]
	local icon = b.icon
	if not cfg.castIcon then
		if b.ours then
			b.ours, b.size = nil, nil
			putBack(icon, b.home)
			if b.shield then putBack(b.shield, b.shieldHome) end
			if b.mask then icon:RemoveMaskTexture(b.mask) end
			b.edge:Hide()
			-- Is it to be seen, by the game's own rule? The answer may be hidden from us: then it stays until the next cast.
			pcall(function() icon:SetShown(b.bar:ShouldIconBeShown()) end)
		end
		return
	end
	if not b.ours then
		b.ours = true
		if b.mask then icon:AddMaskTexture(b.mask) end
	end
	local size, x, y = room(b)
	size = size * cfg.castSize
	if b.size == size and b.x == x and b.y == y then return end -- (a target's bar is not to be touched more often than needed)
	b.size, b.x, b.y = size, x, y
	icon:ClearAllPoints()
	icon:SetSize(size, size)
	icon:SetPoint("RIGHT", b.bar, "LEFT", x, y)
	b.edge:SetSize(size * 46 / 45, size)
	if b.mask then b.mask:SetSize(size * 1.5, size * 1.5) end -- its picture has a wide empty edge
	if b.shield then -- "cannot be interrupted": round the icon, as the game has it
		b.shield:ClearAllPoints()
		b.shield:SetSize(size * 1.45, size * 1.65)
		b.shield:SetPoint("CENTER", icon, "CENTER", 0, -size / 8)
	end
	icon:Show()
	b.edge:Show()
end

-- The game decided about its icon (a cast begins, the bar gets another look): ours after it.
local function iconAgain(b)
	if not ns.db or not ns.db.frames[b.key].castIcon then return end
	if b.look ~= b.bar.look then
		b.look = b.bar.look
		dress(b)
	end
	if b.key == "player" and b.bar.isInEditMode and not b.icon:GetTexture() then b.icon:SetTexture(SAMPLE) end
	b.icon:Show()
	b.edge:Show()
end

-- ---------------------------------------------------------------------------------------------

local function newTimer(line)
	if not (C_DurationUtil and C_DurationUtil.CreateDurationTextBinding and C_StringUtil and C_StringUtil.CreateNumericRuleFormatter) then return nil end
	local seconds = C_StringUtil.CreateNumericRuleFormatter()
	seconds:SetBreakpoints({ { threshold = 0, step = 0.1, format = "%.1f" } })
	local timer = C_DurationUtil.CreateDurationTextBinding()
	timer:SetFormatter(seconds)
	timer:SetExpiredText("")
	timer:SetZeroDurationText("")
	timer:SetUpdateInterval(0.05)
	timer:SetFontString(line)
	return timer
end

local function duration(b)
	local bar = b.bar
	local unit = bar.unit or b.key
	if bar.reverseChanneling then return UnitEmpoweredChannelDuration and UnitEmpoweredChannelDuration(unit) end
	if bar.channeling then return UnitChannelDuration and UnitChannelDuration(unit) end
	if bar.casting then return UnitCastingDuration and UnitCastingDuration(unit) end
end

-- After everything the game does with the bar: the time of the cast it shows, or none.
local function clock(b)
	if not b.timer or not ns.db then return end
	local on = ns.db.frames[b.key].castTime and not b.bar.showCastTimeSetting -- (Edit Mode's "Show Cast Time" is the game's own line)
	if on and b.bar.isInEditMode and not (b.bar.casting or b.bar.channeling) then
		b.timer:SetEnabled(false)
		b.time:SetText("1.5")
		return
	end
	local left = on and duration(b) or nil
	if ns.secret(left) or left then -- (a secret one is there, and may not be asked anything)
		b.timer:SetDuration(left)
		b.timer:SetEnabled(true)
		b.timer:UpdateFontString()
	else
		b.timer:SetEnabled(false)
		b.time:SetText("")
	end
end

-- Nothing of a cast bar is worth an error at every cast: the first one is told, and the bar is the game's from then on.
local function guarded(fn, b)
	if b.broken then return end
	local ok, err = pcall(fn, b)
	if ok then return end
	b.broken = true
	ns.Print("Error (CastBar " .. b.key .. "): " .. tostring(err))
end

local function add(key, bar)
	if type(bar) ~= "table" or type(bar.CreateTexture) ~= "function" then return end
	local icon = path(bar, "Icon")
	if not icon or type(icon.SetPoint) ~= "function" then return end
	local b = { key = key, bar = bar, icon = icon, shield = key ~= "player" and path(bar, "BorderShield") or nil, look = bar.look }
	-- Now, not when the icon is first moved: a bar that hangs under a target's debuffs has places the game keeps secret.
	b.home, b.shieldHome = placesOf(icon), b.shield and placesOf(b.shield)
	b.edge = bar:CreateTexture(nil, "OVERLAY", nil, 6)
	if Skin.atlas(FRAME) then b.edge:SetAtlas(FRAME) end
	b.edge:SetPoint("CENTER", icon, "CENTER", 0, 0)
	b.edge:Hide()
	Skin.dark(b.edge, "hud", true)
	if Skin.atlas(MASK) and type(bar.CreateMaskTexture) == "function" and type(icon.AddMaskTexture) == "function" then
		b.mask = bar:CreateMaskTexture()
		b.mask:SetAtlas(MASK)
		b.mask:SetPoint("CENTER", icon, "CENTER", 0, 0)
	end
	b.time = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.time:SetPoint("LEFT", bar, "RIGHT", 5, 0)
	b.timer = newTimer(b.time)
	bars[key] = b
	if type(bar.UpdateIconShown) == "function" then hooksecurefunc(bar, "UpdateIconShown", function() guarded(iconAgain, b) end) end
	if type(bar.UpdateShownState) == "function" then -- in and out of Edit Mode
		hooksecurefunc(bar, "UpdateShownState", function()
			if bar.isInEditMode or b.sampled then
				b.sampled = bar.isInEditMode
				guarded(iconAgain, b)
				guarded(clock, b)
			end
		end)
	end
	if type(bar.SetCastTimeTextShown) == "function" then hooksecurefunc(bar, "SetCastTimeTextShown", function() guarded(clock, b) end) end
	if type(bar.HookScript) == "function" then bar:HookScript("OnEvent", function() guarded(clock, b) end) end
end

ns.CastBar = ns.module("CastBar", {
	setup = function()
		add("player", PlayerCastingBarFrame)
		add("target", path(TargetFrame, "spellbar"))
		add("focus", path(FocusFrame, "spellbar"))
	end,
	apply = function()
		for _, b in pairs(bars) do
			guarded(dress, b)
			guarded(clock, b)
		end
	end,
})
