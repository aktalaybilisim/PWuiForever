local ADDON, ns = ...

-- The cast bars: yours, your target's and your focus's; each has settings of its own (the `cast` options of ns.FRAME_OPTIONS,
-- in db.frames[key]).
--
-- They are drawn here (`castLook`): one box with the icon of the spell, its name and the seconds that are left in it, in the
-- metal of the unit frames ("box") or without any ("plain"). All of it is art of the game's. The game's own bar still does the
-- work under it: it knows when a cast begins and ends, how far it is, where Edit Mode wants it and when to fade out. Ours hangs
-- on it and is told what it is told, also what the game hides from addons (a target in a fight): that is only handed on.
-- Nothing is taken from the game's bar: its pieces are cut to nothing by a mask that lies elsewhere (veil), because it sets
-- their alpha, their art and their animations again with every cast.
--
-- What is cast is told by the colour of the bar and of what is behind the name (`castArt`). The game tells an addon which spell
-- you cast, so yours has the colour of its school: fire, frost, shadow... What a target casts is always hidden from addons: there
-- the colour says if it can be interrupted. Behind the name is the same colour, dim ("colour"); or, for who wants it, a picture
-- ("picture"): a strip of the game's own painting of the school, and of a target's spell its icon, which can be handed on. "none"
-- has no schools, and nothing behind the name.
--
-- "game" is the game's own bar, with the icon as big as the bar and the strip with the spell's name are together, in the frame
-- of the action buttons, and the time at its right end.
--
-- The time is a line of ours that the game's own timer writes, so it also works where a cast's times are hidden from addons.
--
-- The game hangs a target's bar under its buffs and its target, and draws the action bars over it: low on the screen it cannot
-- be read, and nothing be interrupted in time. Here it is the third bar of the frame: right under the mana bar and as wide, in
-- front of everything, and the buffs go down while it is there. castX, castY: so much further, by the player's hand (its box
-- in Edit Mode: EditMode.lua).
local Skin = ns.Skin
local path = Skin.path

local FRAME, MASK = "UI-HUD-ActionBar-IconFrame", "UI-HUD-ActionBar-IconFrame-Mask"
local SAMPLE = "Interface\\Icons\\Spell_Fire_FlameBolt" -- in Edit Mode, where nothing is cast
local SAMPLE_SPELL = 133 -- and its name

