local ADDON, ns = ...

-- Edit Mode: the settings of a unit frame and of an action bar are where the player moves it.
--   An action bar is the game's own box there: under the game's settings for it are ours (what is behind it).
--   You, your target, focus, pet and party are the game's own boxes there. A click on one opens the game's window for it
--   (place, size), and under it ours with that frame's settings (LibEditMode's AddSystemSettings).
--   A target's target has no box in the game's Edit Mode, and is not even shown there. It gets one of ours: a stand-in
--   over the spot where the real one comes, to drag and to click. The real frame follows it. The cast bars of your target
--   and your focus have one too.
-- Nothing here is needed for the settings to work: without Edit Mode or the library the window's "Frames" page has them all.
local EditMode = {}
ns.EditMode = EditMode

local lem
local ghosts = {}   -- key -> the stand-in of a target's target; key .. "cast" -> of a cast bar
local open = {}     -- key -> the part unfolded in that frame's window ("": none)

local function label(pair)
	return ns.T(ns.L(pair[1], pair[2]))
end

local function percent(v)
	return string.format("%d%%", math.floor(v * 100 + 0.5))
end

local function whole(v)
	return string.format("%d", math.floor(v + 0.5))
end

-- ---------------------------------------------------------------------------------------------
-- A button that opens Edit Mode
--
-- Opened by an addon's own code the game's window would be the addon's from then on, and what is protected in it (the place
-- of every bar) would be refused. The game's own chat command is free of that, and a secure button may run it as a macro.
-- Such a button cannot be hidden or moved in a fight, and neither could a window that holds it. So the one in our window
-- is a plain one; the secure one has nothing to see and lies over it only while the mouse is there, out of a fight.
local cover

local function uncover()
	if not cover or not cover.on or InCombatLockdown() then return end -- (in a fight it is gone already, see below)
	cover.on:UnlockHighlight()
	cover.on:SetButtonState("NORMAL")
	cover.on = nil
	cover:Hide()
end
EditMode.uncover = uncover

local function lay(button)
	if InCombatLockdown() then return end
	if not cover then
		cover = CreateFrame("Button", "PWuiForeverEditModeButton", UIParent, "SecureActionButtonTemplate")
		cover:SetFrameStrata("FULLSCREEN_DIALOG")
		cover:SetAttribute("type", "macro")
		cover:SetAttribute("macrotext", SLASH_EDITMODE1 or "/editmode")
		cover:RegisterForClicks("AnyDown", "AnyUp") -- the game takes one of the two, by the player's own setting
		cover:SetScript("OnLeave", uncover)
		cover:HookScript("OnMouseDown", function(self) if self.on then self.on:SetButtonState("PUSHED") end end)
		cover:HookScript("OnMouseUp", function(self) if self.on then self.on:SetButtonState("NORMAL") end end)
		cover:HookScript("PostClick", function(self)
			-- Of the two clicks only the one that did it: hidden after the first the second would never come.
			if not EditModeManagerFrame:IsShown() then return end
			local done = self.on and self.on.done
			uncover()
			if done then done() end
		end)
		ns.on("PLAYER_REGEN_DISABLED", uncover) -- the last moment it can be hidden
	end
	local left, bottom, width, height = button:GetRect()
	if not left then return end
	local k = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
	cover:ClearAllPoints()
	cover:SetSize(width * k, height * k)
	cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * k, bottom * k)
	cover.on = button
	button:LockHighlight()
	cover:Show()
end

-- Makes a button of ours open Edit Mode; done: what to do once it is open.
function EditMode.opens(button, done)
	button.done = done
	button:SetScript("OnEnter", lay)
	button:SetScript("OnClick", function(self)
		if InCombatLockdown() then
			ns.Print(ns.L("Düzenleme Modu savaşta açılamaz.", "Edit Mode cannot be opened in a fight."))
		else
			lay(self)
		end
	end)
	button:SetScript("OnHide", uncover)
end

-- ---------------------------------------------------------------------------------------------
-- The settings there

