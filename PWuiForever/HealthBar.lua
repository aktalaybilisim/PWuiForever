local ADDON, ns = ...

-- The name and the health bar as one: the bar of you, your target and your focus reaches up over the strip of the name, so
-- it is more than twice as tall and the name stands in it (`bigHealth` of ns.FRAME_OPTIONS, in db.frames[key]). With it
-- come two more: how tall the bar of mana, rage or energy is (`manaTall`), which grows downwards, the foot of the frame
-- going with it, and never touches the health bar; and what is between the two bars (`between`).
--
-- The bars, their pictures and their shapes stay the game's; how big they are is ours. In the frame's picture there are three
-- rooms, for the name, the health and the mana, with an edge of the metal between them. The two bars fill all of it from side
-- to side: they reach a little under the metal round them, so that the dark edge and the round corners of their pictures are
-- out of sight, and that metal is drawn over them once more (rim). A ground of ours, the game's picture behind a cast bar, is
-- behind both, where they are empty. Along the metal the bars go dark in the game's own soft shadow (shade), as if they lay in
-- the frame, not on it.
--
-- The bars are protected, each by its own template: they are changed out of a fight only. The game lays a target's bar anew
-- at every change of target, in a fight too, but never touches how tall it is nor the corner we hold its box by. What it does
-- set again are the shape and a text, which are free: ours over them each time. Yours it makes low again (a vehicle, a third
-- bar, a reload): in a fight a bar of ours then stands over it, as tall as yours was, until the fight ends (stand).
--
-- How much is left has to be seen at a glance: what is empty is nearly black in every theme, a bar in a colour has a bright
-- picture (bright), a light stands at its end (light), and what is empty turns red when little is left (`lowHealth`, warn).
-- With every change that light flares up, and what was lost stays for a moment and runs out (`trail`).
--
-- The bars of a target and a focus fill from the portrait outwards, to the left, as the mirror image of yours (`outwards`); the
-- game has all of them fill to the right.
--
-- Some themes (`shape`, ns.BOXED) do not use the game's picture of the frame: their bars have a box of their own (LOOKS), with
-- the name always in the health.
local Skin = ns.Skin
local path = Skin.path

local GROUND = "UI-CastingBar-Background"
-- The bright pictures: of a bar in a big frame, in the same place of its picture as the green one, and of the small ones.
local BRIGHT, BRIGHT_SMALL = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Status", "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health-Status"
local LIGHT = "Interface\\RaidFrame\\Shield-Overshield" -- the game's light at the end of a bar with a shield: here without its blue
local RED = "widgetstatusbar-fill-white"
local CLAMP = "CLAMPTOBLACKADDITIVE"

