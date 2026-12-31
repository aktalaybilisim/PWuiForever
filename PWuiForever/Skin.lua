local ADDON, ns = ...

-- The tools every module dresses the game's frames with. Nothing here replaces a frame, a texture or a function of the
-- game's: a texture is darkened where it is, a bar is coloured after the game filled it. What we remember about the
-- game's objects is kept in tables of our own (weak keys), never written on the objects.
--
--   Skin.path(frame, "A", "B")    frame.A.B, or nil if any step is missing (the clients differ)
--   Skin.dark(texture, area, plain, light)  this texture follows the theme from now on; area: one of ns.AREAS, where
--                                 the player can turn the theme off (nil: wherever the theme is on); plain: the game never
--                                 colours this one itself, so nothing is hooked on it (the art of windows); light: only
--                                 half as dark, for a picture that is dark already or has to be read
--   Skin.metal(texture, colour, keep)  a texture handed to dark() is of another metal: its own colour taken out, `colour`
--                                 ({ r, g, b }) in its place, under the theme too. keep: the theme is not for this one
--                                 now. Both nil: the game's metal again
--   Skin.darkRegions(frame, area) every texture drawn by this frame
--   Skin.tint(set)                on, desaturate, r, g, b of the theme as it is set now, or of other settings
--                                 ({ theme, brightness, color })
--   Skin.fade(region, hidden)     a piece of the game's is not seen while hidden; it is never Hide()n, so what the game
--                                 asks of it (is it shown?) stays true. A number: that much of it is seen (0 .. 1)
--   Skin.ground(frame, area)      the stone of the game's windows behind all of a frame of ours, in the frame of the main
--                                 bar; returns the two textures
--   Skin.art(texture)             is this a piece of a frame, by the art on it: "frame", "light" (see dark), "glow" (the
--                                 light on a picked tab) or nil
--   Skin.byArt(texture, area)     dark() if its art says so; asked again and again, it lets go when the art is another
--   Skin.classColor(unit)         r, g, b of a player's class, or nil
--   Skin.reactionColor(unit)      r, g, b of how a unit stands to the player, or nil
--   Skin.color(r, g, b, area)     a colour as the theme has it there, for a line that is only a colour
--   Skin.atlas(name)              true if this client has the atlas
--   Skin.usable(values)           the values of a choice whose art this client has (`art`: the atlas it needs)
local Skin = {}
ns.Skin = Skin

local darkened = setmetatable({}, { __mode = "k" }) -- texture -> its area, or true
local hooked = setmetatable({}, { __mode = "k" })
local tinted = setmetatable({}, { __mode = "k" })   -- texture -> true while it carries the theme
local lighter = setmetatable({}, { __mode = "k" })  -- texture -> true: only half as dark; "glow": a light, see paint
local chosen = setmetatable({}, { __mode = "k" })   -- texture -> what Skin.art said, for those that byArt found
local own = setmetatable({}, { __mode = "k" })      -- one of these -> the colour the game gave it, if that is not white
local mine = setmetatable({}, { __mode = "k" })     -- one of these -> the colour we gave it
local metal = setmetatable({}, { __mode = "k" })    -- texture -> { r, g, b, keep = }, see Skin.metal
local painting = false

function Skin.path(root, ...)
	local v = root
	for i = 1, select("#", ...) do
		if type(v) ~= "table" then return nil end
		v = v[(select(i, ...))]
	end
	if type(v) ~= "table" then return nil end
	return v
end

function Skin.atlas(name)
	if not (C_Texture and C_Texture.GetAtlasInfo) then return false end
	local ok, info = pcall(C_Texture.GetAtlasInfo, name)
	return ok and info ~= nil
end

-- A part of a picture of the game's: from x1 to x2 and from y1 to y2, as shares of it. x1 over x2: mirrored.
function Skin.slice(tex, atlas, x1, x2, y1, y2)
	local info = C_Texture.GetAtlasInfo(atlas) or {}
	local l, r, t, b = info.leftTexCoord or 0, info.rightTexCoord or 1, info.topTexCoord or 0, info.bottomTexCoord or 1
	tex:SetTexture(info.file or info.filename)
	tex:SetTexCoord(l + (r - l) * x1, l + (r - l) * x2, t + (b - t) * y1, t + (b - t) * y2)
