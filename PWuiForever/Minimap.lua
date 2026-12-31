local ADDON, ns = ...

-- The minimap: round as the game has it, or square; its frame, header and buttons in the theme; and a box that takes in
-- the buttons addons put round it.
--
-- Square: the game's own minimap with another mask, in one of a few frames (FRAMES): like the action buttons', in the metal
-- of the round one's ring, and so on. The ring is only faded, so "Round" gives back what the game had. GetMinimapShape()
-- tells other addons where the edge is now. "Large" is a square one that takes in the header (see arrange).
--
-- The box: a button of an addon is lent to it, not copied: it stays that addon's button, with its clicks and its tooltip,
-- and one its addon hides is not in the box either. Everything it had (its place, its drag) is kept and given back when
-- the box is turned off. A button at the minimap's edge opens and closes it, and a click anywhere else or Esc closes it too
-- unless the player wants it to stay (`mapBoxAway`). It hangs from that button until it is dragged somewhere else in Edit Mode.
-- While that button is there the game's own list of addons, the number under the calendar, is not (`mapHideList`).
local Skin = ns.Skin
local path = Skin.path

local Map = {}
ns.Minimap = Map

local EDGE = "UI-HUD-ActionBar-Frame"
local ICON, PAD = 31, 7 -- how big a minimap button is, and what is free round them in the box

local squared, large = false, false
local listGone = false -- is the game's list of addons hidden (see gameList)
local box, opener      -- the box and its button
local soon, put, placeOpener

-- ---------------------------------------------------------------------------------------------
-- The shape

local ROUND_MASK, SQUARE_MASK = "ui-hud-minimap-frame-generic-mask", "Interface\\Buttons\\WHITE8X8"
-- Where the pieces on the game's ring stand on a square one, from the middle of the minimap (198 x 198).
local ZOOM = { ZoomIn = { 102, -78 }, ZoomOut = { 78, -102 }, ZoomHitArea = { 88, -88 } }
local ZOOM_LARGE = { ZoomIn = { 86, -70 }, ZoomOut = { 86, -87 }, ZoomHitArea = { 86, -79 } } -- inside, one over the other
local SUN = { 99, 88 }
local SUN_SIZE = 0.75 -- of the game's, on a square one: as big as the buttons at the edge
local SUN_R = 18 * SUN_SIZE -- how far it reaches from its middle, in the header's units: it is as big at every size of the map

local frame       -- our frame round the square minimap
local homes = {}  -- the places the game gave what we move, by name; homes.sun: the day and night picture's