local HealthBar = {}
-- key -> { key, box, bar, mask, cut = the game's shape of it, texts, numbers = the mana bar's, clear = both are moved, art,
-- main = whose textures are over the bars, picture, mana, below, ground, under, red, foot, rim, stand, on = the bar is tall now:
-- how far the foot of the frame is down, edge = what is between the bars, laid = where everything is (HealthBar.measure), tall =
-- the same for the game's own bar, made tall by us, closed = the box is closed at the portrait (Portrait.lua) }
local frames = {}

-- Numbers in the units of the game's frame (232 x 100), from its top left corner. The inside of the box, up to where the bright
-- metal round it begins (the dark line along it is a gap to the eye: the bars cover it): x to `to`, first to foot; the edge
-- between health and mana: last to mana, `meet` its middle. health, power: where the game
-- has the two bars and their shapes (x, y, wide, high). seen: which part of the pictures of the two bars is one colour from side to
-- side (from, to, of; from, to, of). rail: the inner edge of the metal at both sides, two strips of it; clean: the rows where
-- nothing joins them; joint: from here on the edge between health and mana does. mirror, side: Portrait.lua closes the box at
-- the portrait by the mirror image of its other end; where that is, x is mirror - x.
local MINE = { x = 88, to = 210.5, first = 27.5, last = 60.2, meet = 60.4, mana = 61.8, foot = 71,
	health = { 87, 43, 124, 20 }, healthCut = { 85, 37, 128, 32 }, power = { 87, 61, 124, 10 },
	seen = { { 2, 122, 124, 4, 16.25, 20 }, { 2, 122, 124, 1.25, 9, 10 } },
	rail = { { 86.5, 88 }, { 210.5, 212 } }, clean = { 34, 38 }, joint = 57.5, mirror = 298.5, side = 1, wide = 198, high = 71, low = 0 }
local THEIRS = { x = 23, to = 145, first = 25.5, last = 58.2, meet = 58.4, mana = 59.8, foot = 69,
	health = { 21, 41, 126, 20 }, healthCut = { 20, 35, 128, 32 }, power = { 17, 60, 134, 10 },
	seen = { { 3, 123, 126, 4, 16.25, 20 }, { 7, 127, 134, 1.25, 9, 10 } },
	rail = { { 21.5, 23 }, { 145, 146.5 } }, clean = { 32, 36 }, joint = 55.5, mirror = 168, side = 2, wide = 194, high = 68, low = 0 }
-- A druid in a form: a picture with a third room under the mana, all of it half a unit lower.
local THIRD = setmetatable({ first = 28, last = 60.7, meet = 60.9, mana = 62.3, foot = 72, joint = 58, high = 74, low = 1.5,
	art = "UI-HUD-UnitFrame-Player-PortraitOn-ClassResource" }, { __index = MINE })
local MANA = 10
local UNDER = 1 -- so far do the bars reach under the metal
local PAD = 4   -- and so far are the numbers from it
-- What the two are cut to: all of this one is open, so its size is what is seen. (The game's own shapes of these bars have an
-- edge round what they let through, and there are two of each name: Forever's are narrower.)
local SHAPE = "SquareMask"
HealthBar.SHAPE = SHAPE

-- Where a picture goes, and how big it is, when the part `p` of it is to be seen from x1 to x2 and from y1 to y2.
local function fit(p, x1, x2, y1, y2)
	local kx, ky = (x2 - x1) / (p[2] - p[1]), (y2 - y1) / (p[5] - p[4])
	return { x1 - p[1] * kx, y1 - p[4] * ky, p[3] * kx, p[6] * ky }
end

-- The themes with a box of their own (ns.BOXED; their portraits: Portrait.lua). On your side of the game's frame, in its units; a
-- target's is the mirror image, just as high, so that the two are level. x to `to`: the bars from side to side; first, meet,
-- foot: the health's top, where it meets the mana, the mana's foot; name, number: the middle of the two lines of text in the
-- health; under: the mana has a box of its own, { x, to, top }; lean: how much further in the outer end is with every unit down;
-- deep, low: how high the shadow is over the health and over the mana; rim: how wide its line is; hollow: its box has no ground, ours is behind the bars.
-- x is where they begin at the latest: they reach under the ring of the portrait, by `tuck` at the corner that is the furthest
-- from it (tucked).
local FULL = 232 -- how wide the game's frame is
local LOOKS = {
	shadow = { x = 80, to = 212, first = 27, meet = 59.5, foot = 71, name = 36.5, number = 50.5, deep = 9, low = 4.5, rim = 2.5, hollow = true, tuck = 1.5 },
	cut = { x = 78, to = 212, first = 27, meet = 59, foot = 71, name = 36.5, number = 50.3, deep = 8, low = 4, rim = 3.2, tuck = 5 },
	step = { x = 76, to = 214, first = 25, meet = 56, foot = 71.5, under = { 74, 192, 60.5 }, name = 34, number = 47.8, deep = 8, low = 4, rim = 3.2, tuck = 5 },
	blade = { x = 78, to = 216, first = 26, meet = 58.5, foot = 71, lean = 0.55, name = 35.5, number = 49.2, deep = 8, low = 4, rim = 2.5, hollow = true, tuck = 2 },
}
local SOFT = "mainpet-healthbarframe" -- a thin black line that runs out softly on both sides
local BOX = "common-stat-bar-BG"      -- Forever's own box for a bar: a thin line, its corners cut, in a soft shadow
local OPEN = "talents-animations-mask-full" -- a large one, all of it open: a turned one of it has a sharp edge
-- Shapes with the corners cut like that box, for a tall bar and for a low one: which part of the picture is open.
local CORNERS, CORNERS_LOW = { "common-stat-bar-Mask", { 13, 121, 134, 13, 43, 58 } }, { "common-stat-bar-heavy-Mask", { 0, 228, 228, 0, 20, 20 } }

-- The theme of this name, if its bars have a box of their own that this client can draw.
function HealthBar.look(name)
	return ns.BOXED[name] and LOOKS[name] and Skin.atlas(name == "shadow" and SOFT or BOX) and name or nil
end

local function mirror(theirs, a, b)
	if theirs then return FULL - b, FULL - a end
	return a, b
end

-- The box L as it is with a portrait of this size at this place (m: Portrait.measure): whatever they are, nothing is seen
-- between the bars and its ring. Where the ring does not reach up or down to a corner of the box, the end of that is seen
-- beside it, just as it is; where it does, the soft line round the box goes `deeper` in than the bars: its round, fading corners
-- are out of sight then.
local LEAST = 0.35 -- of the ring's radius: so far do they come from its middle at the least
local DEEPER, SOFT_END = 8, 5

local function tucked(L, m)
	if not m then return L end
	local x = m.side.dir > 0 and FULL - m.x or m.x
	local function reach(first, foot)
		local off = math.max(math.abs(first - m.y), math.abs(foot - m.y))
		local wide = math.sqrt(math.max(m.r * m.r - off * off, (LEAST * m.r) ^ 2))
		return x + wide - L.tuck, m.r > off + 2
	end
	local own = {}
	if L.under then
		own.x = math.min(L.x, (reach(L.first, L.meet)))
		own.under = { math.min(L.under[1], (reach(L.under[3], L.foot + m.down))), L.under[2], L.under[3] }
	else
		local begin, hidden = reach(L.first, L.foot + m.down)
		own.x = math.min(L.x, begin)
		own.deeper = hidden and math.min(DEEPER, math.max(0, own.x - SOFT_END - x)) or 0
	end
	return setmetatable(own, { __index = L })
end

-- Where its bars begin: other ones, and they have to be laid anew.
local function begins(laid)
	local L = laid and laid.box
	return L and (L.under and L.x .. " " .. L.under[1] or L.x)
end

-- Between which two heights its bars are, and from where to where, on the side of `key`. m: as for tucked().
function HealthBar.side(name, theirs, m)
	local L = tucked(LOOKS[name], m)
	local side = { top = L.first, foot = L.foot, lean = L.lean }
	side.x1, side.x2 = mirror(theirs, L.x - 3, L.to + (L.lean and 5 or 3))
	if L.under then -- two of them: the first ends where the second begins
		local a, b = mirror(theirs, L.under[1] - 3, L.under[2] + 3)
		side.boxes = { { side.x1, side.x2, L.first, L.meet }, { a, b, L.under[3], L.foot, true } }
	end
	return side
end

-- From where to where its bars go at the height y.
function HealthBar.across(laid, y)
	local L = laid.box
	local a, b = L.x, L.to
	if L.under and y > L.meet then a, b = L.under[1], L.under[2] end
	if L.lean then b = b - L.lean * (y - L.first) end
	return mirror(laid.theirs, a, b)
end
local across = HealthBar.across

local TURNED, PAST = 240, 8 -- how wide and high the turned shape of a leaning end is, and how far its corner is past the bars

-- What cuts the corners of the two bars, or their end: { art, x, y, wide, high, turn }.
local function edgesOf(laid)
	local L, h, p = laid.box, laid.healthCut, laid.manaCut
	local function corners(shape, x, y, wide, high)
		if not Skin.atlas(shape[1]) then return nil end
		return { shape[1], unpack(fit(shape[2], x, x + wide, y, y + high), 1, 4) }
	end
	if L.lean then
		-- One side of a square lies along that end. It is placed so that the part we need of it is inside the square as it was
		-- before it was turned: it does not matter then whether the game turns the picture or what is in it.
		local turn, half = math.atan(L.lean), TURNED / 2
		local c, s = math.cos(turn), math.sin(turn)
		local x, y = L.to - half * c - PAST * s, L.first - half * s + PAST * c
		if laid.theirs then x = FULL - x end
		local art = Skin.atlas(OPEN) and OPEN or SHAPE
		local e = { art, x - half, y - half, TURNED, TURNED, laid.theirs and turn or -turn }
		return { health = e, mana = e }
	elseif L.under then
		return { health = corners(CORNERS, unpack(h, 1, 4)), mana = corners(CORNERS_LOW, unpack(p, 1, 4)) }
	elseif L.single then
		return not L.hollow and { health = corners(CORNERS_LOW, unpack(h, 1, 4)) } or nil
	elseif not L.hollow then
		local x1, x2 = mirror(laid.theirs, L.x, L.to)
		local e = corners(CORNERS, x1, L.first, x2 - x1, laid.foot - L.first)
		return { health = e, mana = e }
	end
end

-- The same as HealthBar.measure, in one of those themes.
local function boxed(name, cfg, at, down)
	local theirs, P = at.side == 2, ns.Portrait
	local L = tucked(LOOKS[name], P and P.measure and P.measure(theirs and "target" or "player", name, cfg.faceSize or 1, cfg.faceHigh or 0, down))
	local last, top, metal = L.meet, L.meet, false
	local from, to = L.x, L.to
	if L.under then
		from, to, top = unpack(L.under, 1, 3)
	elseif cfg.between == "metal" or cfg.between == "line" then
		metal = cfg.between == "metal"
		last, top = last - (metal and 0.9 or 0.6), top + (metal and 0.9 or 0.6)
	end
	if L.lean then to = to - L.lean * (top - L.first) end -- the mana ends further in, all of it is seen
	local x1, x2 = mirror(theirs, L.x, L.to)
	from, to = mirror(theirs, from, to)
	local foot = L.foot + down
	local health, power = { x1, L.first, x2 - x1, last - L.first }, { from, top, to - from, foot - top }
	local laid = { look = name, box = L, theirs = theirs, at = at, down = down, metal = metal, last = last, top = top, foot = foot,
		health = fit(at.seen[1], x1, x2, L.first, last), healthCut = health, mana = fit(at.seen[2], from, to, top, foot), manaCut = power,
		ground = health, under = power }
	laid.edge = edgesOf(laid)
	return laid
end

-- One low bar on its own in one of those themes, inside x, y, wide, high: for case.lay() and HealthBar.edge() below ("health").
function HealthBar.single(name, theirs, x, y, wide, high)
	local L = { single = true, first = y, foot = y + high, lean = LOOKS[name].lean, hollow = LOOKS[name].hollow }
	L.x, L.to = mirror(theirs, x, x + wide)
	local cut = { x, y, wide, high }
	local laid = { look = name, box = L, theirs = theirs, foot = y + high, healthCut = cut, manaCut = cut }
	laid.edge = edgesOf(laid)
	return laid
end

-- With the settings of a frame: where its two bars and their shapes are and how big, what is behind them, and how far the foot of
-- the frame is down. All of them { x, y, wide, high }.
function HealthBar.measure(cfg, at, down)
	at = at or MINE
	down = down or type(cfg.manaTall) == "number" and math.max(0, (cfg.manaTall - 1) * MANA) or 0
	-- (a druid in a form has a third bar: no box of ours has room for it)
	local look = at ~= THIRD and HealthBar.look(cfg.shape)
	if look then return boxed(look, cfg, at, down) end
	local metal = cfg.between == "metal"
	local last, top = at.meet + 0.2, at.meet - 0.2 -- (the edges of the shapes are soft: they lie a little over each other)
	if cfg.between == "line" then
		last, top = at.meet - 0.6, at.meet + 0.6
	elseif metal then
		last, top = at.last, at.mana
	end
	local x1, x2, y1, y2 = at.x - UNDER, at.to + UNDER, at.first - UNDER, at.foot + down + UNDER
	local from, cut = metal and top or last, { x1, y1, x2 - x1, last - y1 }
	return { at = at, down = down, metal = metal, last = last, top = top, foot = at.foot + down,
		health = fit(at.seen[1], x1, x2, y1, last), healthCut = cut, mana = fit(at.seen[2], x1, x2, top, y2), manaCut = { x1, top, x2 - x1, y2 - top },
		ground = cut, under = { x1, from, x2 - x1, y2 - from } }
end

-- ---------------------------------------------------------------------------------------------
-- The foot of the frame, lower than the game has it: its lower edge once more, cut out of the game's own picture. Only the
-- outer corner is there to be cut, the one at the portrait is its mirror image.

-- In the units of the game's frame: how big the picture is (its middle is the frame's), the strip with that corner, where
-- its mirror image goes, the edge between the two, and where the edge begins.
local FEET = {
	player = { wide = 198, high = 71, near = 204, far = 83.5, from = 94.5, to = 204, edge = 69.5 },
	target = { wide = 194, high = 68, near = 19, far = 138, from = 30, to = 138, edge = 67.5 },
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
-- The inner edge of the metal round the two bars, once more over them: they reach under it. At the sides one clean piece of it
-- is stretched from the top to the foot, so that nothing is left there of the edges the bars cover. Textures of `parent`, over
-- the bars and under the portrait and the numbers; own(texture): each new one is handed to it. x, y: as for foot().

local RIM = 2 -- how wide it is

function HealthBar.rim(parent, own, x, y)
	local list, used = {}, 0
	local rim = { list = list }
	x, y = x or 0, y or 0
	-- m: what HealthBar.measure gave, nil: none. closed: the box is closed at the portrait by the mirror image of its other end.
	function rim.lay(art, m, closed)
		for i = 1, used do list[i]:Hide() end
		used = 0
		if not m or not Skin.atlas(art) then return end
		local at, info = m.at, C_Texture.GetAtlasInfo(art)
		local wide, high = info.width or at.wide, info.height or at.high
		local left, top = 116 - wide / 2, 50 + at.low - high / 2
		-- from x1 to x2 and from y1 to y2 of the frame; its picture's rows s1 to s2
		local function piece(x1, x2, y1, y2, s1, s2, mirrored)
			if y2 - y1 < 0.05 then return end
			used = used + 1
			local t = list[used]
			if not t then
				t = parent:CreateTexture(nil, "ARTWORK", nil, 3)
				t:SetTexelSnappingBias(0)
				t:SetSnapToPixelGrid(false)
				list[used] = t
				own(t)
			end
			local a, b = x1, x2
			if mirrored then a, b = at.mirror - x1, at.mirror - x2 end
			Skin.slice(t, art, (a - left) / wide, (b - left) / wide, (s1 - top) / high, (s2 - top) / high)
			t:SetSize(x2 - x1, y2 - y1)
			t:SetPoint("TOPLEFT", parent, "TOPLEFT", x1 - x, y - y1)
			t:Show()
		end
		local c, tail = at.clean, at.joint + 7.5
		for i, r in ipairs(at.rail) do
			local turned = closed and i == at.side
			piece(r[1], r[2], at.first - RIM, at.first, at.first - RIM, at.first, turned)
			if m.metal then -- (the edge between health and mana is there: its joint stays)
				piece(r[1], r[2], at.first, at.joint, c[1], c[2], turned)
				piece(r[1], r[2], at.joint, tail, at.joint, tail, turned)
				piece(r[1], r[2], tail, m.foot, tail + 0.5, tail + 3, turned)
			else
				piece(r[1], r[2], at.first, m.foot, c[1], c[2], turned)
			end
			piece(r[1], r[2], m.foot, m.foot + RIM, at.foot, at.foot + RIM, turned)
		end
		local x1, x2 = at.rail[1][2], at.rail[2][1]
		piece(x1, x2, at.first - RIM, at.first, at.first - RIM, at.first)
		piece(x1, x2, m.foot, m.foot + RIM, at.foot, at.foot + RIM)
	end
	return rim
end

-- ---------------------------------------------------------------------------------------------
-- The soft edge of the two bars: they go dark towards the metal over them and under them, and towards each other. Textures of
-- `parent`, over the bars and under their light and the numbers. x, y: as for foot().

local OVER, UNDERNEATH = "_GM_BehaviorMessage_Top_InnerShadow", "_GM_BehaviorMessage_Bottom_InnerShadow"

function HealthBar.shade(parent, x, y)
	local list, edges = {}, nil
	x, y = x or 0, y or 0
	for i, art in ipairs({ OVER, UNDERNEATH, OVER, UNDERNEATH }) do
		list[i] = parent:CreateTexture(nil, "ARTWORK", nil, 1)
		if Skin.atlas(art) then list[i]:SetAtlas(art) end
		list[i]:Hide()
	end
	local shade = { list = list }
	-- m: what HealthBar.measure gave, nil: none.
	function shade.lay(m)
		local function strip(i, from, high, left, wide)
			list[i]:SetSize(wide or m.at.to - m.at.x, high)
			list[i]:SetPoint("TOPLEFT", parent, "TOPLEFT", (left or m.at.x) - x, y - from)
		end
		if m and m.look then
			local h, p, deep, low = m.healthCut, m.manaCut, m.box.deep, m.box.low
			strip(1, h[2], deep, h[1], h[3])
			strip(2, m.last - deep, deep, h[1], h[3])
			strip(3, m.top, low, p[1], p[3])
			strip(4, m.foot - low, low, p[1], p[3])
			if not edges then
				local put = HealthBar.putter(parent, x, y)
				edges = { HealthBar.edge(parent, "health", put, { list[1], list[2] }), HealthBar.edge(parent, "mana", put, { list[3], list[4] }) }
			end
		elseif m then
			local deep, low = (m.last - m.at.first) * 0.15, (m.foot - m.top) * 0.23
			strip(1, m.at.first, deep)
			strip(2, m.last - deep, deep)
			strip(3, m.top, low)
			strip(4, m.foot - low, low)
		end
		for _, edge in ipairs(edges or {}) do edge(m) end
		for i = 1, #list do list[i]:SetShown(m ~= nil and Skin.atlas(OVER) and true or false) end
	end
	return shade
end

-- ---------------------------------------------------------------------------------------------
-- The box of a theme that has one of its own

-- Puts a region at x, y of the game's frame; ox, oy: where `on` begins in it, k: how big it is next to that.
function HealthBar.putter(on, ox, oy, k, corner)
	ox, oy, k = ox or 0, oy or 0, k or 1
	return function(region, x, y, wide, high)
		region:SetSize(wide * k, high * k)
		region:SetPoint("TOPLEFT", on, corner or "TOPLEFT", (x - ox) * k, (oy - y) * k)
	end
end

-- One more shape for these textures while the theme cuts the corners or the end of that bar (which: "health", "mana").
-- Gives function(m): what HealthBar.measure gave, or nil.
function HealthBar.edge(parent, which, put, textures)
	local mask, on = nil, false
	return function(m)
		local e = m and m.edge and m.edge[which] or nil
		if e then
			mask = mask or parent:CreateMaskTexture()
			mask:SetAtlas(e[1], false, nil, nil, CLAMP, CLAMP)
			if e[6] or mask.turned then mask:SetRotation(e[6] or 0) end
			mask.turned = e[6] ~= nil
			put(mask, e[2], e[3], e[4], e[5])
		end
		if on == (e ~= nil) then return end
		on = e ~= nil
		for _, t in ipairs(textures) do
			if on then t:AddMaskTexture(mask) else t:RemoveMaskTexture(mask) end
		end
	end
end

-- In units of the game's frame for one pixel of the art: BOX is 134 x 58, its line ends 10.5 from the edge; SOFT is 155 x 47.
local THIN, THINNER, SOFT_OVER, SOFT_UNDER = 0.42, 0.34, 0.5, 0.62
local LINE = 10.5

-- back: whose textures are behind the bars (in o.layer and o.level), front: over them. own(texture): each new one is handed to it.
function HealthBar.box(back, front, put, own, o)
	o = o or {}
	local k = o.k or 1
	local lists, used = { {}, {} }, { 0, 0 }
	local function piece(over)
		local i = over and 2 or 1
		used[i] = used[i] + 1
		local t = lists[i][used[i]]
		if not t then
			t = over and front:CreateTexture(nil, "ARTWORK", nil, 3) or back:CreateTexture(nil, o.layer or "BACKGROUND", nil, o.level or 2)
			t:SetTexelSnappingBias(0)
			t:SetSnapToPixelGrid(false)
			lists[i][used[i]] = t
			own(t)
		end
		t:Show()
		return t
	end

	-- A picture in nine: its corners (cx, cy pixels of it) as big as `unit` says, the rest stretched from x1, y1 to x2, y2.
	local function nine(art, wide, high, cx, cy, unit, over, x1, y1, x2, y2)
		local xs, ys = { x1, x1 + cx * unit, x2 - cx * unit, x2 }, { y1, y1 + cy * unit, y2 - cy * unit, y2 }
		local us, vs = { 0, cx / wide, 1 - cx / wide, 1 }, { 0, cy / high, 1 - cy / high, 1 }
		for i = 1, 3 do
			for j = 1, 3 do
				local t = piece(over)
				Skin.lean(t)
				Skin.slice(t, art, us[i], us[i + 1], vs[j], vs[j + 1])
				put(t, xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j])
			end
		end
	end

	-- One edge of BOX over the bars, from u1 to u2 and from v1 to v2 of it, between two lines of the same two heights or widths:
	-- its corners { x, y } left top, left foot, right top, right foot. So two of them meet in a corner of any angle.
	local function strip(u1, u2, v1, v2, lt, lf, rt, rf)
		local t = piece(true)
		local x, y = math.min(lt[1], lf[1]), math.min(lt[2], rt[2])
		local wide, high = math.max(rt[1], rf[1]) - x, math.max(lf[2], rf[2]) - y
		Skin.slice(t, BOX, u1, u2, v1, v2)
		put(t, x, y, wide, high)
		Skin.lean(t, (lt[1] - x) * k, (y - lt[2]) * k, (lf[1] - x) * k, (y + high - lf[2]) * k,
			(rt[1] - x - wide) * k, (y - rt[2]) * k, (rf[1] - x - wide) * k, (y + high - rf[2]) * k)
	end

	local function leaning(m)
		local L, first, foot = m.box, m.box.first, m.foot
		local g = LINE * THINNER
		local far = g / math.cos(math.atan(L.lean)) -- as thick as the others, measured level
		local function out(y) return L.to - L.lean * (y - first) end
		local function p(x, y) return { m.theirs and FULL - x or x, y } end
		local i1, i2, i3, i4 = p(L.x, first), p(out(first), first), p(out(foot), foot), p(L.x, foot)
		local o1, o2, o3, o4 = p(L.x - g, first - g), p(out(first - g) + far, first - g), p(out(foot + g) + far, foot + g), p(L.x - g, foot + g)
		local u, v = LINE / 134, LINE / 58
		if m.theirs then
			strip(0.35, 0.65, 0, v, o2, i2, o1, i1)
			strip(0.35, 0.65, 1 - v, 1, i3, o3, i4, o4)
			strip(0, u, 0.42, 0.58, o2, o3, i2, i3)
			strip(1 - u, 1, 0.42, 0.58, i1, i4, o1, o4)
		else
			strip(0.35, 0.65, 0, v, o1, i1, o2, i2)
			strip(0.35, 0.65, 1 - v, 1, i4, o4, i3, o3)
			strip(1 - u, 1, 0.42, 0.58, i2, i3, o2, o3)
			strip(0, u, 0.42, 0.58, o1, o4, i1, i4)
		end
	end

	local case = { lists = lists }
	-- m: what HealthBar.measure gave; nil, or without a box of its own: none.
	function case.lay(m)
		used[1], used[2] = 0, 0
		if m and m.look then
			local x1, x2 = mirror(m.theirs, m.box.x, m.box.to)
			local y1, y2 = m.box.first, m.foot
			if m.look == "shadow" then
				local more = m.box.deeper or 0
				if m.theirs then x2 = x2 + more else x1 = x1 - more end
				nine(SOFT, 155, 47, 14, 14, SOFT_UNDER, false, x1 - SOFT_END, y1 - SOFT_END, x2 + SOFT_END, y2 + SOFT_END)
				for _ = 1, 2 do nine(SOFT, 155, 47, 14, 14, SOFT_OVER, true, x1 - 3.5, y1 - 3.5, x2 + 3.5, y2 + 3.5) end
			elseif m.box.lean then
				leaning(m)
			else
				local function round(unit, r)
					local g = LINE * unit
					nine(BOX, 134, 58, 26, 24, unit, false, r[1] - g, r[2] - g, r[1] + r[3] + g, r[2] + r[4] + g)
				end
				if m.box.under then
					round(THINNER, m.manaCut)
					round(THIN, m.healthCut)
				else
					round(m.box.single and THINNER or THIN, { x1, y1, x2 - x1, y2 - y1 })
				end
			end
			if m.metal then -- its line once more, between the two
				local a, b = across(m, (m.last + m.top) / 2)
				local t = piece(true)
				Skin.lean(t)
				Skin.slice(t, BOX, 0.35, 0.65, 7.5 / 58, 10.3 / 58)
				put(t, a, m.last, b - a, m.top - m.last)
			end
		end
		for i = 1, 2 do
			for n = used[i] + 1, #lists[i] do lists[i][n]:Hide() end
		end
	end
	return case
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

local function brightOf(art)
	art = art:lower()
	return (art:find("unitframe-player-", 1, true) or art:find("unitframe-target-", 1, true)) and BRIGHT or BRIGHT_SMALL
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
			if p.on then swap(self, brightOf(new)) end
		end)
	end
	return p, fill