end

-- Draws a frame that fades as one picture, like the game's world map while you walk. Piece by piece, all that lies behind the
-- bars and the portrait is seen through them.
function Skin.whole(frame, on)
	if not (frame.SetFlattensRenderLayers and frame.SetIsFrameBuffer) then return end
	if on then frame:SetFlattensRenderLayers(true) end -- (without it nothing is seen of a frame buffer)
	frame:SetIsFrameBuffer(on)
	if not on then frame:SetFlattensRenderLayers(false) end
end

-- Moves the corners of a texture, each by two numbers (right and up are plus): left top, left foot, right top, right foot.
-- Without numbers: a plain rectangle again.
function Skin.lean(tex, ...)
	if select("#", ...) == 0 and not tex.leans then return end
	tex.leans = select("#", ...) > 0
	for i = 1, 4 do
		tex:SetVertexOffset(i, (select(i * 2 - 1, ...)) or 0, (select(i * 2, ...)) or 0)
	end
end

function Skin.usable(values)
	local list = {}
	for _, v in ipairs(values) do
		if not v.art or Skin.atlas(v.art) then list[#list + 1] = v end
	end
	return list
end

-- The player's class colour, for the "class" theme.
local function ownClassColor()
	local class
	if UnitClassBase then class = UnitClassBase("player") end
	if class == nil and UnitClass then
		local _
		_, class = UnitClass("player")
	end
	local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if c then return c.r, c.g, c.b end
	return 1, 1, 1
end

-- The theme as numbers: is it on, is the art's own colour taken out first, and the colour it is multiplied with.
function Skin.tint(set)
	local db = set or ns.db
	local theme = db and db.theme or "off"
	if theme == "off" then return false, false, 1, 1, 1 end
	local v = db.brightness or 0.3
	if theme == "bronze" then return true, false, v, v, v end
	if theme == "dark" then return true, true, v, v, v end
	-- A colour needs more light than a grey to be seen as one: the square root lifts the dark end of the slider.
	local k = math.sqrt(v)
	if theme == "class" then
		local r, g, b = ownClassColor()
		return true, true, r * k, g * k, b * k
	end
	local c = db.color
	return true, true, c.r * k, c.g * k, c.b * k
end

local function areaOn(area)
	local db = ns.db
	if not db or db.theme == "off" then return false end
	return area == true or db.areas[area] ~= false
end

-- A colour somebody chose for a thin line is darker than the art of a frame, whose edges have highlights: it is lifted
-- half way to white first, so that it can still be seen in a dark theme.
function Skin.color(r, g, b, area)
	if not areaOn(area or true) then return r, g, b end
	local _, grey, tr, tg, tb = Skin.tint()
	local light = 0.3 * r + 0.59 * g + 0.11 * b
	if light <= 0 then return r, g, b end
	local lifted = 0.5 + 0.5 * light
	if grey then
		r, g, b = lifted, lifted, lifted
	else
		local k = lifted / light
		r, g, b = math.min(1, r * k), math.min(1, g * k), math.min(1, b * k)
	end
	return r * tr, g * tg, b * tb
end

local function near(c, r, g, b)
	return math.abs(c[1] - r) < 0.01 and math.abs(c[2] - g) < 0.01 and math.abs(c[3] - b) < 0.01
end

-- The colour the game gave a texture: nil if it is white (its art as it is) or not to be known.
local function colourOf(r, g, b)
	if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" or ns.secret(r) or ns.secret(g) or ns.secret(b) then return nil end
	if r > 0.99 and g > 0.99 and b > 0.99 then return nil end
	return { r, g, b }
end

local function paint(tex)
	if tex.IsForbidden and tex:IsForbidden() then return end
	local alpha = 1
	if tex.GetVertexColor then
		local _, _, _, a = tex:GetVertexColor()
		if ns.secret(a) then return end -- what we do not know we cannot give back
		if type(a) == "number" then alpha = a end
	end
	local on, grey, r, g, b = Skin.tint()
	local was, of = own[tex], metal[tex]
	if not on or not areaOn(darkened[tex]) or (of and of.keep) then
		if of and of[1] then
			tinted[tex] = true
			grey, r, g, b = true, of[1], of[2], of[3]
		else
			-- The theme is not for this one (any more): the game's look back once, then it is the game's to colour.
			if not tinted[tex] then return end
			tinted[tex] = nil
			grey, r, g, b = false, 1, 1, 1
			if was then r, g, b = was[1], was[2], was[3] end
		end
	else
		tinted[tex] = true
		local most = lighter[tex] and math.max(r, g, b) or 1
		if most > 0 and most < 1 then -- half way up to full light, in the same hue
			local k = (0.5 + 0.5 * most) / most
			r, g, b = r * k, g * k, b * k
		end
		if of and of[1] and not grey then -- the bronze theme keeps what colour the art has: here that of the other metal
			grey, r, g, b = true, r * of[1], g * of[2], b * of[3]
		end
		if was then
			-- The light on a picked chat tab: orange, or the colour of a whisper. The orange is only the game's bronze.
			local orange = DEFAULT_TAB_SELECTED_COLOR_TABLE
			if lighter[tex] ~= "glow" or not grey then
				r, g, b = r * was[1], g * was[2], b * was[3]
			elseif not (type(orange) == "table" and near(was, orange.r, orange.g, orange.b)) then
				r, g, b = was[1], was[2], was[3]
			end
		end
	end
	if tex.SetDesaturated then tex:SetDesaturated(grey) end
	tex:SetVertexColor(r, g, b, alpha)
	if chosen[tex] then
		local m = mine[tex]
		if m then m[1], m[2], m[3] = r, g, b else mine[tex] = { r, g, b } end
	end
end

local complained = {}
local function repaint(tex)
	if painting then return end
	painting = true
	local ok, err = pcall(paint, tex)
	painting = false
	err = not ok and tostring(err)
	if err and not complained[err] then
		complained[err] = true
		ns.Print("Error (Skin.dark): " .. err)
	end
end

function Skin.dark(tex, area, plain, light)
	if type(tex) ~= "table" or type(tex.SetVertexColor) ~= "function" then return nil end
	if not darkened[tex] then
		darkened[tex] = area or true
		lighter[tex] = light or nil
		if not plain and not hooked[tex] then
			hooked[tex] = true
			-- The game colours some of them again (an empty slot, another state): put ours back after it, with the
			-- alpha it gave. Where the theme is off the game's colour is left as it is.
			hooksecurefunc(tex, "SetVertexColor", function(self, r, g, b)
				if painting or not darkened[self] then return end
				if chosen[self] then own[self] = colourOf(r, g, b) end
				if areaOn(darkened[self]) or metal[self] then repaint(self) end
			end)
		end
	end
	repaint(tex)
	return tex
end

-- The art in it is another one now, darker or lighter than the last: with more light in a theme (see `lighter`), or not.
function Skin.light(tex, on)
	on = on or nil
	if lighter[tex] == on then return end
	lighter[tex] = on
	if darkened[tex] then repaint(tex) end
end

function Skin.metal(tex, colour, keep)
	if type(tex) ~= "table" or not darkened[tex] then return end
	if colour or keep then
		metal[tex] = { colour and colour[1], colour and colour[2], colour and colour[3], keep = keep }
	elseif metal[tex] then
		metal[tex] = nil
	else
		return
	end
	repaint(tex)
end

-- Its art is no frame's any more (the border of a common item is now that of a rare one): it is the game's again. A colour
-- the game gave it meanwhile stays.
local function release(tex)
	local r, g, b, a = tex:GetVertexColor()
	if ns.secret(r) or ns.secret(a) then return end
	if tinted[tex] then
		painting = true
		if tex.SetDesaturated then tex:SetDesaturated(false) end
		if mine[tex] and near(mine[tex], r, g, b) then
			local was = own[tex]
			if was then r, g, b = was[1], was[2], was[3] else r, g, b = 1, 1, 1 end
			tex:SetVertexColor(r, g, b, a)
		end
		painting = false
	end
	darkened[tex], tinted[tex], lighter[tex], chosen[tex], own[tex], mine[tex] = nil, nil, nil, nil, nil, nil
end

local LIGHTS = { light = true, glow = "glow" }

function Skin.byArt(tex, area)
	local known = chosen[tex]
	if darkened[tex] and not known then return end -- somebody handed it over by name
	local art = Skin.art(tex)
	if not known then
		if not art then return end
		chosen[tex] = art
		if tex.GetVertexColor then own[tex] = colourOf(tex:GetVertexColor()) end
		-- the modules on the screen colour some of theirs again and again: there the game is followed
		Skin.dark(tex, area, area == "windows", LIGHTS[art])
	elseif not art then
		release(tex)
	elseif art ~= known then
		chosen[tex], lighter[tex] = art, LIGHTS[art]
		repaint(tex)
	elseif tinted[tex] then
		-- Nothing to do unless the game put its own look back: white, or with the art's colour (a button usable again).
		local r, g, b = tex:GetVertexColor()
		if ns.secret(r) or type(r) ~= "number" then return end
		local _, grey = Skin.tint()
		local white = r > 0.99 and g > 0.99 and b > 0.99 and not near(mine[tex], r, g, b)
		local coloured = grey and tex.IsDesaturated and tex:IsDesaturated()
		if white or coloured == false then repaint(tex) end
	end
end

function Skin.darkRegions(frame, area)
	if type(frame) ~= "table" or type(frame.GetRegions) ~= "function" then return end
	local regions = { frame:GetRegions() }
	for i = 1, #regions do
		local r = regions[i]
		if type(r) == "table" and r.GetObjectType and r:GetObjectType() == "Texture" then Skin.dark(r, area) end
	end
end

local ROCK = "Interface\\FrameGeneral\\UI-Background-Rock"
Skin.ROCK = ROCK

-- The corners of that metal are cut, 4 wide and high where the stone begins under it: so are those of the stone, in two steps
-- at its top and two at its foot, which the metal covers. Each piece hangs on the next, so that no line is seen between them.
local STEP = 2.2

function Skin.ground(frame, area)
	local rock = {}
	local function piece()
		local t = frame:CreateTexture(nil, "BACKGROUND")
		t:SetTexture(ROCK, "REPEAT", "REPEAT")
		if t.SetHorizTile then
			t:SetHorizTile(true)
			t:SetVertTile(true)
		end
		t:SetTexelSnappingBias(0)
		t:SetSnapToPixelGrid(false)
		Skin.dark(t, area, true)
		rock[#rock + 1] = t
		return t
	end
	local middle = piece()
	middle:SetPoint("TOPLEFT", frame, "TOPLEFT", -2.5, 2.5 - 2 * STEP)
	middle:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0.5, 2 * STEP - 1.5)
	for _, side in ipairs({ { "BOTTOM", "TOP" }, { "TOP", "BOTTOM" } }) do
		local last = middle
		for _ = 1, 2 do
			local t = piece()
			t:SetHeight(STEP)
			t:SetPoint(side[1] .. "LEFT", last, side[2] .. "LEFT", STEP, 0)
			t:SetPoint(side[1] .. "RIGHT", last, side[2] .. "RIGHT", -STEP, 0)
			last = t
		end
	end
	local edge = frame:CreateTexture(nil, "BORDER")
	edge:SetAtlas("UI-HUD-ActionBar-Frame")
	edge:SetPoint("TOPLEFT", frame, "TOPLEFT", -6, 6) -- as far out as the main bar's own
	edge:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 4, -5)
	Skin.dark(edge, area, true)
	return rock, edge
