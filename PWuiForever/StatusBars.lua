local ADDON, ns = ...

-- The experience / reputation bars under the action bars, and the cast bars. Their art follows the theme.
--
-- The experience bars can be plain (`plainStatus`): no ticks, a smooth fill in the colour of the game's, a light at its
-- end, and numbers that read well. All of it is art of the game's in the game's own bar, which still counts, animates and
-- says what it is; switched off, every piece gets back what the game last gave it. Their numbers can stay shown without
-- the mouse on them: the game's own setting for that text is not changed, we only show it after the game hid it.
--
-- In a battleground the experience bar can stay away (`hideXpPvp`), and the honor bar the game shows there while it is empty.
local Skin = ns.Skin
local path = Skin.path

local CONTAINERS = { "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }

local FILL, SHAPE, LIGHT = "widgetstatusbar-fill-white", "UI-HUD-ExperienceBar-Fill-Rested", "UI-CastingBar-Pip"
-- The colour of each of the game's fills, by its name; the longer names first.
local COLOURS = {
	{ "fill-reputation-faction-red", 0.82, 0.22, 0.17 }, { "fill-reputation-faction-orange", 0.90, 0.47, 0.15 },
	{ "fill-reputation-faction-yellow", 0.90, 0.75, 0.18 }, { "fill-reputation-faction-green", 0.30, 0.72, 0.24 },
	{ "fill-reputation-faction-blue", 0.27, 0.50, 1 }, { "fill-reputation", 0.30, 0.72, 0.24 }, { "fill-rested", 0.27, 0.50, 1 },
	{ "fill-honor", 0.86, 0.32, 0.18 }, { "fill-artifactpower", 0.90, 0.74, 0.45 }, { "fill-experience", 0.66, 0.34, 0.90 },
}

local texts = setmetatable({}, { __mode = "k" }) -- bar -> its text, for the bars whose hook is in
local said = setmetatable({}, { __mode = "k" })  -- bar -> what the game last wrote there
local looks = setmetatable({}, { __mode = "k" }) -- the game's StatusBar in a bar -> { bar, art = the game's fill, mask, light, on }
local painting = false

local function show(bar)
	local text = texts[bar]
	if text and ns.db.statusText then text:Show() end
end

local function containers(fn)
	for _, global in ipairs(CONTAINERS) do
		local c = _G[global] or path(StatusTrackingBarManager, global)
		if type(c) == "table" then fn(c) end
	end
end

-- "XP: 17443/41400" -> "XP  17,443 / 41,400  ·  42%", the same for a reputation, in every language the game has.
local function write(bar)
	local text, words = texts[bar], said[bar]
	if not text or type(words) ~= "string" or ns.secret(words) then return end
	if ns.db.plainStatus then
		local name, now, most = words:match("^(.-)%s*:?%s*(%d+)%s*/%s*(%d+)%s*$")
		now, most = tonumber(now or ""), tonumber(most or "")
		if now and most and most > 0 then
			local part = math.floor(now / most * 100)
			local big = BreakUpLargeNumbers or tostring
			words = (name ~= "" and name .. "  " or "") .. big(now) .. " / " .. big(most) .. "  ·  " .. ns.L("%" .. part, part .. "%")
		end
	end
	text:SetText(words)
end

-- No ticks: the game keeps them, they are only hidden. (Not by their alpha: the fade the container comes in with at login
-- gives its children theirs back.)
local function ticks(c)
	local pool = path(c, "HorizontalDividersPool")
	if not pool or type(pool.EnumerateActive) ~= "function" then return end
	for tick in pool:EnumerateActive() do tick:SetShown(not ns.db.plainStatus) end
end

local function colourOf(art)
	if type(art) ~= "string" or ns.secret(art) then return nil end
	art = art:lower()
	for _, c in ipairs(COLOURS) do
		if art:find(c[1], 1, true) then return c[2], c[3], c[4] end
	end
end

-- The light stands at the end of the fill, but not at either end of the bar.
local function light(sb)
	local look = looks[sb]
	if not look or not look.light then return end
	local from, to = sb:GetMinMaxValues()
	local v = sb:GetValue()
	local on = look.on
	if on and not (ns.secret(v) or ns.secret(from) or ns.secret(to)) and type(v) == "number" and type(to) == "number" then
		local part = to > from and (v - from) / (to - from) or 0
		on = part > 0.004 and part < 0.996
	end
	look.light:SetShown(on and true or false)
end

