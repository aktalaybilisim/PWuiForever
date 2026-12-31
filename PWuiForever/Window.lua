local ADDON, ns = ...

-- The settings window, built like those of our other addons: the game's portrait frame with the logo, its tabs on top of
-- one inset, gold headings, boxes in two columns, numbers to type or to change with "-" and "+", tiles with a picture for
-- what is a look.
--   Theme     the theme, how bright it is, where it applies
--   Skins     ready looks, the buttons' frame, the ends of the main bar
--   Bars      one action bar, or all of them at once (ns.BAR_OPTIONS), and what holds for every bar
--   Frames    one unit frame, or all of them at once (ns.FRAME_OPTIONS), in six parts (ns.FRAME_PARTS)
--   Minimap   its shape, the box of its icons (ns.MAP_OPTIONS), our own button there
--   General   buffs, experience, windows, language
-- The lines are data: ns.SETTINGS and the lists of options in Data.lua; what stands where is worked out here (flow).
-- The options of a bar and of a frame show in Edit Mode too, when it is clicked there. Built on first use.
local Window = {}
ns.Window = Window
local Skin = ns.Skin

local W, H = 610, 540
local PAGE_W = W - 2 * 12 - 2 * 10 -- inside the inset, with 10 px left free around it
local SECOND = 284                 -- where the second column begins
local ROW, HEAD, GAP = 26, 18, 10  -- a line, a heading, what is free over a heading
local TILE_W, TILE_H, TILE_GAP = 108, 58, 6
local GOLD, WHITE, GREY = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.62, 0.62, 0.62 }

local win
local pages = {}            -- name -> its page: a frame with `lines`
local page = "theme"
local bar = "all"           -- the action bar on the Bars page, or "all"
local selected = "player"   -- the unit frame on the Frames page, or "all"
local part = "look"         -- the part of its settings that is shown there

local function L(pair)
	return ns.T(ns.L(pair[1], pair[2]))
end

local function text(parent, object, color, justify, width)
	local f = parent:CreateFontString(nil, "OVERLAY", object)
	if color then f:SetTextColor(color[1], color[2], color[3]) end
	f:SetJustifyH(justify or "LEFT")
	if width then f:SetWidth(width) end
	return f
end

local function oneLine(f)
	if f.SetWordWrap then f:SetWordWrap(false) end
	return f
end

local function tooltip(widget, title, ...)
	local lines = { ... }
	widget:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(title, 1, 0.82, 0)
		for _, s in ipairs(lines) do GameTooltip:AddLine(s, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function button(parent, w, label, onClick)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w, 22)
	b:SetText(label)
	b:SetScript("OnClick", onClick)
	return b
end

local function at(widget, parent, x, y)
	widget:ClearAllPoints()
	widget:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
end

-- ---------------------------------------------------------------------------------------------
-- Pictures on the tiles: the game's own art, as the choice would look. Each may return a function that is called again
-- when a setting changed.

local ICONS = { "Interface\\Icons\\INV_Sword_04", "Interface\\Icons\\Spell_Fire_FlameBolt", "Interface\\Icons\\Spell_Holy_HolyBolt" }
local MASK = "UI-HUD-ActionBar-IconFrame-Mask"
local FOREVER = { atlas = "UI-HUD-ActionBar-IconFrame", size = 46 / 45, x = 0, y = 0 }

-- A small action button in one of the frames of ns.ActionBars.styles; returns the frame's texture.
local function slot(tile, x, size, icon, name)
	local style = ns.ActionBars.styles[name] or FOREVER
	local picture = tile:CreateTexture(nil, "ARTWORK")
	picture:SetTexture(icon)
	picture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	picture:SetSize(size, size)
	picture:SetPoint("CENTER", tile, "TOP", x, -22)
	if not style.square and Skin.atlas(MASK) and tile.CreateMaskTexture then
		local mask = tile:CreateMaskTexture()
		mask:SetAtlas(MASK)
		mask:SetAllPoints(picture)
		picture:AddMaskTexture(mask)
	end
	if style.clear then return nil end
	local edge = tile:CreateTexture(nil, "OVERLAY")
	if style.atlas then edge:SetAtlas(style.atlas) else edge:SetTexture(style.file) end
	edge:SetSize(size * style.size, size * style.size)
	edge:SetPoint("CENTER", picture, "CENTER", style.x * size, style.y * size)
	return edge
end

local PICTURES = {}

-- A ready look: three buttons in its frame and its theme.
function PICTURES.look(tile, value)
	local _, grey, r, g, b = Skin.tint(value.set)
	for i = 1, 3 do
		local edge = slot(tile, (i - 2) * 30, 24, ICONS[i], value.set.buttonFrame)
		if edge then
			edge:SetDesaturated(grey)
			edge:SetVertexColor(r, g, b)
		end
	end
end

function PICTURES.button(tile, value)
	Skin.dark(slot(tile, 0, 28, ICONS[1], value[1]), "bars", true)
end