local bars = {} -- key -> { bar, icon, shield, edge, mask, time, timer, home = the icon's own size and place, ours = it is as we want it,
--                          box = our drawing, own = the look it has now (nil: the game's), ghost = its box in Edit Mode, words = the
--                          name of the spell, art = its icon, kind, school = what is cast, stopped = the cast was interrupted,
--                          errors by the function that made one }

local CastBar = {}
ns.CastBar = CastBar

-- ---------------------------------------------------------------------------------------------
-- Our drawing

local METAL, SHIELD = "UI-CastingBar-Frame", "UI-CastingBar-Shield"
local GROUND, FILL, LIGHT = "UI-CastingBar-Background", "widgetstatusbar-fill-white", "UI-CastingBar-Pip"
local OVER, UNDERNEATH = "_GM_BehaviorMessage_Top_InnerShadow", "_GM_BehaviorMessage_Bottom_InnerShadow"
local SHAPE, CLAMP = "SquareMask", "CLAMPTOBLACKADDITIVE" -- (all of it is open: its size is what is seen)

-- What is cast, in the colours the game has for it: a spell, a channelled one, something that is made; `steady`: it cannot be
-- interrupted; `stop`: it was, or it failed.
local COLOURS = {
	cast = { 0.98, 0.64, 0.10 }, channel = { 0.30, 0.74, 0.24 }, craft = { 0.27, 0.55, 1 }, steady = { 0.62, 0.62, 0.66 },
	stop = { 0.86, 0.17, 0.13 },
}

-- The schools: their colour, and which strip of which picture (from x1 to x2 and from y1 to y2, as shares of it) as wide and
-- high as the bar is.
local SCHOOLS = {
	holy = { { 0.88, 0.62, 0.16 }, "talents-background-paladin-holy", 0.42, 0.97, 0.10, 0.22 },
	fire = { { 0.92, 0.36, 0.08 }, "talents-background-warlock-destruction", 0.42, 0.97, 0.02, 0.14 },
	frost = { { 0.22, 0.55, 0.92 }, "talents-background-mage-frost", 0.42, 0.97, 0.02, 0.14 },
	nature = { { 0.24, 0.62, 0.20 }, "artifacts-monk-bg", 0.10, 0.90, 0.01, 0.12 },
	shadow = { { 0.50, 0.25, 0.76 }, "talents-background-warlock-affliction", 0.30, 0.85, 0.10, 0.22 },
	arcane = { { 0.62, 0.34, 0.95 }, "artifacts-magearcane-bg", 0.10, 0.90, 0.02, 0.14 },
}
-- How much of the picture is seen where the bar is empty, and how much light it gives the fill. An icon is far brighter.
local DIM, ICON_DIM = { 0.8, 0.7 }, { 0.5, 0.3 }
local TONE = 0.34 -- and how much of the colour, where there is no picture: plain to see, and never taken for what is filled

-- Which school a spell is of (ns.SCHOOLS, Data.lua), or nil: none of these, or the game does not say which spell it is.
local schools
local function schoolOf(spell)
	if ns.secret(spell) or not spell then return nil end
	if not schools then
		schools = {}
		for name, list in pairs(ns.SCHOOLS) do
			for id in list:gmatch("%d+") do schools[tonumber(id)] = name end
		end
	end
	return schools[spell]
end

-- The looks. edge: how wide the metal is, or the dark rim without it; gap: between the icon and the bar.
local LOOKS = { box = { edge = 2, gap = 2, metal = true }, plain = { edge = 1, gap = 1 } }

-- The game's picture of the frame (213 x 15) is cut into corners this big and what is between them, to be as high as wanted.
local CUT, LINE = 5, 2.5 -- LINE: how wide the metal is in it: the line between the icon and the bar
local WIDE_ART, HIGH_ART = 213, 15

-- A cast bar on `parent`. own(texture): each piece of its metal is handed to it, for the theme.
function CastBar.draw(parent, own)
	local s = CreateFrame("StatusBar", nil, parent) -- all of it hangs on what fills up; its textures lie layer over layer
	local box = { bar = s, metal = {} }
	local function piece(layer, sub, atlas)
		local t = s:CreateTexture(nil, layer, nil, sub)
		if atlas and Skin.atlas(atlas) then t:SetAtlas(atlas) end
		return t
	end
	box.plate = ns.HealthBar.empty(piece("BACKGROUND", -2, GROUND)) -- behind all of it, where there is no metal
	box.plate:SetVertexColor(0.08, 0.08, 0.08)
	box.ground = ns.HealthBar.empty(piece("BACKGROUND", -1, GROUND))
	box.tone = piece("BACKGROUND", 0, FILL) -- the colour of what is cast, where the bar is empty
	box.fill = piece("BACKGROUND", 2)
	s:SetStatusBarTexture(box.fill)
	box.fill:SetDrawLayer("BACKGROUND", 2)
	box.fill:SetAtlas(FILL)
	-- The picture of what is cast: dim, and once more as a light on the fill, as far as that goes.
	box.scene, box.lit = piece("BACKGROUND", 1), piece("BACKGROUND", 3)
	box.lit:SetBlendMode("ADD")
	box.reach = s:CreateMaskTexture()
	box.reach:SetAtlas(SHAPE, false, nil, nil, CLAMP, CLAMP)
	box.reach:SetAllPoints(box.fill)
	box.lit:AddMaskTexture(box.reach)
	-- Can it be interrupted? The answer may be hidden: then only the game knows how solid this one is, which lies over the fill.
	-- (Its colour is a plain one: how solid a texture with a gradient is, is in the gradient, and nothing else changes it.)
	box.steady = piece("BACKGROUND", 4, FILL)
	box.steady:SetAllPoints(box.fill)
	box.steady:SetVertexColor(unpack(COLOURS.steady))
	box.shade = piece("BACKGROUND", 5) -- brighter towards its end, as the bars of the frames are
	box.shade:SetColorTexture(1, 1, 1)
	box.shade:SetAllPoints(box.fill)
	if type(CreateColor) == "function" then
		box.shade:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, 0.42), CreateColor(0, 0, 0, 0))
	else
		box.shade:Hide()
	end
	for _, t in ipairs({ box.fill, box.steady, box.shade }) do -- (it moves by less than a pixel at a time)
		t:SetTexelSnappingBias(0)
		t:SetSnapToPixelGrid(false)
	end
	box.over, box.under = piece("ARTWORK", 1, OVER), piece("ARTWORK", 1, UNDERNEATH)
	box.light = piece("ARTWORK", 2, LIGHT)
	box.light:SetDesaturated(true)
	box.light:SetBlendMode("ADD")
	box.light:SetPoint("CENTER", box.fill, "RIGHT", 0, 0)
	local shape = s:CreateMaskTexture()
	shape:SetAtlas(SHAPE, false, nil, nil, CLAMP, CLAMP)
	shape:SetAllPoints(s)
	box.light:AddMaskTexture(shape)
	box.icon = piece("ARTWORK", 0)
	box.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- without the old border in the picture
	for i = 1, 9 do
		local t = piece("ARTWORK", 3)
		t:SetTexelSnappingBias(0)
		t:SetSnapToPixelGrid(false)
		own(t)
		box.metal[i] = t
	end
	box.flash = piece("OVERLAY", 1, FILL)
	box.flash:SetAllPoints(box.fill)
	box.flash:SetBlendMode("ADD")
	box.flash:SetAlpha(0)
	box.flare = box.flash:CreateAnimationGroup()
	local fade = box.flare:CreateAnimation("Alpha")
	fade:SetFromAlpha(0.6)
	fade:SetToAlpha(0)
	fade:SetDuration(0.35)
	fade:SetSmoothing("OUT")
	box.shield = piece("OVERLAY", 2, SHIELD)
	box.name = s:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	box.time = s:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	box.name:SetJustifyH("LEFT")
	box.name:SetWordWrap(false)
	box.time:SetJustifyH("RIGHT")
	box.time:SetPoint("RIGHT", s, "RIGHT", -4, 0)

	-- Its outer edge begins x right of and y over the top left corner of the parent. icon: is there one. time: is there one.
	-- shield: it can have one.
	function box.lay(name, x, y, wide, high, icon, time, shield)
		local look = LOOKS[name]
		local inner = high - 2 * look.edge
		local cell = icon and inner + look.gap or 0
		s:ClearAllPoints()
		s:SetPoint("TOPLEFT", parent, "TOPLEFT", x + look.edge + cell, y - look.edge)
		s:SetSize(wide - 2 * look.edge - cell, inner)
		box.ground:SetAllPoints(s)
		box.tone:SetAllPoints(s)
		box.scene:SetAllPoints(s)
		box.lit:SetAllPoints(s)
		local function at(t, px, py, w, h) -- from the outer corner
			t:SetSize(w, h)
			t:SetPoint("TOPLEFT", s, "TOPLEFT", px - look.edge - cell, look.edge - py)
		end
		at(box.plate, 0, 0, wide, high)
		box.plate:SetShown(not look.metal)
		at(box.icon, look.edge, look.edge, inner, inner)
		box.icon:SetShown(icon)
		at(box.over, look.edge + cell, look.edge, wide - 2 * look.edge - cell, inner * 0.22)
		at(box.under, look.edge + cell, high - look.edge - inner * 0.22, wide - 2 * look.edge - cell, inner * 0.22)
		box.light:SetSize(inner * 0.4, inner * 1.1)
		box.shield:SetSize(inner * 0.62, inner * 0.74) -- on the lower corner of the icon, or at the beginning of the bar
		box.shield:SetPoint("CENTER", s, "BOTTOMLEFT", icon and -look.gap - inner * 0.12 or inner * 0.3, inner * 0.22)
		local font = inner > 16 and "GameFontHighlight" or "GameFontHighlightSmall"
		box.name:SetFontObject(font)
		box.time:SetFontObject(TextStatusBarText or font) -- the numbers in the bars of the frames
		-- The time has a room of its own: how wide its text is may be hidden.
		box.name:SetPoint("LEFT", s, "LEFT", shield and not icon and inner * 0.62 + 3 or 4, 0) -- (clear of the shield)
		box.name:SetPoint("RIGHT", s, "RIGHT", time and -inner * 0.6 - 22 or -4, 0)
		for i = 1, 9 do box.metal[i]:SetShown(look.metal == true and (i < 9 or icon)) end
		if not look.metal then return end
		local info = C_Texture.GetAtlasInfo(METAL) or {}
		local aw, ah = info.width or WIDE_ART, info.height or HIGH_ART
		local cx, cy, n = CUT / aw, CUT / ah, 0
		for i, col in ipairs({ { 0, cx, 0, CUT }, { cx, 1 - cx, CUT, wide - 2 * CUT }, { 1 - cx, 1, wide - CUT, CUT } }) do
			for j, row in ipairs({ { 0, cy, 0, CUT }, { cy, 1 - cy, CUT, high - 2 * CUT }, { 1 - cy, 1, high - CUT, CUT } }) do
				if i ~= 2 or j ~= 2 then
					n = n + 1
					Skin.slice(box.metal[n], METAL, col[1], col[2], row[1], row[2])
					at(box.metal[n], col[3], row[3], col[4], row[4])
				end
			end
		end
		if icon then -- the line between them: a piece of the left edge
			Skin.slice(box.metal[9], METAL, 0, LINE / aw, 0.4, 0.6)
			at(box.metal[9], look.edge + inner - 0.25, look.edge, LINE, inner)
		end
	end

	-- What is behind the name. how: "colour"; "picture": that of the school, or without one a strip of the icon, art (which may be
	-- hidden from us: it is not even asked if it is there); "none".
	function box.show(how, school, art)
		box.tone:SetShown(how == "colour")
		local look, strip = how == "picture" and school and SCHOOLS[school], nil
		if look and not Skin.atlas(look[2]) then look = nil end
		if how == "picture" then strip = art end
		for i, t in ipairs({ box.scene, box.lit }) do
			if look then
				Skin.slice(t, look[2], look[3], look[4], look[5], look[6])
			else
				t:SetTexture(strip)
				t:SetTexCoord(0.1, 0.9, 0.3, 0.7)
			end
			t:SetAlpha((look and DIM or ICON_DIM)[i])
		end
		box.lit:Show()
	end

	-- How solid a texture is, by whether the cast can not be interrupted: true, false or hidden from us.
	local held = false
	local function solid(t, yes, no)
		if not ns.secret(held) then
			t:SetAlpha(held and yes or no)
		elseif t.SetAlphaFromBoolean then
			t:SetAlphaFromBoolean(held, yes, no)
		else
			t:SetAlpha(no)
		end
	end

	-- kind: of COLOURS, or a school.
	function box.colour(kind)
		local c = SCHOOLS[kind] and SCHOOLS[kind][1] or COLOURS[kind]
		box.fill:SetVertexColor(c[1], c[2], c[3])
		box.tone:SetVertexColor(c[1], c[2], c[3])
		solid(box.tone, 0, TONE) -- (after its colour; behind a grey bar there is none)
		box.light:SetVertexColor(0.45 + c[1] * 0.55, 0.45 + c[2] * 0.55, 0.45 + c[3] * 0.55)
	end

	-- on: true, false or hidden from us. shield: is that shown by one too.
	function box.interrupt(on, shield)
		if ns.secret(on) then
			held, on = on, true -- (there it is as solid as the game says)
		else
			on = on == true
			held = on
		end
		solid(box.steady, 1, 0)
		solid(box.shield, 1, 0)
		solid(box.tone, 0, TONE)
		box.steady:SetShown(on)
		box.shield:SetShown(on and shield)
	end

	-- What it looks like, where nothing is cast. how: as in show. yours: the school of what you cast is known.
	function box.sample(name, how, yours)
		s:SetMinMaxValues(0, 1)
		s:SetValue(0.6)
		local school = yours and how ~= "none" and schoolOf(SAMPLE_SPELL) or nil
		box.colour(school or "cast")
		box.show(how, school, SAMPLE)
		box.interrupt(false, false)
		box.light:Show()
		box.icon:SetTexture(SAMPLE)
		box.name:SetText(name)
	end
	return box
