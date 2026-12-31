local ADDON, ns = ...

-- The game's unit frames: you, your target and focus, their targets, your pet, your party. Each has settings of its own
-- (ns.FRAME_OPTIONS in Data.lua, saved in db.frames[key]):
--   colours    the health bar in the class colour of a player or the reaction colour of a creature, the name too
--   pieces     the name, the level, the glow, the PvP icon and more can be taken out of sight
--   portrait   the icon of a player's class in place of the face
--   glow       what the game lights up in a fight goes round the whole frame
--   fight      crossed swords beside the frame of a player who is in combat
--   shape      the portrait and the bars as one piece, the portrait as big as the player wants it: Portrait.lua
--   ornament   your frame is an elite's, a boss's or a rare one's: the game's dragon, and all of the frame in its metal
--   opacity    how solid the whole frame is
--   size       of you, your target and focus, on top of the one in Edit Mode; you and your target as a pair
--   size and place of a target's target: it has no box in Edit Mode, so these two are ours
-- The frames stay the game's. Where you, your target, focus, pet and party stand is Edit Mode's.
--
-- The game never colours these health bars itself (their green is in the picture), so a bar we coloured stays so until
-- its unit changes: we colour after the game filled it (UnitFrameHealthBar_Update) and when the unit behind it changes.
local Skin = ns.Skin
local path = Skin.path

local UnitFrames = {}