-- The library's windows, ours and those of the addons that carry a copy of it, have no name to know them by: a window on
-- the screen with these three parts. In the theme, like the game's window they stand under.
local function dressed()
	if not ns.Windows or type(UIParent.GetChildren) ~= "function" then return end
	for _, child in ipairs({ UIParent:GetChildren() }) do
		if type(child) == "table" and not (child.IsForbidden and child:IsForbidden()) and type(rawget(child, "Settings")) == "table"
			and type(rawget(child, "Buttons")) == "table" and type(rawget(child, "Border")) == "table" then
			ns.Windows.dress(child)
		end
	end
end

-- The window under the game's own is drawn again: the arrows of the folded parts are only set when it is.
local function redraw()
	local inner = type(lem) == "table" and lem.internal
	if type(inner) ~= "table" then return end
	local dialog, below = inner.dialog, inner.extension
	if dialog and dialog:IsShown() and dialog.selection then
		pcall(dialog.Update, dialog, dialog.selection)
	elseif below and below:IsShown() and below.systemID then
		pcall(below.Update, below, below.systemID, below.subSystemID)
	end
end

EditMode.redraw = redraw

-- Ours hangs under the game's window and may end below the screen: both go up by that much.
local function onScreen()
	local inner, top = lem.internal, EditModeSystemSettingsDialog
	local below = type(inner) == "table" and inner.extension
	if not below or type(top) ~= "table" or not below:IsShown() or not top:IsShown() or top:GetNumPoints() ~= 1 then return end
	local low, high = below:GetBottom(), top:GetTop()
	if not low or not high then return end
	local k, screen = top:GetEffectiveScale(), UIParent:GetEffectiveScale()
	low, high = low * below:GetEffectiveScale(), high * k
	local up = math.min(4 * screen - low, UIParent:GetHeight() * screen - high)
	if up < 1 then return end
	local point, rel, relPoint, x, y = top:GetPoint(1)
	top:ClearAllPoints()
	top:SetPoint(point, rel, relPoint, x or 0, (y or 0) + up / k)
end

