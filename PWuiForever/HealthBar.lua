local ADDON, ns = ...

-- The name and the health bar as one: the bar of you, your target and your focus reaches up over the strip of the name, so
-- it is more than twice as tall and the name stands in it (`bigHealth` of ns.FRAME_OPTIONS, in db.frames[key]). With it
-- come two more: how tall the bar of mana, rage or energy is (`manaTall`), which grows downwards, the foot of the frame
-- going with it, and never touches the health bar; and what is between the two bars (`between`).
--
-- The bars, their pictures and their shapes stay the game's; only how tall they are is ours. In the frame's picture the two
-- rooms are 14 and 13 high with an edge of the metal between them. The bar covers that edge as far as it is full, and a
-- ground of ours, the game's picture behind a cast bar, covers it where the bar is empty.
--
-- The bars are protected, each by its own template: they are changed out of a fight only. The game lays a target's bar anew
-- at every change of target, in a fight too, but never touches how tall it is nor the corner we hold its box by. What it does
-- set again are the shape and a text, which are free: ours over them each time. Yours it makes low again (a vehicle, a third
-- bar, a reload): in a fight a bar of ours then stands over it, as tall as yours was, until the fight ends (stand).
--
-- How much is left has to be seen at a glance: what is empty is nearly black in every theme, a bar in a colour has a bright
-- picture (bright), a light stands at its end (light), and what is empty turns red when little is left (`lowHealth`, warn).
local Skin = ns.Skin
local path = Skin.path

local GROUND = "UI-CastingBar-Background"
local BRIGHT = "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health-Status"
local LIGHT = "UI-CastingBar-Pip"
local RED = "widgetstatusbar-fill-white"
local CLAMP = "CLAMPTOBLACKADDITIVE"

local HealthBar = {}
-- key -> { key, box, bar, mask, texts, numbers = the mana bar's, clear = both are out of the portrait's way, art, picture,
-- mana, below, ground, under, red, foot, stand, on = the bar is tall now: how far the foot of the frame is down, edge = what
-- is between the bars, last = where the game's own bar ends, made tall by us }
local frames = {}

-- Numbers in the units of the game's frame (232 x 100), from its top. What is seen of the two bars: from the top of the
-- name's strip to the end of the health bar's room, and the mana bar, 10 high; `meet`: the middle of the metal between them.
local MINE = { x = 89, wide = 119, first = 28.5, last = 59.5, meet = 60.4, mana = 61, foot = 71 }
local THEIRS = { x = 25.5, wide = 118, first = 27, last = 57.3, meet = 58.4, mana = 60, foot = 70 }
local MANA = 10

-- In the game's own picture of a health bar 13 of its 20 are seen, from 3.5 to 16.5; the shape is cut 6 above the bar and is
-- 32 high. So: where the top of a bar is and how tall it is when it is to be seen from `first` to `last`.
function HealthBar.room(first, last)
	local tall = (last - first) * 20 / 13
	return first - tall * 3.5 / 20, tall
end

-- With the settings of a frame: where its health bar ends, where its mana bar begins and ends, and how far that is down.
-- (The shape of a mana bar is soft at its top: it begins 1 higher than it is seen.)
function HealthBar.rooms(key, at, down)
	local cfg = ns.db.frames[key]
	at = at or MINE
	down = down or type(cfg.manaTall) == "number" and math.max(0, (cfg.manaTall - 1) * MANA) or 0
	local last, top = at.last, at.mana
	if cfg.between == "none" then
		last, top = at.meet, at.meet - 1
	elseif cfg.between == "line" then
		last, top = at.meet - 0.4, at.meet + 0.1
	end
	return last, top, at.foot + down, down
end

-- ---------------------------------------------------------------------------------------------
-- The foot of the frame, lower than the game has it: its lower edge once more, cut out of the game's own picture. Only the
-- outer corner is there to be cut, the one at the portrait is its mirror image.

-- In the units of the game's frame: how big the picture is (its middle is the frame's), the strip with that corner, where
-- its mirror image goes, the edge between the two, and where the edge begins.
local FEET = {
	player = { wide = 198, high = 71, near = 204, far = 82, from = 93, to = 204, edge = 69.5 },
	target = { wide = 194, high = 68, near = 19, far = 138.5, from = 30, to = 138.5, edge = 67.5 },
}
local STRIP, EDGE = 11, 6.5 -- how wide the strip and how high the edge is
-- The pictures that have this foot. A small creature's has no room for mana.
local HAS_FOOT = {
	["ui-hud-unitframe-player-portraiton"] = true, ["ui-hud-unitframe-target-portraiton"] = true,
	["ui-hud-unitframe-target-rare-portraiton"] = true,
}