end

function Skin.refresh()
	for tex in pairs(darkened) do repaint(tex) end
end

-- Unit questions may give hidden ("secret") values in a fight: the callers run these in a pcall and take nil for "leave
-- it as the game drew it".
function Skin.classColor(unit)
	if not UnitIsPlayer(unit) then return nil end
	local class = UnitClassBase and UnitClassBase(unit)
	if class == nil then
		local _
		_, class = UnitClass(unit)
	end
	if class == nil or ns.secret(class) then return nil end
	-- The table first: C_ClassColor makes a new colour with every call, and a target's target asks every frame.
	local c = (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
		or (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(class))
	if not c then return nil end
	return c.r, c.g, c.b
end

function Skin.reactionColor(unit)
	if UnitIsPlayer(unit) then return nil end
	if not UnitPlayerControlled(unit) and UnitIsTapDenied(unit) then return 0.5, 0.5, 0.5 end
	local reaction = UnitReaction(unit, "player")
	if reaction == nil or ns.secret(reaction) then return nil end
	local c = FACTION_BAR_COLORS and FACTION_BAR_COLORS[reaction]
	if not c then return nil end
	return c.r, c.g, c.b
end

-- A piece of the game's that the player does not want to see. Hide() would change what the game reads back from it
-- (PlayerFrame asks its own textures whether they are shown), so it only goes clear, and stays clear when the game
-- sets its alpha again (the rest glow pulses every frame). What the game asked for is kept and given back.
-- The game sets the alpha of some of them along with a colour, not with SetAlpha (the strip behind a target's name, your
-- level, the glow when a fight starts): those calls are followed too.
local faded = setmetatable({}, { __mode = "k" })  -- region -> how much of it is seen (0: hidden); nil: all, the game's
local asked = setmetatable({}, { __mode = "k" })  -- region -> the alpha the game wants
local fadeHooked = setmetatable({}, { __mode = "k" })
local fading = false

local function refade(self, alpha)
	if fading or painting then return end
	if type(alpha) == "number" and not ns.secret(alpha) then asked[self] = alpha end
	if faded[self] then
		fading = true
		pcall(self.SetAlpha, self, faded[self] * (asked[self] or 1))
		fading = false
	end
end

local function recolored(self, _, _, _, alpha)
	refade(self, alpha)
end

function Skin.fade(region, hidden)
	if type(region) ~= "table" or type(region.SetAlpha) ~= "function" then return end
	if region.IsForbidden and region:IsForbidden() then return end
	local share = type(hidden) == "number" and hidden or (hidden and 0 or 1)
	if share >= 1 then share = nil end
	if not share and not faded[region] then return end -- never touched, nothing to give back
	if not fadeHooked[region] then
		fadeHooked[region] = true
		local now = region.GetAlpha and region:GetAlpha()
		asked[region] = (type(now) == "number" and not ns.secret(now)) and now or 1
		if type(hooksecurefunc) == "function" then
			hooksecurefunc(region, "SetAlpha", refade)
			if type(region.SetVertexColor) == "function" then hooksecurefunc(region, "SetVertexColor", recolored) end
			if type(region.SetTextColor) == "function" then hooksecurefunc(region, "SetTextColor", recolored) end
		end
	end
	faded[region] = share
	fading = true
	pcall(region.SetAlpha, region, (share or 1) * (asked[region] or 1))
	fading = false
end

-- ---------------------------------------------------------------------------------------------
-- What a texture is a picture of. The game's windows and modules are put together from the same art: metal frames, tabs,
-- dividers, input boxes, scroll bars. A piece is known by its art, so a window needs no list of its pieces here, and one
-- the game adds later follows the theme too.
--
-- Not on the lists, so never touched: icons, portraits, anything that glows, the red buttons, the bars' fillings, what a
-- quality or a class gives its colour, and parchment with dark writing on it.

-- An atlas by the start (^) or a part of its name, in small letters and without the "_" and "!" of a tiled one.
local NEVER = { "highlight", "glow", "icon", "redbutton", "fill", "mask", "tooltip", "flash", "hover", "mouseover", "%-over$", "burst",
	"flipbook", "%-pip$", "shield", "bossportrait", "exitbutton", "watermark", "checkmark", "shadow", "%-select$",
	"^editmode",                  -- the boxes of Edit Mode: their colour says which one is picked
	"^professions%-slot%-frame",  -- the same border in the colour of a quality for better items
	"^uiframebackground%-" }      -- two corners of a plain ground; the rest of it is only a colour
local FRAME = { "^ui%-frame%-", "^uiframe%-", "nineslice", "^macropopup", "^options_innerframe",
	"^options_horizontaldivider", "^common%-framedivider", "^common%-insideframe", "^common%-sidetab", "^common%-search%-border",
	"^common%-searchbar", "^common%-dropdown", "^common%-button%-tertiary", "^common%-button%-square", "^common%-currencybox",
	"^minimal%-scrollbar", "^minimal_sliderbar", "^auctionhouse%-itemheaderframe", "^auctionhouse%-selltab", "^auctionhouse%-nav",
	"^auctionhouse%-ui%-inputfield", "^battlefieldminimap%-border", "^gm%-tab", "^gm%-btn", "^gm%-bgopen",
	"^ui%-character%-info%-scrollline", "^ui%-character%-info%-gearslot", "^ui%-character%-info%-stattab",
	"^ui%-character%-info%-title", "^ui%-character%-info%-button", "^ui%-castingbar%-frame", "^ui%-castingbar%-background",
	"^ui%-castingbar%-textbox", "^ui%-swingtimerbar%-frame", "^ui%-swingtimerbar%-background", "^legacy%-progressbar%-frame",
	"^legacy%-tree%-frame%-divider", "^questlog%-frame", "^questlog_line", "^professions%-.*frame$", "^professions%-.*divider",
	"^craftingorders%-header%-frame", "^damagemeters%-", "^ui%-damagemeters%-header", "^ui%-questtracker%-.*header", "^bank%-divider",
	"^dressingroom%-sideframe", "^ui%-merchant%-botframe", "^ui%-moneyframe", "^ui%-stables%-.*divider", "^ui%-stables%-.*%-bg$",
	"^groupfinder%-scrollline", "^groupfinder%-eye%-frame", "^groupfinder%-button%-cover", "^bag%-border", "^talents%-inner%-frame", "^talents%-divider",
	"^ui%-lfg%-dividerline", "^transmog%-tabs%-frame", "cornerbracket", "stonedivider", "^chatframe%-button%-", "^adventuresframe" }
local LIGHT = { "^ui%-character%-info%-general", "^ui%-character%-info%-stat%-", "^ui%-character%-info%-honor%-level", "^ui%-background%-rock",
	"^bank%-frame%-background", "^legacy%-tree%-frame%-background", "^legacy%-tree%-frame%-points", "^legacy%-rewards", "^legacy%-progressbar%-bg", "^groupfinder%-stat",
	"^groupfinder%-roles%-background", "^auctionhouse%-background", "^common%-stat%-bar%-bg", "^quickjoin%-button",
	"^ui%-questtrackerbutton", "^professions%-background%-summary", "^collections%-background%-tile",
	"^friends%-frame%-.*bg$" }
-- Older art is a file of its own, under Interface\\. "name|a|b" stands for namea and nameb.
local FILES = {
	frame = { "FrameGeneral\\UI-Background-Rock", "FrameGeneral\\UI-Frame", "FrameGeneral\\_UI-Frame",
		"Common\\Common-Input-Border||-B|-BL|-BR|-L|-M|-R|-T|-TL|-TR", "Common\\MoneyFrame",
		"Common\\ThinBorder-|Left|Right|Top|Bottom|TopLeft|TopRight|BottomLeft|BottomRight", "Common\\UI-GoldBorder||-!Tile|-_Tile",
		"Common\\BlueMenu-|GoldBorder-Horiz|Vert", "DialogFrame\\DialogFrame-|Bot|Corners|Left|Right|Top",
		"DialogFrame\\UI-DialogBox-|Border|Gold-Border|Header|Divider", "ChatFrame\\ChatFrameTab",
		"ChatFrame\\ChatFrameTab-|BGLeft|BGMid|BGRight", "LFGFrame\\UI-LFG-SEPARATOR", "FriendsFrame\\UI-FriendsFrame-OnlineDivider",
		"ChatFrame\\UI-ChatInputBorder||-Left|-Right|-Left2|-Mid2|-Right2", "ChatFrame\\UI-ChatIM-SizeGrabber-|Up|Down",
		"ChatFrame\\chat-tab-arrow||-on", "ClassTrainerFrame\\UI-ClassTrainer-|FilterBorder|HorizontalBar",
		"GuildBankFrame\\|Corners|HorizTile|VertTile|UI-TabNameBorder", "RaidFrame\\UI-RaidFrame-GroupOutline", "RaidFrame\\UI-RaidInfo-Header",
		"RaidFrame\\RaidBorder-|BottomLeft|BottomMiddle|BottomRight|Left|Right|UpperLeft|UpperMiddle|UpperRight",
		"PaperDollInfoFrame\\UI-GearManager-|Border|Title-Background", "PaperDollInfoFrame\\UI-Character-|Skills-BarBorder|ScrollBar",
		"MainMenuBar\\UI-MainMenu-|ScrollDownButton-Up|ScrollDownButton-Down|ScrollDownButton-Disabled|ScrollUpButton-Up|ScrollUpButton-Down|ScrollUpButton-Disabled",
		"CharacterFrame\\Char-Paperdoll-|Horizontal|Vertical|Parts", "TalentFrame\\TalentFrame-|Horizontal|Horizontal2|Vertical|Vertical2|Parts",
		"Calendar\\CalendarFrame_|TopAndBottom|Sides", "FriendsFrame\\WhoFrame-ColumnTabs", "MoneyFrame\\UI-MoneyFrame-Border",
		"TimeManager\\TimerBackground", "TimeManager\\ClockBackground", "Spellbook\\Spellbook-SkillLineTab", "TabardFrame\\TabardFrame|OuterFrame|CustomizationFrame",
		"Buttons\\UI-ScrollBar-|Knob|ScrollDownButton-Up|ScrollDownButton-Down|ScrollDownButton-Disabled|ScrollUpButton-Up|ScrollUpButton-Down|ScrollUpButton-Disabled",
		"AchievementFrame\\UI-Achievement-|MetalBorder-Joint|MetalBorder-Left|MetalBorder-Top|WoodBorder|WoodBorder-Corner|ProgressBar-Border",
		"TutorialFrame\\UI-Tutorial-Frame", "HelpFrame\\CS_HelpTextures_Tile" },
	light = { "FrameGeneral\\UI-Background-Marble", "AchievementFrame\\UI-Achievement-|Header|RecentHeader|ComparisonHeader",
		"ChatFrame\\UI-ChatIcon-|Chat-Up|Chat-Down|Chat-Disabled|Minimize-Up|Minimize-Down|Maximize-Up|Maximize-Down",
		"Common\\BlueMenu-Main", "Calendar\\CalendarBackground", "MerchantFrame\\UI-Merchant-LabelSlots", "MailFrame\\MailItemBorder",
		"Buttons\\UI-SquareButton-|Up|Down|Disabled" },
	glow = { "ChatFrame\\ChatFrameTab-Selected|Left|Mid|Right" },
}

local judged = {} -- atlas -> "frame", "light" or false
local fileArt     -- file id, or path in small letters -> "frame", "light" or "glow"

local function any(name, list)
	for i = 1, #list do
		if name:find(list[i]) then return true end
	end
	return false
end

local function judge(atlas)
	local name = atlas:lower():gsub("^[_!]+", ""):gsub("%-shadowless", "") -- (a button without its shadow is still a button)
	if any(name, NEVER) then return false end
	return any(name, LIGHT) and "light" or any(name, FRAME) and "frame" or false
end

-- The game answers with the number of a file, not with its name: asked for each of ours once.
local function fileList()
	local list = {}
	local probe
	local function take(name, kind)
		local file = "Interface\\" .. name
		list[file:lower()] = kind
		local id = GetFileIDFromPath and GetFileIDFromPath(file)
		if not id then
			probe = probe or CreateFrame("Frame"):CreateTexture()
			probe:SetTexture(file)
			id = probe.GetTextureFileID and probe:GetTextureFileID() or probe:GetTexture()
		end
		if type(id) == "number" and id > 0 then list[id] = kind end
	end
	for kind, names in pairs(FILES) do
		for _, line in ipairs(names) do
			local base, ends = line:match("^([^|]*)|(.*)$")
			if base then
				for ending in (ends .. "|"):gmatch("([^|]*)|") do take(base .. ending, kind) end
			else
				take(line, kind)
			end
		end
	end
	return list
end

local function artOf(tex)
	local atlas = tex.GetAtlas and tex:GetAtlas()
	if ns.secret(atlas) then return nil end
	if type(atlas) == "string" and atlas ~= "" then
		local kind = judged[atlas]
		if kind == nil then
			kind = judge(atlas)
			judged[atlas] = kind
		end
		return kind or nil
	end
	local file = tex.GetTextureFileID and tex:GetTextureFileID() or (tex.GetTexture and tex:GetTexture())
	if file == nil or ns.secret(file) then return nil end
	fileArt = fileArt or fileList()
	if type(file) == "string" then file = file:lower():gsub("/", "\\"):gsub("%.blp$", "") end
	return fileArt[file]
end

function Skin.art(tex)
	local art = artOf(tex)
	-- Frame art that only adds light to what is under it says "this one": the picked category, a new message, the mouse.
	if art and art ~= "glow" then
		local blend = tex.GetBlendMode and tex:GetBlendMode()
		if not ns.secret(blend) and blend == "ADD" then return nil end
	end
	return art
end

-- Other addons that want to know: called when the theme they see is another one, not on every setting.
local listeners = {}
local told

local function tell(fn)
	local ok, err = pcall(fn)
	if not ok then ns.Print("Error (PWui.OnChange): " .. tostring(err)) end
end

-- The theme and where it applies, as one string.
local function look()
	local on, grey, r, g, b = Skin.tint()
	local t = { tostring(on), tostring(grey), r, g, b }
	for _, area in ipairs(ns.AREAS) do t[#t + 1] = tostring(areaOn(area)) end
	return table.concat(t, " ")
end

ns.module("Skin", { apply = function()
	Skin.refresh()
	local now = look()
	if now == told then return end
	told = now
	for i = 1, #listeners do tell(listeners[i]) end
end })

-- An area another addon names: one of ours, or none (then the art follows the theme wherever it is on).
local function known(area)
	for _, a in ipairs(ns.AREAS) do
		if a == area then return a end
	end
	return nil
end

-- For our other addons (and anyone's): their own art can follow the player's theme. area (may be left out) is one of
-- "unit", "bars", "auras", "hud", "windows": the art then follows the player's box for it too.
--   PWui.Window(frame)        a window made from one of the game's frame templates: its border, its background and its
--                             tabs follow the theme. Windows that Esc closes (UISpecialFrames) are found without it
--   PWui.Dark(texture, area)  takes the player's theme with the game's frames, and loses it with them
--   PWui.Tint(area)           on, desaturate, r, g, b: the theme as numbers, for art that cannot be handed over (the
--                             border colour of a backdrop); on is false and the colour white where it does not apply
--   PWui.Color(area, r, g, b) a colour of theirs as the theme has it: r, g, b (unchanged where it does not apply)
--   PWui.OnChange(fn)         fn() whenever the theme changes, and once at login (at once when that is over)
--   PWui.ClassColor(unit)     r, g, b or nil
--   PWui.IsDark()             is a theme on, and how bright
PWui = PWui or {}
PWui.Dark = function(texture, area) return Skin.dark(texture, known(area)) end
PWui.Tint = function(area)
	if not areaOn(known(area) or true) then return false, false, 1, 1, 1 end
	return Skin.tint()
end
PWui.Color = function(area, r, g, b) return Skin.color(r, g, b, known(area)) end
PWui.OnChange = function(fn)
	if type(fn) ~= "function" then return end
	listeners[#listeners + 1] = fn
	if told then tell(fn) end
end
PWui.ClassColor = function(unit)
	local ok, r, g, b = pcall(Skin.classColor, unit)
	if ok then return r, g, b end
end
PWui.IsDark = function()
	local db = ns.db
	return db ~= nil and db.theme ~= "off", db and db.brightness or 1
end