-- The settings of one frame, as the library takes them, in its parts (ns.FRAME_PARTS), each folded under its name and one
-- open at a time: all of them at once are longer than the screen is high.
-- An action bar's are of the same kind: `options` with their own `get` and `set`, saved in db[where][key]; the minimap's box
-- has them too (`where` is then a function that gives the table they are in). only: a function(option), which of them.
local function settings(key, options, get, set, where, only)
	options, get, set, where = options or ns.FRAME_OPTIONS, get or ns.frameGet, set or ns.frameSet, where or "frames"
	local function saved()
		if type(where) == "function" then return where() end
		return ns.db[where][key]
	end
	open[key] = open[key] or "look"
	local list, parts, count = {}, {}, 0
	for _, o in ipairs(options) do
		if (not o.on or o.on[key]) and (not only or only(o)) then
			local s = {
				name = label(o.text), desc = o.tip and label(o.tip) or nil, default = o.default,
				get = function() return get(key, o.name) end,
			}
			if o.needs then s.disabled = function() return not o.needs(saved()) end end
			if o.kind == "slider" then
				s.kind = lem.SettingType.Slider
				s.minValue, s.maxValue, s.valueStep = o.min, o.max, o.step
				s.formatter = o.percent and percent or whole
				s.set = function(_, value)
					if type(value) ~= "number" then return end
					value = math.floor(value / o.step + 0.5) * o.step
					value = math.max(o.min, math.min(o.max, math.floor(value * 100 + 0.5) / 100))
					set(key, o.name, value)
				end
			elseif o.kind == "choice" then
				s.kind = lem.SettingType.Dropdown
				s.values = {}
				for i, v in ipairs(ns.Skin.usable(o.values)) do s.values[i] = { text = label(v[2]), value = v[1] } end
				s.set = function(_, value)
					if type(value) == "string" then set(key, o.name, value) end
				end
			else
				s.kind = lem.SettingType.Checkbox
				s.set = function(_, value) set(key, o.name, value and true or false) end
			end
			local part = where == "frames" and ns.partOf(o) or "look"
			if not parts[part] then parts[part], count = {}, count + 1 end
			table.insert(parts[part], s)
		end
	end
	local folded = count > 1 and lem.SettingType.Expander -- (an action bar has one part, and a cast bar's own box: no fold)
	for _, def in ipairs(ns.FRAME_PARTS) do
		local part = def[1]
		if parts[part] then
			if folded then
				list[#list + 1] = {
					kind = lem.SettingType.Expander, name = label(def[2]), default = part == "look",
					get = function() return open[key] == part end,
					set = function(_, value)
						if (open[key] == part) == (value and true or false) then return end
						open[key] = value and part or ""
						C_Timer.After(0, redraw)
					end,
				}
			end
			for _, s in ipairs(parts[part]) do
				if folded then s.hidden = function() return open[key] ~= part end end
				list[#list + 1] = s
			end
		end
	end
	return list
end

EditMode.settings = settings

local function buttons(key)
	return { {
		text = label({ "PWui: bütün çerçeveler", "PWui: all frames" }),
		click = function() if ns.Window then ns.Window.show("frames", key) end end,
	} }
end

-- A layout was made: its name, and the name of the one it was made from, which is the one in use where the library tells none
-- (the game's "New Layout"). What it tells is not enough. It takes the last of the list for the new one, but the game puts an
-- account's layout before the character's own; and it has English names for the game's own layouts, which the game names in
-- the client's language. While its callbacks run it still has the list from before.
local function made(layout, source)
	local before, new, count = {}, nil, 0
	for _, l in ipairs(lem.layoutCache or {}) do before[l.layoutName] = true end
	for _, l in ipairs(C_EditMode.GetLayouts().layouts) do
		if not before[l.layoutName] then new, count = l.layoutName, count + 1 end
	end
	if not source then
		source = lem:GetActiveLayoutName()
	elseif not before[source] then -- (one of the player's own can have such a name too)
		source = source == LAYOUT_STYLE_MODERN and "Modern" or source == LAYOUT_STYLE_CLASSIC and "Classic"
			or source == LAYOUT_STYLE_GAMEPAD and "Gamepad" or source
	end
	return count == 1 and new or layout, source
end

-- A box of ours has a place in each layout of Edit Mode, in db[name]: a new layout gets that of the one it was made from, a
-- renamed one keeps it, and it goes with a deleted one. changed: what to do then.
function EditMode.kept(name, changed)
	lem:RegisterCallback("create", function(layout, _, source)
		local places = ns.db[name]
		layout, source = made(layout, source)
		local from = places[source]
		if from and not places[layout] then places[layout] = { point = from.point, x = from.x, y = from.y } end
		changed()
		-- Put in before the one in use, the new one takes its number, and the library, which looks at the number only, does
		-- not say that another one is in use now.
		C_Timer.After(0, changed)
	end)
	lem:RegisterCallback("rename", function(old, new)
		local places = ns.db[name]
		places[new], places[old] = places[old], nil
		changed()
	end)
	lem:RegisterCallback("delete", function(layout) ns.db[name][layout] = nil end)
end

-- ---------------------------------------------------------------------------------------------
-- The stand-in of a target's target, or of a cast bar

-- What it stands in for: tot, the real one; parent: the frame that hangs from; low: how far it reaches below the real one;
-- at(): how far the player moved that; step(): how big one step of that is on the screen; nudge(dx, dy): moves it.
-- Over the real one, as big as it is. It never hangs from that: in a battleground the game hides where a target's pieces are,
-- and all that hangs from them is hidden with them. The library asks each of its boxes, shown or not, and an answer that is
-- hidden is an error there. Gives false where the place cannot be known.
-- Its "default place" for the library's Reset Position is where the game puts the real one: worked out from where it is now
-- and how far the player moved it.
local function sync(key)
	local g = ghosts[key]
	if not g then return false end
	local tot, parent = g.tot, g.parent
	local ts, us = tot:GetEffectiveScale(), UIParent:GetEffectiveScale()
	if ns.secret(ts) or not ts or not us or ts <= 0 or us <= 0 then return false end
	local cx, cy = tot:GetCenter()
	local wide, high = tot:GetWidth(), tot:GetHeight()
	if ns.secret(cx) or ns.secret(cy) or ns.secret(wide) or ns.secret(high) then return false end
	if not cx then return true end -- (not laid out yet: in a moment, see OnUpdate below)
	g:SetScale(ts / us)
	g:SetSize(wide, high + g.low)
	g:ClearAllPoints()
	g:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx, cy - g.low / 2)
	if parent:GetEffectiveScale() then
		local x, y = g.at()
		local unit = g.step() / ts -- one step of x or y, in the stand-in's own units
		g.home.point = "BOTTOMLEFT"
		g.home.x = cx - x * unit - wide / 2
		g.home.y = cy - y * unit - high / 2 - g.low
	end
	return true
end

-- The stand-in was dropped somewhere (a drag, the arrow keys, typed numbers, Reset Position): the real one goes there.
local function dropped(key)
	local g = ghosts[key]
	if not g then return end
	local gx, gy = g:GetCenter()
	local tx, ty = g.tot:GetCenter()
	if ns.secret(tx) or ns.secret(ty) then return end
	if gx and tx then
		local gs, ts = g:GetEffectiveScale(), g.tot:GetEffectiveScale()
		local dx, dy = gx * gs - tx * ts, gy * gs - (ty - g.low / 2) * ts
		if math.abs(dx) >= 0.5 or math.abs(dy) >= 0.5 then g.nudge(dx, dy) end
	end
	-- Back over the real one: it may not have gone all the way (the edges of the sliders), or not yet (a fight).
	sync(key)
end

local function shown(key)
	local g = ghosts[key]
	if not g then return end
	local on = lem:IsInEditMode() and g.parent:IsShown() and true or false
	g:SetShown(on and sync(key))
end

local function stand(key, frame, name, tot, parent, low, draw, list, under)
	local g = CreateFrame("Frame", frame, UIParent)
	g.tot, g.parent, g.low, g.home = tot, parent, low, { point = "CENTER", x = 0, y = 0 }
	g:SetSize(120, 49)
	g:SetPoint("CENTER")
	g:SetFrameStrata("MEDIUM")
	g:SetClampedToScreen(true)
	if g.SetDontSavePosition then g:SetDontSavePosition(true) end
	g:Hide()
	draw(g)
	ghosts[key] = g

	lem:AddFrame(g, function() dropped(key) end, g.home, "PWui · " .. name)
	lem:AddFrameSettings(g, list)
	if lem.AddFrameSettingsButtons then lem:AddFrameSettingsButtons(g, under) end
	if ns.Snap then pcall(ns.Snap.attach, lem, g) end -- the magnets; the box works without them

	-- The frame it hangs from comes and goes in Edit Mode with the game's own "Target" and "Focus" boxes.
	parent:HookScript("OnShow", function() pcall(shown, key) end)
	parent:HookScript("OnHide", function() pcall(shown, key) end)

	-- The real one moves and grows without us too: its frame is dragged or sized in Edit Mode, the focus frame turns
	-- small. While the stand-in is shown it looks where and how big the real one is, and goes there.
	local seenScale, seenX, seenY
	g:SetScript("OnUpdate", function()
		local s = tot:GetEffectiveScale()
		local x, y = tot:GetCenter()
		if ns.secret(s) or ns.secret(x) or ns.secret(y) then return end
		if s ~= seenScale or x ~= seenX or y ~= seenY then
			seenScale, seenX, seenY = s, x, y
			pcall(sync, key)
		end
	end)
	return g
end

local function ghost(key)
	local tot, parent = ns.UnitFrames.their(key)
	if not tot or not parent then return end
	-- What comes here: the game's own picture of this frame, in the player's theme.
	local function draw(g)
		local art = g:CreateTexture(nil, "ARTWORK")
		if ns.Skin.atlas("UI-HUD-UnitFrame-TargetofTarget-PortraitOn") then
			art:SetAtlas("UI-HUD-UnitFrame-TargetofTarget-PortraitOn")
		else
			art:SetColorTexture(0, 0, 0, 0.5)
		end
		art:SetAllPoints()
		ns.Skin.dark(art, "unit")
	end
	local g = stand(key, key == "targettarget" and "PWuiForeverTargetTargetBox" or "PWuiForeverFocusTargetBox", label(ns.FRAME_NAMES[key]),
		tot, parent, 0, draw, settings(key), buttons(key))
	function g.at() return ns.db.frames[key].x, ns.db.frames[key].y end
	function g.step()
		local _, _, bs = ns.UnitFrames.base(key)
		return parent:GetEffectiveScale() * bs
	end
	function g.nudge(dx, dy) ns.UnitFrames.nudge(key, dx, dy) end
end

-- ---------------------------------------------------------------------------------------------

local SYSTEMS = { player = "Player", target = "Target", focus = "Focus", pet = "Pet", party = "Party" }

-- A cast bar is a box of its own there, so what it can be told shows with it and not with its frame.
local function ofCastBar(o) return o.cast == true end
local function ofFrame(o) return not o.cast end

local function castButton(key)
	return { {
		text = label({ "PWui: büyü barı ayarları", "PWui: cast bar settings" }),
		click = function()
			if not ns.Window then return end
			ns.Window.show("frames", key)
			ns.Window.part("cast")
		end,
	} }
end

-- The cast bar of your target or your focus (CastBar.lua asks for it): an empty one of the game's, with the strip of the
-- spell's name, or our own drawing of it. Gives the box: its look() is told what the bar looks like.
function EditMode.castBox(key, bar, parent)
	if not EditMode.ready then return end
	local low, name = ns.CastBar.STRIP, label(ns.FRAME_NAMES[key]) .. ": " .. label({ "büyü barı", "cast bar" })
	local stock, box = {}, nil -- the pieces of the game's look, and ours
	local function draw(g)
		box = ns.CastBar.draw(g, ns.CastBar.metal(key))
		local function piece(layer, atlas, foot)
			if not ns.Skin.atlas(atlas) then return end
			local t = g:CreateTexture(nil, layer)
			t:SetAtlas(atlas)
			t:SetPoint("TOPLEFT")
			t:SetPoint("BOTTOMRIGHT", 0, foot)
			stock[#stock + 1] = t
			return ns.Skin.dark(t, "hud")
		end
		piece("BACKGROUND", "ui-castingbar-textbox", 0)
		piece("BORDER", "ui-castingbar-background", low)
		local text = g:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		text:SetPoint("BOTTOM", 0, 1)
		text:SetText(name)
		stock[#stock + 1] = text
	end
	local g = stand(key .. "cast", key == "target" and "PWuiForeverTargetCastBox" or "PWuiForeverFocusCastBox", name,
		bar, parent, low, draw, settings(key, nil, nil, nil, nil, ofCastBar), castButton(key))
	function g.at() return ns.db.frames[key].castX, ns.db.frames[key].castY end
	function g.step() return bar:GetEffectiveScale() end
	function g.nudge(dx, dy) ns.CastBar.nudge(key, dx, dy) end
	-- own: the look of ours, or nil for the game's. foot: how far that reaches below the real one. art: what is behind the name.
	-- k: how big the real one is drawn next to its frame.
	function g.look(own, wide, high, foot, icon, art, k)
		g.low = foot
		box.bar:SetShown(own ~= nil)
		for _, t in ipairs(stock) do t:SetShown(own == nil) end
		if own then
			box.scale(k)
			box.lay(own, 0, 0, wide, high, icon, false, false, true)
			box.sample(name, art)
		end
		if g:IsShown() then sync(key .. "cast") end
	end
	return g
end

-- The library draws all of its boxes in one go, and only then tells us that Edit Mode is open. An error at one, where the game
-- hides if a box's name is cut off, would end that: the others and all of ours would stay away. So a box whose name cannot be
-- fitted has it in the size it is in.
local function steady(_, frame)
	local box = lem.frameSelections[frame]
	local fit = box and box.UpdateLabelVisibility
	if type(fit) ~= "function" then return end
	box.UpdateLabelVisibility = function(self)
		if not pcall(fit, self) then self.Label:SetShown(self:ShouldShowLabelText()) end
	end
end

local function setup()
	lem = ns.LibEditMode
	if type(lem) ~= "table" or type(lem.AddSystemSettings) ~= "function" or type(lem.AddFrame) ~= "function" then return end
	if type(EditModeManagerFrame) ~= "table" or not (Enum and Enum.EditModeSystem and Enum.EditModeUnitFrameSystemIndices) then return end

	hooksecurefunc(lem, "AddFrame", steady)

	-- Each one on its own: a frame the library cannot take does not cost the others theirs.
	local failed
	local function try(fn, ...)
		local ok, err = pcall(fn, ...)
		if not ok then failed = failed or err end
		return ok
	end

	local system, indices = Enum.EditModeSystem.UnitFrame, Enum.EditModeUnitFrameSystemIndices
	for _, key in ipairs(ns.FRAMES) do
		local index = SYSTEMS[key] and indices[SYSTEMS[key]]
		if system and index then
			try(function()
				lem:AddSystemSettings(system, settings(key, nil, nil, nil, nil, ofFrame), index)
				if lem.AddSystemSettingsButtons then lem:AddSystemSettingsButtons(system, buttons(key), index) end
			end)
		end
	end
	if Enum.EditModeSystem.CastBar then
		try(function()
			lem:AddSystemSettings(Enum.EditModeSystem.CastBar, settings("player", nil, nil, nil, nil, ofCastBar))
			if lem.AddSystemSettingsButtons then
				lem:AddSystemSettingsButtons(Enum.EditModeSystem.CastBar, castButton("player"))
			end
		end)
	end
	local barSystem, barIndices = Enum.EditModeSystem.ActionBar, Enum.EditModeActionBarSystemIndices
	for _, bar in ipairs(ns.BARS) do
		local index = barIndices and barIndices[bar.system]
		if barSystem and index then
			try(function()
				lem:AddSystemSettings(barSystem, settings(bar.key, ns.BAR_OPTIONS, ns.barGet, ns.barSet, "bars"), index)
				if lem.AddSystemSettingsButtons then
					lem:AddSystemSettingsButtons(barSystem, { {
						text = label({ "PWui: bütün barlar", "PWui: all bars" }),
						click = function() if ns.Window then ns.Window.show("bars", bar.key) end end,
					} }, index)
				end
			end)
		end
	end
	try(ghost, "targettarget")
	try(ghost, "focustarget")

	try(function()
		lem:RegisterCallback("enter", function()
			for key in pairs(ghosts) do shown(key) end
			pcall(dressed)
		end)
		lem:RegisterCallback("exit", function()
			for _, g in pairs(ghosts) do g:Hide() end
		end)
	end)

	-- The real frame moved or grew (a slider, the end of a fight): the stand-in goes with it.
	ns.UnitFrames.placed = function(key)
		if ghosts[key] and ghosts[key]:IsShown() then sync(key) end
	end

	-- A fight starts with Edit Mode open: the library's window for one of our boxes would keep every key to itself until
	-- the fight ends (it cannot hand them on in a fight). It is closed, as the library asks of addons.
	ns.on("PLAYER_REGEN_DISABLED", function()
		if lem:IsInEditMode() and type(EventRegistry) == "table" and type(EventRegistry.TriggerEvent) == "function" then
			EventRegistry:TriggerEvent("EditModeExternal.hideDialog")
		end
	end)
	-- What was done to a stand-in during the fight did not reach the real frame: back over it.
	ns.on("PLAYER_REGEN_ENABLED", function()
		for key, g in pairs(ghosts) do
			if g:IsShown() then sync(key) end
		end
	end)

	try(function()
		local below = type(lem.internal) == "table" and lem.internal.extension
		if type(below) ~= "table" or type(EditModeSystemSettingsDialog) ~= "table" then return end
		local function later() C_Timer.After(0, function() pcall(onScreen) end) end
		below:HookScript("OnShow", later)
		below:HookScript("OnSizeChanged", later)
	end)

	EditMode.ready = true
	if failed then ns.Print("Error (EditMode): " .. tostring(failed)) end
end

ns.module("EditMode", { setup = setup })