function HealthBar.footed(art)
	return type(art) == "string" and not ns.secret(art) and HAS_FOOT[art:lower():gsub("%-c60$", "")] == true
end

-- x, y: where `parent` begins, if that is not as big as the game's frame.
function HealthBar.foot(parent, kind, x, y)
	local f, list = FEET[kind], {}
	x, y = x or 0, y or 0
	for i = 1, 5 do
		list[i] = parent:CreateTexture(nil, "BACKGROUND", nil, 5)
		list[i]:SetTexelSnappingBias(0) -- as the picture it continues
		list[i]:SetSnapToPixelGrid(false)
		list[i]:Hide()
	end
	local foot = { list = list }
	function foot.lay(art, down)
		if not (down > 0 and HealthBar.footed(art) and Skin.atlas(art)) then
			for i = 1, #list do list[i]:Hide() end
			return
		end
		local info = C_Texture.GetAtlasInfo(art)
		local wide, high = info.width or f.wide, info.height or f.high
		local left, top = 116 - wide / 2, 50 - high / 2
		local function piece(i, x1, x2, y1, y2, to, at, tall, mirrored)
			local a, b = (x1 - left) / wide, (x2 - left) / wide
			if mirrored then a, b = b, a end
			Skin.slice(list[i], art, a, b, (y1 - top) / high, (y2 - top) / high)
			list[i]:SetSize(x2 - x1, math.max(tall, 0.1))
			list[i]:SetPoint("TOPLEFT", parent, "TOPLEFT", to - x, y - at)
			list[i]:SetShown(tall > 0)
		end
		local a, b, edge, low = f.near, f.near + STRIP, f.edge, f.edge + down
		piece(1, a, b, edge - 5, edge - 1.5, a, edge - 3.5, down + 3.5)          -- the outer side
		piece(2, a, b, edge, edge + EDGE, a, low, EDGE)                          -- its corner
		piece(3, a, b, edge - 5, edge - 1.5, f.far, edge + 1.5, down - 1.5, true) -- the side at the portrait
		piece(4, a, b, edge, edge + EDGE, f.far, low, EDGE, true)                -- its corner
		piece(5, f.from, f.to, edge, edge + EDGE, f.from, low, EDGE)             -- the edge between them
	end
	return foot
end

-- ---------------------------------------------------------------------------------------------
-- How much is left. (For our party frames too: Party.lua.)