-- A small map in one of the frames for a square minimap.
function PICTURES.map(tile, value)
	local t = tile:CreateTexture(nil, "ARTWORK")
	t:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
	t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	t:SetSize(30, 30)
	t:SetPoint("CENTER", tile, "TOP", 0, -23)
	local border = ns.Minimap.border(tile, t)
	local function again() border.dress(ns.Minimap.frameOf(value[1]), 0.4) end
	again()
	return again
end

function PICTURES.cap(tile, value)
	local art = value.art
	if not art then
		local horde = UnitFactionGroup and UnitFactionGroup("player") == "Horde"
		art = horde and "ui-hud-actionbar-wyvern-left" or "ui-hud-actionbar-gryphon-left"
	end
	local t = tile:CreateTexture(nil, "ARTWORK")
	t:SetAtlas(art)
	t:SetSize(65, 38) -- of 240 x 140
	t:SetPoint("TOP", tile, "TOP", 0, -4)
	Skin.dark(t, "bars", true)
end

-- Your unit frame as an elite's, small: its pieces where the game has them in a frame of 232 x 100.
function PICTURES.elite(tile, value)
	local k = 0.4
	local function piece(layer, level, atlas, x, y, w, h)
		local t = tile:CreateTexture(nil, layer, nil, level)
		if atlas then t:SetAtlas(atlas) end
		t:SetSize(w * k, h * k)
		t:SetPoint("TOPLEFT", tile, "TOP", (x - 108) * k, y * k - 2)
		return t
	end
	local face = piece("BORDER", 1, nil, 24, -19, 60, 60)
	if SetPortraitTexture then pcall(SetPortraitTexture, face, "player") end
	piece("BORDER", 2, "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health", 85, -40, 124, 20)
	piece("BORDER", 2, "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana", 85, -61, 124, 10)
	local frame = piece("ARTWORK", 1, "UI-HUD-UnitFrame-Player-PortraitOn", 17, -14.5, 198, 71)
	Skin.dark(frame, "unit", true)
	local kind = ns.UnitFrames.ornaments[value[1]]
	if not kind then return nil end
	local info = C_Texture.GetAtlasInfo(kind[1])
	local dragon = piece("ARTWORK", 2, nil, -kind[2] - 1, kind[3] - 1, info and info.width or 100, info and info.height or 100)
	dragon:SetTexCoord(1, 0, 0, 1)
	dragon:SetAtlas(kind[1])
	Skin.dark(dragon, "unit", true, true)
	return function()
		local keep = not ns.db.frames.player.eliteDark or nil
		Skin.metal(frame, kind[4], keep)
		Skin.metal(dragon, nil, keep)
	end
end