end

-- ---------------------------------------------------------------------------------------------
-- The game's pieces under it

local PIECES = { "DropShadow", "TextBorder", "Background", "InterruptGlow", "ChargeGlow", "EnergyGlow", "BorderShield", "Icon", "Border",
	"Flakes01", "Flakes02", "Flakes03", "BaseGlow", "WispGlow", "Sparkles01", "Sparkles02", "Flash", "ChargeFlash", "Spark", "Shine",
	"StandardGlow", "CraftGlow", "ChannelShadow" }

-- on: nothing of them is seen.
local function veil(b, on)
	local bar = b.bar
	if not b.veil then
		if not on then return end
		b.veil, b.veiled = bar:CreateMaskTexture(), {}
		b.veil:SetAtlas(SHAPE, false, nil, nil, CLAMP, CLAMP)
		b.veil:SetSize(1, 1)
		b.veil:SetPoint("BOTTOMRIGHT", bar, "TOPLEFT", -300, 300)
	end
	local function one(tex)
		if type(tex) ~= "table" or type(tex.AddMaskTexture) ~= "function" or (b.veiled[tex] or false) == on then return end
		b.veiled[tex] = on or nil
		if on then tex:AddMaskTexture(b.veil) else tex:RemoveMaskTexture(b.veil) end
	end
	for _, name in ipairs(PIECES) do one(path(bar, name)) end
	one(bar:GetStatusBarTexture())
	Skin.fade(path(bar, "Text"), on)
	Skin.fade(path(bar, "CastTimeText"), on)