-- The game's picture of a health bar is green. With the green taken out of it, to be coloured, it was hardly brighter than
-- an empty bar. The game has a grey one made for that: it takes the place of the green one while the bar has a colour of
-- ours, cut to the same shape by the green one.
local pictures = setmetatable({}, { __mode = "k" }) -- the fill of a bar -> { bar, art = the game's picture, cut, light, on }
local laying = false

local function swap(fill, art)
	laying = true
	fill:SetAtlas(art)
	laying = false
end

-- over: the bar whose shape it has, when that is another one.
local function pictureOf(bar, over)
	local fill = type(bar.GetStatusBarTexture) == "function" and bar:GetStatusBarTexture()
	if not fill then return nil end
	local p = pictures[fill]
	if not p then
		local art = fill:GetAtlas()
		if type(art) ~= "string" or ns.secret(art) then return nil end
		p = { bar = bar, art = art, cut = bar:CreateMaskTexture() }
		pictures[fill] = p
		p.cut:SetAllPoints(over or bar)
		p.cut:SetAtlas(art, false, nil, nil, CLAMP, CLAMP)
		-- Another picture (a small creature, a vehicle): the new shape, and ours over it again.
		hooksecurefunc(fill, "SetAtlas", function(self, new)
			if laying or type(new) ~= "string" then return end
			p.art = new
			p.cut:SetAtlas(new, false, nil, nil, CLAMP, CLAMP)
			if p.on then swap(self, BRIGHT) end
		end)
	end
	return p, fill
end

function HealthBar.bright(bar, on, over)
	local p, fill = pictureOf(bar, over)
	on = on and Skin.atlas(BRIGHT) and true or false
	if not p or (p.on or false) == on then return end
	p.on = on
	swap(fill, on and BRIGHT or p.art)
	if on then fill:AddMaskTexture(p.cut) else fill:RemoveMaskTexture(p.cut) end
end

-- The light at the end of the health. The shape of the bar hides it on a full one and on an empty one.
function HealthBar.light(bar, on, high)
	local p, fill = pictureOf(bar)
	if not p then return end
	if on and not p.light and Skin.atlas(LIGHT) then
		p.light = bar:CreateTexture(nil, "ARTWORK", nil, 3) -- over the fill, under the numbers
		p.light:SetAtlas(LIGHT)
		p.light:SetDesaturated(true)
		p.light:SetBlendMode("ADD")
		p.light:SetAlpha(0.7)
		p.light:SetPoint("CENTER", fill, "RIGHT", 0, 0)
		p.light:AddMaskTexture(p.cut)
	end
	if not p.light then return end
	p.light:SetShown(on)
	if on then p.light:SetSize(3.2, high) end
end

function HealthBar.empty(g)
	g:SetDesaturated(true)
	g:SetVertexColor(0.24, 0.24, 0.24)
	return g
end

function HealthBar.red(g)
	g:SetAtlas(RED)
	g:SetVertexColor(0.62, 0.06, 0.04)
	g:SetAlpha(0)
	return g
end

-- How red what is empty is: from half of the health on, all of it at a quarter, not at all on the dead. In a fight the
-- health is a hidden number: the game makes of it how solid the red is, and that is only handed on.
local curve
local function redden(g, unit) g:SetAlpha(UnitHealthPercent(unit, true, curve)) end

function HealthBar.warn(g, unit, on)
	if curve == nil then
		curve = false
		if C_CurveUtil and C_CurveUtil.CreateCurve and type(UnitHealthPercent) == "function" then
			curve = C_CurveUtil.CreateCurve()
			for _, p in ipairs({ { 0, 0 }, { 0.001, 0.85 }, { 0.25, 0.85 }, { 0.5, 0 }, { 1, 0 } }) do curve:AddPoint(p[1], p[2]) end
		end
	end
	if not (on and curve and pcall(redden, g, unit)) then g:SetAlpha(0) end
end

-- Yours, and of a target only a friend's: an enemy with little left is no warning.
local function ally(unit)
	if unit == "player" then return true end
	local ok, friend = pcall(UnitIsFriend, "player", unit)
	return ok and not ns.secret(friend) and friend == true
end

local function warn(key)
	local b = frames[key]
	if not b or not b.red or b.on == nil or not ns.db then return end
	local unit = b.bar.unit or key
	HealthBar.warn(b.red, unit, ns.db.frames[key].lowHealth and ally(unit))
end

-- ---------------------------------------------------------------------------------------------
-- How tall the bars are

-- The mana bar and its shape, from `top` to `foot`; without them the game's own. A target's hangs from the foot of the
-- health bar's box. That foot is never moved: the game puts it back at every change of target, in a fight too.
local function mana(b, at, top, foot)
	local m = b.mana
	if not m then return end
	local high, up = top and foot - top or MANA, top and at.mana - top or 0
	local k = high / MANA
	m.bar:SetHeight(high)
	m.bar:SetPoint(m.point[1], m.point[2], m.point[3], m.point[4], m.point[5] + up)
	m.mask:SetHeight(m.high * k)
	m.mask:SetPoint(m.cut[1], m.cut[2], m.cut[3], m.cut[4], m.cut[5] * k)
	if m.full then m.full:SetHeight(high) end
end

local lay = {} -- key -> function(b), out of a fight; b.last: where the health bar ends, nil for the game's own

function lay.player(b)
	local top, tall = 43, 20
	if b.last then top, tall = HealthBar.room(MINE.first, b.last) end
	b.bar:SetHeight(tall)
	b.bar:SetPoint("TOPLEFT", b.box, "TOPLEFT", 0, 46 - top)
	b.mask:SetHeight(tall * 1.6)
	b.mask:SetPoint("TOPLEFT", b.bar, "TOPLEFT", -2, tall * 0.3)
end

-- How far the portrait reaches into the bars at a height of the frame (Portrait.lua): the texts keep clear of it.
local function into(key, y) return ns.UnitFrames.face("into", key, y) or 0 end

-- And beside the numbers of the two bars: as far for both, so that they stand in one line next to a round one.
local function reach(key)
	local mine = key == "player"
	return math.max(into(key, mine and 53.5 or 51.5), into(key, mine and 66 or 65))
end

-- What the game sets again in a fight: the shape of the bar, and where its texts are in the taller box.
local function shape(b)
	local tall, down = 20, 0
	if b.last then
		local top
		top, tall = HealthBar.room(THEIRS.first, b.last)
		down = (top + 3 + 59) / 2 - 51.5 -- from the middle of the box to where the numbers are to be
	end
	b.mask:SetSize(128, tall * 1.6)
	b.mask:SetPoint("TOPLEFT", b.box, "TOPLEFT", -1, 3 + tall * 0.3)
	local over = reach(b.key)
	for point, list in pairs(b.texts) do
		for i = 1, #list do
			list[i]:SetPoint(point, b.box, point, point == "LEFT" and 2 or point == "RIGHT" and -3 - over or -over / 2, down)
		end
	end
end

-- The numbers on both bars, clear of the portrait: its shape or its size is another one now.
function HealthBar.texts(key)
	local b = frames[key]
	if not b then return end
	local mine = key == "player"
	local over = reach(key)
	if over == 0 and not b.clear then return end -- they are where the game has them
	b.clear = over > 0
	if mine then
		for _, t in ipairs(b.texts.LEFT) do t:SetPoint("LEFT", b.box, "LEFT", 2 + over, 0) end
		for _, t in ipairs(b.texts.CENTER) do t:SetPoint("CENTER", b.box, "CENTER", over / 2, 0) end
	else
		shape(b)
	end
	for name, p in pairs(b.numbers) do -- (where the game has them: its numbers for the player, for a target)
		local x = mine and (p[1] == "LEFT" and 2 + over or p[1] == "RIGHT" and -2 or over / 2)
			or not mine and (p[1] == "LEFT" and 6 or p[1] == "RIGHT" and -7 - over or -over / 2)
		p[2]:SetPoint(p[1], b.mana.bar, p[1], x, 0)
	end
end

function lay.target(b)
	local top, tall = nil, 20
	if b.last then top, tall = HealthBar.room(THEIRS.first, b.last) end
	b.box:ClearAllPoints()
	if top then b.box:SetPoint("TOPLEFT", b.art, "TOPLEFT", 21, -top - 3) end -- the game puts the bar 3 over its box
	b.box:SetPoint("BOTTOMRIGHT", b.art, "LEFT", 147, -9) -- the game's own
	b.bar:SetHeight(tall)
	shape(b)
end
lay.focus = lay.target

-- nil: the game's own; else how far down the foot of the frame is, and what is between the bars.
local function wanted(key)
	if key == "player" and PlayerFrame.state == "vehicle" then return nil end -- another picture, with other rooms
	local cfg = ns.db.frames[key]
	if cfg.bigHealth ~= true then return nil end
	local _, _, _, down = HealthBar.rooms(key)
	-- A druid in a form has their mana under the bar of that form: another picture, with a third room where ours would be.
	if key == "player" and PlayerFrame.activeAlternatePowerBar then down = 0 end
	return down, cfg.between
end

local function ground(b)
	local g = b.art:CreateTexture(nil, "BACKGROUND", nil, 3)
	g:SetAtlas(GROUND)
	return HealthBar.empty(g)
end

local function put(g, b, x, y, w, h)
	g:SetSize(w, h)
	g:SetPoint("TOPLEFT", b.art, "TOPLEFT", x, -y)
end

-- What the game hangs under a frame goes down with its foot: a target's buffs, and under your frame the totems and the pet.
local function hang(b)
	local region, p = b.below, b.hung
	local down = (b.on or 0) + (b.room or 0)
	if not region or not p or p[1]:find("^BOTTOM") then return end -- (buffs over the frame)
	if down == 0 and not b.moved then return end -- it is where the game has it
	if InCombatLockdown() and region:IsProtected() then
		b.late = true
		return
	end
	b.late, b.moved = nil, down > 0
	pcall(region.SetPoint, region, p[1], p[2], p[3], p[4], p[5] - down)
end

-- For the cast bar that stands under a target's mana bar (CastBar.lua): the picture of the frame, and how far its foot is down.
function HealthBar.under(key)
	local b = frames[key]
	if b then return b.picture, b.on or 0 end
	return nil, 0
end

-- While it is there the buffs are so much lower.
function HealthBar.lower(key, room)
	local b = frames[key]
	if not b or (b.room or 0) == room then return end
	b.room = room
	hang(b)
end

-- The pictures behind the bars. Nothing here is protected: it follows the game in a fight too.
local function dress(key)
	local b = frames[key]
	local art = b.picture and b.picture:GetAtlas()
	local down = HealthBar.footed(art) and b.on or 0
	ns.UnitFrames.lower(key, down)
	if not b.ground then return end
	local on = b.on ~= nil
	b.ground:SetShown(on)
	b.red:SetShown(on)
	b.under:SetShown(on and HealthBar.footed(art) and (down > 0 or b.edge ~= "metal"))
	b.foot.lay(art, down)
end

-- The game laid the bars anew, as low as they were: so are ours until they are done again.
local function off(key)
	local b = frames[key]
	b.on, b.anew = nil, true
	dress(key)
	if b.ground then HealthBar.light(b.bar, false) end
end

-- The pictures of ours behind the bars, made once.
local function pieces(key)
	local b = frames[key]
	if b.ground then return end
	b.ground, b.under = ground(b), ground(b)
	b.red = HealthBar.red(b.art:CreateTexture(nil, "BACKGROUND", nil, 4))
	b.foot = HealthBar.foot(b.art, key == "player" and "player" or "target")
	for _, tex in ipairs(b.foot.list) do
		if key == "player" then ns.UnitFrames.plate(tex) else Skin.dark(tex, "unit") end
	end
end

-- Where they are, and the light at the end of `bar`, with a health bar down to `last`.
local function behind(b, at, bar, last, foot, between)
	local high = last - at.first
	put(b.ground, b, at.x, at.first, at.wide, high)
	put(b.red, b, at.x, at.first, at.wide, high)
	local from = between == "metal" and at.mana or last
	put(b.under, b, at.x, from, at.wide, foot - from)
	HealthBar.light(bar, true, high + 4)
end

local function fill(b)
	local unit = b.bar.unit or "player"
	b.stand:SetMinMaxValues(0, UnitHealthMax(unit)) -- (hidden numbers in a fight: only handed on)
	b.stand:SetValue(UnitHealth(unit))
end

-- Your bar in a fight, while the game's own is low and nobody but the game may move it: one of ours over it, which is free.
-- The mana bar and the foot of the frame are the game's until the fight ends.
local function stand()
	local b = frames.player
	local low, between = wanted("player")
	if not low then
		if b.stand then b.stand:Hide() end
		if b.on then
			b.on = nil
			dress("player")
		end
		return
	end
	pieces("player")
	if not b.stand then
		local s = CreateFrame("StatusBar", nil, b.box)
		s.unit = "player"
		local tex = s:CreateTexture(nil, "BACKGROUND", nil, 1) -- over the game's, under the numbers and the name
		s:SetStatusBarTexture(tex)
		tex:SetAtlas("UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health")
		b.stand = s
	end
	local last, _, foot = HealthBar.rooms("player", MINE, 0)
	local top, tall = HealthBar.room(MINE.first, last)
	b.stand:SetFrameLevel(b.bar:GetFrameLevel())
	b.stand:SetSize(124, tall)
	b.stand:SetPoint("TOPLEFT", b.box, "TOPLEFT", 0, 46 - top)
	b.on, b.edge = 0, between
	behind(b, MINE, b.stand, last, foot, between)
	fill(b)
	ns.UnitFrames.paint(b.stand, "player")
	b.stand:Show()
	dress("player")
	warn("player")
end

local function refresh(key)
	local b = frames[key]
	if not b then return end
	if not b.waiting then
		local down, edge = wanted(key)
		if b.on == down and b.edge == edge and not b.anew and not b.late then return end
		b.waiting = true
		ns.afterCombat(function()
			b.waiting = nil
			if b.stand then b.stand:Hide() end
			local at = key == "player" and MINE or THEIRS
			local low, between = wanted(key)
			if low then pieces(key) end
			local own = b.anew and b.last == nil and low == nil -- the game has just laid it itself
			local top, foot
			b.on, b.edge, b.anew, b.last = low, between, nil, nil
			if low then b.last, top, foot = HealthBar.rooms(key, at, low) end
			if not own then lay[key](b) end
			mana(b, at, top, foot)
			hang(b)
			if low then
				behind(b, at, b.bar, b.last, foot, between)
			elseif b.ground then
				HealthBar.light(b.bar, false)
			end
			dress(key)
			warn(key)
		end)
	end
	if b.waiting and key == "player" and (b.anew or b.last == nil) then stand() end
end

-- Where a region hangs, or nil: the game may hide that too, as that of a text with a hidden number in it.
local function home(region)
	local p = { region:GetPoint(1) }
	for i = 1, 5 do
		if ns.secret(p[i]) then return nil end
	end
	return p[5] and p or nil
end

local TEXTS = { LeftText = "LEFT", RightText = "RIGHT", HealthBarText = "CENTER", DeadText = "CENTER", UnconsciousText = "CENTER" }

local function add(key, art, content)
	local box = path(content, "HealthBarsContainer")
	local bar, mask = path(box, "HealthBar"), path(box, "HealthBarMask")
	if not (bar and mask and art and type(art.CreateTexture) == "function") or not Skin.atlas(GROUND) then return end
	local b = { key = key, box = box, bar = bar, mask = mask, numbers = {}, art = art, picture = path(art, "FrameTexture"),
		texts = { LEFT = {}, RIGHT = {}, CENTER = {} } }
	for name, point in pairs(TEXTS) do
		local text = path(box, name)
		if text then table.insert(b.texts[point], text) end
	end
	local power = path(content, "ManaBarArea", "ManaBar") or path(content, "ManaBar")
	local cut = path(power, "ManaBarMask")
	local shaped, hung = cut and home(cut), power and home(power)
	if shaped and hung and not ns.secret(cut:GetHeight()) then
		b.mana = { bar = power, mask = cut, high = cut:GetHeight(), cut = shaped, point = hung, full = path(power, "FullPowerFrame") }
		for name, point in pairs({ LeftText = "LEFT", RightText = "RIGHT", ManaBarText = "CENTER" }) do
			local text = path(power, name)
			if text then b.numbers[name] = { point, text } end
		end
	end
	frames[key] = b
	for _, script in ipairs({ "OnValueChanged", "OnMinMaxChanged" }) do
		bar:HookScript(script, function()
			if b.stand and b.stand:IsShown() then fill(b) end
			warn(key)
		end)
	end
end

-- What hangs under the frame of `key`: the game has just put it there, by the call with this name.
local function below(key, region, where, call)
	local b = frames[key]
	if not b or type(region) ~= "table" or type(where[call]) ~= "function" then return end
	b.below, b.hung = region, home(region)
	hooksecurefunc(where, call, function()
		b.hung = home(region) or b.hung
		hang(b)
		if b.late and ns.db then refresh(key) end
	end)
end

function HealthBar.setup()
	add("player", path(PlayerFrame, "PlayerFrameContainer"), path(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentMain"))
	if frames.player and type(PlayerFrame_UpdateHealthBarVisuals) == "function" then
		hooksecurefunc("PlayerFrame_UpdateHealthBarVisuals", function() -- for you, or for a vehicle
			off("player")
			if ns.db then refresh("player") end
		end)
	end
	if frames.player and frames.player.mana and type(PlayerFrame_UpdateManaBarVisuals) == "function" then
		hooksecurefunc("PlayerFrame_UpdateManaBarVisuals", function()
			local m = frames.player.mana
			local high = m.mask:GetHeight()
			if not ns.secret(high) then m.high = high end
			m.point = home(m.bar) or m.point
			m.mask:SetPoint(unpack(m.cut, 1, 5)) -- the game gives the shape its size again, not its place
			off("player")
			if ns.db then refresh("player") end
		end)
	end
	if type(GetPlayerBottomManagedFrameContainer) == "function" then
		below("player", GetPlayerBottomManagedFrameContainer(), _G, "PlayerFrame_ToPlayerArt")
	end
	for key, f in pairs({ target = TargetFrame, focus = FocusFrame }) do
		add(key, path(f, "TargetFrameContainer"), path(f, "TargetFrameContent", "TargetFrameContentMain"))
		local b = frames[key]
		if b and type(f.UpdateHealthBarVisuals) == "function" then
			hooksecurefunc(f, "UpdateHealthBarVisuals", function()
				if b.on or b.clear then shape(b) end -- (0 counts as on)
				warn(key)
			end)
		end
		if b and b.picture then
			hooksecurefunc(b.picture, "SetAtlas", function() dress(key) end) -- a rare one, a small creature
			below(key, path(f, "TargetFrameContent", "TargetFrameContentContextual", "Auras"), f, "AnchorAuraContainer")
		end
	end
end

function HealthBar.apply()
	for key in pairs(frames) do
		refresh(key)
		warn(key)
	end
end

-- Is the bar of this frame one with its name, as far as the settings go (the name is drawn for it then: UnitFrames.lua).
function HealthBar.has(key) return frames[key] ~= nil and ns.db.frames[key].bigHealth == true end

ns.HealthBar = ns.module("HealthBar", HealthBar)