-- Your unit frame in one of the shapes of its portrait, small, made of the pieces it has on the screen.
function PICTURES.shape(tile, value)
	if value[1] == "game" then return PICTURES.elite(tile, value) end
	if not ns.Portrait then return nil end
	local k, x, y = 0.4, 122, 5
	local HB = ns.HealthBar
	local small, look = ns.Portrait.new(tile, tile, "BORDER", 1, { k = k, x = x, y = y }), HB.look(value[1])
	if ns.BOXED[value[1]] and not look then return nil end
	local function metal(t) Skin.dark(t, "unit", true) end
	for _, t in ipairs(small.metal) do metal(t) end
	small.forge = function()
		for _, t in ipairs(small.metal) do Skin.metal(t, t.dark) end
	end
	local put = HB.putter(tile, x, y, k, "TOP")
	local laid = HB.measure({ shape = value[1], between = "none", manaTall = 1 })
	if look then HB.box(tile, tile, put, metal, { k = k, layer = "BORDER", level = 1 }).lay(laid) end
	for _, bar in ipairs({ { "Health", { 85, 40, 124, 20 } }, { "Mana", { 85, 61, 124, 10 } } }) do
		local t, which = tile:CreateTexture(nil, "BORDER", nil, 2), bar[1]:lower()
		t:SetAtlas("UI-HUD-UnitFrame-Player-PortraitOn-Bar-" .. bar[1])
		if look then
			local mask = tile:CreateMaskTexture()
			mask:SetAtlas(HB.SHAPE, false, nil, nil, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			put(mask, unpack(laid[which .. "Cut"], 1, 4))
			t:AddMaskTexture(mask)
			HB.edge(tile, which, put, { t })(laid)
		end
		put(t, unpack(look and laid[which] or bar[2], 1, 4))
	end
	small.lay(ns.Portrait.measure("player", value[1], 1, 0, 0), "UI-HUD-UnitFrame-Player-PortraitOn", "UI-HUD-UnitFrame-Player-PortraitOn")
	if SetPortraitTexture then pcall(SetPortraitTexture, small.face, "player", true) end
end

-- ---------------------------------------------------------------------------------------------
-- The lines. Each is a table with
--   wide      it takes a whole row (and is `high`), else one of the two columns
--   place(x, y), show(on), refresh(db)
-- made from a row of Data.lua: `get` and `set` its value, `needs` whether it is usable now.

local function value(row)
	if row.get then return row.get() end
	return ns.get(row.key)
end

local function change(row, v)
	if row.set then row.set(v) else ns.set(row.key, v) end
	Window.refresh()
end

local function usable(row, db)
	return not row.needs or (row.needs(db) and true or false)
end

local function check(p, row)
	local line, word = {}, L(row.text)
	local cb = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
	cb:SetSize(24, 24)
	local label = oneLine(text(cb, "GameFontHighlight", nil, "LEFT"))
	label:SetPoint("LEFT", cb, "RIGHT", 2, 1)
	label:SetText(word)
	if cb.SetHitRectInsets then -- a click on the words counts too
		local w = label.GetStringWidth and label:GetStringWidth()
		cb:SetHitRectInsets(0, -((type(w) == "number" and math.min(w, SECOND - 36) or 160) + 6), 0, 0)
	end
	cb:SetScript("OnClick", function(self) change(row, self:GetChecked() and true or false) end)
	tooltip(cb, word, row.tip and L(row.tip))
	function line.place(x, y) at(cb, p, x, y) end
	function line.show(on) cb:SetShown(on) end
	function line.refresh(db)
		local on = usable(row, db)
		local c = on and WHITE or GREY
		cb:SetChecked(value(row) and true or false)
		cb:SetEnabled(on)
		label:SetTextColor(c[1], c[2], c[3])
	end
	return line
end

-- The box a number is being typed into. What was typed is taken before another frame or bar is picked: it is meant for the one
-- picked now, and a click in the game's drop-down menu does not end the typing.
local typing
local function typed()
	if typing then typing:ClearFocus() end
	typing = nil
end

-- A number: "-", the value, "+". With Shift ten steps at once.
local function stepper(p, row)
	local line, word = {}, L(row.text)
	local label = oneLine(text(p, "GameFontHighlight", nil, "LEFT", 166))
	label:SetText(word)
	local function put(v)
		change(row, math.max(row.min, math.min(row.max, math.floor(v * 100 + 0.5) / 100))) -- no 0.30000000000000004 in the saved settings
	end
	-- The value: the game's own input box. Enter, or a click into another box, takes what was typed; Esc does not.
	local number = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
	number:SetSize(44, 20)
	number:SetAutoFocus(false)
	number:SetFontObject("GameFontHighlight")
	number:SetJustifyH("CENTER")
	number:SetMaxLetters(6)
	local dropped = false
	number:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	number:SetScript("OnEscapePressed", function(self)
		dropped = true
		self:ClearFocus()
	end)
	number:HookScript("OnEditFocusGained", function(self) typing = self end)
	number:HookScript("OnEditFocusLost", function(self)
		typing = nil
		local new = not dropped and tonumber(((self:GetText() or ""):gsub(",", "."):match("%-?%d+%.?%d*")))
		dropped = false
		if new and usable(row, ns.db) then put(row.percent and new / 100 or math.floor(new + 0.5)) end
		Window.refresh()
	end)
	local function step(way)
		if number:HasFocus() then number:ClearFocus() end -- what was typed first
		local v = value(row)
		v = type(v) == "number" and v or row.min
		v = v + way * row.step * (IsShiftKeyDown() and 10 or 1)
		put(math.floor(v / row.step + 0.5) * row.step)
	end
	local less = button(p, 26, "-", function() step(-1) end)
	local more = button(p, 26, "+", function() step(1) end)
	local tip = L({ "Sayıya tıklayıp yazabilirsin, Enter ile geçerli olur. - ve + ile Shift: on adım birden.",
		"Click the number to type one, Enter takes it. Shift with - and +: ten steps at once." })
	for _, b in ipairs({ less, number, more }) do
		if row.tip then tooltip(b, word, L(row.tip), tip) else tooltip(b, word, tip) end
	end
	function line.place(x, y)
		at(label, p, x + 4, y - 6)
		at(less, p, x + 172, y - 1)
		at(number, p, x + 205, y - 2)
		at(more, p, x + 252, y - 1)
	end
	function line.show(on)
		for _, w in ipairs({ label, less, number, more }) do w:SetShown(on) end
	end
	function line.refresh(db)
		local on, v = usable(row, db), value(row)
		v = type(v) == "number" and v or row.min
		local c = on and WHITE or GREY
		if not number:HasFocus() then
			number:SetText(row.percent and string.format("%d%%", math.floor(v * 100 + 0.5)) or string.format("%d", math.floor(v + 0.5)))
			number:SetCursorPosition(0)
		end
		number:SetTextColor(c[1], c[2], c[3])
		number:SetEnabled(on)
		label:SetTextColor(c[1], c[2], c[3])
		less:SetEnabled(on and v > row.min + 0.001)
		more:SetEnabled(on and v < row.max - 0.001)
	end
	return line
end

-- One of a few values: buttons side by side, the one in use lit.
local function buttons(p, row)
	local line, list = { wide = true, high = ROW + 2 }, {}
	local w = math.floor((PAGE_W - (#row.values - 1) * 4) / #row.values)
	for i, v in ipairs(row.values) do
		local b = button(p, w, L(v[2]), function() change(row, v[1]) end)
		tooltip(b, L(v[2]), v.tip and L(v.tip))
		list[i] = b
	end
	function line.place(x, y)
		for i, b in ipairs(list) do at(b, p, x + (i - 1) * (w + 4), y - 2) end
	end
	function line.show(on)
		for _, b in ipairs(list) do b:SetShown(on) end
	end
	function line.refresh(db)
		local now, free = value(row), usable(row, db)
		for i, b in ipairs(list) do
			b.on = row.values[i][1] == now
			if b.on then b:LockHighlight() else b:UnlockHighlight() end
			if row.offers or row.needs then b:SetEnabled(free and (not row.offers or row.offers(row.values[i][1]))) end
		end
	end
	return line
end

-- One of a few looks: tiles with a picture of it, the one in use in gold.
local TOOLTIP = { bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } }
local ACROSS = math.floor((PAGE_W + TILE_GAP) / (TILE_W + TILE_GAP))

local function tiles(p, row)
	-- one more than there is room for: a little narrower, all in one line
	local across = #row.values == ACROSS + 1 and #row.values or ACROSS
	local wide = math.min(TILE_W, math.floor((PAGE_W + TILE_GAP) / across) - TILE_GAP)
	local rows = math.ceil(#row.values / across)
	local line, list = { wide = true, high = rows * (TILE_H + TILE_GAP) }, {}
	for i, v in ipairs(row.values) do
		local b = CreateFrame("Button", nil, p, "BackdropTemplate")
		b:SetSize(wide, TILE_H)
		b:SetBackdrop(TOOLTIP)
		local light = b:CreateTexture(nil, "HIGHLIGHT")
		light:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
		light:SetBlendMode("ADD")
		light:SetAllPoints(b)
		light:SetAlpha(0.5)
		local word = oneLine(text(b, "GameFontHighlightSmall", nil, "CENTER", wide - 6))
		word:SetPoint("BOTTOM", b, "BOTTOM", 0, 5)
		word:SetText(L(v[2]))
		b:SetScript("OnClick", function() change(row, v[1]) end)
		tooltip(b, L(v[2]), v.tip and L(v.tip))
		-- a picture that this client cannot draw costs the tile nothing but the picture
		local ok, again = pcall(PICTURES[row.picture], b, v)
		list[i] = { b = b, word = word, again = ok and again or nil }
	end
	function line.place(x, y)
		for i, t in ipairs(list) do
			at(t.b, p, x + (i - 1) % across * (wide + TILE_GAP), y - math.floor((i - 1) / across) * (TILE_H + TILE_GAP))
		end
	end
	function line.show(on)
		for _, t in ipairs(list) do t.b:SetShown(on) end
	end
	function line.refresh(db)
		local now, free = value(row), usable(row, db)
		for i, t in ipairs(list) do
			t.b:SetEnabled(free)
			t.b:SetAlpha(free and 1 or 0.5)
			if t.again then t.again() end
			t.b.on = row.values[i][1] == now
			if t.b.on then
				t.b:SetBackdropBorderColor(1, 0.82, 0, 1)
				t.b:SetBackdropColor(0.43, 0.34, 0.18, 1)
				t.word:SetTextColor(1, 0.91, 0.66)
			else
				local r, g, b = Skin.color(0.55, 0.45, 0.30, "windows")
				t.b:SetBackdropBorderColor(r, g, b, 1)
				t.b:SetBackdropColor(0.18, 0.145, 0.10, 1)
				t.word:SetTextColor(0.80, 0.75, 0.65)
			end
		end
	end
	return line
end

-- A colour: the game's own swatch, and the game's colour picker on a click.
local function colour(p, row)
	local line = {}
	local s = CreateFrame("Button", nil, p)
	s:SetSize(18, 18)
	local t = s:CreateTexture(nil, "ARTWORK")
	t:SetTexture("Interface\\ChatFrame\\ChatFrameColorSwatch")
	t:SetAllPoints()
	local label = oneLine(text(s, "GameFontHighlight", nil, "LEFT"))
	label:SetPoint("LEFT", s, "RIGHT", 5, 0)
	label:SetText(L(row.text))
	s:SetScript("OnClick", function()
		local c = ns.db.color
		local r, g, b = c.r, c.g, c.b
		if not (ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow) then return end
		local due = false -- (dragged through the colours it tells of every step: a few in a second are enough)
		ColorPickerFrame:SetupColorPickerAndShow({
			r = r, g = g, b = b, hasOpacity = false,
			swatchFunc = function()
				if due then return end
				due = true
				C_Timer.After(0.05, function()
					if not due then return end
					due = false
					local nr, ng, nb = ColorPickerFrame:GetColorRGB()
					ns.setColor(nr, ng, nb)
					Window.refresh()
				end)
			end,
			cancelFunc = function()
				due = false
				ns.setColor(r, g, b)
				Window.refresh()
			end,
		})
	end)
	tooltip(s, L(row.text), row.tip and L(row.tip))
	function line.place(x, y) at(s, p, x + 4, y - 3) end
	function line.show(on) s:SetShown(on) end
	function line.refresh(db)
		local on = usable(row, db)
		local c = on and WHITE or GREY
		t:SetVertexColor(db.color.r, db.color.g, db.color.b)
		label:SetTextColor(c[1], c[2], c[3])
		s:SetEnabled(on)
		s:SetAlpha(on and 1 or 0.5)
	end
	return line
end

-- A button that does something; with `name` it says what it is at now.
local function press(p, row)
	local line = {}
	local b = button(p, 270, row.text and L(row.text) or "", function()
		row.click()
		Window.refresh()
	end)
	tooltip(b, row.title or L(row.text), row.tip and L(row.tip))
	function line.place(x, y) at(b, p, x, y - 1) end
	function line.show(on) b:SetShown(on) end
	function line.refresh(db)
		if row.name then b:SetText(row.name()) end
		b:SetEnabled(usable(row, db))
	end
	return line
end

local function heading(p, row)
	local line = { wide = true, head = true, high = HEAD }
	local f = text(p, "GameFontNormal", GOLD)
	f:SetText(L(row.head))
	function line.place(x, y) at(f, p, x + 4, y - 2) end
	function line.show(on) f:SetShown(on) end
	return line
end

local function hint(p, row)
	local line = { wide = true, high = row.high }
	local f = text(p, "GameFontHighlightSmall", GREY, "LEFT", PAGE_W - 8)
	f:SetText(L(row.hint))
	function line.place(x, y) at(f, p, x + 4, y - 2) end
	function line.show(on) f:SetShown(on) end
	function line.say(pair) f:SetText(L(pair)) end
	return line
end

local MAKE = { check = check, slider = stepper, color = colour, button = press }

local function add(p, row)
	local make = row.head and heading or row.hint and hint or row.kind == "choice" and (row.picture and tiles or buttons) or MAKE[row.kind]
	local line = make(p, row)
	line.on = row.on
	p.lines[#p.lines + 1] = line
	return line
end

-- Gives the lines of a page their places, from top to bottom: boxes and numbers in two columns, the rest across both. A
-- line that is not for what is picked now is not there, and neither is a heading with nothing under it.
local function flow(p)
	local lines, y, column = p.lines, p.top or 0, 0
	local function wanted(line) return not line.on or line.on() and true or false end
	for i, line in ipairs(lines) do
		local here = wanted(line)
		if line.head then
			here = false
			for j = i + 1, #lines do
				if lines[j].head then break end
				here = here or wanted(lines[j])
			end
			here = here and wanted(line)
		end
		line.here = here
		line.show(here)
		if here and line.wide then
			if column == 1 then y, column = y - ROW, 0 end
			if line.head and y < 0 then y = y - GAP end
			line.place(0, y)
			y = y - line.high
		elseif here then
			line.place(column * SECOND, y)
			if column == 1 then y = y - ROW end
			column = 1 - column
		end
	end
	p.low = column == 1 and y - ROW or y
end

-- ---------------------------------------------------------------------------------------------
-- The pages

-- Which one: the game's drop-down menu beside the heading, else a button that steps through them.
local function which(p, head, list, get, set)
	local f = text(p, "GameFontNormal", GOLD)
	f:SetPoint("TOPLEFT", p, "TOPLEFT", 4, -6)
	f:SetText(head)
	local ok, pick = pcall(CreateFrame, "DropdownButton", nil, p, "WowStyle1DropdownTemplate")
	if ok and pick and pick.SetupMenu then
		pick:SetSize(200, 25)
		pick:SetupMenu(function(_, root)
			for _, e in ipairs(list) do
				root:CreateRadio(e[2], function(key) return get() == key end, function(key) set(key) end, e[1])
			end
		end)
		p.pick = function() if pick.GenerateMenu then pick:GenerateMenu() end end -- it shows the name of the one picked
	else
		pick = button(p, 200, "", function()
			for i, e in ipairs(list) do
				if e[1] == get() then
					set(list[i % #list + 1][1])
					return
				end
			end
		end)
		p.pick = function()
			for _, e in ipairs(list) do
				if e[1] == get() then pick:SetText(e[2]) end
			end
		end
	end
	at(pick, p, 116, 0)
	p.top = -30
end

local function copy(src)
	local row = {}
	for k, v in pairs(src) do row[k] = v end
	if row.values then row.values = Skin.usable(row.values) end -- only what this client has the art for
	return row
end

-- The lines of ns.SETTINGS that belong to a page.
local function settings(p, name)
	local here
	for _, src in ipairs(ns.SETTINGS) do
		if src.head then here = src.page or here end
		if here == name then add(p, copy(src)) end
	end
end

local BUILD = {}

function BUILD.theme(p) settings(p, "theme") end
function BUILD.skins(p) settings(p, "skins") end

function BUILD.bars(p)
	local list = { { "all", L({ "Bütün barlar", "All bars" }) } }
	for _, b in ipairs(ns.BARS) do list[#list + 1] = { b.key, L(b.text) } end
	which(p, L({ "Hangi bar", "Which bar" }), list, function() return bar end, Window.pickBar)
	add(p, { high = 32, hint = {
		"'Bütün barlar' seçiliyken değişiklik her bara gider; bir bar seçersen yalnızca ona. Düzenleme Modu'nda bara tıklayınca da çıkar.",
		"With 'All bars' picked a change goes to every bar; with one bar picked only to that one. They show in Edit Mode too, under the bar you click." } })
	for _, o in ipairs(ns.BAR_OPTIONS) do
		local row = copy(o)
		row.get = function() return ns.barGet(bar, o.name) end
		row.set = function(v) ns.barSet(bar, o.name, v) end
		if o.needs then
			row.needs = function(db)
				if bar ~= "all" then return o.needs(db.bars[bar]) end
				for _, cfg in pairs(db.bars) do
					if o.needs(cfg) then return true end -- at least one bar has it
				end
				return false
			end
		end
		add(p, row)
	end
	settings(p, "bars")
end

local NOTES = {
	all = { "Değişiklik bu ayarı olan bütün çerçevelere gider. Boyut için yukarıdan çerçeveyi seç.",
		"A change goes to every frame that has the setting. For its size pick the frame above." },
	one = { "Yerini Esc > Düzenleme Modu'nda sürükle. Bu ayarlar orada, çerçeveye tıklayınca da çıkar.",
		"Drag it to its place in Esc > Edit Mode. These settings show there too, when you click the frame." },
}
local function noteOf(key)
	return key == "all" and NOTES.all or NOTES.one
end

-- Has the picked frame this setting?
local function offered(o)
	if selected == "all" then return o.all == true end
	return o.on[selected] == true
end

local function partOffered(name)
	for _, o in ipairs(ns.FRAME_OPTIONS) do
		if ns.partOf(o) == name and offered(o) then return true end
	end
	return false
end

function BUILD.frames(p)
	local list = { { "all", L({ "Bütün çerçeveler", "All frames" }) } }
	for _, key in ipairs(ns.FRAMES) do list[#list + 1] = { key, L(ns.FRAME_NAMES[key]) } end
	which(p, L({ "Hangi çerçeve", "Which frame" }), list, function() return selected end, Window.pick)
	p.note = add(p, { high = 20, hint = noteOf(selected) })
	add(p, { kind = "choice", values = ns.FRAME_PARTS, offers = partOffered, get = function() return part end, set = Window.part })
	for _, o in ipairs(ns.FRAME_OPTIONS) do
		local row = copy(o)
		row.on = function() return ns.partOf(o) == part and offered(o) end
		if o.kind == "choice" then add(p, { head = o.text, on = row.on }) end
		row.get = function() return ns.frameGet(selected, o.name) end
		row.set = function(v) ns.frameSet(selected, o.name, v) end
		if o.needs then
			row.needs = function(db)
				if selected ~= "all" then return o.needs(db.frames[selected]) end
				for key in pairs(o.on) do
					if o.needs(db.frames[key]) then return true end -- at least one frame has a use for it
				end
				return false
			end
		end
		add(p, row)
	end
end

function BUILD.minimap(p)
	settings(p, "minimap")
	for _, o in ipairs(ns.MAP_OPTIONS) do
		local row = copy(o)
		row.key = o.name
		row.needs = function(db) return db.mapBox and (not o.needs or o.needs(db)) end
		add(p, row)
	end
	add(p, { kind = "button", text = { "Kutuyu yerine koy", "Put the box back" },
		tip = { "Kutu yine minimap'teki çantanın yanında durur. Düzenleme Modu'nda sürükleyerek taşınır.",
			"The box hangs beside the bag at the minimap again. It is moved by dragging it in Edit Mode." },
		needs = function(db) return db.mapBox and next(db.mapBoxPlaces) ~= nil end, click = function() ns.Minimap.home() end })
	add(p, { head = { "PWui Forever'ın düğmesi", "PWui Forever's button" } })
	add(p, { key = "minimap", kind = "check", text = { "Minimap düğmesini göster", "Show the minimap button" },
		tip = { "Tıkla: bu pencere. Sürükle: yerini değiştir (simge kutusunda değilken). Shift + sol tık: gizle.",
			"Click it: this window. Drag: move it (while it is not in the box of the icons). Shift + left click: hide it." },
		set = function(v) ns.MinimapButton.show(v) end })
end

function BUILD.general(p)
	settings(p, "general")
	-- (the last heading there is "Windows")
	add(p, { kind = "button", text = { "Pencereleri yerine koy", "Put the windows back" },
		tip = { "Sürüklediğin bütün pencereler oyunun koyduğu yere döner.", "Every window you dragged goes back to where the game puts it." },
		needs = function(db) return next(db.windows) ~= nil end, click = function() ns.Windows.putBack() end })
	add(p, { head = { "Dil / Language", "Dil / Language" } })
	add(p, { kind = "button", title = "Dil / Language",
		tip = { "Arayüz yeniden yüklenince uygulanır. Tıkla: değiştir.", "Applies after the interface is loaded again. Click: change." },
		name = function() return (ns.db.lang or ns.lang) == "tr" and "Türkçe" or "English" end,
		click = function()
			ns.db.lang = (ns.db.lang or ns.lang) == "tr" and "en" or "tr"
			if ns.db.lang ~= ns.lang then ns.askReload() end
		end })
	local commands = text(p, "GameFontHighlightSmall", GREY, "LEFT", PAGE_W - 8)
	commands:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 4, 2)
	commands:SetText(L({ "/pwui dark: temayı aç ya da kapat.  /pwui reset: bütün ayarlar ilk haline döner.  /pwui help: bütün komutlar.",
		"/pwui dark: the theme on or off.  /pwui reset: all settings back to how they started.  /pwui help: all commands." }))
end

-- ---------------------------------------------------------------------------------------------
-- The window

-- The tabs: the game's own on top of the inset, else plain buttons in their place. Returns the function that turns to one.
local function makeTabs(inset, top, list)
	local ids = {}
	local ok = TabSystemMixin and TabSystemOwnerMixin and Mixin and pcall(function()
		local tabs = CreateFrame("Frame", nil, inset, "TabSystemTemplate")
		tabs.tabTemplate = "TabSystemTopButtonTemplate"
		tabs.maxTabWidth = math.floor((W - 24 - 18 - 8) / #list) - 1
		tabs.minTabWidth = math.min(96, tabs.maxTabWidth)
		TabSystemMixin.OnLoad(tabs)
		tabs:SetPoint("BOTTOMLEFT", inset, "TOPLEFT", 18, 0)
		inset.TabSystem = tabs
		Mixin(inset, TabSystemOwnerMixin)
		TabSystemOwnerMixin.OnLoad(inset)
		inset:SetTabSystem(tabs)
		for i, p in ipairs(list) do ids[i] = inset:AddNamedTab(p.title, p) end
	end)
	if ok then return function(i) inset:SetTab(ids[i]) end end

	if inset.TabSystem then inset.TabSystem:Hide() end
	inset.TabSystem = nil
	local plain = {}
	local function turn(to)
		for i, p in ipairs(list) do
			p:SetShown(i == to)
			plain[i]:SetAlpha(i == to and 1 or 0.65)
		end
	end
	for i, p in ipairs(list) do
		plain[i] = button(top, 110, p.title, function() turn(i) end)
		plain[i]:SetPoint("BOTTOMLEFT", inset, "TOPLEFT", 8 + (i - 1) * 113, 3)
	end
	return turn
end

local function highest(f, best)
	best = math.max(best or 0, f:GetFrameLevel())
	if f.GetChildren then
		for _, child in ipairs({ f:GetChildren() }) do best = highest(child, best) end
	end
	return best
end

local function build()
	win = CreateFrame("Frame", "PWuiForeverWindow", UIParent)
	win:SetSize(W, H)
	win:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
	win:SetFrameStrata("DIALOG")
	win:SetToplevel(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win:SetClampedToScreen(true)
	win:Hide()

	-- the game's portrait frame (else a plain dark panel with the title on top)
	local title = "PWui Forever v" .. ns.VERSION
	local ok, content = pcall(CreateFrame, "Frame", nil, win, "PortraitFrameTemplateNoCloseButton")
	local portrait = ok and content and true or false
	if portrait then
		content:SetAllPoints(win)
		if content.SetTitle then content:SetTitle(title) end
		if content.SetPortraitToAsset then pcall(content.SetPortraitToAsset, content, ns.LOGO) end
	else
		content = CreateFrame("Frame", nil, win)
		content:SetAllPoints(win)
		local ground = content:CreateTexture(nil, "BACKGROUND")
		ground:SetAllPoints(content)
		ground:SetColorTexture(0.08, 0.07, 0.06, 0.97)
		local name = text(content, "GameFontNormalLarge", GOLD, "CENTER")
		name:SetPoint("TOP", content, "TOP", 0, -10)
		name:SetText(title)
	end
	-- dragged by its title bar
	local drag = CreateFrame("Frame", nil, win)
	drag:SetPoint("TOPLEFT", win, "TOPLEFT", 60, 0)
	drag:SetPoint("TOPRIGHT", win, "TOPRIGHT", -30, 0)
	drag:SetHeight(28)
	drag:SetFrameLevel(content:GetFrameLevel() + 5)
	drag:EnableMouse(true)
	drag:RegisterForDrag("LeftButton")
	drag:SetScript("OnDragStart", function() win:StartMoving() end)
	drag:SetScript("OnDragStop", function()
		win:StopMovingOrSizing()
		if win.SetUserPlaced then win:SetUserPlaced(false) end
	end)
	-- the close button, over the frame's border pieces (the portrait frame draws its title bar on high levels)
	local top = CreateFrame("Frame", nil, win)
	top:SetAllPoints(win)
	local close = CreateFrame("Button", nil, top, "UIPanelCloseButton")
	close:ClearAllPoints()
	if portrait then
		close:SetSize(19, 19)
		close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -4, -1)
	else
		close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -5, -5)
	end
	close:SetScript("OnClick", function() win:Hide() end)

	-- Where everything is moved and sized: the game's own Edit Mode, one click away on every page.
	if type(EditModeManagerFrame) == "table" then
		local edit = button(top, 150, L({ "Düzenleme Modu", "Edit Mode" }))
		edit:SetPoint("TOPRIGHT", win, "TOPRIGHT", -14, -29)
		ns.EditMode.opens(edit, function() win:Hide() end)
	end

	local okInset, inset = pcall(CreateFrame, "Frame", nil, content, "InsetFrameTemplate")
	if not (okInset and inset) then
		inset = CreateFrame("Frame", nil, content)
		local ground = inset:CreateTexture(nil, "BACKGROUND")
		ground:SetAllPoints(inset)
		ground:SetColorTexture(0, 0, 0, 0.5)
	end
	inset:SetPoint("TOPLEFT", content, "TOPLEFT", 12, -86)
	inset:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -12, 14)

	local list = {}
	for i, def in ipairs(ns.PAGES) do
		local name = def[1]
		local p = CreateFrame("Frame", nil, inset)
		p:SetPoint("TOPLEFT", inset, "TOPLEFT", 10, -10)
		p:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -10, 10)
		p:Hide()
		p.title, p.lines, p.index = L(def[2]), {}, i
		BUILD[name](p)
		flow(p)
		if p.pick then p.pick() end
		p:SetScript("OnShow", function()
			page = name
			Window.refresh()
		end)
		pages[name], list[i] = p, p
	end
	win.turn = makeTabs(inset, top, list)

	win:SetScript("OnShow", function()
		local level = highest(content) + 5
		top:SetFrameLevel(level)
		close:SetFrameLevel(level + 2)
		Window.refresh()
	end)
	table.insert(UISpecialFrames, "PWuiForeverWindow")
	-- Our own window follows the theme like the game's. Its inset and tabs are one frame deeper than the game has them.
	if portrait then content.Inset, content.TabSystem = inset, inset.TabSystem end
	if ns.Windows then ns.Windows.dress(win) end
end

function Window.refresh()
	if not win or not win:IsShown() then return end
	for _, p in pairs(pages) do
		for _, line in ipairs(p.lines) do -- a line that belongs to another setting came or went (the frames of a square minimap)
			if line.on and (line.on() and true or false) ~= line.here then
				flow(p)
				break
			end
		end
		for _, line in ipairs(p.lines) do
			if line.here and line.refresh then line.refresh(ns.db) end
		end
	end
end

-- Turns to a page: "theme", "skins", "bars", "frames", "minimap" or "general".
function Window.turn(name)
	if pages[name] then win.turn(pages[name].index) end
end

local function picked(p)
	if not p then return end
	p.pick()
	flow(p)
	Window.refresh()
end

-- Picks the unit frame the Frames page shows, or "all".
function Window.pick(key)
	if key ~= "all" and not ns.FRAME_NAMES[key] then return end
	typed()
	selected = key
	if not partOffered(part) then part = "look" end
	if pages.frames then pages.frames.note.say(noteOf(key)) end
	picked(pages.frames)
end

-- Turns the Frames page to one of the parts of a frame's settings: "look", "face", "bars", "combat", "cast" or "hide".
function Window.part(name)
	if not partOffered(name) then return end
	typed()
	part = name
	picked(pages.frames)
end

-- Picks the bar the Bars page shows, or "all".
function Window.pickBar(key)
	typed()
	bar = key
	picked(pages.bars)
end

-- Opens the window on a page, with a unit frame or a bar picked (from Edit Mode's "PWui: all frames" / "all bars").
function Window.show(name, key)
	if not ns.db then return end
	if not win then build() end
	if key and name == "bars" then Window.pickBar(key) elseif key then Window.pick(key) end
	win:Show()
	Window.turn(name or page)
	Window.refresh()
end

function Window.toggle()
	if win and win:IsShown() then
		win:Hide()
	else
		Window.show()
	end
end

function Window.isOpen()
	return win ~= nil and win:IsShown() and true or false
end

-- The page, what is picked on it, and how far down its lines go: not further than -Window.ROOM (the tests look).
Window.ROOM = H - 86 - 14 - 2 * 10
function Window.state()
	return page, page == "bars" and bar or selected, pages[page] and pages[page].low
end