-- The header is the zone, the clock and the calendar, with the magnifier. In the units of MinimapCluster, which are its own:
local HEADER, HEADER_WIDE, FREE = 23, 196, 3 -- how high and wide it is, and what is free between it and the map
local LETTER = 25                            -- how high the letter is, that hangs under the magnifier of a large one
local METAL = 7                              -- how far the metal of a square frame reaches past the map, in the map's units
local under = false                          -- is it under the map (a box of Edit Mode's)

-- How large the map is drawn beside the header: Edit Mode's size is the scale of its container, that of a large one its own.
local function drawnAt()
	local container = path(MinimapCluster, "MinimapContainer")
	return (container and container:GetScale() or 1) * Minimap:GetScale()
end

-- The frames there are for a square one: pictures of the game's, cut into corners and sides. size: how large the whole
-- picture is drawn, in the minimap's units; corner, side: how much of that they are; out: how far the picture's edge lies
-- outside the map, so that its metal lies on the map's edge. What is inside the metal is left out: that is where the map is.
-- line: how far outside the map the middle of the metal runs, on the left (and at the top) and at the foot, as measured in
-- the pictures.
local FRAMES = {
	ring = { atlas = "heavybronze-frame-basic", size = 92, corner = 24, side = 22, out = 13.5, line = { 0.3, 1.1 } }, -- the metal of the ring, as thick
	diamond = { atlas = "UI-DiamondDialogBox-Border", size = 84, corner = 20, side = 17, out = 10, line = { -0.5, -0.2 } },
	bar = { atlas = EDGE, size = 55, corner = 9, side = 6, out = 6, line = { 2, 2.2 } },
	classic = { file = "Interface\\Buttons\\UI-Quickslot2", size = 100, corner = 28, side = 25, out = 22, line = { 0.9, -0.7 } },
	plunder = { atlas = "plunderstorm-actionbar-slot-border", size = 110, corner = 28, side = 24, out = 18.5, line = { 1.5, 1.5 } },
}
-- "match": the frame that goes with the one of the action buttons. Theirs of the game goes with the game's ring.
local MATCH = { game = "ring", classic = "classic", plunder = "plunder", none = "none" }

local PIECES = {
	{ "TOPLEFT" }, { "TOPRIGHT", right = true }, { "BOTTOMLEFT", bottom = true }, { "BOTTOMRIGHT", right = true, bottom = true },
	{ "TOP", wide = true }, { "BOTTOM", wide = true, bottom = true }, { "LEFT", tall = true }, { "RIGHT", tall = true, right = true },
}

-- A frame round `inside`: f.dress(name, k) gives it one of FRAMES (nil: none) in k times its size.
function Map.border(parent, inside)
	local f, list = CreateFrame("Frame", nil, parent), {}
	for i in ipairs(PIECES) do list[i] = Skin.dark(f:CreateTexture(nil, "ARTWORK"), "hud", true) end
	function f.dress(name, k)
		local style = FRAMES[name]
		if style and style.atlas and not Skin.atlas(style.atlas) then style = nil end
		f:SetShown(style ~= nil)
		if not style or (f.style == style and f.k == k) then return end
		f.style, f.k = style, k
		local info = style.atlas and C_Texture.GetAtlasInfo(style.atlas) or {}
		local l, r, t, b = info.leftTexCoord or 0, info.rightTexCoord or 1, info.topTexCoord or 0, info.bottomTexCoord or 1
		local c, s, out = style.corner / style.size, style.side / style.size, style.out * k
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", inside, "TOPLEFT", -out, out)
		f:SetPoint("BOTTOMRIGHT", inside, "BOTTOMRIGHT", out, -out)
		for i, p in ipairs(PIECES) do
			local tex, point = list[i], p[1]
			local w, h = p.tall and s or c, p.wide and s or c -- its share of the picture
			local x1, x2 = p.right and 1 - w or 0, p.right and 1 or w
			local y1, y2 = p.bottom and 1 - h or 0, p.bottom and 1 or h
			if p.wide then x1, x2 = c, 1 - c end
			if p.tall then y1, y2 = c, 1 - c end
			tex:SetTexture(style.file or info.file or info.filename)
			tex:SetTexCoord(l + (r - l) * x1, l + (r - l) * x2, t + (b - t) * y1, t + (b - t) * y2)
			local corner, side = style.corner * k, style.side * k
			tex:ClearAllPoints()
			if p.wide then
				tex:SetHeight(side)
				tex:SetPoint(point .. "LEFT", corner, 0)
				tex:SetPoint(point .. "RIGHT", -corner, 0)
			elseif p.tall then
				tex:SetWidth(side)
				tex:SetPoint("TOP" .. point, 0, -corner)
				tex:SetPoint("BOTTOM" .. point, 0, corner)
			else
				tex:SetSize(corner, corner)
				tex:SetPoint(point)
			end
		end
	end
	return f
end

-- The name of the frame that is meant now by one of the settings.
function Map.frameOf(name)
	if name == "match" then name = MATCH[ns.db.buttonFrame] or "ring" end
	if FRAMES[name] and FRAMES[name].atlas and not Skin.atlas(FRAMES[name].atlas) then name = "bar" end
	return name
end

local function dressed()
	if frame then frame.dress(squared and Map.frameOf(ns.db.mapFrame) or nil, 1) end
end

-- The game's picture of day and night, smaller on a square map. It is as big at every size of the minimap: its own units go the
-- other way.
local function sun()
	local f, container = path(MinimapCluster, "DielFrame"), path(MinimapCluster, "MinimapContainer")
	if not f or not container then return end
	local k = container:GetScale()
	if not homes.sun then
		local _, _, _, x, y = f:GetPoint(1)
		if not x then return end
		homes.sun = { x / k, y / k }
	end
	local x, y = homes.sun[1] * k, homes.sun[2] * k
	local size = squared and SUN_SIZE or 1
	if squared then
		local s, r = drawnAt(), f:GetSize() / 2 * size
		x, y = SUN[1] * s, SUN[2] * s
		if large then -- on the left corner that is away from the header: its middle is where the metal of the two sides meets
			local style = FRAMES[Map.frameOf(ns.db.mapFrame)]
			local left, foot = unpack(style and style.line or { 0, 0 })
			x, y = -(99 + left) * s, under and (99 + left) * s or -(99 + foot) * s
		elseif listGone and not under then -- not up into the calendar
			y = math.min(y, (99 + METAL) * s + FREE - 1 - r)
		end
	end
	f:SetScale(size / k)
	f:ClearAllPoints()
	f:SetPoint("CENTER", container, "CENTER", x / size, y / size)
end

local function zoom()
	local lift = large and under and (HEADER + FREE) / drawnAt() or 0
	for name, at in pairs(large and ZOOM_LARGE or ZOOM) do
		local f = path(Minimap, name)
		if f then
			homes[name] = homes[name] or { f:GetPoint(1) }
			if squared then
				f:ClearAllPoints()
				f:SetPoint("CENTER", Minimap, "CENTER", at[1], at[2] + lift)
			elseif homes[name][1] then
				f:ClearAllPoints()
				f:SetPoint(unpack(homes[name], 1, 5))
			end
		end
	end
end

-- The game shows "+" and "-" only while the mouse is on the map. On a large one they are always there, a little paler then.
local PALE = 0.7
local zoomHooked = false
local function showZoom()
	for _, name in ipairs({ "ZoomIn", "ZoomOut" }) do
		local b = path(Minimap, name)
		if b then
			if large and not zoomHooked then
				hooksecurefunc(b, "Show", function(self) if large then Skin.fade(self, false) end end)
				hooksecurefunc(b, "Hide", function(self)
					if not large then return end
					self:Show()
					Skin.fade(self, PALE)
				end)
			end
			if large then
				b:Show()
				Skin.fade(b, not Minimap:IsMouseOver() and PALE)
			else
				Skin.fade(b, false)
				if not Minimap:IsMouseOver() then b:Hide() end
			end
		end
	end
	zoomHooked = zoomHooked or large
end

-- Where a square one stands. The game leaves room between the header and the map: for its ring, whose picture is higher than
-- the map, and for the number of addons. With no ring, and that number gone, the map goes up to the header. A large one takes
-- the header's room as well: from the header's top down to where the ring ended, with the header inside, at its edge.
--
-- The game's container of the map is made as big as the map with its metal: it hangs where it hung, and MinimapCluster, which
-- is as big as what is in it, stays on the screen. Its Layout() is not called for that: what we write there would be in the
-- way of Edit Mode. The size it would come to is set instead.
local own -- the size the game gave the container; nil: it was never touched
local PLACED = { "MinimapContainer", "ZoneTextButton", "IndicatorFrame" }

local function remember() -- right after the game has put them there
	for _, name in ipairs(PLACED) do
		local f = path(MinimapCluster, name)
		homes[name] = f and { f:GetPoint(1) } or nil
	end
	under = homes.MinimapContainer[1] == "BOTTOM"
end

local function hang(f, ...)
	if not f then return end
	f:ClearAllPoints()
	f:SetPoint(...)
end

local function over(f, level) -- the header lies on the map, not under it
	if type(f) == "table" and f.SetFrameLevel and f:GetFrameLevel() < level then f:SetFrameLevel(level) end
end

local function arrange()
	local cluster = MinimapCluster
	local container, zone, letter = path(cluster, "MinimapContainer"), path(cluster, "ZoneTextButton"), path(cluster, "IndicatorFrame")
	if not (container and zone) or not (squared or own) then return end
	if InCombatLockdown() and cluster:IsProtected() then return ns.afterCombat(arrange) end
	if not own then
		own = { container:GetSize() }
		remember()
	end
	local k, half = container:GetScale(), Minimap:GetWidth() / 2 + METAL
	local point, up = under and "BOTTOM" or "TOP", under and 1 or -1
	local scale, w, h, rest = 1, own[1], own[2], under and 22 or 30 -- rest: what of the header is not beside the container
	if large then
		scale = math.max(30 + k * (own[2] / 2 + half), HEADER_WIDE + 2 * METAL) / (2 * half) / k
		w, h, rest = 2 * half * scale, 2 * half * scale, 0
	elseif squared and listGone then
		w, h = 2 * half, 2 * half + up * 2 * (30 - HEADER - FREE) / k
	end
	for _, name in ipairs(PLACED) do
		if homes[name] then hang(path(cluster, name), unpack(homes[name], 1, 5)) end
	end
	Minimap:SetScale(scale)
	container:SetSize(w, h)
	if large then
		hang(container, point, cluster, point, 10 / k, 0)
		hang(zone, point, container, point, 0, up * (METAL * k * scale + FREE))
		local magnifier = path(cluster, "Tracking", "Button")
		if magnifier then hang(letter, point, magnifier, under and "TOP" or "BOTTOM", 0, up) end
	end
	if squared then
		local level = Minimap:GetFrameLevel() + (large and 20 or 3) -- (the pins of map addons go up to 12 over the map)
		over(path(cluster, "Tracking"), level)
		over(letter, level)
		over(zone, level)
		over(GameTimeFrame, level)
		over(AddonCompartmentFrame, level)
		over(TimeManagerClockButton, zone:GetFrameLevel() + 1)
	end
	if large then
		over(path(Minimap, "ZoomIn"), Minimap:GetFrameLevel() + 20)
		over(path(Minimap, "ZoomOut"), Minimap:GetFrameLevel() + 20)
	end
	zoom()
	showZoom()
	sun()
	cluster:SetSize(math.max(w * k, HEADER_WIDE - 8) + 20, h * k + rest)
	if opener then placeOpener() end
	ns.Auras.beside()
end

-- The drawn map the game puts over the minimap in some dungeons has a mask of its own.
local hybrid = false
local function drawn()
	local mask = path(HybridMinimap, "CircleMask")
	if not mask or squared == hybrid then return end
	hybrid = squared
	local wrap, inset = "CLAMPTOBLACKADDITIVE", squared and 0 or 3
	mask:SetTexture(squared and SQUARE_MASK or "Interface\\CharacterFrame\\TempPortraitAlphaMask", wrap, wrap)
	mask:ClearAllPoints()
	mask:SetPoint("TOPLEFT", HybridMinimap, "TOPLEFT", inset, -inset)
	mask:SetPoint("BOTTOMRIGHT", HybridMinimap, "BOTTOMRIGHT", -inset, inset)
end

-- The game puts its round mask back when "rotate minimap" is switched: this is done again after it.
local function mask()
	Minimap:SetMaskTexture(squared and SQUARE_MASK or Skin.atlas(ROUND_MASK) and ROUND_MASK or "Textures\\MinimapMask")
end

local function shapeForOthers()
	local theirs = _G.GetMinimapShape
	_G.GetMinimapShape = function()
		if squared then return "SQUARE" end
		return type(theirs) == "function" and theirs() or "ROUND"
	end
end

-- Returns true when the shape is another one now.
local function reshape()
	local shape = Skin.atlas(EDGE) and ns.db.mapShape or "round"
	local want, big = shape ~= "round", shape == "large"
	if want == squared and big == large then
		dressed() -- (another frame, maybe)
		if large then sun() end
		return false
	end
	squared, large = want, big
	if want and not frame then
		frame = Map.border(Minimap, Minimap)
		frame.ignoreInLayout = true
		frame:SetFrameLevel(type(MinimapBackdrop) == "table" and MinimapBackdrop:GetFrameLevel() or Minimap:GetFrameLevel() + 1)
		shapeForOthers()
	end
	dressed()
	Skin.fade(MinimapCompassTexture, squared)
	Skin.fade(MinimapCompassTextureUnderlay, squared)
	mask()
	arrange()
	drawn()
	return true
end

-- ---------------------------------------------------------------------------------------------
-- The addons' buttons

local known = setmetatable({}, { __mode = "k" }) -- the button of an addon -> its name
local held = {}                                  -- the ones in the box -> what they had before
local hooked = setmetatable({}, { __mode = "k" })

-- How far out the buttons at the side of a large one stand at its header, so that they are beside it.
local function atHeader(w) return math.max(w, HEADER_WIDE / 2 / drawnAt() + ICON / 2) end

-- What a square minimap takes of the screen with the buttons that can stand at its sides, wherever they are now: left, right,
-- top and bottom in the screen's own pixels. nil: a round one, the game has room for that.
function Map.taken()
	if not squared then return end
	local left, bottom, w, h = Minimap:GetRect()
	if type(left) ~= "number" or ns.secret(left) then return end
	local k, far = Minimap:GetEffectiveScale(), w / 2 + 6
	far = (large and atHeader(far) or far) + ICON / 2 + FREE - w / 2
	return (left - far) * k, (left + w + far) * k, (bottom + h + METAL) * k, (bottom - METAL) * k
end

-- Where on the minimap's edge an angle is. At a large one it is never on the header, the letter or the sun, but beside them: up
-- the side it goes to the corner, as far out there as the header needs.
local function edge(angle)
	local x, y = math.cos(math.rad(angle)), math.sin(math.rad(angle))
	local w, h = Minimap:GetWidth() / 2 + 6, Minimap:GetHeight() / 2 + 6
	if not squared then return x * w, y * h end
	x = math.max(-w, math.min(x * (w * math.sqrt(2) - 10), w))
	y = math.max(-h, math.min(y * (h * math.sqrt(2) - 10), h))
	if large then
		local s, up = drawnAt(), under and -1 or 1 -- (reckoned as if the header was at the top)
		local free, clear = 99 - (HEADER + FREE + LETTER) / s - ICON / 2, 99 - SUN_R / s - ICON / 2
		y = y * up
		if y > free then
			x = x < 0 and -atHeader(w) or atHeader(w)
		elseif x < -clear and y < -clear then
			if x < y then x, y = -w, -clear else x, y = -clear, -h end
		end
		y = y * up
	end
	return x, y
end

-- A button of an addon at the minimap, by its name: LibDBIcon's, and the ones called "...Minimap...Button" or the like. The
-- pins of a map addon have numbers at the end, the game's own are not made by an addon.
local function named(f)
	if type(f) ~= "table" or (f.IsForbidden and f:IsForbidden()) or f == opener then return nil end
	if not (f.IsObjectType and f:IsObjectType("Button")) then return nil end
	local name = f:GetName()
	if type(name) ~= "string" then return nil end
	local low = name:lower()
	if not name:find("^LibDBIcon10_") and not (low:find("minimap", 1, true) and (low:find("button$") or low:find("icon$") or low:find("btn$"))) then return nil end
	if issecurevariable and issecurevariable(_G, name) then return nil end
	if f.IsProtected and f:IsProtected() then return nil end
	return name
end

-- The gold ring such a button has round its icon follows the theme.
local function ring(f)
	for _, tex in ipairs({ f:GetRegions() }) do
		if tex.GetObjectType and tex:GetObjectType() == "Texture" then
			local file = tex.GetTextureFileID and tex:GetTextureFileID() or tex:GetTexture()
			if file == 136430 or type(file) == "string" and file:lower():find("minimap%-trackingborder") then Skin.dark(tex, "hud", true) end
		end
	end
end

local function hook(f)
	if hooked[f] then return end
	hooked[f] = true
	-- Its addon puts it at the minimap's edge again: back to its place in the box.
	hooksecurefunc(f, "SetPoint", function(self) if held[self] then put(self) end end)
	hooksecurefunc(f, "SetParent", function(self, parent)
		local was = held[self]
		if was and parent ~= box then -- somebody else took it: it is theirs now
			held[self] = nil
			if was.start and not self:GetScript("OnDragStart") then self:SetScript("OnDragStart", was.start) end
			soon()
		end
	end)
	for _, method in ipairs({ "Show", "Hide", "SetShown" }) do
		hooksecurefunc(f, method, function(self) if held[self] then soon() end end)
	end
end

-- LibDBIcon fixes the strata and the level of its buttons: a fixed one stays where it is, whatever it is given, and would lie
-- under the ground of the box. Gives back whether they were.
local function fix(f, strata, level)
	if type(f.SetFixedFrameLevel) ~= "function" or type(f.HasFixedFrameLevel) ~= "function" then return end
	local was, wasLevel = f:HasFixedFrameStrata(), f:HasFixedFrameLevel()
	f:SetFixedFrameStrata(strata and true or false)
	f:SetFixedFrameLevel(level and true or false)
	return was, wasLevel
end

local function take(f)
	local was = { parent = f:GetParent(), strata = f:GetFrameStrata(), level = f:GetFrameLevel(), scale = f:GetScale(), points = {},
		start = f:GetScript("OnDragStart") }
	for i = 1, f:GetNumPoints() do was.points[i] = { f:GetPoint(i) } end
	hook(f)
	was.fixedStrata, was.fixedLevel = fix(f)
	f:SetParent(box)
	f:SetFrameStrata("MEDIUM")
	f:SetFrameLevel(box:GetFrameLevel() + 3)
	f:SetScript("OnDragStart", nil) -- (it would only change the angle its addon keeps)
	local size = math.max(f:GetWidth() or ICON, f:GetHeight() or ICON)
	if size > ICON + 5 then f:SetScale(ICON / size) end
	held[f] = was
end

local function giveBack(f)
	local was = held[f]
	held[f] = nil
	f:SetParent(was.parent)
	if was.strata then f:SetFrameStrata(was.strata) end
	if was.level then f:SetFrameLevel(was.level) end
	fix(f, was.fixedStrata, was.fixedLevel)
	f:SetScale(was.scale)
	f:ClearAllPoints()
	for _, p in ipairs(was.points) do f:SetPoint(unpack(p, 1, 5)) end
	if was.start and not f:GetScript("OnDragStart") then f:SetScript("OnDragStart", was.start) end
end

-- The frames of the game's that addons hang their buttons on.
local function parents()
	local list = { Minimap }
	if type(MinimapBackdrop) == "table" then list[#list + 1] = MinimapBackdrop end
	if type(MinimapCluster) == "table" and MinimapCluster.GetChildren then list[#list + 1] = MinimapCluster end
	return list
end

local function scan()
	local more = false
	for _, parent in ipairs(parents()) do
		for _, f in ipairs({ parent:GetChildren() }) do
			local name = not known[f] and named(f)
			if name then
				known[f] = name
				more = true
				ring(f)
			end
		end
	end
	-- The order they came in is kept; those that come together, or all of them after a reset, are put in by their names.
	local order, there, new = ns.db.mapOrder, {}, {}
	for _, name in ipairs(order) do there[name] = true end
	for _, name in pairs(known) do
		if not there[name] then
			there[name] = true
			new[#new + 1] = name
		end
	end
	table.sort(new)
	for _, name in ipairs(new) do order[#order + 1] = name end
	return more
end

-- On the large one the header and the sun have a part of the edge, and what belongs there would all stand on the next free spot,
-- one on the other (their addons know a square, but not those two): each goes on along the edge until it lies on none.
local asked = {} -- button -> { x, y, angle }: where we put it, and the angle its addon had it at
local function angleOf(f)
	local point, on, onPoint, x, y = f:GetPoint(1)
	if point ~= "CENTER" or on ~= Minimap or onPoint ~= "CENTER" or (x == 0 and y == 0) then return end
	local was = asked[f]
	if was and math.abs(x - was[1]) < 0.1 and math.abs(y - was[2]) < 0.1 then return was[3] end
	return math.deg(math.atan2(y, x))
end

local function apart()
	if not large then return end
	local list, taken = {}, {}
	for f, name in pairs(known) do
		local angle = not held[f] and angleOf(f)
		if angle then list[#list + 1] = { f = f, name = name, angle = angle, shown = f:IsShown() and 0 or 1 } end
	end
	table.sort(list, function(a, b)
		if a.shown ~= b.shown then return a.shown < b.shown end
		return a.name < b.name
	end)
	for _, one in ipairs(list) do
		local x, y
		for step = 0, 180, 3 do
			for side = 1, -1, -2 do
				local toX, toY = edge(one.angle + step * side)
				local free = true
				for _, t in ipairs(taken) do
					if math.abs(t[1] - toX) < ICON - 1 and math.abs(t[2] - toY) < ICON - 1 then free = false end
				end
				if free then
					x, y = toX, toY
					break
				end
			end
			if x then break end
		end
		if not x then x, y = edge(one.angle) end -- (more of them than there is room)
		if one.shown == 0 then taken[#taken + 1] = { x, y } end
		one.f:ClearAllPoints()
		one.f:SetPoint("CENTER", Minimap, "CENTER", x, y)
		asked[one.f] = { x, y, one.angle }
	end
end

-- The shape changed, or buttons came back from the box: the ones at the edge go where the edge is now. Our addons' follow the
-- minimap's size, LibDBIcon has a call for it, and whoever still stands where it was is put there by its angle.
local function settle()
	local before = {}
	for f in pairs(known) do
		if not held[f] then before[f] = { f:GetPoint(1) } end
	end
	local sized = Minimap:GetScript("OnSizeChanged")
	if sized then pcall(sized, Minimap, Minimap:GetWidth(), Minimap:GetHeight()) end
	local lib = type(LibStub) == "table" and LibStub("LibDBIcon-1.0", true)
	for f, p in pairs(before) do
		if lib and lib.SetButtonToPosition and known[f]:find("^LibDBIcon10_") then
			pcall(lib.SetButtonToPosition, lib, f, type(f.db) == "table" and f.db.minimapPos or f.minimapPos)
		end
		local _, _, _, x, y = f:GetPoint(1)
		if x == p[4] and y == p[5] and p[1] == "CENTER" and p[2] == Minimap and p[3] == "CENTER" and (x ~= 0 or y ~= 0) then
			local angle = angleOf(f)
			local toX, toY = edge(angle)
			f:ClearAllPoints()
			f:SetPoint("CENTER", Minimap, "CENTER", toX, toY)
			asked[f] = { toX, toY, angle }
		end
	end
	apart()
end

-- ---------------------------------------------------------------------------------------------
-- The box

local lem                                      -- the library, once the box is in Edit Mode
local home = { point = "BOTTOMLEFT", x = 0, y = 0 } -- where it hangs from its button: Reset Position goes there
local putting = false

local function place()
	local layout = lem and lem:GetActiveLayoutName()
	return layout and ns.db.mapBoxPlaces[layout] or nil
end

-- Puts the box where it was dragged to in this layout of Edit Mode, else beside its button, on the side with more room.
local function hangBox(atButton)
	local at, s = not atButton and place(), box:GetScale()
	box:ClearAllPoints()
	if at then
		box:SetPoint(at.point, UIParent, at.point, at.x / s, at.y / s)
		return
	end
	local x, y = opener:GetCenter()
	local k = opener:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local right = not x or x * k > UIParent:GetWidth() / 2
	local side = (not y or y * k > UIParent:GetHeight() / 2) and "TOP" or "BOTTOM"
	box:SetPoint(side .. (right and "RIGHT" or "LEFT"), opener, side .. (right and "LEFT" or "RIGHT"), right and -4 or 4, 0)
end

function put(f)
	local at = held[f]
	if putting or not at or not at.x then return end
	putting = true
	local k = f:GetScale()
	f:ClearAllPoints()
	f:SetPoint("CENTER", box, "TOPLEFT", at.x / k, at.y / k)
	putting = false
end

-- Esc closes what the game has in this list. In Edit Mode, or when the box is to stay open, it is not in there.
local function escapes(on)
	if type(UISpecialFrames) ~= "table" then return end
	for i = #UISpecialFrames, 1, -1 do
		if UISpecialFrames[i] == "PWuiForeverMinimapBox" then
			if on then return end
			table.remove(UISpecialFrames, i)
		end
	end
	if on then table.insert(UISpecialFrames, "PWuiForeverMinimapBox") end
end

-- The game's list of addons: a number under the calendar that opens a menu with much the same addons. The game shows it anew
-- whenever an addon joins the list; UpdateDisplay is also what gives it back, if there is anything in it. A square map takes
-- the room it leaves.
local function gameList()
	local f = path(AddonCompartmentFrame)
	if not f or type(f.UpdateDisplay) ~= "function" then return end
	local was = listGone
	listGone = opener and opener:IsShown() and ns.db.mapHideList or false
	if listGone then
		f:Hide()
	elseif was then
		f:UpdateDisplay()
	end
	if was ~= listGone then arrange() end
end

local function lay()
	if not box then return end
	local db = ns.db
	local byName, list = {}, {}
	for f in pairs(held) do byName[known[f]] = f end
	for _, name in ipairs(db.mapOrder) do
		local f = byName[name]
		if f and f:IsShown() then list[#list + 1] = f end
	end
	local count = #list
	local across = math.max(1, math.min(db.mapBoxRow, count))
	local down = math.max(1, math.ceil(count / across))
	local step = ICON + db.mapBoxGap
	box:SetScale(db.mapBoxScale)
	box:SetSize(2 * PAD + across * step - db.mapBoxGap, 2 * PAD + down * step - db.mapBoxGap)
	for i, f in ipairs(list) do
		held[f].x = PAD + (i - 1) % across * step + ICON / 2
		held[f].y = -(PAD + math.floor((i - 1) / across) * step + ICON / 2)
		put(f)
	end
	box.ground:SetShown(db.mapBoxStone)
	box.ground:SetAlpha(db.mapBoxAlpha)
	local editing = lem ~= nil and lem:IsInEditMode()
	if editing then
		hangBox(true)
		home.x, home.y = box:GetLeft() or 0, box:GetBottom() or 0
	end
	hangBox()
	opener.count = count
	opener:SetShown(db.mapBox and count > 0)
	gameList()
	box:SetShown(db.mapBox and (editing or db.mapBoxOpen and count > 0))
	if db.mapBoxOpen then opener:LockHighlight() else opener:UnlockHighlight() end
	escapes(db.mapBox and db.mapBoxAway and not editing)
end

-- A click somewhere else closes the box. Not one on our settings, where its look is picked, nor on a menu that a button in it
-- has opened: closed at the press of the mouse, the menu would never get the click.
local function pointed(f) return type(f) == "table" and f:IsShown() and f:IsMouseOver() end

local function onMenu()
	for _, f in ipairs(type(GetMouseFoci) == "function" and GetMouseFoci() or {}) do
		if type(f) == "table" and not (f.IsForbidden and f:IsForbidden()) and f.GetFrameStrata and f:GetFrameStrata() == "FULLSCREEN_DIALOG" then return true end
	end
	return false
end

local function elsewhere()
	local db = ns.db
	if not (db and box and box:IsShown() and db.mapBoxOpen and db.mapBoxAway) or lem and lem:IsInEditMode() then return end
	if pointed(box) or pointed(opener) or pointed(PWuiForeverWindow) or onMenu() then return end
	db.mapBoxOpen = false
	lay()
	if ns.Window then ns.Window.refresh() end
end

function placeOpener()
	opener:ClearAllPoints()
	opener:SetPoint("CENTER", Minimap, "CENTER", edge(ns.db.mapBoxAngle))
end

local function follow()
	local mx, my = Minimap:GetCenter()
	local cx, cy = GetCursorPosition()
	local k = Minimap:GetEffectiveScale()
	if not (mx and cx and k) then return end
	ns.db.mapBoxAngle = math.deg(math.atan2(cy / k - my, cx / k - mx))
	placeOpener()
end

local function newOpener()
	local b = CreateFrame("Button", "PWuiForeverMinimapBoxButton", Minimap)
	b:SetSize(ICON, ICON)
	b:SetClampedToScreen(true) -- (the corners of a large map are at the edge of the screen)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	local back = b:CreateTexture(nil, "BACKGROUND")
	back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	back:SetSize(24, 24)
	back:SetPoint("CENTER")
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_08")
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetSize(18, 18)
	icon:SetPoint("CENTER")
	local round = b:CreateTexture(nil, "OVERLAY")
	round:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	round:SetSize(50, 50)
	round:SetPoint("TOPLEFT")
	Skin.dark(round, "hud", true)
	b:SetScript("OnClick", function(_, mouse)
		GameTooltip:Hide()
		if mouse == "RightButton" then return ns.Window.show("minimap") end
		ns.db.mapBoxOpen = not ns.db.mapBoxOpen
		lay()
		if ns.Window then ns.Window.refresh() end
	end)
	b:SetScript("OnDragStart", function(self)
		GameTooltip:Hide()
		self:SetScript("OnUpdate", follow)
	end)
	local function stop(self) self:SetScript("OnUpdate", nil) end
	b:SetScript("OnDragStop", function(self)
		stop(self)
		lay() -- the box may hang on its other side now
	end)
	b:SetScript("OnHide", stop)
	b:SetScript("OnEnter", function(self)
		local function line(tr, en, shade) GameTooltip:AddLine(ns.T(ns.L(tr, en)), shade, shade, shade) end
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine(ns.T(ns.L("Minimap simgeleri", "Minimap icons")) .. " (" .. (self.count or 0) .. ")", 1, 0.82, 0)
		line("Sol tık: kutuyu aç / kapat", "Left click: open / close the box", 1)
		line("Sağ tık: ayarlar", "Right click: settings", 1)
		line("Sürükle: yerini değiştir. Kutunun yeri Düzenleme Modu'nda.", "Drag: move it. The box is moved in Edit Mode.", 0.8)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

-- Edit Mode: its own box there with its settings. The place is kept for each layout.
local function dropped(_, layout, point, x, y)
	layout = layout or lem:GetActiveLayoutName()
	if not layout then return end
	local left, bottom, s = box:GetLeft(), box:GetBottom(), box:GetScale()
	if left and bottom and math.abs(left - home.x) < 0.5 and math.abs(bottom - home.y) < 0.5 then
		ns.db.mapBoxPlaces[layout] = nil -- back where it hangs from its button
		hangBox()
	else
		ns.db.mapBoxPlaces[layout] = { point = point, x = x * s, y = y * s }
	end
	if ns.Window then ns.Window.refresh() end
end

local function toEditMode()
	local mode = ns.EditMode
	if not (mode and mode.ready) then return end
	lem = ns.LibEditMode
	local name = ns.T(ns.L("Minimap simgeleri", "Minimap icons"))
	lem:AddFrame(box, dropped, home, "PWui · " .. name)
	lem:AddFrameSettings(box, mode.settings("map", ns.MAP_OPTIONS, function(_, key) return ns.get(key) end,
		function(_, key, value)
			ns.set(key, value)
			if ns.Window then ns.Window.refresh() end
		end, function() return ns.db end))
	if lem.AddFrameSettingsButtons then
		lem:AddFrameSettingsButtons(box, { { text = ns.T(ns.L("PWui: minimap ayarları", "PWui: minimap settings")),
			click = function() ns.Window.show("minimap") end } })
	end
	if ns.Snap then pcall(ns.Snap.attach, lem, box) end
	lem:RegisterCallback("enter", lay)
	lem:RegisterCallback("exit", lay)
	lem:RegisterCallback("layout", lay)
	mode.kept("mapBoxPlaces", lay)
end

-- The box lies over what it opens on, a list of quests above all (Questie's rows go up to 100 in the same strata), and under
-- the box Edit Mode puts over it to drag it, which is at 1000 there. So not a higher strata: that one would be out of reach.
local LEVEL = 500

local function build()
	opener = newOpener()
	box = CreateFrame("Frame", "PWuiForeverMinimapBox", UIParent)
	box:SetFrameStrata("MEDIUM")
	box:SetFrameLevel(LEVEL)
	box:SetClampedToScreen(true)
	if box.SetDontSavePosition then box:SetDontSavePosition(true) end
	box:EnableMouse(true)
	box:Hide()
	box:SetScript("OnHide", function(self) -- by Esc (not when all of the screen is hidden: then it is still "shown")
		if self:IsShown() or not (ns.db.mapBoxOpen and ns.db.mapBoxAway) then return end
		ns.db.mapBoxOpen = false
		opener:UnlockHighlight()
		if ns.Window then ns.Window.refresh() end
	end)
	box.ground = CreateFrame("Frame", nil, box)
	box.ground:SetFrameLevel(LEVEL)
	box.ground:SetAllPoints(box)
	Skin.ground(box.ground, "hud")
	local ok, err = pcall(toEditMode)
	if not ok then ns.Print("Error (Minimap): " .. tostring(err)) end
end

-- Every button is where the settings say: in the box, or at the edge of the minimap.
local function gather()
	local more = scan()
	if ns.db.mapBox then
		if not box then build() end
		for f in pairs(known) do
			for _, parent in ipairs(held[f] and {} or parents()) do
				if f:GetParent() == parent then
					take(f)
					break
				end
			end
		end
		placeOpener()
	elseif next(held) then
		for f in pairs(held) do giveBack(f) end
		settle()
	elseif more then
		apart()
	end
	lay()
end

-- Addons make their buttons when they like, often some seconds after the login: looked for again then.
local waiting = false
function soon()
	if waiting then return end
	waiting = true
	C_Timer.After(0, function()
		waiting = false
		if not ns.db then return end
		local ok, err = pcall(gather)
		if not ok then ns.Print("Error (Minimap): " .. tostring(err)) end
	end)
end

function Map.home() -- the box hangs from its button again, in every layout
	ns.db.mapBoxPlaces = {}
	lay()
end

-- ---------------------------------------------------------------------------------------------

local function setup()
	if type(Minimap) ~= "table" then return end
	if ns.db.mapBoxAway then ns.db.mapBoxOpen = false end -- (left open at the logout)
	pcall(ns.on, "GLOBAL_MOUSE_DOWN", elsewhere)
	Skin.dark(MinimapCompassTexture, "hud")
	Skin.dark(MinimapCompassTextureUnderlay, "hud") -- the ring when "rotate minimap" is on
	Skin.dark(path(MinimapCluster, "ZoneTextButton", "StateTexture"), "hud")
	Skin.dark(path(MinimapCluster, "Tracking", "Button", "StateTexture"), "hud")
	Skin.dark(path(AddonCompartmentFrame, "StateTexture"), "hud")
	local list = path(AddonCompartmentFrame)
	if list and type(list.UpdateDisplay) == "function" then hooksecurefunc(list, "UpdateDisplay", gameList) end
	Skin.dark(path(GameTimeFrame, "StateTexture"), "hud", nil, true) -- the calendar: it has to be read
	-- ("+" and "-" stay as the game has them: dark, they would not be seen on the map.)
	local day = path(MinimapCluster, "DielFrame")
	for _, tex in ipairs(day and { day:GetRegions() } or {}) do
		local atlas = tex.GetAtlas and tex:GetAtlas()
		if type(atlas) == "string" and atlas:lower():find("frame%-cycle") then Skin.dark(tex, "hud") end
	end

	if type(MinimapCluster) == "table" then
		if type(MinimapCluster.UpdateMinimapConfig) == "function" then
			hooksecurefunc(MinimapCluster, "UpdateMinimapConfig", function()
				if squared then mask() end
				if not own then return end
				own = { MinimapCluster.MinimapContainer:GetSize() }
				arrange()
			end)
		end
		if type(MinimapCluster.SetEditModeScale) == "function" then
			hooksecurefunc(MinimapCluster, "SetEditModeScale", function() if own then arrange() end end)
		end
		if type(MinimapCluster.SetHeaderUnderneath) == "function" then -- (after every change of the size too)
			hooksecurefunc(MinimapCluster, "SetHeaderUnderneath", function()
				if not own then return end
				remember()
				arrange()
			end)
		end
	end
	ns.on("ADDON_LOADED", function(name)
		if name == "Blizzard_HybridMinimap" then drawn() end
		if name == "Blizzard_TimeManager" then arrange() end -- the clock
		soon()
	end)
	for _, seconds in ipairs({ 1, 4, 10 }) do C_Timer.After(seconds, soon) end
	local lib = type(LibStub) == "table" and LibStub("LibDBIcon-1.0", true)
	if lib and lib.RegisterCallback then pcall(lib.RegisterCallback, Map, "LibDBIcon_IconCreated", soon) end
end

ns.module("Minimap", {
	setup = setup,
	apply = function()
		if type(Minimap) ~= "table" then return end
		local changed = reshape()
		gather()
		if changed then settle() end
	end,
})