end

function HealthBar.bright(bar, on, over)
	local p, fill = pictureOf(bar, over)
	if not p then return end
	local art = brightOf(p.art)
	on = on and Skin.atlas(art) and true or false
	if (p.on or false) == on then return end
	p.on = on
	swap(fill, on and art or p.art)
	if p.bare then return end
	if on then fill:AddMaskTexture(p.cut) else fill:RemoveMaskTexture(p.cut) end
end

-- The light at the end of the health. The shape of the bar hides it on an empty one.
local CALM = 0.4 -- how bright it is while nothing happens
local outward = setmetatable({}, { __mode = "k" }) -- the health bars that fill from their right end, to the left

local function atEnd(bar, light, fill) -- (the brightest of it is a little left of its middle)
	light:ClearAllPoints()
	if outward[bar] then
		light:SetPoint("RIGHT", fill, "LEFT", 6.5, 0)
		light:SetTexCoord(1, 0, 0, 1)
	else
		light:SetPoint("LEFT", fill, "RIGHT", -6.5, 0)
		light:SetTexCoord(0, 1, 0, 1)
	end
end

local function lit(bar, p, fill)
	if p.light then return end
	p.light = bar:CreateTexture(nil, "ARTWORK", nil, 2) -- over the fill, under the rim and the numbers
	p.light:SetTexture(LIGHT)
	p.light:SetDesaturated(true)
	p.light:SetBlendMode("ADD")
	p.light:SetAlpha(CALM)
	atEnd(bar, p.light, fill)
	p.light:AddMaskTexture(p.cut)
	p.light:Hide()
	p.flare = p.light:CreateAnimationGroup()
	local fade = p.flare:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(CALM)
	fade:SetDuration(0.7)
	fade:SetSmoothing("OUT")
