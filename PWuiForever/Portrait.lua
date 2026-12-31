local ADDON, ns = ...

-- The portrait and the bars as one piece, for you, your target, your focus and your party (`shape`, `faceSize` and `faceHigh`
-- of ns.FRAME_OPTIONS, in db.frames[key]; the party's frames are ours: Party.lua has them drawn with what is in here).
--
-- In the game's picture of a frame the ring of the portrait and the box of the bars are side by side, with an empty panel
-- between them, and a target's portrait hangs lower than its bars. Here the box is closed at the portrait by the mirror image
-- of its outer end, and the portrait stands over that end: round, square or in another of the game's frames, as big and as
-- high as the player wants it.
--
-- Nothing of the game's is replaced. Its picture of the frame is faded out (Skin.fade) and drawn again out of its own parts;
-- its portrait lies under ours, at the same place and as big, so that what hangs on it goes along (a raid mark, a ready
-- check, combo points). All of it are plain textures: they change in a fight too.
--
-- The ring has to be over the bars and under the level and the texts, so our pieces are the textures of the frame that has
-- the level: with frames of one level the game draws layer by layer. A target's mana bar is a level higher there, and is
-- brought down to the others out of a fight.
--
-- A dragon is made for the game's round ring: a frame that has one is "joined", whatever shape was picked. The themes with a box of
-- their own for the bars (ns.BOXED, HealthBar.lua) are round, and stay under a dragon: a target's bars cannot change in a fight.
-- There the portrait goes with the box the bars really have.
local Skin = ns.Skin
local path = Skin.path

local CIRCLE = "CircleMask"
local CLAMP = "CLAMPTOBLACKADDITIVE"
local STRIP = 11     -- how wide the end of the box is that is mirrored
local RING = 32.8    -- the game's ring: from its middle to its outer edge
local CUT = 33.6     -- and half of the square it is cut out in

local Portrait = {}

-- In the units of the game's frame (232 x 100), from its top left corner. dir: which way the portrait is from the bars;
-- bar: where what is seen of the bars begins there; top, foot, x1, x2: the edges of the box round them; x, y: the middle of
-- the ring; art, wide, high: the picture. The box is the picture from a to b, and its end from `out` on once more at `near`.
local SIDES = {
	player = { dir = -1, bar = 89, top = 25.5, foot = 73.5, x1 = 86.5, x2 = 212, x = 53.6, y = 50, a = 94.5, b = 215, out = 204, near = 83.5,
		art = "UI-HUD-UnitFrame-Player-PortraitOn", wide = 198, high = 71 },
	target = { dir = 1, bar = 143.5, top = 23.5, foot = 71.5, x1 = 21, x2 = 147, x = 178.6, y = 49.6, a = 19, b = 138, out = 19, near = 138,
		art = "UI-HUD-UnitFrame-Target-PortraitOn", wide = 194, high = 68 },
}
SIDES.focus = SIDES.target
local THIRD = 11     -- so much further down is the box of a druid in a form, with a third bar (and its picture 1.5 lower)

-- The shapes. r: from the middle to the outer edge at 100% (flush: half as much as the box is high); up: how much higher than
-- the middle of the bars it stands; inside: how far a square one reaches over the bars; face: how much of r the face is.
-- art: another frame of the game's, its size, its middle and its r in its own pixels; turn: it has an outer side, mirrored
-- for a target; gem: a part of it that keeps its colour in every theme (x, y, r); disc: the level has a place of its own in it
-- (from the middle); light: its metal is much darker than the bars' and gets more light in a theme. fight: where the game's
-- small crossed swords go, in r: towards the bars, down. over: how far what is seen of it goes, in r: outwards, up, down.
local SHAPES = {
	joined = { r = RING, up = 2, face = 0.86, fight = { 0.12, 0.95 } },
	square = { flush = true, square = true, face = 0.92, fight = { 0.25, 1.02 }, over = { 1.05, 1.05, 1.05 },
		art = "Legacy-Tree-Frame-icon-frame", wide = 120, high = 120, x = 60, y = 60, of = 46 },
	medal = { r = 33.5, up = 2, face = 0.73, fight = { 0.62, 0.80 }, disc = { 0, 0.83 }, light = true, over = { 1.03, 1.04, 1.24 },
		art = "delves-companion-portrait-frame", wide = 228, high = 247, x = 113, y = 113, of = 85.4 },
	jewel = { r = 33.5, up = 2, face = 0.89, fight = { 0.55, 0.86 }, gem = { 40, 71.5, 7 }, over = { 1, 1.02, 1.14 },
		art = "pvptalents-warmode-ring", wide = 80, high = 84, x = 40.1, y = 38.3, of = 37.5 },
	vine = { r = 30, square = true, inside = 3, face = 0.87, turn = true, fight = { 0.20, 1.02 }, over = { 1.42, 1.10, 1.25 },
		art = "spellbook-item-iconframe", wide = 138, high = 131, x = 79, y = 61, of = 52 },
}

-- Those of the boxed themes: a thin ring of Forever's, the face darker towards it (shade). bar: where the bars begin as far as the
-- portrait goes, on your side. dark: its colour while no theme colours it: as dark as the line round the bars.
for name, own in pairs({ shadow = { dark = { 0.22, 0.21, 0.20 } }, cut = {}, blade = {}, step = { r = 32.5, bar = 75.6 } }) do
	SHAPES[name] = { boxed = true, shade = true, r = own.r or 32, face = 0.94, bar = own.bar or 76.8, dark = own.dark, fight = { 0.12, 0.95 },
		art = "character-create-icon-circle-frame", wide = 64, high = 64, x = 32, y = 31.5, of = 30.5 }
end
local SHADE = "portrait-frame-color" -- black, solid at the edge and nothing in the middle

-- The shape to draw for the one that was picked: nil for the game's own, the round one under a dragon and where the game has
-- no such art.
function Portrait.shape(name, dragon)
	local shape = SHAPES[name]
	if not shape then return nil end
	if shape.boxed then return ns.HealthBar.look(name) and Skin.atlas(shape.art) and name or "joined" end
	return (dragon or shape.art and not Skin.atlas(shape.art)) and "joined" or name
end

-- The box of a theme that has one of its own, on the side of `key`: what SIDES says of the game's.
local boxes = {}
local function sideOf(key, name)
	if not SHAPES[name].boxed then return SIDES[key] end
	local id = (key == "player" and "" or "-") .. name
	if not boxes[id] then
		local side = ns.HealthBar.side(name, key ~= "player")
		side.bar = key == "player" and SHAPES[name].bar or 232 - SHAPES[name].bar
		boxes[id] = setmetatable(side, { __index = SIDES[key] })
	end
	return boxes[id]
end

-- Where a portrait stands and how big it is. down: how much lower than the game's the foot of the box is.
function Portrait.measure(key, name, size, high, down)
	local side, shape = sideOf(key, name), SHAPES[name]
	local half = (side.foot - side.top + down) / 2
	local r, up = (shape.flush and half or shape.r) * size, high + (shape.up or 0)
	local reach = r - (shape.inside or 0)
	if not shape.square then -- so far over the end of the box that it hides both corners, or as far as it can
		local corner = half + math.abs(up)
		reach = math.sqrt(math.max(r * r - corner * corner, (0.55 * r) ^ 2))
	end
	local m = { side = side, shape = shape, r = r, down = down, x = side.bar + side.dir * reach, y = side.top + half - up, bar = SIDES[key].bar }
	-- (how far the bars of such a box reach under the ring goes by the ring)
	if shape.boxed then m.side = setmetatable(ns.HealthBar.side(name, key ~= "player", m), { __index = side }) end
	return m
end

-- How far the portrait reaches into the bars at the height y. from: where they begin there, if not where the game's do.
local function into(m, y, from)
	local wide, off = m.r, math.abs(y - m.y)
	if m.shape.square then
		if off > m.r then return 0 end
	else
		wide = math.sqrt(math.max(0, m.r * m.r - off * off))
	end
	return math.max(0, wide - (m.x - (from or m.bar)) * m.side.dir)
end
Portrait.reach = into

-- How far the portrait and the box of the bars go together, on your side of them: the left edge, the top, the foot, the right edge.
local ROUND = { 1, 1, 1 }
function Portrait.ends(m)
	local side, over, r = m.side, m.shape.over or ROUND, m.r
	return math.min(side.x1, m.x - over[1] * r), math.min(side.top, m.y - over[2] * r), math.max(side.foot + m.down, m.y + over[3] * r), side.x2
end

-- ---------------------------------------------------------------------------------------------
-- The pieces

-- back: whose textures the box is made of, in the layer and level given; front: the same of the portrait. at: where they are not
-- as big as the game's frame: how big that is (k), and which point of it (x, y) is at the parent's `corner`; without one at the
-- middle of its top edge (a small picture in the settings window).
function Portrait.new(back, front, layer, level, at)
	local k, ox, oy = at and at.k or 1, at and at.x or 0, at and at.y or 0
	local corner = at and (at.corner or "TOP") or "TOPLEFT"
	local list = {}
	local function piece(parent, on, sub)
		local t = parent:CreateTexture(nil, on, nil, sub)
		t:SetTexelSnappingBias(0) -- they are one picture: none of them is moved to a whole pixel by itself
		t:SetSnapToPixelGrid(false)
		t:Hide()
		list[#list + 1] = t
		return t
	end
	local function put(t, x, y, w, h)
		t:SetSize(w * k, h * k)
		t:SetPoint("TOPLEFT", t:GetParent(), corner, (x - ox) * k, (oy - y) * k)
	end
	local function round(t)
		local mask = front:CreateMaskTexture()
		mask:SetAtlas(CIRCLE, false, nil, nil, CLAMP, CLAMP)
		if t then t:AddMaskTexture(mask) end
		return mask
	end

	local o = {}
	local box, closed = piece(back, layer, level), piece(back, layer, level)
	o.face = piece(front, "ARTWORK", 4)
	local own, frame, gem = piece(front, "ARTWORK", 5), piece(front, "ARTWORK", 5), piece(front, "ARTWORK", 6)
	local shade = piece(front, "ARTWORK", 5) -- (its frame lies in the place of the gem then, over it)
	if Skin.atlas(SHADE) then shade:SetAtlas(SHADE) end
	shade:SetVertexColor(0, 0, 0)
	shade:SetAlpha(0.85)
	local thin = piece(front, "ARTWORK", 6)
	local circle, ownCircle, gemCircle, cut = round(shade), round(own), round(gem), false
	o.metal = { box, closed, own, frame, thin } -- (the face and the gem have colours of their own)

	-- art: the picture of the frame its box is made of now; ring: the one with its ring.
	function o.lay(m, art, ring)
		local side, shape, c = m.side, m.shape, m.r / (m.shape.of or RING)
		local function slice(t, from, x1, x2, y1, y2)
			local info = C_Texture.GetAtlasInfo(from) or {}
			local w, h = info.width or side.wide, info.height or side.high
			local left, top = 116 - w / 2, 50 + (m.third and 1.5 or 0) * (from == art and 1 or 0) - h / 2
			y1, y2 = y1 or top, y2 or top + h
			Skin.slice(t, from, (x1 - left) / w, (x2 - left) / w, (y1 - top) / h, (y2 - top) / h)
			return y1, y2 - y1
		end
		if not shape.boxed then
			local top, high = slice(box, art, side.a, side.b)
			put(box, side.a, top, side.b - side.a, high)
			slice(closed, art, side.out + STRIP, side.out)
			put(closed, side.near, top, STRIP, high)
		end

		local f = shape.face * m.r
		put(o.face, m.x - f, m.y - f, 2 * f, 2 * f)
		put(circle, m.x - f, m.y - f, 2 * f, 2 * f)
		if cut ~= not shape.square then
			cut = not shape.square
			if cut then o.face:AddMaskTexture(circle) else o.face:RemoveMaskTexture(circle) end
		end
		if shape.art then
			local turned, frame = shape.turn and side.dir > 0, shape.boxed and thin or frame
			Skin.slice(frame, shape.art, turned and 1 or 0, turned and 0 or 1, 0, 1)
			Skin.light(frame, shape.light)
			put(frame, m.x - (turned and shape.wide - shape.x or shape.x) * c, m.y - shape.y * c, shape.wide * c, shape.high * c)
		else
			slice(own, ring, side.x - CUT, side.x + CUT, side.y - CUT, side.y + CUT)
			put(own, m.x - CUT * c, m.y - CUT * c, 2 * CUT * c, 2 * CUT * c)
			local edge = (CUT - 0.2) * c
			put(ownCircle, m.x - edge, m.y - edge, 2 * edge, 2 * edge)
		end
		local g = shape.gem
		if g then
			Skin.slice(gem, shape.art, (g[1] - g[3]) / shape.wide, (g[1] + g[3]) / shape.wide, (g[2] - g[3]) / shape.high, (g[2] + g[3]) / shape.high)
			for _, t in ipairs({ gem, gemCircle }) do
				put(t, m.x + (g[1] - g[3] - shape.x) * c, m.y + (g[2] - g[3] - shape.y) * c, 2 * g[3] * c, 2 * g[3] * c)
			end
		end
		for _, t in ipairs(list) do t:Show() end
		box:SetShown(not shape.boxed)
		closed:SetShown(not shape.boxed)
		own:SetShown(not shape.art)
		frame:SetShown(shape.art ~= nil and not shape.boxed)
		thin:SetShown(shape.boxed == true)
		shade:SetShown(shape.shade == true and Skin.atlas(SHADE) and true or false)
		gem:SetShown(g ~= nil)
		if shape.shade then put(shade, m.x - f, m.y - f, 2 * f, 2 * f) end
		if thin.dark ~= shape.dark then
			thin.dark = shape.dark
			if o.forge then o.forge() end
		end
	end
	function o.hide()
		for _, t in ipairs(list) do t:Hide() end
	end
	return o
end

-- ---------------------------------------------------------------------------------------------
-- The game's frames

local frames = {} -- key -> see add(); now: where its portrait is (Portrait.measure), nil: as the game has it
local places = setmetatable({}, { __mode = "k" }) -- a region of the game's that we moved -> where it was, how big

-- A region of the game's with its middle at x, y of its frame, w wide and high; without x: back where the game had it.
local function move(region, to, x, y, w)
	if not region then return end
	local was = places[region]
	if not x then
		if not was then return end
		places[region] = nil
		region:ClearAllPoints()
		region:SetPoint(was[1], was[2], was[3], was[4], was[5])
		if was[6] then region:SetSize(was[6], was[7]) end
		return
	end
	if not was then
		was = { region:GetPoint(1) }
		if w then was[6], was[7] = region:GetSize() end
		for i = 1, 7 do
			if ns.secret(was[i]) then return end
		end
		if not was[5] then return end
		places[region] = was
	end
	local k = region.GetScale and region:GetScale() or 1 -- (the PvP icon is one of 80%)
	region:ClearAllPoints()
	region:SetPoint("CENTER", to, "TOPLEFT", x / k, -y / k)
	if w then region:SetSize(w, w) end
end

-- Questie puts a picture on the frame of a target that one of your quests asks for: a bag, a sword. It is bare, and its place
-- is reckoned for the game's own portrait: on ours it lies on the head. Here it is a badge like the level's, at the other corner.
-- One the player gave a place of their own in Questie stays there.
local quests = {} -- Questie's frame -> { disc = our ring under its picture, wide, high = as big as Questie made it, k = its size next to the usual }
local QUESTIE_X, QUESTIE_Y, QUESTIE_WIDE = -30, 25, 27.2 -- where Questie puts it, and how wide
local DISC, BADGE, PICTURE = "UI-HUD-UnitFrame-SmallCircle", 0.85, 18

local function badge(f, b, m)
	local q = quests[f]
	if not m then
		if q and q.on then
			q.on = false
			q.disc:Hide()
			q.laying = true
			f:SetSize(q.wide, q.high)
			f:ClearAllPoints()
			f:SetPoint("RIGHT", QUESTIE_X, QUESTIE_Y)
			q.laying = false
		end
		return
	end
	if not (q and q.on) then
		local point, _, _, x, y = f:GetPoint(1)
		if point ~= "RIGHT" or math.abs((x or 0) - QUESTIE_X) > 0.5 or math.abs((y or 0) - QUESTIE_Y) > 0.5 then return end
		if not q then
			q = { disc = f:CreateTexture(nil, "BACKGROUND") }
			q.disc:SetAtlas(DISC, true)
			q.disc:SetPoint("CENTER")
			ns.UnitFrames.plate(q.disc, b.key)
			quests[f] = q
			hooksecurefunc(f, "SetPoint", function() -- its place or size is changed in Questie
				if q.laying or not q.on then return end
				q.on = false
				q.disc:Hide()
				Portrait.quests()
			end)
		end
		q.wide, q.high = f:GetSize()
		q.on = true
	end
	local k = q.wide / QUESTIE_WIDE
	local wide = b.disc and b.disc:GetWidth() or 0
	wide = (type(wide) == "number" and not ns.secret(wide) and wide > 0 and wide or 34) * BADGE * k
	local off = math.max(0.966 * m.r, 24)
	local dx, dy = 0.664 * off, 0.747 * off
	if m.shape.square then dx = math.max(m.r - 5, 17); dy = dx end
	q.laying = true
	f:SetSize(PICTURE * k, PICTURE * k)
	f:ClearAllPoints()
	f:SetPoint("CENTER", b.main, "TOPLEFT", m.x + b.side.dir * dx, -(m.y - dy))
	q.laying = false
	q.disc:SetSize(wide, wide)
	q.disc:Show()
end

-- It is made with the first such target, and has no name: a frame on the target's with a picture and nothing else we know.
function Portrait.quests()
	local b = frames.target
	if not b or not ns.db or type(Questie) ~= "table" or not Skin.atlas(DISC) then return end
	for _, f in ipairs({ b.frame:GetChildren() }) do
		if quests[f] then
			badge(f, b, b.now)
		elseif b.now and not (f.IsForbidden and f:IsForbidden()) and not f:GetName() and type(rawget(f, "Icon")) == "table"
			and f:GetFrameStrata() == "MEDIUM" and f:GetNumPoints() == 1 then
			badge(f, b, b.now)
		end
	end
end

-- What of the frame is round its portrait: the level, the PvP icon and the rest go where the portrait is.
local function around(b, m)
	local side, main = b.side, b.main
	if not m then
		for _, region in ipairs({ b.theirs, b.mask, b.disc, b.hit, b.rest, b.swords }) do move(region) end
		-- (in the game's place it lies on the ring of the level, and a target's under it)
		move(b.pvp, main, side.x + side.dir * 35, side.y + 3)
		return
	end
	local out, r = side.dir, m.r
	local f = 2 * m.shape.face * r
	move(b.theirs, b.art, m.x, m.y, f)
	move(b.mask, b.art, m.x, m.y, f)
	move(b.hit, main, m.x, m.y)
	local dx, dy = 0.664 * math.max(0.966 * r, 24), 0.747 * math.max(0.966 * r, 24)
	if m.shape.disc then
		dx, dy = m.shape.disc[1] * r, m.shape.disc[2] * r
	elseif m.shape.square then
		dx = math.max(r - 5, 17)
		dy = dx
	end
	move(b.disc, main, m.x + out * dx, m.y + dy)
	move(b.pvp, main, m.x + out * (r + (m.shape.square and 4 or 1)), m.y + (m.shape.square and r - 32 or -3)) -- over the level
	move(b.rest, main, m.x - out * 0.62 * r, m.y - 1.04 * r)
	move(b.swords, main, m.x - out * m.shape.fight[1] * r, m.y + m.shape.fight[2] * r)
end

-- The name keeps clear of the portrait. (The numbers on the bars: HealthBar.texts.) A target's hangs by its outer end.
local NAME = { player = 116, target = 117, focus = 117 }

local function title(key)
	local b = frames[key]
	if not b.name then return end
	local y, left, right = ns.HealthBar.line(key)
	if y and b.now then -- in a box of ours: in the middle of what is free of its line
		if not b.stood then
			b.stood = { b.name:GetPoint(1) }
			for i = 1, 5 do
				if ns.secret(b.stood[i]) then b.stood[i] = nil end
			end
		end
		b.narrow = true
		b.name:SetWidth(right - left)
		b.name:ClearAllPoints()
		b.name:SetPoint("CENTER", b.main, "TOPLEFT", (left + right) / 2, -y)
		return
	elseif b.stood then
		if key ~= "player" then
			local colour = path(b.main, "ReputationColor")
			if b.stood[5] then
				b.name:ClearAllPoints()
				b.name:SetPoint(unpack(b.stood, 1, 5))
			elseif colour then -- the game did not tell where it was: where its own frame puts it
				b.name:ClearAllPoints()
				b.name:SetPoint("TOPLEFT", colour, "TOPRIGHT", -126, -4)
			end
		end
		b.stood = nil
	end
	local room = b.now and into(b.now, 36) or 0
	if room == 0 and not b.narrow then return end
	b.narrow = room > 0
	b.name:SetWidth(NAME[key] - room)
	if key == "player" then b.name:SetPoint("CENTER", b.main, "TOPLEFT", 149 + room / 2, -37) end
end

-- The face once more, over the bars: whole, our mask or a square frame cuts it.
local function replaced(b, cfg)
	return cfg.classPortrait or type(UnitFrame_ShouldReplacePortrait) == "function" and UnitFrame_ShouldReplacePortrait(b.frame)
end

local function face(key)
	local b = frames[key]
	if not b.now or not b.frame.unit then return end
	local tex, unit = b.pieces.face, b.frame.unit
	local ok, icon = pcall(replaced, b, ns.db.frames[key])
	if ok and icon then
		ok, icon = pcall(ns.UnitFrames.classAtlas, unit)
		if ok and icon then
			tex:SetAtlas(icon)
			return
		end
	end
	tex:SetTexCoord(0, 1, 0, 1) -- (a class icon is a piece of its picture)
	pcall(SetPortraitTexture, tex, unit, true)
end

-- A dragon round the portrait. x, y: the top left corner of its picture where the game's ring is.
function Portrait.dragon(key, tex, x, y, wide, high)
	local b = frames[key]
	local m = b and b.now
	if not m then return end
	local k = m.r / RING
	tex:SetSize(wide * k, high * k)
	tex:ClearAllPoints()
	tex:SetPoint("TOPLEFT", b.main, "TOPLEFT", m.x + (x - m.side.x) * k, -(m.y + (y - m.side.y) * k))
end

-- A target's: the game's own is under the bars and under our ring, so it is drawn once more over them.
local function elite(b, m)
	local theirs = b.boss
	if not theirs then return end
	Skin.fade(theirs, m ~= nil)
	local art = m and theirs:IsShown() and theirs:GetAtlas()
	if not art then
		if b.dragon then b.dragon:Hide() end
		return
	end
	if not b.dragon then
		b.dragon = b.main:CreateTexture(nil, "ARTWORK", nil, 7)
		Skin.dark(b.dragon, "elite", false, true)
	end
	b.dragon:SetAtlas(art)
	b.dragon:Show()
	local info = C_Texture.GetAtlasInfo(art) or {}
	local _, _, _, x, y = theirs:GetPoint(1)
	local wide = info.width or 100
	Portrait.dragon(b.key, b.dragon, 232 + (x or 0) - wide, -(y or 0), wide, info.height or 100)
end

local function dragonOn(b)
	if b.key == "player" then
		local kind = ns.UnitFrames.ornaments[ns.db.frames.player.ornament]
		return kind and Skin.atlas(kind[1]) and kind[1]
	end
	local art = b.boss and b.boss:IsShown() and b.boss:GetAtlas()
	return type(art) == "string" and not ns.secret(art) and art
end

local function lay(key)
	local b = frames[key]
	if not b or not ns.db then return end
	local cfg = ns.db.frames[key]
	local dragon = dragonOn(b)
	-- the bars have a box of ours: that theme's, also one that was picked in this fight and waits for its end
	local name = ns.HealthBar.drawn(key)
	if name then
		name = Portrait.shape(name)
	elseif not (key == "player" and PlayerFrame.state == "vehicle") then
		name = Portrait.shape(cfg.shape, dragon)
		if name and SHAPES[name].boxed then name = "joined" end
	end
	-- the picture the game has there now: a rare one's has a silver ring, that of a druid in a form a third bar
	local art = b.picture:GetAtlas()
	if type(art) ~= "string" or ns.secret(art) or not Skin.atlas(art) then art = b.side.art end
	local ring, third = art, b.third and b.third:IsShown() and b.third:GetAtlas()
	third = type(third) == "string" and Skin.atlas(third) and third
	local now = table.concat({ name or "", cfg.faceSize, cfg.faceHigh, b.down, art, third or "", dragon or "" }, " ")
	if b.seen == now then return end
	b.seen = now

	local m
	if name then
		m = Portrait.measure(key, name, cfg.faceSize, cfg.faceHigh, b.down + (third and THIRD or 0))
		m.third = third and true or false
	end
	b.now = m
	Skin.fade(b.picture, m ~= nil)
	Skin.fade(b.third, m ~= nil)
	if m then
		if not b.pieces then
			b.pieces = Portrait.new(b.art, b.main, "BACKGROUND", 2)
			for _, t in ipairs(b.pieces.metal) do ns.UnitFrames.plate(t, key) end
			b.pieces.forge = function() ns.UnitFrames.forge(key) end
			b.pieces.face:SetVertexColor(b.theirs:GetVertexColor())
			b.pieces.face:SetAlpha(b.theirs:GetAlpha())
		end
		b.pieces.lay(m, third or art, ring)
		face(key)
		if b.power and not b.level then
			b.level = true
			ns.afterCombat(function() b.power:SetFrameLevel(b.main:GetFrameLevel()) end)
		end
	elseif b.pieces then
		b.pieces.hide()
	end
	around(b, m)
	if key == "target" then Portrait.quests() end
	title(key)
	elite(b, m)
	if key == "player" then ns.UnitFrames.decorate() end
	ns.UnitFrames.fit(key, m)
	ns.HealthBar.closed(key, m ~= nil)
	ns.HealthBar.texts(key)
	ns.CastBar.stand(key)
	if b.combo then b.combo:SetScale(m and math.max(0.8, m.r / RING * (m.shape.square and 1.3 or 1)) or 1) end
end

-- The bars of `key` have another box now, or the game's again (HealthBar.lua).
function Portrait.again(key)
	if frames[key] then lay(key) end
end

-- For the other modules, through UnitFrames.face: how far the portrait of `key` reaches into the bars at a height of its frame,
function Portrait.into(key, y, from)
	local b = frames[key]
	return b and b.now and into(b.now, y, from) or 0
end

-- is this piece of the game's in the way of the shape (the level's disc where the art has one, the corner of the game's
-- square portrait),
function Portrait.hides(key, region)
	local b = frames[key]
	if not b or not b.now then return false end
	return region == b.corner or (region == b.disc and b.now.shape.disc ~= nil)
end

-- and the foot of its box is so much lower now.
function Portrait.lower(key, down)
	local b = frames[key]
	if not b or b.down == down then return end
	b.down = down
	lay(key)
end

local function add(key, frame, art, main, extra, own)
	if not (type(frame) == "table" and art and main and type(main.CreateTexture) == "function") then return end
	if not (own.theirs and path(art, "FrameTexture")) then return end
	local b = own
	b.key, b.frame, b.art, b.main, b.side, b.down = key, frame, art, main, SIDES[key], 0
	b.picture = path(art, "FrameTexture")
	b.disc, b.pvp = path(main, "LevelBackgroundCircle"), path(main, "PvpBackgroundIcon") or path(extra, "PvpBackgroundIcon")
	if b.pvp then b.pvp:SetDrawLayer("OVERLAY", 5) end -- over the ring of the level
	frames[key] = b
	-- The game greys the face of a target someone else tapped, and lets that of a dying player blink.
	hooksecurefunc(b.theirs, "SetVertexColor", function(_, r, g, bl)
		if b.pieces then b.pieces.face:SetVertexColor(r, g, bl) end
	end)
	hooksecurefunc(b.theirs, "SetAlpha", function(_, a)
		if b.pieces then b.pieces.face:SetAlpha(a) end
	end)
end

function Portrait.setup()
	local art = path(PlayerFrame, "PlayerFrameContainer")
	local main = path(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentMain")
	local extra = path(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentContextual")
	add("player", PlayerFrame, art, main, extra, { theirs = path(art, "PlayerPortrait"), mask = path(art, "PlayerPortraitMask"),
		third = path(art, "AlternatePowerFrameTexture"), name = PlayerName, hit = path(main, "HitIndicator", "HitText"),
		rest = path(extra, "PlayerRestLoop", "RestTexture"), swords = path(extra, "AttackIcon"), corner = path(extra, "PlayerPortraitCornerIcon") })
	for _, name in ipairs({ "PlayerFrame_ToVehicleArt", "PlayerFrame_ToPlayerArt" }) do
		if type(_G[name]) == "function" then hooksecurefunc(name, function() lay("player") end) end
	end
	if type(PlayerFrame_UpdatePlayerNameTextAnchor) == "function" then
		hooksecurefunc("PlayerFrame_UpdatePlayerNameTextAnchor", function() if frames.player and ns.db then title("player") end end)
	end
	for key, f in pairs({ target = TargetFrame, focus = FocusFrame }) do
		art, main = path(f, "TargetFrameContainer"), path(f, "TargetFrameContent", "TargetFrameContentMain")
		add(key, f, art, main, path(f, "TargetFrameContent", "TargetFrameContentContextual"), { theirs = path(art, "Portrait"),
			boss = path(art, "BossPortraitFrameTexture"), name = path(main, "Name"), power = path(main, "ManaBar"),
			combo = key == "target" and type(ComboFrame) == "table" and not ComboFrame:IsProtected() and ComboFrame or nil })
		if frames[key] and type(f.CheckClassification) == "function" then
			hooksecurefunc(f, "CheckClassification", function() lay(key) end) -- another picture, a dragon or none
		end
	end
	if type(UnitFramePortrait_Update) == "function" then
		hooksecurefunc("UnitFramePortrait_Update", function(frame)
			for key, b in pairs(frames) do
				if b.frame == frame and ns.db then face(key) end
			end
		end)
	end
	-- (Questie hears of a target in its own time, and of a quest that is done: after it)
	for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "QUEST_LOG_UPDATE" }) do
		ns.on(event, function() C_Timer.After(0, Portrait.quests) end)
	end
	-- (the game's own options "class icon as the portrait" come by another way: UnitFrames.lua)
	ns.on("CVAR_UPDATE", function(name)
		if name ~= "ReplaceMyPlayerPortrait" and name ~= "ReplaceOtherPlayerPortraits" then return end
		C_Timer.After(0, function()
			for key in pairs(frames) do face(key) end
		end)
	end)
end

function Portrait.apply()
	for key in pairs(frames) do
		lay(key)
		face(key)
	end
end

ns.Portrait = ns.module("Portrait", Portrait)
