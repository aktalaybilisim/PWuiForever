local ADDON, ns = ...

-- What is being cast: the icon of the spell left of a cast bar and the time that is left at its right. Yours, your target's
-- and your focus's; each has settings of its own (the `cast` options of ns.FRAME_OPTIONS, in db.frames[key]).
--
-- The bars stay the game's. Each has an icon already: on yours the game shows it only while the bar hangs under your frame,
-- on the others it is small and bare. It is made as big as the bar and the strip with the spell's name are together, in the
-- frame of the action buttons. The time is a line of ours that the game's own timer writes, so it also works where a cast's
-- times are hidden from addons (a target in a fight).
--
-- The game hangs a target's bar under its buffs and its target, and draws the action bars over it: low on the screen it cannot
-- be read, and nothing be interrupted in time. Here it is the third bar of the frame: right under the mana bar and as wide, in
-- front of everything, and the buffs go down while it is there. castX, castY: so much further, by the player's hand (its box
-- in Edit Mode: EditMode.lua).
local Skin = ns.Skin
local path = Skin.path

local FRAME, MASK = "UI-HUD-ActionBar-IconFrame", "UI-HUD-ActionBar-IconFrame-Mask"
local SAMPLE = "Interface\\Icons\\Spell_Fire_FlameBolt" -- in Edit Mode, where nothing is cast

local bars = {} -- key -> { bar, icon, shield, edge, mask, time, timer, home = the icon's own size and place, ours = it is as we want it,
--                          errors by the function that made one }

local ICON, SPACE = 22, 4 -- a target's icon, and what is between it and the bar

-- As big as what it stands beside: { size, x, y } from the middle of the bar's left end.
local function room(b)
	if b.key ~= "player" then return ICON, -SPACE, -6 end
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
	if b.key ~= "player" then y = y - (size - ICON) / 2 end -- (over it is the mana bar: it grows downwards)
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
-- Where a target's bar is

local HIGH, STRIP = 10, 12 -- the bar, and how far the strip with the spell's name reaches below it
local WIDE = 118           -- with its icon as wide as the two bars over it
local LEAST = 70           -- and at least this without it, next to a big portrait
local GAP = 3              -- to the buffs

local function place(b)
	if b.key == "player" then return end
	local cfg, bar = ns.db.frames[b.key], b.bar
	local picture, down = ns.HealthBar.under(b.key)
	local icon = cfg.castIcon and ICON * cfg.castSize or 18 -- (the game's own: 20, and closer to the bar)
	bar:ClearAllPoints()
	if picture then -- (as the game hangs the buffs: also right for the smaller picture of a small creature)
		bar:SetPoint("TOPLEFT", picture, "BOTTOMLEFT", 6.5 + icon + SPACE + cfg.castX, 8.5 - down + cfg.castY)
	else
		bar:SetPoint("TOPLEFT", bar:GetParent(), "TOPLEFT", 25.5 + icon + SPACE + cfg.castX, cfg.castY - 75.5)
	end
	bar:SetWidth(math.max(LEAST, WIDE - icon - SPACE - ns.Portrait.into(b.key, 76 + down)))
	-- The buffs begin where it does. Moved away by hand it needs less of their place, or none.
	local need = math.max(HIGH + STRIP, icon) + GAP
	local off = math.abs(cfg.castX) >= WIDE or math.abs(cfg.castY) >= need
	ns.HealthBar.lower(b.key, bar:IsShown() and not off and need - cfg.castY or 0)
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

-- Nothing of a cast bar is worth an error at every cast: the first one is told, and that part is the game's from then on.
local function guarded(fn, b)
	if b[fn] then return end
	local ok, err = pcall(fn, b)
	if ok then return end
	b[fn] = true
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
	if key == "player" then
		b.time = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.time:SetPoint("LEFT", bar, "RIGHT", 5, 0)
	else -- (beside it is the portrait)
		b.time = bar:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		b.time:SetPoint("RIGHT", bar, "RIGHT", -3, 0)
	end
	b.timer = newTimer(b.time)
	bars[key] = b
	if key ~= "player" then -- in front of the action bars, like your own
		bar:SetFrameStrata("HIGH")
		if type(bar.SetFixedFrameStrata) == "function" then bar:SetFixedFrameStrata(true) end
	end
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
	if key ~= "player" and type(bar.AdjustPosition) == "function" then
		local function again() if ns.db then guarded(place, b) end end
		hooksecurefunc(bar, "AdjustPosition", again)
		bar:HookScript("OnShow", again) -- (the script has the game's own function, without the hook)
		bar:HookScript("OnHide", again)
		guarded(function() ns.EditMode.castBox(key, bar, bar:GetParent()) end, b)
	end
end

local CastBar = {}

-- Its frame is another one now: a bigger portrait, a taller mana bar.
function CastBar.stand(key)
	if bars[key] and ns.db then guarded(place, bars[key]) end
end

-- Moves it by so much of the screen (in screen pixels: a length times its effective scale).
function CastBar.nudge(key, dx, dy)
	local cfg, unit = ns.db.frames[key], bars[key].bar:GetEffectiveScale()
	local function clamp(v) return math.max(-300, math.min(300, math.floor(v + 0.5))) end
	cfg.castX, cfg.castY = clamp(cfg.castX + dx / unit), clamp(cfg.castY + dy / unit)
	ns.apply()
	if ns.Window then ns.Window.refresh() end
end
CastBar.STRIP = STRIP

ns.CastBar = CastBar
ns.module("CastBar", {
	setup = function()
		add("player", PlayerCastingBarFrame)
		add("target", path(TargetFrame, "spellbar"))
		add("focus", path(FocusFrame, "spellbar"))
	end,
	apply = function()
		for _, b in pairs(bars) do
			guarded(dress, b)
			guarded(clock, b)
			guarded(place, b)
		end
	end,
})