end

function HealthBar.light(bar, on, high)
	local p, fill = pictureOf(bar)
	if not p then return end
	if on then lit(bar, p, fill) end
	if not p.light then return end
	p.light:SetShown(on)
	if on then p.light:SetSize(12, high) end
end

-- In a theme with a box of its own (m, what HealthBar.measure gave; nil: in the others) a bar does not end where its picture does:
-- that one's shape is off it, and off its light, which is cut like the bar. alone: nothing of the game's cuts this bar.
function HealthBar.bare(bar, m, put, alone, over)
	if m and not m.look then m = nil end
	local p, fill = pictureOf(bar, over)
	if not p or not m and not p.bare then return end
	if not p.hold then
		lit(bar, p, fill)
		p.hold = bar:CreateMaskTexture()
		p.hold:SetAtlas(SHAPE, false, nil, nil, CLAMP, CLAMP)
		p.held = { p.light, alone and fill or nil }
		p.edge = HealthBar.edge(bar, "health", put, p.held)
	end
	if m then put(p.hold, unpack(m.healthCut, 1, 4)) end
	if (p.bare or false) ~= (m ~= nil) then
		p.bare = m ~= nil
		for _, t in ipairs(p.held) do
			if m then t:AddMaskTexture(p.hold) else t:RemoveMaskTexture(p.hold) end
		end
		if m then p.light:RemoveMaskTexture(p.cut) else p.light:AddMaskTexture(p.cut) end
		if p.on then
			if m then fill:RemoveMaskTexture(p.cut) else fill:AddMaskTexture(p.cut) end
		end
	end
	p.edge(m)
end

-- What was lost: a pale bar behind the health that stays where that was, and then follows it. How much it is may be a hidden
-- number: it is only handed on, and the game moves the bar.
local trails = setmetatable({}, { __mode = "k" }) -- a health bar -> { its trail, now = when it is not to follow but to be there }
local WAIT = 0.3
local FOLLOW = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut -- nil: no trail on this client

local function changed(bar)
	local t = trails[bar]
	if not t:IsShown() then return end
	if t.now == GetTime() then
		t:SetValue(bar:GetValue())
		return
	end
	local p = pictures[bar:GetStatusBarTexture()]
	if p and p.flare then
		p.flare:Stop()
		p.flare:Play()
	end
	local turn = t.turn
	if t.waiting == turn then return end
	t.waiting = turn
	C_Timer.After(WAIT, function()
		if t.turn ~= turn then return end -- somebody else's by now
		t.waiting = nil
		t:SetValue(bar:GetValue(), FOLLOW)
	end)
end

-- The bar shows somebody else now, or is seen again: nothing was lost.
function HealthBar.fresh(bar)
	local t = trails[bar]
	if not t then return end
	t.now, t.turn, t.waiting = GetTime(), t.turn + 1, nil
	t:SetMinMaxValues(bar:GetMinMaxValues())
	t:SetValue(bar:GetValue())
end