end

-- ---------------------------------------------------------------------------------------------
-- The icon of the game's own look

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

local function iconOf(b)
	local cfg = ns.db.frames[b.key]
	local icon = b.icon
	if b.own or not cfg.castIcon then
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

-- ---------------------------------------------------------------------------------------------
-- The time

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

-- Edit Mode's "Show Cast Time" is the game's own line beside the bar: over ours it is the line in the box, whatever ours says.
local function timed(b)
	local cfg = ns.db.frames[b.key]
	if b.own then return cfg.castTime or b.bar.showCastTimeSetting == true end
	return cfg.castTime and not b.bar.showCastTimeSetting
end

-- After everything the game does with the bar: the time of the cast it shows, or none.
local function clock(b)
	if not b.timer or not ns.db then return end
	local on = timed(b)
	local line, other = b.time, b.box.time
	if b.own then line, other = other, line end
	if b.line ~= line then
		b.line = line
		b.timer:SetEnabled(false)
		b.timer:SetFontString(line)
		other:SetText("")
	end
	if on and b.bar.isInEditMode and not (b.bar.casting or b.bar.channeling) then
		b.timer:SetEnabled(false)
		line:SetText("1.5")
		return
	end
	local left = on and duration(b) or nil
	if ns.secret(left) or left then -- (a secret one is there, and may not be asked anything)
		b.timer:SetDuration(left)
		b.timer:SetEnabled(true)
		b.timer:UpdateFontString()
	else
		b.timer:SetEnabled(false)
		line:SetText("")
	end
