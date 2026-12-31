local ADDON, ns = ...

-- The game's windows in the player's theme: character, bags, spellbook, quests, merchant, mail, friends, the game menu,
-- the options and the rest, and the modules on the screen: the chat, the damage meter, the quest list, timers. Nothing is
-- drawn again: the pieces of a frame (its border and corners, the stone behind the title, tabs, dividers, input boxes,
-- scroll bars) take the theme where they are, like the unit frames and the bars. What is inside a window (parchment,
-- icons, the map) is left as it is.
--
-- Two ways lead to a piece. The windows on LIST are known by name, with the places their pieces have. Everything else
-- the game has is walked through: every frame of the game's under UIParent, down to its last child, and a texture in it
-- follows the theme if its art is that of a frame (Skin.art). So a window or a module needs no line here to be found.
--
-- The game does not colour the pieces of a window itself, so nothing is hooked on them: each one is coloured once when it
-- is found and again when the theme changes. It is looked for at login, whenever a part of the game's interface loads (the
-- spellbook, the auction house and others come when they are first opened), when it is opened and, for what the game
-- makes late (another page, a new row), again and again while it is open.
--
-- The windows of other addons (ours and anyone's) are built from the same pieces: those that Esc closes are dressed too.
--
-- The game puts its windows side by side on fixed places and lets none be moved. Here each can be dragged by any empty
-- spot of it and stays where it was put (db.windows), also the next time it opens. Never in a fight for a window that
-- has protected buttons (the spellbook): the game allows nobody to move those then, so it goes to its place after it.
local Skin = ns.Skin
local path = Skin.path

-- The game's windows by their global names. `in`: the border is on a child of that name (the map). `noBg`: its
-- background is parchment or stone that belongs to the content, not to the frame. `fixed`: it cannot be dragged here
-- (Edit Mode has a box for the loot window). `mover`: an addon that already moves it; ours leaves it alone with that one.
-- `grips`: frames that lie over its title and take the mouse there (its pages): a drag on one moves the window.
local LIST = {
	-- there from the start
	{ "CharacterFrame", grips = { "PaperDollFrame", "ReputationFrame", "SkillsFrame", "PVPRankFrame", "TokenFrame", "StatisticsFrame" } },
	{ "MerchantFrame" }, { "QuestFrame" }, { "GossipFrame" }, { "ItemTextFrame" },
	{ "QuestLogPopupDetailFrame", noBg = true }, { "PetitionFrame", noBg = true }, { "GuildRegistrarFrame", noBg = true },
	{ "TradeFrame" }, { "TabardFrame" }, { "DressUpFrame" }, { "LootFrame", fixed = true }, { "TaxiFrame" }, { "BankFrame" },
	{ "MailFrame", grips = { "SendMailFrame" } }, { "OpenMailFrame" }, { "FriendsFrame" }, { "RaidParentFrame" }, { "CommunitiesFrame" },
	{ "ChannelFrame" }, { "GameMenuFrame" }, { "SettingsPanel" }, { "AddonList" }, { "HelpFrame" }, { "PetStableFrame" },
	{ "ChatConfigFrame" }, { "ColorPickerFrame", fixed = true }, { "WorldMapFrame", ["in"] = "BorderFrame", mover = "NavigatorForever" },
	{ "ContainerFrameCombinedBags" },
	-- loaded when first opened
	{ "PlayerSpellsFrame" }, { "ProfessionsFrame" }, { "ProfessionsBookFrame" }, { "ClassTrainerFrame" },
	{ "AuctionHouseFrame" }, { "InspectFrame" }, { "MacroFrame" }, { "TimeManagerFrame" }, { "ItemSocketingFrame" },
	{ "CollectionsJournal" }, { "LFGParentFrame", grips = { "LFGListingFrame", "LFGBrowseFrame", "LFGWhoListFrame" } },
	{ "LFGListingFrame", fixed = true }, { "LFGBrowseFrame", noBg = true, fixed = true }, { "LFGWhoListFrame", fixed = true },
	{ "FlightMapFrame", ["in"] = "BorderFrame" }, { "GuildBankFrame" }, { "LegacySystemFrame" },
}
-- the bags stand on each other: the first one takes the others along (see bagsAlong)
for i = 1, 7 do LIST[#LIST + 1] = { "ContainerFrame" .. i, fixed = i > 1 } end
local listed = {}
for _, entry in ipairs(LIST) do listed[entry[1]] = true end

-- A window's frame is cut in nine: four corners, four edges (and no middle).
local NINE = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge" }
-- The older kind (the taxi map, the guild bank, our own window): one texture for each piece, on the window itself.
local BASIC = { "TopLeftCorner", "TopRightCorner", "BotLeftCorner", "BotRightCorner", "TopBorder", "BottomBorder", "LeftBorder", "RightBorder",
	"TitleBg", "TopTileStreaks", "InsetBorderTopLeft", "InsetBorderTopRight", "InsetBorderBottomLeft", "InsetBorderBottomRight",
	"InsetBorderTop", "InsetBorderBottom", "InsetBorderLeft", "InsetBorderRight" }
-- The plate with the title on top of a dialog (the game menu, the colour picker).
local HEADER = { "LeftBG", "RightBG", "CenterBG" }
-- A tab at the bottom or the top of a window, and the picture behind a tab at its side.
local TAB = { "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive", "Background" }

local known = setmetatable({}, { __mode = "k" }) -- a window -> its line in LIST, once it was found

local function take(tex)
	if type(tex) ~= "table" or type(tex.GetObjectType) ~= "function" then return end
	if tex.IsForbidden and tex:IsForbidden() then return end
	if tex:GetObjectType() ~= "Texture" then return end
	Skin.dark(tex, "windows", true)
end

local function pieces(owner, names)
	if type(owner) ~= "table" then return end
	for i = 1, #names do take(owner[names[i]]) end
end

local function tabsOf(list)
	if type(list) ~= "table" then return end
	for _, tab in pairs(list) do pieces(tab, TAB) end
end

local function dress(frame, entry)
	if type(frame) ~= "table" then return end
	if frame.IsForbidden and frame:IsForbidden() then return end
	local chrome = entry and entry["in"] and path(frame, entry["in"]) or frame
	pieces(path(chrome, "NineSlice"), NINE)
	pieces(path(chrome, "Inset", "NineSlice"), NINE)
	pieces(path(chrome, "Border"), NINE) -- a dialog (the game menu): the border is a child cut in nine
	pieces(path(chrome, "Header"), HEADER)
	-- A frame with a backdrop of its own has two of these names for two of its corners: all of them or none.
	if not path(chrome, "backdropInfo") or path(chrome, "BotLeftCorner") or path(chrome, "TitleBg") then pieces(chrome, BASIC) end
	if not (entry and entry.noBg) then take(chrome.Bg) end -- the stone behind the title; a "flat" window has a frame here
	-- the tabs, however this window keeps them
	tabsOf(frame.Tabs)
	tabsOf(path(frame, "TabSystem", "tabs"))
	tabsOf(path(frame, "ModeTabs", "Tabs"))
	tabsOf(path(frame, "TabContainer", "Tabs"))
	local name = type(frame.GetName) == "function" and frame:GetName()
	local count = frame.numTabs
	if type(name) == "string" and type(count) == "number" and not ns.secret(count) then
		for i = 1, math.min(count, 12) do pieces(_G[name .. "Tab" .. i], TAB) end
	end
end

-- A window of an addon. Many are an empty frame with the game's window as a child in it, or have their tabs and insets
-- on such a child: the children are looked at too, two deep. An inset's own background belongs to what is in it.
local function dressAddon(frame, depth)
	if type(frame) ~= "table" or (frame.IsForbidden and frame:IsForbidden()) then return end
	if frame.GetObjectType and frame:GetObjectType() == "GameTooltip" then return end -- its border has the item's colour
	if not depth then dress(frame) end
	if type(frame.GetChildren) ~= "function" then return end
	local children = { frame:GetChildren() }
	for i = 1, #children do
		local child = children[i]
		local closed = type(child) ~= "table" or (child.IsForbidden and child:IsForbidden())
		if not closed then
			local own = type(child.NineSlice) == "table"
			if own or type(child.Inset) == "table" or type(child.TabSystem) == "table" then
				dress(child, { noBg = not own or child.layoutType == "InsetFrameTemplate" })
			end
			if (depth or 1) < 2 then dressAddon(child, (depth or 1) + 1) end
		end
	end
end

-- The addons' windows: the game keeps the names of all that Esc closes in one list. They are made when they are first
-- opened, so the list is looked at again when it grew.
local seen = 0
local function addons(all)
	if type(UISpecialFrames) ~= "table" then return end
	local count = #UISpecialFrames
	if count == seen and not all then return end
	seen = count
	for i = 1, count do
		local name = UISpecialFrames[i]
		local frame = type(name) == "string" and _G[name]
		-- (the box of the minimap's icons is no window, and what is in it is not ours)
		if type(frame) == "table" and not known[frame] and name ~= "PWuiForeverMinimapBox" then pcall(dressAddon, frame) end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Everything else of the game's: a walk through its frames

local function set(...)
	local t = {}
	for i = 1, select("#", ...) do t[(select(i, ...))] = true end
	return t
end
-- What other files of ours dress, each in its own way.
local OWN = set("PlayerFrame", "TargetFrame", "FocusFrame", "TargetFrameToT", "FocusFrameToT", "PetFrame", "PartyFrame",
	"CompactRaidFrameContainer", "CompactPartyFrame", "BossTargetFrameContainer", "ArenaEnemyFramesContainer", "MainActionBar",
	"MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarLeft", "MultiBarRight", "MultiBar5", "MultiBar6", "MultiBar7", "StanceBar",
	"PetActionBar", "PossessActionBar", "OverrideActionBar", "ExtraAbilityContainer", "BagsBar", "MicroMenu", "MicroMenuContainer",
	"MinimapCluster", "Minimap", "BuffFrame", "DebuffFrame", "StatusTrackingBarManager", "MainStatusTrackingBarContainer",
	"SecondaryStatusTrackingBarContainer", "PlayerCastingBarFrame", "OverlayPlayerCastingBarFrame", "PetCastingBarFrame", "WorldFrame")
-- Modules that stay on the screen; the rest are windows. The two have a switch each in the settings.
local MODULES = { "DamageMeter", "ObjectiveTrackerFrame", "GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton",
	"ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton", "QuickJoinToastButton", "ChatAlertFrame",
	"CombatLogQuickButtonFrame_Custom", "MirrorTimerContainer", "SwingTimerMainHandFrame", "SwingTimerOffHandFrame",
	"SwingTimerRangedFrame", "StopwatchFrame", "TimeManagerClockButton", "BattlefieldMapFrame", "BattlefieldMapTab", "TimerTracker",
	"QueueStatusButton", "CompactRaidFrameManager", "GroupLootContainer", "UIWidgetTopCenterContainerFrame", "UIWidgetPowerBarContainerFrame" }
local HUD = set(unpack(MODULES))

local roots = setmetatable({}, { __mode = "k" }) -- a frame of the game's that is walked through -> its area
local DEEP = 16

local function forbidden(frame)
	return type(frame) ~= "table" or (frame.IsForbidden and frame:IsForbidden()) and true or false
end

-- The frames still to look at: four places each on one pile (frame, area, how deep, only what is shown now), so that a
-- walk can stop anywhere and go on in the next frame of the game, and leaves no garbage behind.
local pile, top = {}, 0

local function put(frame, area, depth, open)
	pile[top + 1], pile[top + 2], pile[top + 3], pile[top + 4] = frame, area, depth, open
	top = top + 4
end

local function textures(area, ...)
	for i = 1, select("#", ...) do
		local tex = (select(i, ...))
		if not forbidden(tex) and tex:GetObjectType() == "Texture" then Skin.byArt(tex, area) end
	end
end

local function below(area, depth, open, canvas, ...)
	for i = 1, select("#", ...) do
		local child = (select(i, ...))
		if child ~= canvas and not forbidden(child) then
			local shown = not open or child:IsShown()
			if ns.secret(shown) or shown then put(child, area, depth, open) end
		end
	end
end

-- One frame: its own textures now, its children on the pile.
local function look(frame, area, depth, open)
	if forbidden(frame) or type(frame.GetChildren) ~= "function" then return end
	if frame:GetObjectType() == "GameTooltip" then return end
	local name = frame:GetName()
	if type(name) == "string" and not ns.secret(name) and depth > 0 then
		if OWN[name] then return end
		if HUD[name] or name:find("^ChatFrame%d") then area = "hud" end
	end
	textures(area, frame:GetRegions())
	if depth >= DEEP then return end
	-- a map's canvas holds a pin for everything on it, and none of the frame
	local canvas = type(frame.GetCanvas) == "function" and frame.ScrollContainer or nil
	below(area, depth + 1, open, canvas, frame:GetChildren())
end

-- The walks that are due, a few milliseconds of them in each frame of the game: the first ones go through all it has.
local queue, due, working = {}, setmetatable({}, { __mode = "k" }), false
local SLICE = 3

local function work()
	working = false
	local clock = debugprofilestop
	local from = clock and clock()
	while top > 0 or queue[1] do
		if top == 0 then
			local frame = table.remove(queue, 1)
			put(frame, roots[frame] or "windows", 0, due[frame] == "open")
			due[frame] = nil
		end
		top = top - 4
		local frame, area, depth, open = pile[top + 1], pile[top + 2], pile[top + 3], pile[top + 4]
		pile[top + 1] = nil
		pcall(look, frame, area, depth, open)
		if from and clock() - from > SLICE then break end
	end
	if top > 0 or queue[1] then
		working = true
		C_Timer.After(0, work)
	end
end

local function visit(frame, how)
	if due[frame] then
		if how ~= "open" then due[frame] = "all" end
		return
	end
	due[frame] = how or "all"
	queue[#queue + 1] = frame
	if not working then
		working = true
		C_Timer.After(0, work)
	end
end

local function opened(frame)
	visit(frame)
	C_Timer.After(0.3, function() visit(frame) end) -- lists fill a moment after their window opens
end

local function root(frame, area)
	if forbidden(frame) or roots[frame] or type(frame.GetChildren) ~= "function" then return end
	roots[frame] = area
	if type(frame.HookScript) == "function" then frame:HookScript("OnShow", opened) end
	visit(frame)
end

-- The frames there are now: the modules by name, the chat windows (whispers get one of their own), and every other
-- frame of the game's on the screen. An addon's is not one of them: its name is not the game's own.
local function discover()
	for _, name in ipairs(MODULES) do root(_G[name], "hud") end
	for _, name in pairs(type(CHAT_FRAMES) == "table" and CHAT_FRAMES or {}) do
		if type(name) == "string" then
			root(_G[name], "hud")
			root(_G[name .. "Tab"], "hud")
		end
	end
	if type(issecurevariable) ~= "function" then return end
	local children = { UIParent:GetChildren() }
	for i = 1, #children do
		local frame = children[i]
		if not forbidden(frame) and not roots[frame] then
			local name = frame:GetName()
			if type(name) == "string" and not ns.secret(name) and not OWN[name] and _G[name] == frame and issecurevariable(name) then
				root(frame, "windows")
			end
		end
	end
end

local finding = false
local function discoverSoon()
	if finding then return end
	finding = true
	C_Timer.After(0.1, function()
		finding = false
		discover()
	end)
end

local function visitOpen()
	for frame in pairs(roots) do
		local ok, there = pcall(frame.IsVisible, frame)
		if ok and not ns.secret(there) and there then visit(frame, "open") end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The damage meter: its rows as the bars of our frames are, one dark box each with the icon in it and the bar to all its edges.
-- Only drawing: what a row says and how long its bar is stays the game's, which may hide both in a fight.

local BAR, STOCK = "widgetstatusbar-fill-white", "UI-HUD-CoolDownManager-Bar" -- the fill, ours and the game's
local OVER, UNDERNEATH, PIP = "_GM_BehaviorMessage_Top_InnerShadow", "_GM_BehaviorMessage_Bottom_InnerShadow", "UI-CastingBar-Pip"
local rows = setmetatable({}, { __mode = "k" })   -- a row -> our pieces of it, `on`: it has our look now
local meters = setmetatable({}, { __mode = "k" }) -- the windows of the meter that were seen

local function piecesOf(entry)
	local bar = entry.StatusBar
	local r = { list = {} }
	local function piece(owner, layer, sub, atlas)
		local t = owner:CreateTexture(nil, layer, nil, sub)
		if atlas then t:SetAtlas(atlas) end
		r.list[#r.list + 1] = t
		return t
	end
	r.plate = piece(entry, "BACKGROUND", 0, BAR)
	r.plate:SetVertexColor(0.05, 0.05, 0.05)
	local fill = bar:GetStatusBarTexture()
	r.shade = piece(bar, "ARTWORK", 1) -- brighter towards its end, as the bars of the frames are
	r.shade:SetColorTexture(1, 1, 1)
	r.shade:SetAllPoints(fill)
	r.shade:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, 0.42), CreateColor(0, 0, 0, 0))
	r.over, r.under = piece(bar, "ARTWORK", 2, OVER), piece(bar, "ARTWORK", 2, UNDERNEATH)
	r.over:SetPoint("TOPLEFT")
	r.over:SetPoint("TOPRIGHT")
	r.under:SetPoint("BOTTOMLEFT")
	r.under:SetPoint("BOTTOMRIGHT")
	r.light = piece(bar, "ARTWORK", 3, PIP)
	r.light:SetDesaturated(true)
	r.light:SetBlendMode("ADD")
	r.light:SetAlpha(0.35)
	r.light:SetPoint("RIGHT", fill, "RIGHT", 1, 0) -- inside the bar: nothing of it on what is empty
	return r
end

local function font(entry, object)
	entry.StatusBar.Name:SetFontObject(object)
	entry.StatusBar.Value:SetFontObject(object)
end

-- After the game has laid a row for the style that is set in Edit Mode. In the thin one the names stay over the bars.
local function layRow(entry)
	local r, bar = rows[entry], entry.StatusBar
	if not r.on then return end
	local high = entry:GetHeight()
	if ns.secret(high) or high < 4 then return end
	local thin = Enum.DamageMeterStyle and entry:GetStyle() == Enum.DamageMeterStyle.Thin
	-- The icon is square and as high as the row, and a hair more: the row cuts off the old border in the picture.
	local icon = entry.Icon
	icon:ClearAllPoints()
	icon:SetPoint("LEFT", entry, "LEFT", -1, 0)
	icon:SetSize(high + 2, high + 2)
	if thin then
		r.plate:SetAllPoints(bar)
	else
		r.plate:SetAllPoints(entry)
		bar:ClearAllPoints()
		local there = icon.Icon:IsShown()
		bar:SetPoint("TOPLEFT", entry, "TOPLEFT", (ns.secret(there) or there) and high + 2 or 0, 0)
		bar:SetPoint("BOTTOMRIGHT", entry, "BOTTOMRIGHT", 0, 0)
		bar.Name:SetPoint("LEFT", bar, "LEFT", 5, 0)
		bar.Value:SetPoint("RIGHT", bar, "RIGHT", -5, 0)
	end
	local tall = thin and high * 0.4 or high
	r.over:SetHeight(tall * 0.3)
	r.under:SetHeight(tall * 0.3)
	r.light:SetSize(6, tall * 2.5) -- (its pointed ends are cut off by the row)
end

local function dressRow(entry)
	if forbidden(entry) or type(entry.StatusBar) ~= "table" or type(entry.Icon) ~= "table" then return end
	local r, on = rows[entry], (PWui.Tint("hud")) and Skin.atlas(BAR) and true or false
	if not r then
		if not on then return end
		r = piecesOf(entry)
		rows[entry] = r
		hooksecurefunc(entry, "UpdateStyle", layRow)
		entry:HookScript("OnSizeChanged", layRow)
	end
	if r.on ~= on then
		r.on = on
		local bar = entry.StatusBar
		Skin.fade(bar.Background, on)
		Skin.fade(bar.BackgroundEdge, on)
		bar:GetStatusBarTexture():SetAtlas(on and BAR or STOCK)
		font(entry, on and GameFontHighlight or NumberFontNormal)
		for _, t in ipairs(r.list) do t:SetShown(on) end
		if not on then
			entry.Icon:ClearAllPoints()
			entry.Icon:SetPoint("LEFT")
			entry.Icon:SetSize(24, 24)
			entry:UpdateStyle()
		end
	end
	layRow(entry)
end

local function rowsOf(box)
	if type(box) ~= "table" or type(ScrollUtil) ~= "table" or not ScrollUtil.AddAcquiredFrameCallback then return end
	ScrollUtil.AddAcquiredFrameCallback(box, function(_, entry) pcall(dressRow, entry) end, rows)
	pcall(box.ForEachFrame, box, function(entry) dressRow(entry) end)
end

-- What is in the header is on one line and of one brightness: the three buttons at its right were three of each.
local HEAD = { -- region, point, whose, its point, x and y of the game's, x and y of ours
	{ "MinimizeButton", "TOPRIGHT", "Header", "TOPRIGHT", -3, -5, -2.7, -2.6 },
	{ "SettingsDropdown", "RIGHT", "MinimizeButton", "LEFT", -2, -2, -2, -3.2 },
	{ "SessionTimer", "TOPLEFT", "Header", "TOPLEFT", 1, -9, 1, -6.6 },
	{ "DamageMeterTypeDropdown", "TOPLEFT", "SessionTimer", "TOPRIGHT", 0, 6, 0, 4.8 },
}

local function dressHead(window)
	local on = PWui.Tint("hud") and true or false
	if meters[window] == on then return end
	meters[window] = on
	for _, h in ipairs(HEAD) do
		local region, to = window[h[1]], window[h[3]]
		if region and to then region:SetPoint(h[2], to, h[4], on and h[7] or h[5], on and h[8] or h[6]) end
	end
	if window.MinimizeButton then window.MinimizeButton:SetScale(on and 1.1 or 1) end
end

local function meter(window)
	if forbidden(window) then return end
	if meters[window] == nil then
		meters[window] = false
		for name, art in pairs({ SessionDropdown = "Background", SettingsDropdown = "Icon", DamageMeterTypeDropdown = "Arrow" }) do
			Skin.dark(path(window, name, art), "hud", nil, true)
		end
		local inner = window.MinimizeContainer
		rowsOf(path(inner, "ScrollBox"))
		rowsOf(path(inner, "SourceWindow", "ScrollBox"))
		if path(inner, "LocalPlayerEntry") then dressRow(inner.LocalPlayerEntry) end
	end
	dressHead(window)
end

local function metersNow()
	if type(DamageMeter) == "table" and type(DamageMeter.ForEachSessionWindow) == "function" then
		DamageMeter:ForEachSessionWindow(function(window) meter(window) end)
	end
	for entry in pairs(rows) do dressRow(entry) end
end

-- ---------------------------------------------------------------------------------------------
-- Moving

local movable = setmetatable({}, { __mode = "k" }) -- window -> its name, once it can be dragged
local theirs = setmetatable({}, { __mode = "k" })  -- window -> true: something else moves it already
local home = setmetatable({}, { __mode = "k" })    -- window -> the points it had before we placed it; nil: never placed
local placing = false
local dragging
local missed = false -- a window that came in a fight cannot be made draggable before the end of it

local function shut(frame) -- can it not be moved right now
	return InCombatLockdown() and frame.IsProtected and frame:IsProtected() and true or false
end

local function full(frame) -- the map over the whole screen
	return type(frame.IsMaximized) == "function" and frame:IsMaximized() == true
end

local function remember(frame)
	if home[frame] then return end
	local points = {}
	for i = 1, (frame.GetNumPoints and frame:GetNumPoints()) or 0 do points[i] = { frame:GetPoint(i) } end
	home[frame] = points
end

-- Puts a window where the player left it. The place is kept in the screen's units (UIParent's), whatever the window's
-- scale is: its top left corner, so a window that grows (the spellbook's second page) stays where it is.
local function place(frame)
	local db = ns.db
	local at = db and db.moveWindows and movable[frame] and db.windows[movable[frame]]
	if type(at) ~= "table" or frame == dragging or full(frame) then return end
	if shut(frame) then
		ns.afterCombat(function() if frame:IsShown() then place(frame) end end)
		return
	end
	local mine, screen = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
	if type(mine) ~= "number" or type(screen) ~= "number" or mine <= 0 then return end
	remember(frame)
	placing = true
	pcall(function()
		frame:SetClampedToScreen(true) -- on a smaller screen than the one it was placed on, too
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", at.x * screen / mine, at.y * screen / mine)
	end)
	placing = false
end

-- Back to where the game had it. Its next opening puts most of them in place anyway.
local function goHome(frame)
	local points = home[frame]
	if not points then return end
	if shut(frame) then
		ns.afterCombat(function() goHome(frame) end)
		return
	end
	home[frame] = nil
	if #points == 0 then return end
	placing = true
	pcall(function()
		frame:ClearAllPoints()
		for i = 1, #points do frame:SetPoint(unpack(points[i], 1, 5)) end
	end)
	placing = false
	if frame == ContainerFrame1 then ns.Windows.bags() end
end

-- The game stands the other bags on the first one and begins a new row on its left, and takes the first one to be in its
-- own corner for that. From where the player put it there may be no room above: then they hang below it or stand beside it.
local UPON, BESIDE = 8, 11 -- the game's own gaps
local hung = false
local function bagsAlong()
	local first = ContainerFrame1
	if type(first) ~= "table" or not movable[first] or not first:IsShown() or not ns.db then return end
	local ours = ns.db.moveWindows and ns.db.windows.ContainerFrame1 ~= nil
	if not hung and not ours then return end
	local x, y, w, h = first:GetRect()
	local mine, screen = first:GetEffectiveScale(), UIParent:GetEffectiveScale()
	if type(x) ~= "number" or type(mine) ~= "number" or ns.secret(x) or mine <= 0 then return end
	hung = true
	local wide, high = UIParent:GetWidth() * screen / mine, UIParent:GetHeight() * screen / mine
	local column, upper, lower = first, first, first -- of the row at hand: the one it began with, its highest, its lowest
	local base, over, under = y, y + h, y
	local toLeft = x - BESIDE - w >= 0
	for i = 2, 13 do
		local bag = _G["ContainerFrame" .. i]
		if type(bag) == "table" and bag:IsShown() and not shut(bag) then
			local tall = bag:GetHeight()
			bag:SetClampedToScreen(true)
			bag:ClearAllPoints()
			if over + UPON + tall <= high then
				bag:SetPoint("BOTTOMRIGHT", upper, "TOPRIGHT", 0, UPON)
				upper, over = bag, over + UPON + tall
			elseif under - UPON - tall >= 0 then
				bag:SetPoint("TOPRIGHT", lower, "BOTTOMRIGHT", 0, -UPON)
				lower, under = bag, under - UPON - tall
			else
				local up = base + tall <= high -- its lower edge on the line of the first one's, or its upper edge
				local edge = up and "BOTTOM" or "TOP"
				if toLeft then
					bag:SetPoint(edge .. "RIGHT", column, edge .. "LEFT", -BESIDE, 0)
				else
					bag:SetPoint(edge .. "LEFT", column, edge .. "RIGHT", BESIDE, 0)
				end
				local head = base + column:GetHeight()
				base = up and base or head - tall
				column, upper, lower, over, under = bag, bag, bag, base + tall, base
				x = toLeft and x - BESIDE - w or x + BESIDE + w
				if toLeft and x - BESIDE - w < 0 then toLeft = false end
			end
		end
	end
	hung = ours
end

local function start(frame)
	if dragging or not (ns.db and ns.db.moveWindows) or not movable[frame] or full(frame) or shut(frame) then return end
	remember(frame)
	frame:SetClampedToScreen(true)
	dragging = frame
	frame:StartMoving()
end

local function stop(frame)
	if dragging ~= frame then return end
	dragging = nil
	frame:StopMovingOrSizing()
	-- The game would save the place of a window it calls "user placed" by itself, and put it there before we do.
	if frame.SetUserPlaced then pcall(frame.SetUserPlaced, frame, false) end
	local left, top = frame:GetLeft(), frame:GetTop()
	local mine, screen, height = frame:GetEffectiveScale(), UIParent:GetEffectiveScale(), UIParent:GetHeight()
	if type(left) ~= "number" or type(top) ~= "number" or ns.secret(left) or ns.secret(top) then return end
	ns.db.windows[movable[frame]] = {
		x = math.floor(left * mine / screen + 0.5),
		y = math.floor(top * mine / screen - height + 0.5),
	}
	place(frame)
	if frame == ContainerFrame1 then pcall(bagsAlong) end
end

-- Something that lies over a window's title and takes the mouse there: a drag on it is a drag of the window.
local gripped = setmetatable({}, { __mode = "k" })
local function grip(child, window)
	if type(child) ~= "table" or gripped[child] or type(child.RegisterForDrag) ~= "function" then return end
	if child.IsForbidden and child:IsForbidden() then return end
	if child:GetScript("OnDragStart") then return end
	if shut(child) then
		missed = true
		return
	end
	gripped[child] = true
	child:RegisterForDrag("LeftButton")
	child:HookScript("OnDragStart", function() start(window) end)
	child:HookScript("OnDragStop", function() stop(window) end)
	child:HookScript("OnHide", function() stop(window) end)
end

local function letMove(frame, name)
	if movable[frame] or theirs[frame] or type(frame.StartMoving) ~= "function" then return end
	if frame.IsForbidden and frame:IsForbidden() then return end
	-- Many of the game's windows call themselves movable and still nothing moves them. One that does something with a drag
	-- is moved already: by the game, or by another addon that was first.
	if frame:GetScript("OnDragStart") then
		theirs[frame] = true
		return
	end
	if shut(frame) then
		missed = true
		return
	end
	movable[frame] = name
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:HookScript("OnDragStart", start)
	frame:HookScript("OnDragStop", stop)
	frame:HookScript("OnHide", stop) -- closed with Esc while it is on the mouse
	frame:HookScript("OnShow", place)
	-- The game puts a window in its place when it opens, and again when another opens beside it: ours after it.
	hooksecurefunc(frame, "SetPoint", function(self)
		if not placing and self ~= dragging then place(self) end
	end)
	place(frame)
end

-- What lies over the title of a window that we move: its pages, and the button over a bag's name.
local function grips(frame, entry)
	if not movable[frame] then return end
	for _, name in ipairs(entry.grips or {}) do grip(_G[name], frame) end
	if entry[1]:find("^ContainerFrame") and type(frame.GetChildren) == "function" then
		local children = { frame:GetChildren() }
		for i = 1, #children do
			if type(children[i]) == "table" and children[i].routeToSibling == "PortraitButton" then grip(children[i], frame) end
		end
	end
end

local function loaded(addon)
	local ask = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	return type(ask) == "function" and ask(addon) and true or false
end

-- ---------------------------------------------------------------------------------------------

-- The other windows of the game that open side by side with those on the list: it keeps their names. Not one that fills
-- the whole screen (a film, the barber).
local function others()
	if type(UIPanelWindows) ~= "table" then return end
	for name, info in pairs(UIPanelWindows) do
		local frame = type(name) == "string" and not listed[name] and _G[name]
		-- a page of another window has a name there too (the currencies): the window is what moves
		if type(frame) == "table" and type(info) == "table" and info.area ~= "full" and not known[frame] and type(frame.GetParent) == "function"
			and frame:GetParent() == UIParent then
			known[frame] = { name }
		end
	end
	if not ns.db.moveWindows then return end
	for frame, entry in pairs(known) do
		if not listed[entry[1]] then pcall(letMove, frame, entry[1]) end
	end
end

-- Looks for every window on the list; the ones that are there now are dressed (again: new tabs) and can be dragged.
local function scan()
	for i = 1, #LIST do
		local entry = LIST[i]
		local frame = _G[entry[1]]
		if type(frame) == "table" then
			known[frame] = entry
			pcall(dress, frame, entry)
			if ns.db.moveWindows and not entry.fixed and not (entry.mover and loaded(entry.mover)) then
				pcall(letMove, frame, entry[1])
				pcall(grips, frame, entry)
			end
		end
	end
	others()
	addons(true)
end

-- The setting was turned off, or every place forgotten: the windows we placed go back, the others stay.
local function settle()
	local db = ns.db
	for frame, name in pairs(movable) do
		if db.moveWindows and db.windows[name] then
			if not home[frame] then place(frame) end
		else
			goHome(frame)
		end
	end
end

local function setup()
	ns.on("ADDON_LOADED", function()
		if not ns.db then return end
		scan()
		discoverSoon()
	end)
	ns.on("PLAYER_ENTERING_WORLD", discoverSoon)
	-- a click turns a page or unfolds a list: what is new on it is looked at right after
	pcall(ns.on, "GLOBAL_MOUSE_UP", function() if not InCombatLockdown() then C_Timer.After(0.1, visitOpen) end end)
	if type(UpdateContainerFrameAnchors) == "function" then
		hooksecurefunc("UpdateContainerFrameAnchors", function() pcall(bagsAlong) end)
	end
	-- another window of the damage meter
	if type(DamageMeter) == "table" and type(DamageMeter.SetupSessionWindow) == "function" then
		hooksecurefunc(DamageMeter, "SetupSessionWindow", function()
			visit(DamageMeter)
			if ns.db then metersNow() end
		end)
	end
	ns.on("PLAYER_REGEN_DISABLED", function() if dragging then stop(dragging) end end) -- still allowed at this moment
	ns.on("PLAYER_REGEN_ENABLED", function()
		if not missed then return end
		missed = false
		scan()
	end)
	local ticks = 0
	C_Timer.NewTicker(0.5, function()
		addons()
		ticks = ticks + 1
		if ticks % 4 == 0 and not InCombatLockdown() then visitOpen() end
	end)
	-- A window that opens may have got tabs since (the bank's, a profession's): one more look at that window only.
	if type(ShowUIPanel) == "function" then
		hooksecurefunc("ShowUIPanel", function(frame)
			local entry = frame ~= nil and known[frame]
			if entry then pcall(dress, frame, entry) end
		end)
	end
end

ns.Windows = ns.module("Windows", {
	setup = setup,
	apply = function()
		scan()
		settle()
		metersNow()
	end,
	-- A window of an addon (our own settings window): the same look as the game's.
	dress = function(frame) pcall(dressAddon, frame) end,
	-- Every window back where the game puts it.
	bags = function() pcall(bagsAlong) end,
	putBack = function()
		ns.db.windows = {}
		settle()
	end,
})

PWui.Window = function(frame) pcall(dressAddon, frame) end