-- parent: whose textures are right behind the bar. Gives the shape that is laid over it, as the ground, and the trail.
function HealthBar.trail(bar, parent, on)
	local t = trails[bar]
	if not t and on and FOLLOW then
		t = CreateFrame("StatusBar", nil, parent)
		t:SetFrameLevel(parent:GetFrameLevel())
		t:SetAllPoints(bar)
		local tex = t:CreateTexture(nil, "BACKGROUND", nil, 6)
		t:SetStatusBarTexture(tex)
		tex:SetAtlas(BRIGHT)
		t.mask = t:CreateMaskTexture()
		t.mask:SetAtlas(SHAPE, false, nil, nil, CLAMP, CLAMP)
		tex:AddMaskTexture(t.mask)
		t.tex = tex
		t:SetAlpha(0.55)
		t:SetReverseFill(outward[bar] == true)
		t.turn = 0
		t:Hide()
		trails[bar] = t
		bar:HookScript("OnValueChanged", changed)
		bar:HookScript("OnMinMaxChanged", function(self) t:SetMinMaxValues(self:GetMinMaxValues()) end)
	end
	if not t then return nil end
	if on and not t:IsShown() then
		t:Show()
		HealthBar.fresh(bar)
	else
		t:SetShown(on)
	end
	return t.mask, t
end

-- Which way a health bar fills, with all of ours that goes with its end.
local function direct(bar, out)
	outward[bar] = out or nil
	bar:SetReverseFill(out)
	local p, fill = pictureOf(bar)
	if p and p.light then atEnd(bar, p.light, fill) end
	if trails[bar] then trails[bar]:SetReverseFill(out) end
end

-- A bar so bright that white on it needs an edge to be read (a priest's, a rogue's).
function HealthBar.pale(r, g, b) return r ~= nil and r * 0.3 + g * 0.59 + b * 0.11 > 0.8 end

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
-- Which way the bars of a target and a focus fill

-- What the game hangs on the end of the health goes with it: a heal on its way, a shield, what takes heals away. (The piece the
-- highest health can lose stays at the portrait. The lights at the end of some powers are of classes there are not here.)
local SEGMENTS = { "MyHealPredictionBar", "OtherHealPredictionBar", "HealAbsorbBar", "TotalAbsorbBar" }
local OTHER = { LEFT = "RIGHT", RIGHT = "LEFT" }

-- Hangs a texture by one side of it on a side of `on`, as high as that; out: the mirror image of all this.
local function hold(t, on, side, at, x, mirrored, out)
	if not t or not on then return end
	if out then side, at, x, mirrored = OTHER[side], OTHER[at], -x, not mirrored end
	t:ClearAllPoints()
	t:SetPoint("TOP" .. side, on, "TOP" .. at, x, 0)
	t:SetPoint("BOTTOM" .. side, on, "BOTTOM" .. at, x, 0)
	t:SetTexCoord(mirrored and 1 or 0, mirrored and 0 or 1, 0, 1)
end

-- Heals that something takes away let a piece reach back over the health, by a share of the bar (`share`, minus). In a fight
-- that is a hidden number, which cannot be turned round: a bar nobody sees makes a place of it. It begins where `before` does
-- and is as wide as the health bar; its fill comes from the right, so that it ends as far in as the piece is to reach.
local function reaching(b, piece, before, share)
	b.places = b.places or {}
	local s = b.places[piece]
	if not s then
		s = CreateFrame("StatusBar", nil, piece)
		s:SetAlpha(0)
		s.tex = s:CreateTexture(nil, "BACKGROUND")
		s.tex:SetTexture("Interface\\Buttons\\WHITE8X8")
		s:SetStatusBarTexture(s.tex)
		s:SetReverseFill(true)
		s:SetMinMaxValues(-1, 0)
		b.places[piece] = s
	end
	s:ClearAllPoints()
	s:SetPoint("TOPLEFT", before, "TOPLEFT", 0, 0)
	s:SetPoint("BOTTOMLEFT", before, "BOTTOMLEFT", 0, 0)
	s:SetWidth(b.tall and b.tall.health[3] or THEIRS.health[3])
	s:SetValue(share)
	return s.tex
end

local function follow(b)
	for _, name in ipairs(SEGMENTS) do
		local piece = path(b.bar, name)
		if piece and piece.FillMask and type(piece.UpdateFillPosition) == "function" then
			hooksecurefunc(piece, "UpdateFillPosition", function(self, before, _, share)
				if not b.out then return end
				local on = before
				if ns.secret(share) or share then on = reaching(b, self, before, share) end
				self.FillMask:ClearAllPoints()
				self.FillMask:SetPoint("TOPRIGHT", on, "TOPLEFT", 0, 0)
				self.FillMask:SetPoint("BOTTOMRIGHT", on, "BOTTOMLEFT", 0, 0)
			end)
		end
	end
end

-- Nothing here is protected: a new setting is seen at once, in a fight too.
local function turn(key)
	local b = frames[key]
	local out = key ~= "player" and ns.db.frames[key].outwards == true
	if (b.out or false) == out then return end
	b.out = out
	direct(b.bar, out)
	if b.mana then b.mana.bar:SetReverseFill(out) end
	hold(path(b.bar, "OverAbsorbGlow"), b.bar, "LEFT", "RIGHT", -7, false, out)
	hold(path(b.bar, "OverHealAbsorbGlow"), b.bar, "RIGHT", "LEFT", 7, false, out)
	local less = path(b.bar, "HealAbsorbBar")
	hold(path(less, "LeftShadow"), path(less, "FillMask"), "LEFT", "LEFT", 0, false, out)
	hold(path(less, "RightShadow"), path(less, "FillMask"), "LEFT", "RIGHT", -8, true, out)
end

-- ---------------------------------------------------------------------------------------------
-- How tall the bars are

local function sidesOf(key) return key == "player" and MINE or THEIRS end

-- The shape of a bar: `at` its place and size, `from` those of the bar it hangs on.
local function cut(mask, art, at, on, from)
	if art then mask:SetAtlas(art, false, nil, nil, CLAMP, CLAMP) end
	mask:SetSize(at[3], at[4])
	mask:SetPoint("TOPLEFT", on, "TOPLEFT", at[1] - from[1], from[2] - at[2])
end

-- The shape of the mana bar as the game has it.
local function uncut(m)
	if m.shape then m.mask:SetAtlas(m.shape, false, nil, nil, CLAMP, CLAMP) end
	m.mask:SetSize(m.wide, m.high)
	m.mask:SetPoint(unpack(m.cut, 1, 5))
end

-- The box round the health bar, which the bar, its numbers and a target's mana hang on: where its right end is. It is as wide as the
-- bar: the game gives the bar the width of that box again and again, in a fight too (for a loss of the highest health there
-- can be), so in a narrower one a full bar ended before its room did.
local function right(b)
	if b.key == "player" then return 87 + b.wide end
	return b.tall and b.tall.health[1] + b.tall.health[3] or 147
end

-- The mana bar and its shape, as `laid` has them; without it the game's own. A target's hangs from the foot of the health bar's
-- box, by its right end. That foot is never moved: the game puts it back at every change of target, in a fight too.
local function mana(b, laid)
	local m = b.mana
	if not m then return end
	local was = sidesOf(b.key).power
	local now = laid and laid.mana or was
	local more = m.point[1]:find("RIGHT") and now[3] - was[3] + 147 - right(b) or 0
	m.now = laid and now or nil
	m.bar:SetSize(now[3], now[4])
	m.bar:SetPoint(m.point[1], m.point[2], m.point[3], m.point[4] + now[1] - was[1] + more, m.point[5] + was[2] - now[2])
	if laid then cut(m.mask, SHAPE, laid.manaCut, m.bar, now) else uncut(m) end
	if m.full then m.full:SetHeight(now[4]) end
end

local lay = {} -- key -> function(b), out of a fight; b.tall: where the health bar is, nil for the game's own

function lay.player(b)
	local at = b.tall and b.tall.health or MINE.health
	b.wide = at[3]
	b.box:SetWidth(b.wide)
	b.bar:SetSize(at[3], at[4])
	b.bar:SetPoint("TOPLEFT", b.box, "TOPLEFT", at[1] - 87, 46 - at[2])
	if b.tall then
		cut(b.mask, SHAPE, b.tall.healthCut, b.bar, at)
	else
		cut(b.mask, b.cut, MINE.healthCut, b.bar, at)
	end
end

-- How far the portrait reaches into the bars at a height of the frame (Portrait.lua): the texts keep clear of it.
local function into(key, y) return ns.UnitFrames.face("into", key, y) or 0 end

-- And beside the numbers of the two bars: as far for both, so that they stand in one line next to a round one.
local function reach(key)
	local mine = key == "player"
	return math.max(into(key, mine and 53.5 or 51.5), into(key, mine and 66 or 65))
end

-- From where to where the texts at the height y can go, in a theme with a box of its own: clear of the portrait. level: the
-- height of another line they begin or end with there, one under the other, next to a round one too.
local between
function between(b, y, level)
	local first, last = across(b.laid, y)
	local over = ns.UnitFrames.face("into", b.key, y, b.laid.theirs and last or first) or 0
	if b.laid.theirs then last = last - over else first = first + over end
	first, last = first + PAD, last - PAD
	if level then
		local a, z = between(b, level)
		if b.laid.theirs then last = math.min(last, z) else first = math.max(first, a) end
	end
	return first, last