end

-- ---------------------------------------------------------------------------------------------
-- What is cast. All of these run after the game's own functions of the same meaning, whatever the look is, so that ours is
-- right when it is picked in the middle of a cast.

local function follow(b)
	local s = b.box.bar
	s:SetMinMaxValues(b.bar:GetMinMaxValues())
	s:SetValue(b.bar:GetValue())
end

local function sample(b)
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(SAMPLE_SPELL)
	b.box.sample(name or ns.T(ns.L("Büyü", "Spell")), ns.db.frames[b.key].castArt, b.key == "player")
end

-- The colour of what is cast, and what is behind its name.
local function paint(b)
	local bar, how = b.bar, ns.db.frames[b.key].castArt
	if b.sampled and not (bar.casting or bar.channeling) then return sample(b) end
	if b.stopped or not b.kind then return end
	local school = how ~= "none" and b.school or nil
	b.box.colour(school or b.kind)
	b.box.show(how, school, b.art)
end

local function begins(b)
	local bar, box = b.bar, b.box
	local unit = bar.unit or b.key
	local channel = bar.channeling or bar.reverseChanneling
	if not (bar.casting or channel) then return end
	local name, craft, steady, spell, _
	if channel then
		name, _, _, _, _, craft, steady, spell = UnitChannelInfo(unit)
	else
		name, _, _, _, _, craft, _, steady, spell = UnitCastingInfo(unit)
	end
	b.stopped = nil
	follow(b)
	b.kind, b.school = craft and "craft" or channel and "channel" or "cast", not craft and schoolOf(spell) or nil
	paint(b)
	if craft or b.key == "player" then steady = false end -- (nobody has to interrupt you)
	box.interrupt(steady, true)
	box.light:Show()
	if b.own then veil(b, true) end -- (the fill may be another texture by now)
	-- Opening a chest or picking a herb has no words for the bar: the name of the spell then.
	if not ns.secret(b.words) and (b.words or "") == "" then
		if not ns.secret(name) and (name or "") == "" and not ns.secret(spell) and spell and C_Spell and C_Spell.GetSpellName then
			name = C_Spell.GetSpellName(spell)
		end
		box.name:SetText(name)
	end