local function paint(sb)
	local look = looks[sb]
	local r, g, b = colourOf(look.art)
	local on = ns.db.plainStatus and r ~= nil and look.usable
	if not on and not look.on then return end
	local fill, rest = sb:GetStatusBarTexture(), path(look.bar, "ExhaustionLevelFillBar") -- (how far the rested experience goes)
	painting = true
	sb:SetStatusBarTexture(on and FILL or look.art)
	painting = false
	if on then
		if not look.mask then
			-- The game's fill has the cut corners of the frame in its picture; the smooth one gets them from there.
			look.mask = sb:CreateMaskTexture()
			look.mask:SetAtlas(SHAPE, false, nil, nil, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			look.mask:SetAllPoints(sb)
			local over = path(look.bar, "OverlayFrame")
			look.light = (over or sb):CreateTexture(nil, "BACKGROUND")
			look.light:SetAtlas(LIGHT)
			look.light:SetDesaturated(true)
			look.light:SetBlendMode("ADD")
			look.light:SetPoint("CENTER", fill, "RIGHT", 0, 0)
		end
		if not look.on then
			fill:AddMaskTexture(look.mask)
			if rest then
				look.rest, look.restHigh = rest:GetAtlas() or "UI-HUD-ExperienceBar-Fill-Prediction", rest:GetHeight()
				rest:SetAtlas(FILL)
				rest:AddMaskTexture(look.mask)
			end
		end
		fill:SetGradient("HORIZONTAL", CreateColor(r * 0.6, g * 0.6, b * 0.6, 1), CreateColor(r, g, b, 1)) -- brighter towards its end
		local high = sb:GetHeight()
		high = type(high) == "number" and not ns.secret(high) and high > 0 and high or 14
		if rest then
			rest:SetVertexColor(r * 0.6, g * 0.6, b * 0.6, 1) -- as much darker than the fill as the game's own
			rest:SetHeight(high)                              -- (the game's stays lower than the bar)
		end
		look.light:SetSize(high * 0.5, high * 1.9)
		look.light:SetVertexColor(0.45 + r * 0.55, 0.45 + g * 0.55, 0.45 + b * 0.55)
	else
		fill:RemoveMaskTexture(look.mask)
		fill:SetVertexColor(1, 1, 1, 1)
		if rest then
			rest:RemoveMaskTexture(look.mask)
			rest:SetAtlas(look.rest)
			rest:SetHeight(look.restHigh)
			rest:SetVertexColor(1, 1, 1, 1)
			local tick = path(look.bar, "ExhaustionTick")
			if tick and type(tick.UpdateTickPosition) == "function" then pcall(tick.UpdateTickPosition, tick) end -- how much of it is seen
		end
	end
	look.on = on
	Skin.fade(path(look.bar, "ExhaustionTick"), on) -- its bracket stands where the paler fill ends anyway
	light(sb)
end

local function fills(bar)
	local sb = path(bar, "StatusBar")
	if not sb or looks[sb] or type(sb.GetStatusBarTexture) ~= "function" or not sb:GetStatusBarTexture() then return end
	local fill = sb:GetStatusBarTexture()
	looks[sb] = { bar = bar, art = fill.GetAtlas and fill:GetAtlas() or nil,
		usable = Skin.atlas(FILL) and Skin.atlas(LIGHT) and type(fill.SetGradient) == "function" and type(CreateColor) == "function" }
	-- The game changes the fill (rested, another standing): in our look again, in its colour.
	hooksecurefunc(sb, "SetStatusBarTexture", function(self, art)
		if painting then return end
		looks[self].art = art
		paint(self)
	end)
	sb:HookScript("OnValueChanged", light)
	sb:HookScript("OnMinMaxChanged", light)
end

-- No experience bar in a battleground, and no honor bar with nothing in it: that one is an empty frame in the same place.
-- What holds a bar is only made clear, never hidden: the game counts, fades and changes
-- its bars there as always (it puts the honor bar in the place of this one and moves this one to the other), and takes one
-- that is clear for one that faded out. In Edit Mode both are seen, to be moved.
local away = setmetatable({}, { __mode = "k" }) -- what holds it -> true while it is clear
local ears = setmetatable({}, { __mode = "k" }) -- the bar and its tick -> did they notice the mouse before

local function deaf(f, on)
	if type(f) ~= "table" or type(f.SetMouseMotionEnabled) ~= "function" or on == (ears[f] ~= nil) then return end
	if on then
		ears[f] = f:IsMouseMotionEnabled() and true or false
		f:SetMouseMotionEnabled(false)
	else
		f:SetMouseMotionEnabled(ears[f])
		ears[f] = nil
	end
end

local function inBattleground()
	if type(IsInInstance) ~= "function" then return false end
	local _, kind = IsInInstance()
	return not ns.secret(kind) and kind == "pvp"
end

local function unwanted(bar)
	if bar.isExpBar then return true end
	local kinds, sb = path(StatusTrackingBarInfo, "BarsEnum"), path(bar, "StatusBar")
	if not kinds or kinds.Honor == nil or bar.barIndex ~= kinds.Honor or not sb then return false end
	local from, v = sb:GetMinMaxValues(), sb:GetValue()
	if ns.secret(v) or ns.secret(from) then return false end
	return (tonumber(v) or 0) <= (tonumber(from) or 0)
end

-- So clear is one that is away. Not quite 0: from there the game changes the bars in one step and does not come back to put in
-- the next one, and after a battle the experience bar would be missing until something else happens.
local GONE = 0.01

-- `changing`: the game is about to fade in what it has just put there, so what comes back is left to that.
local function clear(c, changing)
	local lem, shown, none = ns.LibEditMode, false, false
	for _, bar in pairs(path(c, "bars") or {}) do
		if type(bar) == "table" and bar:IsShown() then
			shown = true
			if unwanted(bar) then none = true end
		end
	end
	local editing = lem and type(lem.IsInEditMode) == "function" and lem:IsInEditMode()
	local on = none and ns.db.hideXpPvp and not editing and inBattleground() and true or false
	for _, bar in pairs(path(c, "bars") or {}) do
		if type(bar) == "table" then
			local quiet = on and unwanted(bar)
			deaf(bar, quiet)
			deaf(path(bar, "ExhaustionTick"), quiet)
		end
	end
	if not on and not away[c] then return end
	away[c] = on or nil
	for name, method in pairs({ FadeInAnimation = "SetToAlpha", FadeOutAnimation = "SetFromAlpha", MaxLevelFadeOutAnimation = "SetFromAlpha" }) do
		local fade = path(c, name)
		for _, step in ipairs(fade and type(fade.GetAnimations) == "function" and { fade:GetAnimations() } or {}) do
			if type(step[method]) == "function" then step[method](step, on and GONE or 1) end
		end
	end
	if on then
		c:SetAlpha(GONE)
	elseif shown and not changing then
		c:SetAlpha(1)
	end
end

local function battleground()
	containers(function(c) clear(c) end)
end

local function bars()
	containers(function(c)
		if not looks[c] and type(c.UpdateDividers) == "function" then
			looks[c] = {}
			hooksecurefunc(c, "UpdateDividers", ticks)
			if type(c.ApplyPendingBarToShow) == "function" then
				hooksecurefunc(c, "ApplyPendingBarToShow", function(self) clear(self, true) end)
			end
			local fade = path(c, "FadeInAnimation")
			if fade and type(fade.HookScript) == "function" then fade:HookScript("OnFinished", function() clear(c) end) end -- (one that was under way)
		end
		ticks(c)
		local list = path(c, "bars")
		if not list then return end
		for _, bar in pairs(list) do
			if type(bar) == "table" and not texts[bar] then
				local text = path(bar, "OverlayFrame", "Text")
				if text and type(bar.UpdateTextVisibility) == "function" then
					texts[bar] = text
					hooksecurefunc(bar, "UpdateTextVisibility", show)
					if type(bar.SetBarText) == "function" then
						said[bar] = text:GetText()
						hooksecurefunc(bar, "SetBarText", function(self, words)
							said[self] = words
							write(self)
						end)
					end
					fills(bar)
					local sb = path(bar, "StatusBar")
					if sb and type(sb.HookScript) == "function" then -- the first honor of a battle: its bar is seen
						sb:HookScript("OnValueChanged", function() if away[c] then clear(c) end end)
					end
				end
			end
		end
	end)
end

-- A cast bar's frame, the plate with the spell's name and what is behind the bar. The shield of a cast that cannot be
-- interrupted keeps its colour: it says something.
local function castBar(bar)
	if type(bar) ~= "table" then return end
	Skin.dark(path(bar, "Border"), "hud")
	Skin.dark(path(bar, "TextBorder"), "hud")
	Skin.dark(path(bar, "Background"), "hud")
end

local function setup()
	castBar(PlayerCastingBarFrame)
	castBar(OverlayPlayerCastingBarFrame) -- crafting
	castBar(PetCastingBarFrame)
	castBar(path(TargetFrame, "spellbar"))
	castBar(path(FocusFrame, "spellbar"))
	containers(function(c) Skin.dark(path(c, "BarFrameTexture"), "hud") end)
	bars()
	local lem = ns.EditMode and ns.EditMode.ready and ns.LibEditMode
	if lem then
		lem:RegisterCallback("enter", battleground)
		lem:RegisterCallback("exit", battleground)
	end
end

ns.StatusBars = ns.module("StatusBars", {
	setup = setup,
	apply = function()
		bars()
		battleground()
		for sb, look in pairs(looks) do
			if look.bar then paint(sb) end
		end
		for bar, text in pairs(texts) do
			write(bar)
			if ns.db.statusText then
				text:Show()
			elseif type(bar.UpdateTextVisibility) == "function" then
				bar:UpdateTextVisibility() -- the game's own rule again
			end
		end
	end,
})