end

local function themed(b) return b.on ~= nil and b.laid ~= nil and b.laid.look ~= nil end

-- The numbers there: on the line the theme has for them, and those of the mana in the middle of its bar.
local function boxedTexts(b)
	local laid = b.laid
	local mine, L = not laid.theirs, laid.box
	b.clear = true
	local power = b.mana and (laid.top + laid.foot) / 2
	local function hang(text, point, on, x1, x2, middle, y, level)
		local first, last = between(b, y, level)
		if point == "LEFT" then
			text:SetPoint(point, on, point, first - x1, middle - y)
		elseif point == "RIGHT" then
			text:SetPoint(point, on, point, last - x2, middle - y)
		else
			text:SetPoint(point, on, point, (first + last - x1 - x2) / 2, middle - y)
		end
	end
	-- what the health's hang on: from side to side, and its middle
	local x1, middle = 87, 53.5
	if not mine then x1, middle = laid.health[1], (laid.health[2] + 3 + 59) / 2 end
	for point, list in pairs(b.texts) do
		for i = 1, #list do hang(list[i], point, b.box, x1, right(b), middle, L.number, power) end
	end
	if not b.mana then return end
	local bar = b.mana.now or sidesOf(b.key).power
	for _, p in pairs(b.numbers) do
		hang(p[2], p[1], b.mana.bar, bar[1], bar[1] + bar[3], bar[2] + bar[4] / 2, power, L.number)
	end
end

-- The line of the name there: how high, from where to where. nil: another theme.
function HealthBar.line(key)
	local b = frames[key]
	if not b or not themed(b) then return nil end
	return b.laid.box.name, between(b, b.laid.box.name)
end

-- What the game sets again in a fight: the shape of the bar, and where its texts are in the taller box.
local function shape(b)
	local left, down = 21, 0 -- the left end of the box, and from its middle to where the numbers are to be
	local first, last = 23, 144
	if b.tall then
		local at = b.tall.health
		left, down = at[1], (at[2] + 3 + 59) / 2 - 51.5
		first, last = THEIRS.x + PAD, THEIRS.to - PAD
		cut(b.mask, SHAPE, b.tall.healthCut, b.box, { left, at[2] + 3 })
	else
		cut(b.mask, b.cut, THEIRS.healthCut, b.box, { left, 44 })
	end
	if themed(b) then return boxedTexts(b) end
	local over = reach(b.key)
	for point, list in pairs(b.texts) do
		for i = 1, #list do
			list[i]:SetPoint(point, b.box, point, point == "LEFT" and first - left or point == "RIGHT" and last - right(b) - over or (168 - left - right(b) - over) / 2, down)
		end
	end
end

-- The numbers on both bars, clear of the portrait and in the same place whatever the size of the bars is: that, or the portrait, is
-- another one now.
function HealthBar.texts(key)
	local b = frames[key]
	if not b then return end
	if themed(b) then return boxedTexts(b) end
	local mine, now = key == "player", b.mana and b.mana.now
	local over = reach(key)
	if over == 0 and not now and not b.on and not b.clear then return end -- they are where the game has them
	b.clear = over > 0 or now ~= nil or b.on ~= nil
	local at = sidesOf(key)
	local first, last = at.x + PAD, at.to - PAD
	if not b.on then -- where the game has them
		first, last = mine and 89 or 23, mine and 209 or 144
	end
	if mine then
		for _, t in ipairs(b.texts.LEFT) do t:SetPoint("LEFT", b.box, "LEFT", first - 87 + over, 0) end
		for _, t in ipairs(b.texts.RIGHT) do t:SetPoint("RIGHT", b.box, "RIGHT", last - right(b), 0) end
		for _, t in ipairs(b.texts.CENTER) do t:SetPoint("CENTER", b.box, "CENTER", (over + 211 - right(b)) / 2, 0) end
	else
		shape(b)
	end
	if not b.mana then return end
	-- In one line with those over them, whatever the ends of the bar are now.
	at = now or at.power
	local middle = mine and 149 + over / 2 or 84 - over / 2
	if mine then first = first + over else last = last - over end
	for _, p in pairs(b.numbers) do
		local x = p[1] == "LEFT" and first - at[1] or p[1] == "RIGHT" and last - at[1] - at[3] or middle - at[1] - at[3] / 2
		p[2]:SetPoint(p[1], b.mana.bar, p[1], x, 0)
	end
end

function lay.target(b)
	local at = b.tall and b.tall.health
	b.box:ClearAllPoints()
	if at then -- the game puts the bar 3 over its box
		b.box:SetPoint("TOPLEFT", b.art, "TOPLEFT", at[1], -at[2] - 3)
		b.box:SetPoint("TOPRIGHT", b.art, "TOPLEFT", right(b), -at[2] - 3)
	end
	-- The game's own: it sets this one again at every change of target. How wide the box is do the upper two say: of two
	-- corners on one side the game asks the upper one.
	b.box:SetPoint("BOTTOMRIGHT", b.art, "LEFT", 147, -9)
	at = at or THEIRS.health
	b.bar:SetSize(at[3], at[4])
	shape(b)
end
lay.focus = lay.target

-- nil: the game's own; else where all of it is (HealthBar.measure). low: the foot of the frame is where the game has it.
local function wanted(key, low)
	if key == "player" and PlayerFrame.state == "vehicle" then return nil end -- another picture, with other rooms
	local cfg = ns.db.frames[key]
	if cfg.bigHealth ~= true and not HealthBar.look(cfg.shape) then return nil end
	-- A druid in a form has their mana under the bar of that form: another picture, with a third room where ours would be.
	if key == "player" and PlayerFrame.activeAlternatePowerBar then return HealthBar.measure(cfg, THIRD, 0) end
	return HealthBar.measure(cfg, sidesOf(key), low and 0 or nil)
end

local function ground(b)
	local g = b.art:CreateTexture(nil, "BACKGROUND", nil, 3)
	g:SetAtlas(GROUND)
	return HealthBar.empty(g)
end

-- A box of ours ends a little further down than the game's: what stands right under it does too.
local AIR = 2 -- and so much is left free over a target's buffs, which the game hangs right at the metal
local METAL = 7.5 -- so far from the bars is that, where the frame is the game's: a box of ours has its thin line there
local function lower(b) return themed(b) and b.laid.box.foot - 67.5 or 0 end

-- What the game hangs under a frame goes down with its foot: a target's buffs, and under your frame the totems and the pet.
local function hang(b)
	local region, p = b.below, b.hung or b.usual and b.usual()
	local down = (b.on or 0) + (b.room or 0) + lower(b)
	local room = b.room or 0 -- (for the cast bar: then they hang at that)
	if b.key ~= "player" and (b.on or room > 0) then down = down + AIR end
	if b.key ~= "player" and themed(b) and room == 0 then down = down - METAL + b.laid.box.rim end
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
	if b then return b.picture, (b.on or 0) + lower(b) end
	return nil, 0
end

-- While it is there the buffs are so much lower.
function HealthBar.lower(key, room)
	local b = frames[key]
	if not b or (b.room or 0) == room then return end
	b.room = room
	hang(b)
end

local function put(g, b, at)
	g:SetSize(at[3], at[4])
	g:SetPoint("TOPLEFT", b.art, "TOPLEFT", at[1], -at[2])
end

-- What was lost, behind the game's own bar while that is tall. Yours has one of the game's, in red: ours takes its place.
local function trail(key)
	local b = frames[key]
	local on = b.on ~= nil and b.tall ~= nil and ns.db ~= nil and ns.db.frames[key].trail == true
	local shape, tail = HealthBar.trail(b.bar, b.art, on)
	if on and shape then
		put(shape, b, b.laid.ground)
		tail:SetAllPoints(b.stand and b.stand:IsShown() and b.stand or b.bar) -- (a fight's own bar in place of the game's)
		b.tail = b.tail or HealthBar.edge(tail, "health", b.put, { tail.tex })
		b.tail(b.laid)
	end
	if b.loss then b.loss:SetAlpha(on and shape and 0 or 1) end
end