end

local function ends(b)
	b.box.light:Hide()
	if b.stopped or not b.bar:IsShown() then return end
	b.box.flare:Stop()
	b.box.flare:Play()
end

local function stops(b)
	local box = b.box
	b.stopped = true
	box.bar:SetMinMaxValues(0, 1)
	box.bar:SetValue(1)
	box.colour("stop")
	box.lit:Hide()
	box.interrupt(false, false)
	box.light:Hide()
end

-- ---------------------------------------------------------------------------------------------
-- Where a target's bar is

local HIGH, STRIP = 10, 12 -- the game's bar, and how far the strip with the spell's name reaches below it
local WIDE = 118           -- with its icon as wide as the two bars over it
local LEAST = 70           -- and at least this without it, next to a big portrait
local GAP = 3              -- to the buffs
local FOOT = 75.5          -- so far down the game's frame is where the buffs begin

-- Ours is one more room of the frame, in units of that: its outer edges are the frame's, and its upper metal lies on the
-- metal of the frame's foot.
local OURS = { x = 21, y = 69, wide = 126, high = 17 }
local END = 3.5 -- so much of it is the metal at its end, past the end of the bars
-- Yours fills the box it has in Edit Mode; under your frame it is a target's.
local MINE = { x = 0, y = 0, wide = 208, high = 23 }
local HANGING = { x = 0, y = 2, wide = 150, high = 17 }