local bars = setmetatable({}, { __mode = "k" })    -- health bar -> { name = its name's font string, key = whose settings }
local shown = setmetatable({}, { __mode = "k" })   -- health bar -> { r, g, b } we gave it
local grey = setmetatable({}, { __mode = "k" })    -- health bar -> true while we took the colour out of its picture
local named = setmetatable({}, { __mode = "k" })   -- font string -> the colour key we gave it
local inBar = setmetatable({}, { __mode = "k" })   -- font string -> { font = the one it had before it stood in a health bar, light }
local members = setmetatable({}, { __mode = "k" }) -- party member frames that are known
local owners = setmetatable({}, { __mode = "k" })  -- a frame of the game's -> whose settings it follows
local dimmed = setmetatable({}, { __mode = "k" })  -- frame -> true while we made it less solid
local icons = setmetatable({}, { __mode = "k" })   -- frame -> true while its portrait is a class icon of ours
local moved = setmetatable({}, { __mode = "k" })   -- a target's target -> true while it is not where the game put it
-- What Portrait.lua says or does, where it is there: a new file of an addon is not loaded before the game is started anew.
function UnitFrames.face(what, ...)
	if ns.Portrait then return ns.Portrait[what](...) end
end

local entries = {}                                 -- key -> { { frame =, parent =, parts = { option -> { regions } } }, ... }
local waiting = {}                                 -- key -> true: its place is set when the fight ends

-- ---------------------------------------------------------------------------------------------
-- Colours

-- "color", r, g, b: paint it. "offline": grey, as the game shows an offline party member. nil: as the game draws it.
local function wanted(unit, cfg)
	if not unit or not UnitExists(unit) then return nil end
	if not UnitIsConnected(unit) then return "offline" end
	local r, g, b
	if cfg.classHealth then r, g, b = Skin.classColor(unit) end
	if not r and cfg.reactionHealth then r, g, b = Skin.reactionColor(unit) end
	if r then return "color", r, g, b end
	return nil
end

-- light: the bar it stands in is so bright that it needs an edge.
local function paintName(name, unit, cfg, key, light)
	-- In the health bar (HealthBar.lua) it is white: with the game's soft shadow, on a very bright one with an edge.
	local inside = ns.HealthBar.has(key)
	if inside and (not inBar[name] or inBar[name].light ~= light) then
		inBar[name] = inBar[name] or { font = name:GetFontObject() or GameFontNormalSmall }
		inBar[name].light = light
		name:SetFontObject(light and GameFontNormalSmallOutline or inBar[name].font)
		named[name] = nil
	elseif not inside and inBar[name] then
		name:SetFontObject(inBar[name].font)
		inBar[name] = nil
		named[name] = true -- to be coloured as the game has it
	end
	local r, g, b
	if cfg.classNames and unit then
		local ok, cr, cg, cb = pcall(Skin.classColor, unit)
		if not ok then return end
		r, g, b = cr, cg, cb
	end
	if inside and (not r or cfg.classHealth) then r, g, b = 1, 1, 1 end -- (on a bar in the same colour it could not be read)
	if r then
		local code = r * 65536 + g * 256 + b
		if named[name] ~= code then
			named[name] = code
			name:SetTextColor(r, g, b)
		end
	elseif named[name] then
		named[name] = nil
		name:SetTextColor(1, 0.82, 0) -- the game's own gold
	end
end

local function paint(bar, force)
	local info = bars[bar]
	if not info then return end
	local unit = bar.unit
	local cfg = ns.db.frames[info.key]
	local ok, state, r, g, b = pcall(wanted, unit, cfg)
	if not ok then state = nil end -- hidden in this fight: the game's look, not the colour of the unit before
	local old = shown[bar]
	if state == "color" then
		if force or not old or old[1] ~= r or old[2] ~= g or old[3] ~= b then
			if bar.SetStatusBarDesaturated then bar:SetStatusBarDesaturated(true) end
			grey[bar] = true
			ns.HealthBar.bright(bar, true)
			bar:SetStatusBarColor(r, g, b)
			if old then
				old[1], old[2], old[3] = r, g, b
			else
				shown[bar] = { r, g, b }
			end
		end
	else
		if old then
			shown[bar] = nil
			ns.HealthBar.bright(bar, false)
			bar:SetStatusBarColor(1, 1, 1)
		end
		-- The game greys an offline party member itself, and nothing else: the grey is ours to keep and to undo.
		if state == "offline" then
			if (force or not grey[bar]) and bar.SetStatusBarDesaturated then bar:SetStatusBarDesaturated(true) end
			grey[bar] = true
		elseif grey[bar] then
			grey[bar] = nil
			if bar.SetStatusBarDesaturated then bar:SetStatusBarDesaturated(false) end
		end
	end
	if info.name then paintName(info.name, unit, cfg, info.key, state == "color" and ns.HealthBar.pale(r, g, b)) end
end

-- key: whose settings this bar follows, one of ns.FRAMES (each frame has its own).
local function register(bar, name, key)
	if type(bar) ~= "table" or type(bar.SetStatusBarColor) ~= "function" then return nil end
	if not bars[bar] then
		bars[bar] = { key = key, name = (type(name) == "table" and type(name.SetTextColor) == "function") and name or nil }
	end
	return bar
end

local function all()
	for bar in pairs(bars) do paint(bar, true) end
end

-- A bar of ours that stands in for one of the game's (HealthBar.lua): in the colour that one has.
function UnitFrames.paint(bar, key)
	register(bar, nil, key)
	paint(bar, true)
end

-- ---------------------------------------------------------------------------------------------
-- Pieces, portrait, opacity

-- One frame of the game's under the settings of `key`. parts: for each "hide" option the pieces it takes out of sight.
local function entry(key, frame, parts, parent)
	if type(frame) ~= "table" then return nil end
	entries[key] = entries[key] or {}
	local e = { frame = frame, parts = parts or {}, parent = parent }
	table.insert(entries[key], e)
	owners[frame] = key
	return e
end

-- The game's own icon of a class, or nil: not a player, hidden in this fight, or no such picture on this client.
local atlases = {}
local function classAtlas(unit)
	if not UnitIsPlayer(unit) then return nil end
	local class = UnitClassBase and UnitClassBase(unit)
	if class == nil then
		local _
		_, class = UnitClass(unit)
	end
	if type(class) ~= "string" or ns.secret(class) then return nil end
	local atlas = atlases[class]
	if atlas == nil then
		atlas = (type(GetClassAtlas) == "function" and GetClassAtlas(class)) or ("classicon-" .. class:lower())
		atlas = Skin.atlas(atlas) and atlas or false
		atlases[class] = atlas
	end
	return atlas or nil
end

-- After the game drew a portrait (it does so for a target's target every frame): ours over it, if this frame asks.
local function portrait(frame)
	local key = owners[frame]
	if not key or not ns.db then return end
	if not ns.db.frames[key].classPortrait then return end
	local tex, unit = frame.portrait, frame.unit
	if type(tex) ~= "table" or type(tex.SetAtlas) ~= "function" or not unit then return end
	local ok, atlas = pcall(classAtlas, unit)
	if ok and atlas then
		icons[frame] = true
		tex:SetAtlas(atlas)
	end
end

-- The elite frame. The game has only a dragon for it, round the portrait, and leaves the frame itself in its bronze. So
-- that the two are one piece the metal of your frame (its ring, the edges of its bars, the ring of your level) takes the
-- dragon's: the same picture without its bronze, in gold or in silver. Under the theme both are as dark as it wants them,
-- the dragon half as much, or its scales could not be seen.
--
-- The dragons the game has for a target's portrait, with how far it moves each from the top right corner of the target's
-- frame. On your side it is the same picture mirrored, round your portrait: that one is 1 px further from its own corner,
-- both ways.
local GOLD, SILVER = { 1, 0.80, 0.35 }, { 1, 1, 1 } -- measured on the dragons
local ORNAMENTS = {
	elite = { "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold", 0, 1, GOLD },
	winged = { "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold-Winged", 11, -4, GOLD },
	silver = { "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver", 0, 1, SILVER },
	rare = { "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver-Winged", 8, -7, SILVER },
}
local BLACK = { 0.06, 0.06, 0.06 } -- `black`: whatever the theme is; not 0, or the ring and the box would be one flat patch
local ornament
local plates = {}     -- key -> what of that frame is made of metal: { [texture] = true }
local driving = false -- in a vehicle the frame is the vehicle's

local function elite()
	local want = ORNAMENTS[ns.db.frames.player.ornament]
	return want and Skin.atlas(want[1]) and want or nil
end

local function forge(key)
	local cfg, colour, keep = ns.db.frames[key], nil, nil
	if cfg.black then
		colour, keep = BLACK, true
	elseif key == "player" and not driving then
		local want = elite()
		if want then colour, keep = want[4], not cfg.eliteDark or nil end -- gold and silver, whatever the theme is
	end
	for tex in pairs(plates[key] or {}) do Skin.metal(tex, colour or tex.dark, keep) end -- (dark: Portrait.lua)
end
UnitFrames.forge = forge

local function decorate()
	local cfg, want = ns.db.frames.player, elite()
	local keep = want and not cfg.eliteDark or nil
	forge("player")
	if not want then
		if ornament then ornament:Hide() end
		return
	end
	local main = path(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentMain")
	if not main or type(main.CreateTexture) ~= "function" then return end
	if not ornament then
		ornament = main:CreateTexture(nil, "ARTWORK", nil, 7) -- over the bars and the portrait, under the level
		Skin.dark(ornament, "unit", true, true)
	end
	Skin.metal(ornament, nil, keep)
	ornament:SetTexCoord(1, 0, 0, 1) -- mirrored: the coordinates before the atlas, as the game's own nine-slices do it
	ornament:SetAtlas(want[1], true)
	ornament:ClearAllPoints()
	ornament:SetPoint("TOPLEFT", main, "TOPLEFT", -want[2] - 1, want[3] - 1)
	local info = C_Texture.GetAtlasInfo(want[1]) or {}
	UnitFrames.face("dragon", "player", ornament, -want[2] - 1, 1 - want[3], info.width or 100, info.height or 100)
	ornament:SetShown(not driving)
end

-- One more piece of the metal of a frame (its foot and its rim: HealthBar.lua, its box and its ring: Portrait.lua). plain: see
-- Skin.dark.
function UnitFrames.plate(tex, key, plain)
	if not Skin.dark(tex, "unit", plain) then return end
	plates[key] = plates[key] or {}
	if plates[key][tex] then return end
	plates[key][tex] = true
	if ns.db then forge(key) end
end
local plate = UnitFrames.plate

-- The glow. The game's own is a ring in the portrait and a line along the strip of the name, which would go through the
-- middle of a tall health bar: red in a fight, gold while you rest, and in the colour of the threat on you or your target.
-- `outerGlow`: the same signs as a glow round the whole frame, the game's art of a target's frame. On your side it is
-- mirrored: the one the game has for you still has a corner under the portrait that Forever's frame does not.
local GLOW = "UI-HUD-UnitFrame-Target-PortraitOn-OuterGlow"
local AROUND = { -5.4, -4.2, 239.8, 107.5 }          -- x, y, width, height, from the top left corner of the game's frame
local AROUND_MINE = { -5.7, -4.6, 242.4, 110.2 }
local glows = {}                                    -- key -> { tex, from = the game's own, what matters most first }

-- With the foot of the frame lower than the game has it (HealthBar.lua) the glow is laid in five: what is over the foot; what
-- is under the portrait; under the bars, lower; between, stretched; and at the portrait the outer corner's mirror image.
-- Each: from x1 to x2, where to (nil: where it is).
local SEAM = 60
local CUT = { { 101, 236.7 }, { -5.7, 86 }, { 196, 236.7, 60.3 } }       -- your bars, your portrait, the corner
local CUT_THEIRS = { { -5.4, 130.5 }, { 145, 234.4 }, { -5.4, 38, 130.5 } }

-- Round a portrait of another shape (Portrait.lua) it is laid in parts of the same picture: the left half of a target's bars
-- cut in corners and edges, for a box as wide and high as wanted, and for a ring the right half, once more mirrored.
-- In the units of the game's frame: a corner from the left edge to FAR, what is stretched between two of them, the edges of
-- the bars, and the middle and the outer edge of the ring.
local FAR, HALF, TOP, FOOT, BARS_LEFT, BARS_TOP, BARS_FOOT = 40, 47.5, -4.2, 103.3, 21, 23.5, 71.5
local MIDDLE_X, MIDDLE_Y, RADIUS = 178.6, 49.6, 32.8

local function pulse(tex, on)
	if on and not tex.beat then
		tex.beat = tex:CreateAnimationGroup()
		tex.beat:SetLooping("BOUNCE")
		local a = tex.beat:CreateAnimation("Alpha")
		a:SetFromAlpha(1)
		a:SetToAlpha(0.45)
		a:SetDuration(0.8)
		a:SetSmoothing("IN_OUT")
	end
	if not tex.beat then return end
	if on then tex.beat:Play() else tex.beat:Stop() end
end

-- x, y: where the picture of the frame begins in `parent`, if that is not as big as the game's frame.
function UnitFrames.glow(parent, mirrored, x, y)
	if type(parent) ~= "table" or type(parent.CreateTexture) ~= "function" or not Skin.atlas(GLOW) then return nil end
	local at = mirrored and AROUND_MINE or AROUND
	local parts, down, shown, beating, alpha, colour = {}, 0, false, false, 1, nil
	local round, fitted = {}, 0 -- the parts round a portrait of another shape, and how many of them are used now
	x, y = x or 0, y or 0
	local function part(i)
		if not parts[i] then
			parts[i] = parent:CreateTexture(nil, "BACKGROUND", nil, -8) -- behind the frame
			parts[i]:Hide()
		end
		return parts[i]
	end
	local whole = part(1)
	if mirrored then whole:SetTexCoord(1, 0, 0, 1) end -- (before the atlas, see decorate)
	whole:SetAtlas(GLOW)
	whole:SetSize(at[3], at[4])
	whole:SetPoint("TOPLEFT", parent, "TOPLEFT", at[1] - x, y - at[2])

	local glow = { parts = parts }
	local function each(fn)
		for i = 1, #parts do fn(parts[i], fitted == 0 and (i == 1) == (down == 0)) end
		for i = 1, #round do fn(round[i], i <= fitted) end
	end
	-- After its parts are other ones: they look as the ones before did.
	local function again()
		if colour then glow:SetVertexColor(unpack(colour, 1, 3)) end
		glow:SetAlpha(alpha)
		glow:SetShown(shown)
		if beating then -- all of them from the start, or they would not beat as one
			each(function(tex) pulse(tex, false) end)
			each(function(tex) pulse(tex, true) end)
		end
	end
	function glow:SetVertexColor(...)
		colour = { ... }
		each(function(tex) tex:SetVertexColor(unpack(colour, 1, 3)) end)
	end
	function glow:SetAlpha(a)
		alpha = a
		each(function(tex) tex:SetAlpha(a) end)
	end
	function glow:SetShown(on)
		shown = on
		each(function(tex, used) tex:SetShown(on and used) end)
	end
	function glow:Show() self:SetShown(true) end
	function glow:Hide() self:SetShown(false) end
	function glow:Beat(on)
		if beating == on then return end
		beating = on
		each(function(tex) pulse(tex, on) end)
	end
	function glow:Lower(by)
		if by == down then return end
		down = by
		if by > 0 then
			local function piece(i, x1, x2, y1, y2, to, top, tall, turned)
				local a, b = (x1 - at[1]) / at[3], (x2 - at[1]) / at[3]
				if mirrored then a, b = 1 - a, 1 - b end
				if turned then a, b = b, a end
				local tex = part(i)
				Skin.slice(tex, GLOW, a, b, (y1 - at[2]) / at[4], (y2 - at[2]) / at[4])
				tex:SetSize(x2 - x1, tall)
				tex:SetPoint("TOPLEFT", parent, "TOPLEFT", to - x, y - top)
			end
			local bars, face, corner = unpack(mirrored and CUT or CUT_THEIRS)
			local left, top, right, foot = at[1], at[2], at[1] + at[3], at[2] + at[4]
			piece(2, left, right, top, SEAM, left, top, SEAM - top)
			piece(3, face[1], face[2], SEAM, foot, face[1], SEAM, foot - SEAM)
			piece(4, bars[1], bars[2], SEAM, foot, bars[1], SEAM + by, foot - SEAM)
			piece(5, bars[1], bars[2], SEAM - 1, SEAM, bars[1], SEAM, by)
			piece(6, corner[1], corner[2], SEAM, foot, corner[3], SEAM + by, foot - SEAM, true)
		end
		again()
	end
	-- Round the bars and a portrait as Portrait.measure has them; nil: round the game's picture.
	function glow:Fit(m)
		fitted = 0
		-- from x1, y1 to x2, y2 of the game's picture of a target; where to, how wide and high
		-- a, b: how far its upper and its lower corners at the left are moved sideways, c, d: at the right
		local function piece(x1, x2, y1, y2, to, top, wide, tall, a, b, c, d)
			if wide < 0.05 or tall < 0.05 then return end -- (nothing between two corners)
			fitted = fitted + 1
			local tex = round[fitted]
			if not tex then
				tex = parent:CreateTexture(nil, "BACKGROUND", nil, -8)
				tex:Hide()
				round[fitted] = tex
			end
			Skin.slice(tex, GLOW, (x1 - AROUND[1]) / AROUND[3], (x2 - AROUND[1]) / AROUND[3], (y1 - AROUND[2]) / AROUND[4], (y2 - AROUND[2]) / AROUND[4])
			tex:SetSize(wide, tall)
			tex:SetPoint("TOPLEFT", parent, "TOPLEFT", to - x, y - top)
			if a then Skin.lean(tex, a, 0, b, 0, c, 0, d, 0) else Skin.lean(tex) end
		end
		-- lean: so much further in is its outer end with every unit down
		local function box(x1, x2, y1, y2, lean)
			local first, out = y1, m.side.dir
			local left, k = AROUND[1], math.min(1, (y2 - y1) / (BARS_FOOT - BARS_TOP)) -- (a small one: its corners too)
			local wide, head, foot = (FAR - left) * k, (HALF - TOP) * k, (FOOT - HALF) * k
			x1, x2, y1, y2 = x1 - (BARS_LEFT - left) * k, x2 + (BARS_LEFT - left) * k, y1 - (BARS_TOP - TOP) * k, y2 + (FOOT - BARS_FOOT) * k
			for _, row in ipairs({ { TOP, HALF, y1, head }, { HALF, HALF + 1, y1 + head, y2 - y1 - head - foot }, { HALF, FOOT, y2 - foot, foot } }) do
				local a, b = 0, 0
				if lean then a, b = out * lean * (row[3] - first), out * lean * (row[3] + row[4] - first) end
				local la, lb, ra, rb = 0, 0, a, b
				if out > 0 then la, lb, ra, rb = a, b, 0, 0 end
				piece(left, FAR, row[1], row[2], x1, row[3], wide, row[4], la, lb, la, lb)
				piece(FAR, left, row[1], row[2], x2 - wide, row[3], wide, row[4], ra, rb, ra, rb)
				if row[1] ~= HALF or row[2] == FOOT then piece(60, 120, row[1], row[2], x1 + wide, row[3], x2 - x1 - 2 * wide, row[4], la, lb, ra, rb) end
			end
		end
		if m then
			for _, r in ipairs(m.side.boxes or { { m.side.x1, m.side.x2, m.side.top, m.side.foot, true } }) do
				box(r[1], r[2], r[3], r[4] + (r[5] and m.down or 0), m.side.lean)
			end
			if m.shape.square then
				box(m.x - m.r, m.x + m.r, m.y - m.r, m.y + m.r)
			else
				local right, k = AROUND[1] + AROUND[3], m.r / RADIUS
				local wide, top, tall = (right - MIDDLE_X) * k, m.y - (MIDDLE_Y - TOP) * k, (FOOT - TOP) * k
				piece(MIDDLE_X, right, TOP, FOOT, m.x, top, wide, tall)
				piece(right, MIDDLE_X, TOP, FOOT, m.x - wide, top, wide, tall)
			end
		end
		again()
	end
	function glow:Fitted() return fitted > 0 end
	return glow
end

function UnitFrames.lower(key, down)
	local g = glows[key]
	if g and g.tex then g.tex:Lower(down) end
	UnitFrames.face("lower", key, down)
end

-- Does ours take the place of the game's now? A vehicle and a small creature have frames of another shape. Round a portrait
-- of ours it always does: the game's is drawn for its own.
local function around(key)
	local g = glows[key]
	if g.tex and g.tex:Fitted() then return true end
	if not g.tex or not ns.db.frames[key].outerGlow then return false end
	if key == "player" then return not driving end
	local art = g.from[1]:GetAtlas()
	return not (type(art) == "string" and not ns.secret(art) and art:lower():find("minusmob", 1, true))
end

local function glowing(key)
	local g, cfg = glows[key], ns.db.frames[key]
	if not g then return end
	local ours, from = around(key), nil
	for i = 1, #g.from do
		local theirs = g.from[i]
		Skin.fade(theirs, cfg.hideGlow or ours)
		local on = theirs:IsShown()
		if not from and not ns.secret(on) and on then from = theirs end
	end
	if not g.tex then return end
	if not ours or cfg.hideGlow then from = nil end
	if from then
		local r, green, b = from:GetVertexColor()
		g.tex:SetVertexColor(r, green, b)
		-- A fight beats, a threat stands still, a rest is only a shine.
		g.tex:SetAlpha((key == "player" and not PlayerFrame.inCombat) and 0.5 or 0.9)
	end
	g.tex:SetShown(from ~= nil)
	g.tex:Beat(from ~= nil and key == "player" and PlayerFrame.inCombat and true or false)
end

local function lights(key, parent, ...)
	local g = { from = {} }
	for i = 1, select("#", ...) do
		local theirs = select(i, ...)
		if theirs then
			g.from[#g.from + 1] = theirs
			for _, method in ipairs({ "Show", "Hide", "SetShown", "SetVertexColor", "SetAtlas" }) do
				hooksecurefunc(theirs, method, function() if ns.db then glowing(key) end end)
			end
		end
	end
	if #g.from == 0 then return end
	g.tex = UnitFrames.glow(parent, key == "player")
	glows[key] = g
end

-- Crossed swords beside the frame while its unit is in combat (`fight`). A target and a focus have them only when they are a
-- player: that is what counts in PvP (can they drink, hide, be put to sleep), and a creature you look at is nearly always in
-- one. The picture is the one the game counts down to a battle with. It hangs where the bars end, on the side that looks at
-- the middle of the screen: at the portrait are the dragon, the level and the PvP icon.
local SWORDS, SWORDS_SIZE = "countdown-swords", 44
local BESIDE = { player = { "LEFT", 216 }, target = { "RIGHT", 17 }, focus = { "RIGHT", 17 } } -- in the units of the game's frame
local swords = {}     -- key -> the picture
local editing = false -- Edit Mode is open: they are shown, to be set

local function fighting(unit)
	return UnitAffectingCombat(unit) and (unit == "player" or UnitIsPlayer(unit))
end

local function fight(key)
	local tex = swords[key]
	if not tex or not ns.db then return end
	local on = ns.db.frames[key].fight
	if on and not editing then
		local ok, yes = pcall(fighting, key)
		on = ok and not ns.secret(yes) and yes
	end
	tex:SetShown(on and true or false)
end

local function fights()
	for key in pairs(swords) do fight(key) end
end

local function arm(key, parent)
	if not parent or type(UnitAffectingCombat) ~= "function" or not Skin.atlas(SWORDS) then return end
	local tex = parent:CreateTexture(nil, "OVERLAY")
	tex:SetAtlas(SWORDS)
	tex:SetPoint(BESIDE[key][1], parent, "TOPLEFT", BESIDE[key][2], -49.5) -- (the middle of the two bars)
	tex:Hide()
	swords[key] = tex
end

-- The pieces the player does not want to see, and those a portrait of another shape has no use for.
local function pieces(key)
	local list, cfg = entries[key], ns.db.frames[key]
	for i = 1, list and #list or 0 do
		for option, regions in pairs(list[i].parts) do
			-- (a name that stands in the health bar has no strip behind it)
			local gone = cfg[option] or (option == "hideRep" and ns.HealthBar.has(key))
			for j = 1, #regions do Skin.fade(regions[j], gone or UnitFrames.face("hides", key, regions[j])) end
		end
	end
end

-- The portrait is another one, m (Portrait.measure), or the game's own again.
function UnitFrames.fit(key, m)
	pieces(key)
	local g = glows[key]
	if not g or not g.tex then return end
	g.tex:Fit(m)
	glowing(key)
end

local function dress(key)
	glowing(key)
	pieces(key)
	if swords[key] then
		local size = SWORDS_SIZE * ns.db.frames[key].fightSize
		swords[key]:SetSize(size, size)
		fight(key)
	end
	local list = entries[key]
	if not list then return end
	local cfg = ns.db.frames[key]
	for i = 1, #list do
		local e = list[i]
		local frame = e.frame
		-- opacity: only frames the player made less solid are touched, and given back at 100%
		local a = cfg.alpha
		if type(a) == "number" and type(frame.SetAlpha) == "function" and (a < 1 or dimmed[frame]) then
			local was = dimmed[frame]
			dimmed[frame] = a < 1 or nil
			if was ~= dimmed[frame] then Skin.whole(frame, a < 1) end
			frame:SetAlpha(a)
		end
		-- Your portrait is cut with a square corner under that ornament: without it the corner would stick out of the ring.
		if e.mask and (cfg.hideCorner or e.rounded) then
			e.rounded = cfg.hideCorner or nil
			e.mask:SetAtlas(cfg.hideCorner and "CircleMask" or "UI-HUD-UnitFrame-Player-Portrait-Mask")
		end
		-- portrait: ours now, or the game's again once
		if cfg.classPortrait then
			portrait(frame)
		elseif icons[frame] then
			icons[frame] = nil
			if type(UnitFramePortrait_Update) == "function" then pcall(UnitFramePortrait_Update, frame) end
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- You, your target, your focus: their size

-- The game sets the scale of each when it loads a layout and when its "Frame Size" is changed in Edit Mode. Ours is a
-- part of that one, given after it. The frame stays where it is held: a corner of it, for you and your target the ones
-- that look at each other, so that as a pair they grow away from the middle of the screen.
local SIZED = { player = "PlayerFrame", target = "TargetFrame", focus = "FocusFrame" }
local native = {} -- key -> the scale the game gave it
local sized = {}  -- key -> true while it is not that one

-- The scale alone would move it too: how far it is from what it hangs on is counted in its own units. SetScaleBase and
-- SetPointBase are the frame's plain ones: those of Edit Mode take notes on the frame.
local function rescale(frame, to)
	local from = frame:GetScale()
	if type(from) ~= "number" or math.abs(from - to) < 0.0005 then return end
	local setScale, setPoint = frame.SetScaleBase or frame.SetScale, frame.SetPointBase or frame.SetPoint
	setScale(frame, to)
	for i = 1, frame:GetNumPoints() do
		local point, on, onPoint, x, y = frame:GetPoint(i)
		if point then setPoint(frame, point, on, onPoint, (x or 0) * from / to, (y or 0) * from / to) end
	end
end

local function keep(frame, parent, factor)
	if type(frame) ~= "table" or type(frame.GetParent) ~= "function" or not parent or frame:GetParent() ~= parent then return end
	rescale(frame, frame:GetScale() * factor)
end

-- How much of the room under your frame your pet takes.
local function petRoom(below)
	local pet = PetFrame
	if type(below) ~= "table" or type(pet) ~= "table" or pet:GetParent() ~= below or not below:IsShown() or not pet:IsShown() then return 0 end
	local high = pet:GetHeight()
	return type(high) == "number" and not ns.secret(high) and high * pet:GetScale() or 0
end

-- Where you and your target stand, when numbers say it (`byNumber`): each from the bottom of the screen by the corner that
-- looks at the middle, so the height is that of both at every size.
local HELD = { player = "BOTTOMRIGHT", target = "BOTTOMLEFT" }
local EDGE = 60       -- so much of a frame stays on the screen, whatever number is typed
local standing = {}   -- key -> true while it is where our numbers put it

local function clearPoints(frame) return (frame.ClearAllPointsBase or frame.ClearAllPoints)(frame) end

-- Two numbers for where a frame is now: how far from the middle, how high.
local function here(key)
	local frame = _G[SIZED[key]]
	if type(frame) ~= "table" or not HELD[key] then return nil end
	local side, low
	if key == "player" then side = frame:GetRight() else side = frame:GetLeft() end
	low = frame:GetBottom()
	local middle = UIParent:GetCenter()
	if not (side and low and middle) then return nil end
	local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local away = key == "player" and middle - side * k or side * k - middle
	return math.floor(away + 0.5), math.max(0, math.floor(low * k - (UIParent:GetBottom() or 0) + 0.5))
end

local function stand(key)
	if not HELD[key] then return end
	local frame, cfg = _G[SIZED[key]], ns.db.frames[key]
	local setPoint, scale = frame.SetPointBase or frame.SetPoint, frame:GetScale()
	if cfg.byNumber then
		local away = math.min(cfg.away, UIParent:GetWidth() / 2 - EDGE)
		local high = math.min(cfg.high, UIParent:GetHeight() - EDGE)
		standing[key] = true
		clearPoints(frame)
		setPoint(frame, HELD[key], UIParent, "BOTTOM", (key == "player" and -away or away) / scale, high / scale)
	elseif standing[key] then
		-- Back to where Edit Mode has it: what it saved, read and never written.
		standing[key] = nil
		local saved = path(frame, "systemInfo")
		if not path(saved, "anchorInfo") then return end
		clearPoints(frame)
		for _, name in ipairs({ "anchorInfo", "anchorInfo2" }) do
			local a = path(saved, name)
			if a and a.point then setPoint(frame, a.point, a.relativeTo, a.relativePoint, (a.offsetX or 0) / scale, (a.offsetY or 0) / scale) end
		end
	end
end

local function resize(key)
	local frame = _G[SIZED[key]]
	if not native[key] or waiting[key] then return end
	local cfg = ns.db.frames[key]
	if cfg.size == 1 and not sized[key] and not cfg.byNumber and not standing[key] then return end -- as the game has it, and never touched by us
	waiting[key] = true
	-- They are protected: in a fight they keep the size they have.
	ns.afterCombat(function()
		waiting[key] = nil
		local size = ns.db.frames[key].size
		sized[key] = size ~= 1 or nil
		local from, to = frame:GetScale(), native[key] * size
		rescale(frame, to)
		if key == "player" and from ~= to then
			-- What hangs on your frame with a size of its own keeps it. The game does the same when it sizes your frame.
			local below, cast = type(GetPlayerBottomManagedFrameContainer) == "function" and GetPlayerBottomManagedFrameContainer(), PlayerCastingBarFrame
			local tall = petRoom(below)
			keep(PetFrame, below, from / to)
			keep(cast, frame, from / to)
			-- A cast bar that hangs under it all stands as far down as the pet needs. The game counts that again only when
			-- something comes or goes there.
			local less = tall - petRoom(below)
			if less ~= 0 and type(cast) == "table" and cast:GetParent() == frame then
				local point, on, onPoint, x, y = cast:GetPoint(1)
				if point then (cast.SetPointBase or cast.SetPoint)(cast, point, on, onPoint, x or 0, (y or 0) + less / cast:GetScale()) end
			end
		end
		stand(key)
	end)
end

-- The game gave this one its scale: ours on top of it.
local function given(key)
	native[key] = _G[SIZED[key]]:GetScale()
	if ns.db then resize(key) end
end

-- ---------------------------------------------------------------------------------------------
-- A target's target: its size and place

-- Where the game hangs it from its frame's bottom right corner, and at what scale. A small focus frame is drawn at 75%
-- with its target scaled back up.
local function base(key)
	if key == "focustarget" and type(FocusFrame) == "table" and FocusFrame.smallSize then return 20, 8, 1.333 end
	return 12, 10, 1
end

local function place(key)
	local e = entries[key] and entries[key][1]
	if not e or not e.parent then return end
	local cfg = ns.db.frames[key]
	local custom = cfg.x ~= 0 or cfg.y ~= 0 or cfg.scale ~= 1
	if not custom and not moved[e.frame] then return end -- as the game placed it, and never touched by us
	if waiting[key] then return end
	waiting[key] = true
	-- Its frame is protected: in a fight it cannot move, so this waits for the end of it.
	ns.afterCombat(function()
		waiting[key] = nil
		cfg = ns.db.frames[key]
		local tot = e.frame
		local bx, by, bs = base(key)
		local s = cfg.scale
		moved[tot] = (cfg.x ~= 0 or cfg.y ~= 0 or s ~= 1) or nil
		tot:SetScale(bs * s)
		tot:ClearAllPoints()
		-- x and y are in the game's own units for it: they mean the same at every size, and its top right corner stays
		-- where it is while it grows.
		tot:SetPoint("TOPRIGHT", e.parent, "BOTTOMRIGHT", (bx + cfg.x) / s, (by + cfg.y) / s)
		if UnitFrames.placed then UnitFrames.placed(key) end
	end)
end

UnitFrames.base = base

-- For Edit Mode: the frame of a target's target and the frame it hangs from.
function UnitFrames.their(key)
	local e = entries[key] and entries[key][1]
	if not e then return nil end
	return e.frame, e.parent
end

-- Moves a target's target by so much of the screen (dx, dy in screen pixels: a length times its effective scale).
function UnitFrames.nudge(key, dx, dy)
	local e = entries[key] and entries[key][1]
	if not e or not e.parent then return end
	local _, _, bs = base(key)
	local unit = (e.parent:GetEffectiveScale() or 1) * bs
	if unit <= 0 then return end
	local cfg = ns.db.frames[key]
	local function clamp(v) return math.max(-300, math.min(300, math.floor(v + 0.5))) end
	cfg.x, cfg.y = clamp(cfg.x + dx / unit), clamp(cfg.y + dy / unit)
	ns.apply("frames")
	if ns.Window then ns.Window.refresh() end
end

-- ---------------------------------------------------------------------------------------------
-- Finding the frames

-- The party's frames come from a pool: look again whenever the group changes.
local function party()
	for i = 1, 4 do
		local m = path(PartyFrame, "MemberFrame" .. i)
		if m then
			plate(path(m, "Texture"), "party")
			plate(path(m, "VehicleTexture"), "party")
			local bar = register(path(m, "HealthBarContainer", "HealthBar"), path(m, "Name"), "party")
			if not members[m] then
				members[m] = true
				entry("party", m, { hideName = { path(m, "Name") } })
				-- Coming back online the game takes the grey off the bar, and our colour with it.
				if bar and type(m.UpdateOnlineStatus) == "function" then
					hooksecurefunc(m, "UpdateOnlineStatus", function() paint(bar, true) end)
				end
			end
		end
	end
end

local function setup()
	-- you
	local container = path(PlayerFrame, "PlayerFrameContainer")
	local main = path(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentMain")
	local contextual = path(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentContextual")
	for _, tex in pairs({ path(container, "FrameTexture"), path(container, "AlternatePowerFrameTexture"), path(main, "LevelBackgroundCircle"),
		path(container, "VehicleFrameTexture") }) do
		plate(tex, "player")
	end
	register(path(main, "HealthBarsContainer", "HealthBar"), PlayerName, "player")
	local you = entry("player", PlayerFrame, {
		hideName = { PlayerName },
		hideLevel = { PlayerLevelText, path(main, "LevelBackgroundCircle") },
		hideRest = { path(contextual, "PlayerRestLoop") },
		hideHits = { path(main, "HitIndicator") },
		hidePvp = { path(main, "PvpBackgroundIcon"), path(contextual, "PVPIcon"), PlayerPVPTimerText },
		-- in a fight the game shows crossed swords in the same corner
		hideCorner = { path(contextual, "PlayerPortraitCornerIcon"), path(contextual, "AttackIcon") },
	})
	if you then you.mask = path(container, "PlayerPortraitMask") end
	lights("player", container, path(container, "FrameFlash"), path(main, "StatusTexture"))
	arm("player", container)

	for name, inside in pairs({ PlayerFrame_ToVehicleArt = true, PlayerFrame_ToPlayerArt = false }) do
		if type(_G[name]) == "function" then
			hooksecurefunc(name, function()
				driving = inside
				if ns.db then
					decorate()
					glowing("player")
				end
			end)
		end
	end

	-- your target and focus, and theirs
	for _, own in ipairs({ { "TargetFrame", "target", "targettarget" }, { "FocusFrame", "focus", "focustarget" } }) do
		local f = _G[own[1]]
		if type(f) == "table" then
			local art = path(f, "TargetFrameContainer")
			local content = path(f, "TargetFrameContent", "TargetFrameContentMain")
			local extra = path(f, "TargetFrameContent", "TargetFrameContentContextual")
			plate(path(art, "FrameTexture"), own[2])
			Skin.dark(path(art, "BossPortraitFrameTexture"), "elite", false, true)
			plate(path(content, "LevelBackgroundCircle"), own[2])
			local bar = register(path(content, "HealthBarsContainer", "HealthBar"), path(content, "Name"), own[2])
			-- Tapped by someone else, or not any more: the game tells its frame here.
			if bar and type(f.CheckFaction) == "function" then
				hooksecurefunc(f, "CheckFaction", function() paint(bar, true) end)
			end
			entry(own[2], f, {
				hideName = { path(content, "Name") },
				hideLevel = { path(content, "LevelText"), path(content, "LevelBackgroundCircle"), path(extra, "HighLevelTexture") },
				hidePvp = { path(extra, "PvpBackgroundIcon"), path(extra, "PvpIcon") },
				hideRep = { path(content, "ReputationColor") },
			})
			lights(own[2], art, path(art, "Flash"))
			arm(own[2], art)
			local tot = path(f, "totFrame")
			if tot then
				plate(path(tot, "FrameTexture"), own[3])
				register(path(tot, "HealthBar"), path(tot, "Name"), own[3])
				entry(own[3], tot, { hideName = { path(tot, "Name") } }, f)
			end
		end
	end
	for key, name in pairs(SIZED) do
		local f = _G[name]
		if type(f) == "table" and type(f.GetScale) == "function" then
			native[key] = f:GetScale()
			if type(f.UpdateSystemSettingFrameSize) == "function" then
				hooksecurefunc(f, "UpdateSystemSettingFrameSize", function()
					if not f.smallSize then given(key) end -- a small focus frame has one size only: the game set nothing here
				end)
			end
			if HELD[key] then
				local function numbered() return ns.db and ns.db.frames[key].byNumber end
				-- The game puts it where Edit Mode has it (a layout is loaded): ours over that.
				if type(f.ApplySystemAnchor) == "function" then
					hooksecurefunc(f, "ApplySystemAnchor", function() if numbered() then resize(key) end end)
				end
				-- It was dragged, or moved with the arrow keys: the numbers go along, and the other one with them.
				if type(f.OnSystemPositionChange) == "function" then
					hooksecurefunc(f, "OnSystemPositionChange", function()
						if not numbered() then return end
						local away, high = here(key)
						if away then ns.framePlace(key, away, high) end
					end)
				end
				-- "Reset To Default Position": the game's own numbers.
				if type(f.ResetToDefaultPosition) == "function" then
					hooksecurefunc(f, "ResetToDefaultPosition", function()
						local start = ns.DEFAULTS.frames[key]
						if numbered() then ns.framePlace(key, start.away, start.high) end
					end)
				end
			end
		end
	end
	-- The game sets a focus's target again when the focus frame changes between small and large.
	if type(FocusFrame) == "table" and type(FocusFrame.SetSmallSize) == "function" then
		hooksecurefunc(FocusFrame, "SetSmallSize", function()
			given("focus")
			if not ns.db then return end
			place("focustarget")
			if UnitFrames.placed then UnitFrames.placed("focustarget") end -- as the game set it, it changed too
		end)
	end

	-- your pet
	plate(PetFrameTexture, "pet")
	register(PetFrameHealthBar, PetName, "pet")
	entry("pet", PetFrame, { hideName = { PetName } })

	party()

	if type(UnitFrameHealthBar_Update) == "function" then
		hooksecurefunc("UnitFrameHealthBar_Update", function(bar)
			if bars[bar] then paint(bar) end
		end)
	end
	if type(UnitFramePortrait_Update) == "function" then
		hooksecurefunc("UnitFramePortrait_Update", function(frame)
			if owners[frame] then portrait(frame) end
		end)
	end

	-- The game's own options "class icon for my portrait / for other players" draw every portrait again, by a way the
	-- hook above does not see: ours over them once more, a moment later.
	ns.on("CVAR_UPDATE", function(name)
		if name ~= "ReplaceMyPlayerPortrait" and name ~= "ReplaceOtherPlayerPortraits" then return end
		if not (C_Timer and C_Timer.After) then return end
		C_Timer.After(0, function()
			for _, list in pairs(entries) do
				for i = 1, #list do portrait(list[i].frame) end
			end
		end)
	end)

	-- in combat, or not any more
	ns.on("UNIT_FLAGS", function(unit) if swords[unit] then fight(unit) end end)
	for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED" }) do ns.on(event, fights) end
	local lem = ns.LibEditMode
	if lem and lem.RegisterCallback then
		for name, open in pairs({ enter = true, exit = false }) do
			lem:RegisterCallback(name, function()
				editing = open
				fights()
			end)
		end
	end

	ns.on("PLAYER_TARGET_CHANGED", all)
	ns.on("PLAYER_FOCUS_CHANGED", all)
	ns.on("UNIT_FACTION", all)
	ns.on("UNIT_PET", all)
	ns.on("GROUP_ROSTER_UPDATE", function()
		party()
		all()
		dress("party")
	end)
end

UnitFrames.ornaments = ORNAMENTS -- for the pictures in the settings window
UnitFrames.decorate = decorate
UnitFrames.here = here
UnitFrames.classAtlas = classAtlas
UnitFrames.setup = setup
UnitFrames.apply = function()
	party()
	all()
	for _, key in ipairs(ns.FRAMES) do
		dress(key)
		forge(key)
	end
	decorate()
	for key in pairs(SIZED) do resize(key) end
	place("targettarget")
	place("focustarget")
end

ns.UnitFrames = ns.module("UnitFrames", UnitFrames)