-- The pictures behind the bars. Nothing here is protected: it follows the game in a fight too.
local function dress(key)
	local b = frames[key]
	local art = b.picture and b.picture:GetAtlas()
	local down = (themed(b) or HealthBar.footed(art)) and b.on or 0
	ns.UnitFrames.lower(key, down)
	HealthBar.texts(key)
	if not b.ground then return end
	local on = b.on ~= nil
	local look = on and b.laid.look or nil
	local whole = on and (look ~= nil or HealthBar.footed(art)) -- (a small creature has another picture)
	local bare = look and not b.laid.box.hollow -- the box has a ground of its own
	b.ground:SetShown(on and not bare)
	b.red:SetShown(on)
	b.under:SetShown(whole and not bare)
	b.foot.lay(art, look and 0 or down)
	b.rim.lay(whole and b.laid.at.art or art, whole and not look and b.laid or nil, b.closed)
	b.shade.lay(whole and b.laid or nil)
	b.case.lay(on and b.laid or nil)
	-- The mask of the game's bar goes before ours come, and comes back after they went: three on one picture are too many.
	if look then HealthBar.bare(b.bar, b.laid, b.put) end
	for _, edge in ipairs(b.edges) do edge(on and b.laid or nil) end
	if not look then HealthBar.bare(b.bar, on and b.laid or nil, b.put) end
	if b.stand then HealthBar.bare(b.stand, on and b.laid or nil, b.put, true) end
	trail(key)
	if b.told ~= look then -- the portrait goes with the box
		b.told = look
		ns.UnitFrames.face("again", key)
	end
end

-- The theme with a box of its own that the bars of `key` have now. (In a fight they keep the one they had.)
function HealthBar.drawn(key)
	local b = frames[key]
	return b and themed(b) and b.laid.look or nil
end

-- From where to where it goes so far under the foot of that box, as if that went on.
function HealthBar.beneath(key, past)
	local laid = frames[key].laid
	return across(laid, laid.foot + past)
end

-- The box of `key` is closed at the portrait now, or it is the game's picture again (Portrait.lua).
function HealthBar.closed(key, on)
	local b = frames[key]
	if not b or (b.closed or false) == on then return end
	b.closed = on
	dress(key)
end

-- The game laid the bars anew, as low as they were: so are ours until they are done again.
local function off(key)
	local b = frames[key]
	b.on, b.anew, b.recut = nil, true, nil
	dress(key)
	if b.ground then HealthBar.light(b.bar, false) end
end