local function place(b)
	if b.key == "player" then return end
	local cfg, bar = ns.db.frames[b.key], b.bar
	local picture, down = ns.HealthBar.under(b.key)
	local x, y, wide, need
	if b.own then
		x, y = OURS.x, OURS.y
		local into = 0 -- how far the portrait reaches into it, wherever that is widest
		for share = 0, 1, 0.5 do into = math.max(into, ns.Portrait.into(b.key, y + OURS.high * share + down)) end
		wide = math.max(LEAST, OURS.wide - (into > 0 and into + END or 0))
		need = OURS.y + OURS.high - FOOT + GAP
	else
		local icon = cfg.castIcon and ICON * cfg.castSize or 18 -- (the game's own: 20, and closer to the bar)
		x, y = 25.5 + icon + SPACE, FOOT
		wide = math.max(LEAST, WIDE - icon - SPACE - ns.Portrait.into(b.key, 76 + down))
		need = math.max(HIGH + STRIP, icon) + GAP
	end
	bar:ClearAllPoints()
	if picture then -- (as the game hangs the buffs: also right for the smaller picture of a small creature)
		bar:SetPoint("TOPLEFT", picture, "BOTTOMLEFT", x - 19 + cfg.castX, 84 - y - down + cfg.castY)
	else
		bar:SetPoint("TOPLEFT", bar:GetParent(), "TOPLEFT", x + cfg.castX, cfg.castY - y)
	end
	bar:SetWidth(wide)
	if b.own then b.box.lay(b.own, 0, 0, wide, OURS.high, cfg.castIcon, timed(b), b.key ~= "player") end
	if b.ghost then b.ghost.look(b.own, wide, OURS.high, b.own and OURS.high - HIGH or STRIP, cfg.castIcon, cfg.castArt) end
	-- The buffs begin where it does. Moved away by hand it needs less of their place, or none.
	local off = math.abs(cfg.castX) >= WIDE or math.abs(cfg.castY) >= need
	ns.HealthBar.lower(b.key, bar:IsShown() and not off and need - cfg.castY or 0)
end

-- ---------------------------------------------------------------------------------------------

local function dress(b)
	local cfg = ns.db.frames[b.key]
	b.own = LOOKS[cfg.castLook] and Skin.atlas(METAL) and Skin.atlas(FILL) and cfg.castLook or nil
	veil(b, b.own ~= nil)
	iconOf(b)
	b.box.bar:SetShown(b.own ~= nil)
	paint(b)
	if b.own and b.key == "player" then
		local at = b.bar.look == "UNITFRAME" and HANGING or MINE
		b.box.lay(b.own, at.x, at.y, at.wide, at.high, cfg.castIcon, timed(b), b.key ~= "player")
	end
end

-- The game decided about its icon (a cast begins, the bar gets another look): ours after it.
local function iconAgain(b)
	if not ns.db then return end
	if b.look ~= b.bar.look then
		b.look = b.bar.look
		dress(b)
	end
	if b.own or not ns.db.frames[b.key].castIcon then return end
	if b.key == "player" and b.bar.isInEditMode and not b.icon:GetTexture() then b.icon:SetTexture(SAMPLE) end
	b.icon:Show()
	b.edge:Show()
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
	b.timer, b.line = newTimer(b.time), b.time
	b.box = CastBar.draw(bar, CastBar.metal(key))
	b.box.bar:Hide()
	b.box.colour("cast")
	b.box.interrupt(false, false)
	bars[key] = b
	if key ~= "player" then -- in front of the action bars, like your own
		bar:SetFrameStrata("HIGH")
		if type(bar.SetFixedFrameStrata) == "function" then bar:SetFixedFrameStrata(true) end
	end

	-- What the game's bar is told is told to ours. Any of it may be a hidden value: it is only handed on.
	bar:HookScript("OnValueChanged", function(_, v) if not b.stopped then b.box.bar:SetValue(v) end end)
	bar:HookScript("OnMinMaxChanged", function(_, from, to) if not b.stopped then b.box.bar:SetMinMaxValues(from, to) end end)
	hooksecurefunc(icon, "SetTexture", function(_, art)
		b.art = art
		b.box.icon:SetTexture(art)
	end)
	local text = path(bar, "Text")
	if text then
		hooksecurefunc(text, "SetText", function(_, words)
			b.words = words
			b.box.name:SetText(words)
		end)
	end
	for name, fn in pairs({ HandleCastStart = begins, HandleCastDelayed = begins, UpdateInterruptibleState = begins,
		PlayFinishAnim = ends, PlayInterruptAnims = stops }) do
		if type(bar[name]) == "function" then hooksecurefunc(bar, name, function() guarded(fn, b) end) end
	end

	if type(bar.UpdateIconShown) == "function" then hooksecurefunc(bar, "UpdateIconShown", function() guarded(iconAgain, b) end) end
	if type(bar.UpdateShownState) == "function" then -- in and out of Edit Mode
		hooksecurefunc(bar, "UpdateShownState", function()
			if bar.isInEditMode or b.sampled then
				b.sampled = bar.isInEditMode
				if b.sampled and not (bar.casting or bar.channeling) then guarded(sample, b) end
				guarded(iconAgain, b)
				guarded(clock, b)
			end
		end)
	end
	if type(bar.SetCastTimeTextShown) == "function" then
		hooksecurefunc(bar, "SetCastTimeTextShown", function()
			if not ns.db then return end
			guarded(dress, b)
			guarded(clock, b)
			guarded(place, b)
		end)
	end
	if type(bar.HookScript) == "function" then bar:HookScript("OnEvent", function() guarded(clock, b) end) end
	if key ~= "player" and type(bar.AdjustPosition) == "function" then
		local function again() if ns.db then guarded(place, b) end end
		hooksecurefunc(bar, "AdjustPosition", again)
		bar:HookScript("OnShow", again) -- (the script has the game's own function, without the hook)
		bar:HookScript("OnHide", again)
		guarded(function() b.ghost = ns.EditMode.castBox(key, bar, bar:GetParent()) end, b)
	end
end

-- Its metal is that of the frame it belongs to, yours too: in the theme, black, or in the gold or silver of your elite frame.
function CastBar.metal(key)
	return function(tex) ns.UnitFrames.plate(tex, key, true) end
end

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