-- Every texture of `frame` and of what is in it that the game cuts with this shape: a bar, a heal on its way, a shield.
local function cutBy(mask, frame, list)
	for _, t in ipairs({ frame:GetRegions() }) do
		for i = 1, type(t.GetNumMaskTextures) == "function" and t:GetNumMaskTextures() or 0 do
			if t:GetMaskTexture(i) == mask then
				list[#list + 1] = t
				break
			end
		end
	end
	for _, child in ipairs({ frame:GetChildren() }) do cutBy(mask, child, list) end
end

local function cutBars(mask, frame, bar)
	local list, fill = {}, bar:GetStatusBarTexture()
	if not pcall(cutBy, mask, frame, list) then list = {} end
	for _, t in ipairs(list) do
		if t == fill then return list end
	end
	list[#list + 1] = fill
	return list
end

-- The pictures of ours behind the bars, made once.
local function pieces(key)
	local b = frames[key]
	if b.ground then return end
	b.ground, b.under = ground(b), ground(b)
	b.red = HealthBar.red(b.art:CreateTexture(nil, "BACKGROUND", nil, 4))
	b.foot = HealthBar.foot(b.art, key == "player" and "player" or "target")
	local function own(tex) ns.UnitFrames.plate(tex, key) end
	for _, tex in ipairs(b.foot.list) do own(tex) end
	b.rim = HealthBar.rim(b.main, own)
	b.shade = HealthBar.shade(b.main)
	b.put = HealthBar.putter(b.art)
	b.case = HealthBar.box(b.art, b.main, b.put, own)
	b.edges = {
		HealthBar.edge(b.art, "health", b.put, { b.ground, b.red }), HealthBar.edge(b.art, "mana", b.put, { b.under }),
		HealthBar.edge(b.box, "health", b.put, cutBars(b.mask, b.box, b.bar)),
		b.mana and HealthBar.edge(b.mana.bar, "mana", b.put, cutBars(b.mana.mask, b.mana.bar, b.mana.bar)) or nil,
	}
end

-- Where they are, and the light at the end of `bar`.
local function behind(b, bar)
	put(b.ground, b, b.laid.ground)
	put(b.red, b, b.laid.ground)
	put(b.under, b, b.laid.under)
	HealthBar.light(bar, true, b.laid.ground[4] + 4)
end

local function fill(b)
	local unit = b.bar.unit or "player"
	b.stand:SetMinMaxValues(0, UnitHealthMax(unit)) -- (hidden numbers in a fight: only handed on)
	b.stand:SetValue(UnitHealth(unit))
end

-- The game's two bars are where it has them until the fight ends: under a box of our own only what is inside it is seen of them.
local function recut(b, laid)
	if not laid and not b.recut then return end
	b.recut = laid ~= nil
	local m = b.mana
	if laid then
		cut(b.mask, SHAPE, laid.healthCut, b.bar, MINE.health)
		if m then cut(m.mask, SHAPE, laid.manaCut, m.bar, m.now or MINE.power) end
	else
		cut(b.mask, b.cut, MINE.healthCut, b.bar, MINE.health)
		if m then uncut(m) end
	end
end

-- Your bar in a fight, while the game's own is low and nobody but the game may move it: one of ours over it, which is free.
-- The mana bar and the foot of the frame are the game's until the fight ends.
local function stand()
	local b = frames.player
	local laid = wanted("player", true)
	if not laid then
		recut(b, nil)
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
	local at = laid.health
	b.stand:SetFrameLevel(b.bar:GetFrameLevel())
	b.stand:SetSize(at[3], at[4])
	b.stand:SetPoint("TOPLEFT", b.box, "TOPLEFT", at[1] - 87, 46 - at[2])
	b.on, b.edge, b.laid = 0, ns.db.frames.player.between, laid
	recut(b, laid.look and laid or nil)
	behind(b, b.stand)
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
		local laid = wanted(key)
		if b.on == (laid and laid.down) and b.edge == (laid and ns.db.frames[key].between) and (b.laid and b.laid.look) == (laid and laid.look)
			and begins(b.laid) == begins(laid) and not b.anew and not b.late then return end
		b.waiting = true
		ns.afterCombat(function()
			b.waiting = nil
			if b.stand then b.stand:Hide() end
			local now = wanted(key)
			if now then pieces(key) end
			local own = b.anew and b.tall == nil and now == nil and not b.recut -- the game has just laid it itself
			b.recut = nil
			b.on, b.edge, b.anew, b.tall, b.laid = now and now.down, now and ns.db.frames[key].between, nil, now, now
			if not own then lay[key](b) end
			mana(b, now)
			-- A target's mana bar is a level over all the rest: the rim has to lie over it too.
			if now and b.mana and key ~= "player" then b.mana.bar:SetFrameLevel(b.main:GetFrameLevel()) end
			hang(b)
			if now then
				behind(b, b.bar)
			elseif b.ground then
				HealthBar.light(b.bar, false)
			end
			dress(key)
			warn(key)
		end)
	end
	if b.waiting and key == "player" and (b.anew or b.tall == nil) then stand() end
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
	local b = { key = key, box = box, bar = bar, wide = MINE.health[3], mask = mask, cut = mask:GetAtlas(), numbers = {}, art = art, main = content,
		picture = path(art, "FrameTexture"), loss = path(box, "PlayerFrameHealthBarAnimatedLoss"), texts = { LEFT = {}, RIGHT = {}, CENTER = {} } }
	for name, point in pairs(TEXTS) do
		local text = path(box, name)
		if text then table.insert(b.texts[point], text) end
	end
	local power = path(content, "ManaBarArea", "ManaBar") or path(content, "ManaBar")
	local shaped = path(power, "ManaBarMask")
	local cutAt, hung = shaped and home(shaped), power and home(power)
	if cutAt and hung and not ns.secret(shaped:GetHeight()) then
		b.mana = { bar = power, mask = shaped, wide = shaped:GetWidth(), high = shaped:GetHeight(), shape = shaped:GetAtlas(), cut = cutAt,
			point = hung, full = path(power, "FullPowerFrame") }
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

-- What hangs under the frame of `key`: the game has just put it there, by the call with this name. usual: gives where that is, for
-- what the game does not tell us (how many buffs a target has is hidden, and where the box of them hangs with it).
local function below(key, region, where, call, usual)
	local b = frames[key]
	if not b or type(region) ~= "table" or type(where[call]) ~= "function" then return end
	b.below, b.hung, b.usual = region, home(region), usual
	hooksecurefunc(where, call, function()
		b.hung = home(region) or not usual and b.hung or nil
		hang(b)
		if b.late and ns.db then refresh(key) end
	end)
end

-- ---------------------------------------------------------------------------------------------
-- When mana comes back. A spell that costs mana stops what your spirit gives for five seconds; after that some comes in every
-- two. A light crosses your mana bar: golden for the five seconds, blue from one time to the next. How much mana you have may be
-- a hidden number in a fight, that it changed is not. The beat is only shown once it was seen: two times that far apart.

local REST, BEAT, OFF = 5, 2, 0.3 -- OFF: so much may a beat be early or late
local GOLD, BLUE = { 1, 0.62, 0.08 }, { 0.45, 0.75, 0.9 }
local regen -- { bar, line = goes from 0 to 1, nobody sees it, light, spent, beat = when, sure = that is a beat, last = how much there was }

-- Does this spell cost mana? What the game does not tell counts as yes.
local function costsMana(spell)
	if ns.secret(spell) then return true end
	local costs = spell and C_Spell and C_Spell.GetSpellPowerCost and C_Spell.GetSpellPowerCost(spell)
	if ns.secret(costs) then return true end
	for _, c in ipairs(costs or {}) do
		if ns.secret(c.type) or ns.secret(c.cost) then return true end
		if c.type == 0 and (c.cost or 0) > 0 then return true end
	end
	return false
end

-- On a full bar nothing comes in: no light. Where the amount is hidden only the game knows that, and makes the light clear.
local notFull
local function full()
	local have, most = UnitPower("player", 0), UnitPowerMax("player", 0)
	return not ns.secret(have) and not ns.secret(most) and have >= most
end
local function clearWhenFull(light) light:SetAlpha(UnitPowerPercent("player", 0, false, notFull)) end

-- How far the light is now, and its colour; nil: none.
local function regenAt(now)
	local r = regen
	if full() then return nil end
	local kind = UnitPowerType("player")
	if not ns.secret(kind) and kind ~= 0 or (r.bar.unit or "player") ~= "player" then return nil end
	if r.spent and now - r.spent < REST then return (now - r.spent) / REST, GOLD end
	-- (full: nothing comes in any more)
	if not r.sure or now - math.max(r.beat, (r.spent or 0) + REST) > 2 * BEAT + OFF then return nil end
	return (now - r.beat) % BEAT / BEAT, BLUE
end

local function moveRegen()
	local share, colour = regenAt(GetTime())
	if not share then
		regen.line:Hide()
		regen.light:Hide()
		return
	end
	regen.line:SetValue(share)
	regen.light:SetVertexColor(colour[1], colour[2], colour[3])
	if not notFull then return end
	-- (the blue one is not worth a light that may never end, if the game does not answer)
	if not pcall(clearWhenFull, regen.light) then regen.light:SetAlpha(colour == BLUE and ns.secret(UnitPower("player", 0)) and 0 or 1) end
end

local function showRegen()
	if not regen or not ns.db then return end
	local on = ns.db.frames.player.regen and regenAt(GetTime()) ~= nil
	regen.line:SetShown(on)
	regen.light:SetShown(on)
	if on then moveRegen() end
end

local function manaCame(unit, token)
	if not regen or unit ~= "player" or token ~= "MANA" then return end
	local r, now = regen, GetTime()
	local have, most = UnitPower("player", 0), UnitPowerMax("player", 0)
	local before = r.last
	if ns.secret(have) then
		r.last = nil
		if r.spent and now - r.spent < OFF then return end -- that was the spell
	else
		r.last = have
		if not before or have <= before then return end
		if not ns.secret(most) and have >= most then r.sure = false end
	end
	local gap = r.beat and now - r.beat or 0
	local times = math.floor(gap / BEAT + 0.5)
	if times >= 1 and times <= 6 and math.abs(gap - times * BEAT) <= OFF then
		r.beat, r.sure = now, ns.secret(have) or ns.secret(most) or have < most
	elseif not r.sure or gap > 6 * BEAT then -- (else a potion, between two beats)
		r.beat, r.sure = now, false
	end
	showRegen()
end

local function addRegen()
	local m = frames.player and frames.player.mana
	if not m then return end
	local line = CreateFrame("StatusBar", nil, m.bar)
	line:SetAllPoints(m.bar)
	line:SetMinMaxValues(0, 1)
	local tex = line:CreateTexture(nil, "BACKGROUND")
	tex:SetTexture("Interface\\Buttons\\WHITE8X8")
	tex:SetAlpha(0)
	line:SetStatusBarTexture(tex)
	local light = m.bar:CreateTexture(nil, "ARTWORK", nil, 3) -- over the mana, under its numbers
	light:SetAtlas("UI-CastingBar-Pip")
	light:SetDesaturated(true)
	light:SetBlendMode("ADD")
	light:SetPoint("TOP", tex, "TOPRIGHT", 0, 10) -- (its pointed ends are cut off with the bar)
	light:SetPoint("BOTTOM", tex, "BOTTOMRIGHT", 0, -10)
	light:SetWidth(4)
	if C_CurveUtil and C_CurveUtil.CreateCurve then
		notFull = C_CurveUtil.CreateCurve()
		for _, p in ipairs({ { 0, 1 }, { 0.995, 1 }, { 0.999, 0 }, { 1, 0 } }) do notFull:AddPoint(p[1], p[2]) end
	end
	light:AddMaskTexture(m.mask) -- cut with the bar, in every theme (cutBars)
	light:Hide()
	line:Hide()
	line:SetScript("OnUpdate", moveRegen)
	regen = { bar = m.bar, line = line, light = light }
	ns.on("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spell)
		if unit ~= "player" or not costsMana(spell) then return end
		regen.spent = GetTime()
		showRegen()
	end)
	ns.on("UNIT_POWER_UPDATE", manaCame)
	ns.on("UNIT_DISPLAYPOWER", function(unit) if unit == "player" then showRegen() end end) -- a druid back from a form
end

function HealthBar.setup()
	add("player", path(PlayerFrame, "PlayerFrameContainer"), path(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentMain"))
	if frames.player and type(PlayerFrame_UpdateHealthBarVisuals) == "function" then
		hooksecurefunc("PlayerFrame_UpdateHealthBarVisuals", function() -- for you, or for a vehicle
			frames.player.wide = MINE.health[3]
			off("player")
			if ns.db then refresh("player") end
		end)
	end
	if frames.player and frames.player.mana and type(PlayerFrame_UpdateManaBarVisuals) == "function" then
		hooksecurefunc("PlayerFrame_UpdateManaBarVisuals", function()
			local m = frames.player.mana
			local wide, high = m.mask:GetSize()
			if not ns.secret(high) then m.wide, m.high = wide, high end
			m.shape, m.now = m.mask:GetAtlas() or m.shape, nil
			m.point = home(m.bar) or m.point
			m.mask:SetPoint(unpack(m.cut, 1, 5)) -- the game gives the shape its size again, not its place
			HealthBar.texts("player")
			off("player")
			if ns.db then refresh("player") end
		end)
	end
	addRegen()
	if type(GetPlayerBottomManagedFrameContainer) == "function" then
		below("player", GetPlayerBottomManagedFrameContainer(), _G, "PlayerFrame_ToPlayerArt")
	end
	for key, f in pairs({ target = TargetFrame, focus = FocusFrame }) do
		add(key, path(f, "TargetFrameContainer"), path(f, "TargetFrameContent", "TargetFrameContentMain"))
		local b = frames[key]
		if b then follow(b) end
		if b and type(f.UpdateHealthBarVisuals) == "function" then
			hooksecurefunc(f, "UpdateHealthBarVisuals", function()
				b.cut = b.mask:GetAtlas() or b.cut
				if b.on or b.clear then shape(b) end -- (0 counts as on)
				warn(key)
			end)
		end
		if b and b.picture then
			hooksecurefunc(b.picture, "SetAtlas", function() dress(key) end) -- a rare one, a small creature
			below(key, path(f, "TargetFrameContent", "TargetFrameContentContextual", "Auras"), f, "AnchorAuraContainer", function()
				if f.buffsOnTop then return nil end
				return { "TOPLEFT", b.picture, "BOTTOMLEFT", 5, 9 } -- (TargetFrame.lua: AURA_START_X, AURA_START_Y)
			end)
		end
	end
	for event, key in pairs({ PLAYER_TARGET_CHANGED = "target", PLAYER_FOCUS_CHANGED = "focus" }) do
		if frames[key] then ns.on(event, function() HealthBar.fresh(frames[key].bar) end) end
	end
end

function HealthBar.apply()
	for key in pairs(frames) do
		turn(key)
		refresh(key)
		warn(key)
		if frames[key].ground then trail(key) end
	end
	showRegen()
end

-- Is the bar of this frame one with its name, as far as the settings go (the name is drawn for it then: UnitFrames.lua).
function HealthBar.has(key)
	return frames[key] ~= nil and (ns.db.frames[key].bigHealth == true or HealthBar.look(ns.db.frames[key].shape) ~= nil)
end

ns.HealthBar = ns.module("HealthBar", HealthBar)
