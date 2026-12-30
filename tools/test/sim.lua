-- A fake game: loads the addon's files in TOC order, fires PLAYER_LOGIN and walks scenarios. The frames here are named
-- and nested like WoW Forever's own (Gethe/wow-ui-source, branch forever), so a wrong path in the addon fails a scenario.
-- sim.js fills %DIR%, %FILES% and %ADDON%.
local dir, files, ADDON = "%DIR%", %FILES%, "%ADDON%"
local clock = 1000
local locale = "enUS" -- the game client's language; the last scenario logs in with another one
math.atan2 = math.atan2 or math.atan -- the game's Lua 5.1 has it
local frames, timers, errors = {}, {}, {}

local function expect(ok, what)
	if not ok then error("FAILED: " .. what, 2) end
	print("  ok  " .. what)
end

-- Every frame, texture and font string: methods are no-ops unless listed. Capitalized fields that templates provide
-- as child objects (button.Text, frame.TabSystem) must be nil, or code that does `if f.Text then f.Text:SetText()`
-- calls a function as a table.
local FIELDS = { Text = true, TabSystem = true, NineSlice = true, Bg = true, TitleText = true, CloseButton = true }
local frameStub
local function made(parent, kind)
	local f = frameStub()
	f._parent, f._type = parent, kind
	return f
end
function frameStub(name)
	local f = { _name = name }
	frames[#frames + 1] = f
	return setmetatable(f, { __index = function(_, k)
		if k == "SetScript" then return function(self, ev, fn) self["_" .. ev] = fn end end
		if k == "GetScript" then return function(self, ev) return self["_" .. ev] end end
		if k == "HookScript" then return function(self, ev, fn)
			local old = self["_" .. ev]
			self["_" .. ev] = function(...) if old then old(...) end fn(...) end
		end end
		if k == "RegisterEvent" then return function(self, ev) self._events = self._events or {}; self._events[ev] = true end end
		if k == "UnregisterEvent" then return function(self, ev) if self._events then self._events[ev] = nil end end end
		if k == "CreateTexture" then return function(self, _, layer, _, sub)
			local t = made(self, "Texture")
			t._layer = (layer or "ARTWORK") .. " " .. (sub or 0)
			return t
		end end
		if k == "CreateMaskTexture" then return function(self) return made(self, "MaskTexture") end end
		if k == "CreateFontString" then return function(self) return made(self, "FontString") end end
		if k == "CreateAnimationGroup" then return function(self) return made(self, "AnimationGroup") end end
		if k == "CreateAnimation" then return function(self) return made(self, "Animation") end end
		if k == "Play" or k == "Stop" then return function(self) self._playing = k == "Play" end end
		if k == "SetStatusBarTexture" then return function(self, t) self._fill = t end end
		if k == "GetStatusBarTexture" then return function(self) return self._fill end end
		if k == "GetObjectType" then return function(self) return self._type or "Frame" end end
		if k == "SetParent" then return function(self, p) self._parent = p end end
		if k == "IsObjectType" then return function(self, t) return self._kind == t or (self._type or "Frame") == t end end
		if k == "GetParent" then return function(self) return self._parent end end
		if k == "SetText" then return function(self, s) self._text = s end end
		if k == "GetText" then return function(self) return self._text end end
		if k == "SetAttribute" then return function(self, a, v) self["@" .. a] = v end end
		if k == "GetAttribute" then return function(self, a) return self["@" .. a] end end
		if k == "SetPoint" then return function(self, ...) self._point = { ... } end end
		if k == "GetPoint" then return function(self)
			local p = self._point or { "CENTER", nil, "CENTER", 0, 0 }
			return p[1], p[2], p[3], p[4], p[5]
		end end
		if k == "SetFrameLevel" then return function(self, v) self._level = v end end
		if k == "GetFrameLevel" then return function(self) return self._level or 1 end end
		if k == "SetFrameStrata" then return function(self, v) self._strata = v end end
		if k == "GetFrameStrata" then return function(self) return self._strata or "MEDIUM" end end
		if k == "RegisterUnitEvent" then return function(self, ev, unit)
			self:RegisterEvent(ev)
			self._units = self._units or {}
			self._units[ev] = unit
		end end
		if k == "UnregisterAllEvents" then return function(self) self._events, self._units = nil, nil end end
		if k == "SetFormattedText" then return function(self, s, ...) self._text, self._with = s, { ... } end end
		if k == "SetMinMaxValues" then return function(self, _, most) self._most = most end end
		if k == "EnableMouse" then return function(self, on) self._mouse, self._click, self._motion = on, on, on end end
		if k == "SetMouseClickEnabled" then return function(self, on) self._click = on end end
		if k == "SetMouseMotionEnabled" then return function(self, on) self._motion = on end end
		if k == "IsMouseClickEnabled" then return function(self) return self._click ~= false end end
		if k == "IsMouseMotionEnabled" then return function(self) return self._motion ~= false end end
		if k == "SetAlphaFromBoolean" then return function(self, v, yes, no) self._alphaBy = { v, yes, no } end end
		if k == "SetIgnoreParentAlpha" then return function(self, on) self._ownAlpha = on end end
		if k == "GetWidth" or k == "GetHeight" then return function() return 100 end end
		if k == "GetLeft" then return function(self) return self._left or 100 end end
		if k == "GetTop" then return function(self) return self._top or 100 end end
		if k == "GetRect" then return function(self) -- left, bottom, width, height
			if self._rect then return self._rect[1], self._rect[2], self._rect[3], self._rect[4] end
		end end
		if k == "GetAtlas" then return function(self) return self._atlas end end
		if k == "GetTexture" then return function(self) return self._file end end
		if k == "GetNumPoints" then return function(self) return self._point and 1 or 0 end end
		if k == "SetMovable" then return function(self, v) self._movable = v end end
		if k == "IsMovable" then return function(self) return self._movable == true end end
		if k == "StartMoving" then return function(self) self._moving = true end end
		if k == "StopMovingOrSizing" then return function(self) self._moving = nil end end
		if k == "SetEnabled" then return function(self, v) self._enabled = v end end
		if k == "SetTexture" then return function(self, t) self._file, self._atlas = t, nil end end
		if k == "SetTexCoord" then return function(self, ...) self._coords = { ... } end end
		if k == "IsShown" or k == "IsVisible" then return function(self) return self._shown end end
		if k == "Show" or k == "Hide" then return function(self) -- like the game: OnShow / OnHide only when it changes
			local on = k == "Show"
			if (self._shown or false) == on then self._shown = on return end -- never shown and hidden: hidden, for sure
			self._shown = on
			local fn = self[on and "_OnShow" or "_OnHide"]
			if fn then fn(self) end
		end end
		if k == "SetShown" then return function(self, v) if v then self:Show() else self:Hide() end end end
		if k == "GetName" then return function(self) return self._name end end
		if k == "GetChildren" or k == "GetRegions" then return function() end end
		-- what the addon changes on the game's frames, recorded
		if k == "SetVertexColor" then return function(self, r, g, b, a) self._color = { r, g, b, a or 1 } end end
		if k == "GetVertexColor" then return function(self)
			local c = self._color or { 1, 1, 1, 1 }
			return c[1], c[2], c[3], c[4]
		end end
		if k == "SetDesaturated" then return function(self, v) self._grey = v and true or false end end
		if k == "SetStatusBarColor" then return function(self, r, g, b) self._bar = { r, g, b } end end
		if k == "SetStatusBarDesaturated" then return function(self, v) self._barGrey = v and true or false end end
		if k == "SetTextColor" then return function(self, r, g, b) self._textColor = { r, g, b } end end
		if k == "SetFontObject" then return function(self, f) self._font = f end end
		if k == "GetFontObject" then return function(self) return self._font end end
		if k == "SetAlpha" then return function(self, a) self._alpha = a end end
		if k == "GetAlpha" then return function(self) return self._alpha or 1 end end
		if k == "SetScale" then return function(self, v) self._scale = v end end
		if k == "GetScale" then return function(self) return self._scale or 1 end end
		if k == "GetEffectiveScale" then return function(self) return self._eff or 1 end end
		if k == "GetCenter" then return function(self)
			if self._center then return self._center[1], self._center[2] end
		end end
		if k == "ClearAllPoints" then return function(self) self._point = nil; self._cleared = (self._cleared or 0) + 1 end end
		if k == "SetAtlas" then return function(self, a) self._atlas = a end end
		if k == "SetGradient" then return function(self, ...) self._gradient = { ... } end end
		if k == "SetSize" then return function(self, w, h) self._size = { w, h } end end
		if k == "SetWidth" then return function(self, w) self._wide = w end end
		if k == "GetSize" then return function(self) if self._size then return self._size[1], self._size[2] end return 100, 100 end end
		if k == "AddMaskTexture" then return function(self, m) self._mask = m end end
		if k == "RemoveMaskTexture" then return function(self) self._mask = nil end end
		if k == "SetDrawLayer" then return function(self, layer, sub) self._layer = layer .. " " .. (sub or 0) end end
		if k == "SetChecked" then return function(self, v) self._checked = v and true or false end end
		if k == "GetChecked" then return function(self) return self._checked end end
		if k == "SetValue" then return function(self, v) -- like the game: the script runs
			self._value = v
			if self._OnValueChanged then self._OnValueChanged(self, v) end
		end end
		if k == "GetValue" then return function(self) return self._value end end
		if FIELDS[k] or not k:match("^%u") then return nil end
		return function() end
	end })
end

local function tex() return made(nil, "Texture") end
local function text() return made(nil, "FontString") end
local function same(c, r, g, b)
	return c ~= nil and math.abs(c[1] - r) < 0.001 and math.abs(c[2] - g) < 0.001 and math.abs(c[3] - b) < 0.001
end

-- Fires an event at every frame that registered it, like the game.
local function fire(event, ...)
	for _, f in ipairs(frames) do
		local only = f._units and f._units[event]
		if f._events and f._events[event] and f._OnEvent and (not only or only == ...) then f._OnEvent(f, event, ...) end
	end
end

-- Runs the C_Timer callbacks queued so far (and the ones they queue), at most `rounds` times.
local function runTimers(rounds)
	for _ = 1, rounds or 5 do
		local now = timers
		timers = {}
		if #now == 0 then return end
		for _, fn in ipairs(now) do
			local ok, err = pcall(fn)
			if not ok then error("TIMER ERROR: " .. tostring(err), 0) end -- (the game shows it: the run fails)
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The game API the addon uses

GetTime = function() return clock end
GetLocale = function() return locale end
time, date = os.time, os.date
local addonMade = {} -- the names addons gave their frames
CreateFrame = function(kind, name, parent, template)
	local f = frameStub(name)
	if name then addonMade[name] = true end
	f._parent, f._kind, f._template = parent, kind, template
	if template and template:find("^Secure") then -- protected: an addon cannot touch these in a fight, the game can
		for _, k in ipairs({ "Show", "Hide", "SetPoint", "ClearAllPoints", "SetSize", "SetScale", "SetAttribute" }) do
			local plain = f[k]
			f[k] = function(...)
				if InCombatLockdown() and not theGame then error("ADDON_ACTION_BLOCKED " .. k, 0) end
				return plain(...)
			end
		end
	end
	if kind == "DropdownButton" then -- the game's menu: `list` is what it offers, its text is the one picked
		f.SetupMenu = function(self, generator) self.generator = generator; self:GenerateMenu() end
		f.GenerateMenu = function(self)
			self.list = {}
			self.generator(self, { CreateRadio = function(_, label, isPicked, pick, data)
				self.list[label] = function() pick(data); self:GenerateMenu() end
				if isPicked(data) then self._text = label end
			end })
		end
	end
	if name then _G[name] = f end
	return f
end
-- The game's tabs, as in Blizzard_SharedXML/Shared/TabSystem
Mixin = function(object, ...)
	for _, mixin in ipairs({ ... }) do for k, v in pairs(mixin) do object[k] = v end end
	return object
end
TabSystemMixin = { OnLoad = function(self)
	expect(self.tabTemplate == "TabSystemTopButtonTemplate" and self.minTabWidth <= self.maxTabWidth, "the tabs' look and width are set before they load")
	self.tabs = {}
	self.AddTab = function(_, label) self.tabs[#self.tabs + 1] = label; return #self.tabs end
	self.SetTabSelectedCallback = function(_, fn) self.click = fn end
	self.SetTabVisuallySelected = function(_, id) self.lit = id end
end }
TabSystemOwnerMixin = {
	OnLoad = function(self) self.elements = {} end,
	SetTabSystem = function(self, tabs) self.tabSystem = tabs; tabs:SetTabSelectedCallback(function(id) self:SetTab(id) end) end,
	AddNamedTab = function(self, label, ...)
		local id = self.tabSystem:AddTab(label)
		self.elements[id] = { ... }
		return id
	end,
	SetTab = function(self, id)
		for other, list in pairs(self.elements) do
			for _, f in ipairs(list) do if other ~= id then f:Hide() end end
		end
		for _, f in ipairs(self.elements[id]) do f:Show() end
		self.tabSystem:SetTabVisuallySelected(id)
	end,
}
UIParent, GameTooltip = frameStub("UIParent"), frameStub("GameTooltip")
UISpecialFrames, StaticPopupDialogs = {}, {}
local popups = {}
StaticPopup_Show = function(which) popups[#popups + 1] = which end
tinsert, unpack = table.insert, unpack or table.unpack
local combat = false
local tick -- what the addon runs twice a second
InCombatLockdown = function() return combat end
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end, NewTicker = function(_, fn) timers[#timers + 1] = fn; tick = fn end }
-- The addon prints what went wrong in an event or a module instead of throwing: here that fails the run.
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m)
	print("  [chat] " .. m)
	if m:find("Error (", 1, true) then errors[#errors + 1] = m end
end }
SlashCmdList = {}
IsShiftKeyDown = function() return false end
ReloadUI = function() end
local hooked = {} -- what the addon hung on the game's functions, in order
hooksecurefunc = function(a, b, c)
	local t, name, fn = _G, a, b
	if type(a) == "table" then t, name, fn = a, b, c end
	local old = t[name]
	if type(old) ~= "function" then error("hooksecurefunc: no function " .. tostring(name), 2) end
	local new = function(...)
		local r = { old(...) }
		fn(...)
		return unpack(r)
	end
	t[name] = new
	hooked[#hooked + 1] = { t, name, old, new }
end
-- A login begins without the hooks of the one before it. (They would all still answer, each login more of them.)
local function logOut()
	for i = #hooked, 1, -1 do
		local h = hooked[i]
		if h[1][h[2]] == h[4] then h[1][h[2]] = h[3] end
		hooked[i] = nil
	end
end
C_Texture = { GetAtlasInfo = function(name) return { file = name } end }
local picker -- what the game's colour picker was opened with
ColorPickerFrame = { SetupColorPickerAndShow = function(_, info) picker = info end, GetColorRGB = function() return picker.r, picker.g, picker.b end }

-- units
local units = {
	player = { player = true, class = "MAGE", online = true },
}
UnitExists = function(u) return units[u] ~= nil end
UnitIsPlayer = function(u)
	if units[u].secret then error("secret value") end
	return units[u].player == true
end
UnitAffectingCombat = function(u) return units[u] ~= nil and units[u].fighting == true end
UnitIsConnected = function(u) return units[u].online ~= false end
UnitClassBase = function(u) return units[u].class end
UnitClass = function(u) return "Class", units[u].class end
UnitReaction = function(u) return units[u].reaction end
UnitPlayerControlled = function(u) return units[u].player == true end
UnitIsTapDenied = function(u) return units[u].tapped == true end
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 }, ROGUE = { r = 1, g = 0.96, b = 0.41 } }
FACTION_BAR_COLORS = { [2] = { r = 0.8, g = 0.3, b = 0.22 }, [4] = { r = 0.9, g = 0.7, b = 0 }, [5] = { r = 0, g = 0.6, b = 0.1 } }

-- unit frames, as in Blizzard_UnitFrame
local function healthBar(unit)
	local b = frameStub()
	b.unit, b._fill = unit, made(b, "Texture")
	b._fill._atlas = "UI-HUD-UnitFrame-TargetofTarget-PortraitOn-Bar-Health"
	return b
end
-- A region with all of its points, not only the last. held: it is protected (the health and mana bars and their boxes are,
-- each by its own template), so an addon cannot move it in a fight; the game can.
local byGame = false
local function pinned(held)
	local f = frameStub()
	f.points = {}
	local function free() if held and combat and not byGame then error("ADDON_ACTION_BLOCKED", 0) end end
	f.SetPoint = function(self, point, on, onPoint, x, y)
		free()
		if type(on) == "number" then on, onPoint, x, y = nil, point, on, onPoint end
		self.points[point] = { on, onPoint, x, y }
	end
	f.ClearAllPoints = function(self) free(); self.points = {} end
	f.GetNumPoints = function(self)
		local n = 0
		for _ in pairs(self.points) do n = n + 1 end
		return n
	end
	f.GetPoint = function(self)
		local point, p = next(self.points)
		if point then return point, p[1], p[2], p[3], p[4] end
	end
	f.GetHeight = function(self) return self.high or 100 end
	f.SetHeight = function(self, h) free(); self.high = h end
	f.SetSize = function(self, _, h) free(); self.high = h end
	return f
end
local function healthBox(unit)
	local bar = pinned(true)
	bar.unit, bar.high = unit, 20
	bar._fill = made(bar, "Texture")
	bar._fill._atlas = unit == "player" and "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health" or "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health"
	local box = pinned(true)
	box.HealthBar, box.HealthBarMask = bar, pinned()
	box.LeftText, box.RightText, box.HealthBarText, box.DeadText, box.UnconsciousText = pinned(), pinned(), pinned(), pinned(), pinned()
	box.LeftText:SetPoint("LEFT", box, "LEFT", 2, 0)
	box.RightText:SetPoint("RIGHT", box, "RIGHT", -2, 0)
	return box
end
-- The bar of mana, rage or energy: 10 high, cut by a shape of 16 that begins 3 above it.
local function manaBar(...)
	local bar = pinned(true)
	bar.high = 10
	bar:SetPoint(...)
	bar.ManaBarMask, bar.FullPowerFrame = pinned(), pinned()
	bar.ManaBarMask.high = 16
	bar.ManaBarMask:SetPoint("TOPLEFT", bar, "TOPLEFT", -2, 3)
	bar.LeftText, bar.RightText, bar.ManaBarText = pinned(), pinned(), pinned()
	return bar
end
UnitFrameHealthBar_Update = function() end
-- The game draws the face of the unit; a frame's portrait and unit are fields it sets itself (UnitFrame_Initialize).
UnitFramePortrait_Update = function(f)
	if f.portrait then f.portrait._atlas = "face of " .. tostring(f.unit) end
end
PlayerFrame = frameStub("PlayerFrame")
PlayerFrame.unit, PlayerFrame.portrait = "player", tex()
PlayerFrame.PlayerFrameContainer = frameStub()
PlayerFrame.PlayerFrameContainer.FrameTexture, PlayerFrame.PlayerFrameContainer.FrameFlash = tex(), tex()
PlayerFrame.PlayerFrameContainer.PlayerPortraitMask = tex()
PlayerFrame.PlayerFrameContainer.FrameTexture._atlas = "UI-HUD-UnitFrame-Player-PortraitOn"
PlayerFrame.PlayerFrameContainer.PlayerPortrait = PlayerFrame.portrait
PlayerFrame.PlayerFrameContainer.AlternatePowerFrameTexture = tex()
PlayerFrame.PlayerFrameContainer.AlternatePowerFrameTexture._atlas = "UI-HUD-UnitFrame-Player-PortraitOn-ClassResource"
PlayerFrame.PlayerFrameContainer.AlternatePowerFrameTexture:Hide()
-- Several frames in one table: the fields of it on a frame that can do what a frame does.
local function filled(fields)
	local f = frameStub()
	for k, v in pairs(fields) do f[k] = v end
	return f
end
PlayerFrame_ToVehicleArt = function() PlayerFrame.state = "vehicle" end
PlayerFrame_ToPlayerArt = function() PlayerFrame.state = "player"; PlayerBottomManagedFrameContainer:SetPoint("TOP", PlayerFrame, "BOTTOM", 30, 25) end
PlayerFrame.PlayerFrameContent = {
	PlayerFrameContentMain = filled({ HealthBarsContainer = healthBox("player"), LevelBackgroundCircle = tex(),
		ManaBarArea = { ManaBar = manaBar("TOPLEFT", nil, "TOPLEFT", 87, -61) },
		StatusTexture = tex(), HitIndicator = filled({ HitText = text() }), PvpBackgroundIcon = tex() }),
	PlayerFrameContentContextual = { PlayerRestLoop = filled({ RestTexture = tex() }), PVPIcon = tex(), PlayerPortraitCornerIcon = tex(), AttackIcon = tex() },
}
PlayerName, PlayerLevelText, PlayerPVPTimerText = text(), text(), text()
GameFontNormalSmall, GameFontNormalSmallOutline = { "small" }, { "small, with an edge" }
PlayerFrame_UpdateHealthBarVisuals = function()
	local box = PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.HealthBarsContainer
	byGame = true
	box.HealthBar:SetHeight(20)
	box.HealthBar:ClearAllPoints()
	box.HealthBar:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 3)
	box.HealthBarMask:SetHeight(32)
	box.HealthBarMask:SetPoint("TOPLEFT", box.HealthBar, "TOPLEFT", -2, 6)
	byGame = false
end
PlayerFrame_UpdateManaBarVisuals = function()
	local bar = PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.ManaBarArea.ManaBar
	byGame = true
	bar:SetHeight(10)
	bar:SetPoint("TOPLEFT", 87, -61)
	bar.ManaBarMask.high = 16
	byGame = false
end
PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.PvpBackgroundIcon._scale = 0.8
local playerArt = PlayerFrame.PlayerFrameContainer.FrameTexture
local playerBar = PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.HealthBarsContainer.HealthBar
local playerGlow = PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.StatusTexture
-- Your target and your focus are built from one template, each with the small frame of its own target.
local function targetLike(name, unit)
	local f = frameStub(name)
	f.unit, f.portrait = unit, tex()
	local art = frameStub()
	art.FrameTexture, art.Flash, art.Portrait, art.BossPortraitFrameTexture = tex(), tex(), f.portrait, tex()
	art.FrameTexture._atlas = "UI-HUD-UnitFrame-Target-PortraitOn"
	f.TargetFrameContainer = art
	f.AnchorAuraContainer = function(self)
		local top = self.buffsOnTop
		self.TargetFrameContent.TargetFrameContentContextual.Auras:SetPoint(top and "BOTTOMLEFT" or "TOPLEFT", art.FrameTexture, top and "TOPLEFT" or "BOTTOMLEFT", 5, top and -10 or 9)
	end
	-- As Camelot does it at every change of target: how tall the bar is it leaves alone.
	f.UpdateHealthBarVisuals = function(self)
		local box = self.TargetFrameContent.TargetFrameContentMain.HealthBarsContainer
		byGame = true
		box.HealthBar:ClearAllPoints()
		box.HealthBar:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 3)
		box:SetHeight(15)
		box:SetPoint("BOTTOMRIGHT", art, "LEFT", 147, -9)
		box.RightText:SetPoint("RIGHT", -3, 0)
		box.HealthBarMask.high = 32
		box.HealthBarMask:SetPoint("TOPLEFT", -1, 9)
		byGame = false
	end
	f.TargetFrameContent = {
		TargetFrameContentMain = filled({ HealthBarsContainer = healthBox(unit), Name = text(), LevelText = text(),
			LevelBackgroundCircle = tex(), ReputationColor = tex() }),
		TargetFrameContentContextual = { HighLevelTexture = tex(), PvpBackgroundIcon = tex(), PvpIcon = tex(), Auras = frameStub() },
	}
	art.BossPortraitFrameTexture:Hide()
	-- What kind of creature it is: the picture of its frame, and the dragon of an elite, a boss or a rare one.
	f.CheckClassification = function(self)
		local dragon = self.dragon -- (a test sets it) { atlas, x, y }
		if dragon then
			art.BossPortraitFrameTexture:SetAtlas(dragon[1])
			art.BossPortraitFrameTexture:SetPoint("TOPRIGHT", art, "TOPRIGHT", dragon[2], dragon[3])
		end
		art.BossPortraitFrameTexture:SetShown(dragon ~= nil)
	end
	f.TargetFrameContent.TargetFrameContentContextual.PvpBackgroundIcon._scale = 0.8
	f:AnchorAuraContainer()
	f.TargetFrameContent.TargetFrameContentMain.ManaBar = manaBar("TOPRIGHT", f.TargetFrameContent.TargetFrameContentMain.HealthBarsContainer, "BOTTOMRIGHT", 4, -1)
	f.CheckFaction = function() end
	local tot = frameStub(name .. "ToT")
	tot._parent = f
	tot.unit, tot.portrait = unit .. "target", tex()
	tot.FrameTexture, tot.HealthBar, tot.Name = tex(), healthBar(unit .. "target"), text()
	f.totFrame = tot
	_G[name] = f
	return f
end
targetLike("TargetFrame", "target")
targetLike("FocusFrame", "focus")
-- The game's: a small focus frame is drawn at 75%, its target scaled back up and hung a little further out.
FocusFrame.SetSmallSize = function(self, small)
	self.smallSize = small
	self:SetScale(small and 0.75 or 1)
	self.totFrame:SetScale(small and 1.333 or 1)
	self.totFrame:SetPoint("TOPRIGHT", self, "BOTTOMRIGHT", small and 20 or 12, small and 8 or 10)
end
-- Edit Mode's frames: SetScale and SetPoint take notes on the frame there (an addon must not), the plain ones are the
-- ...Base; a new scale leaves the frame where it is. gameSize: its own "Frame Size".
local gameSize, notes = { PlayerFrame = 1, TargetFrame = 1, FocusFrame = 1, PetFrame = 1 }, 0
for name in pairs(gameSize) do
	local f = _G[name] or frameStub(name)
	_G[name] = f
	f.SetScaleBase, f.SetPointBase = f.SetScale, f.SetPoint
	f.SetScale = function(self, to)
		local from = self:GetScale()
		notes = notes + 1
		self:SetScaleBase(to)
		if self._point then
			local p = self._point
			self:SetPointBase(p[1], p[2], p[3], p[4] * from / to, p[5] * from / to)
		end
	end
	f.SetPoint = function(self, ...) notes = notes + 1; self:SetPointBase(...) end
	f.UpdateSystemSettingFrameSize = function(self)
		if self.smallSize then return end
		self:SetScale(gameSize[name])
		if self == PlayerFrame then PetFrame:UpdateSystemSettingFrameSize() end
	end
end
-- Where Edit Mode has the two, in the screen's units. dragTo: what is left after the player dropped one somewhere.
UIParent.GetCenter = function() return 800, 450 end
UIParent.GetWidth, UIParent.GetHeight = function() return 1600 end, function() return 900 end
UIParent.GetBottom = function() return 0 end
for name, x in pairs({ PlayerFrame = -300, TargetFrame = 300 }) do
	local f, corner = _G[name], x < 0 and "BOTTOMRIGHT" or "BOTTOMLEFT"
	f.systemInfo = { anchorInfo = { point = corner, relativeTo = "UIParent", relativePoint = "BOTTOM", offsetX = x, offsetY = 250 } }
	f.ApplySystemAnchor = function(self)
		local a = self.systemInfo.anchorInfo
		self:SetPoint(a.point, a.relativeTo, a.relativePoint, a.offsetX / self:GetScale(), a.offsetY / self:GetScale())
	end
	f.OnSystemPositionChange = function() end
	f.ResetToDefaultPosition = function(self)
		self.systemInfo.anchorInfo.offsetX, self.systemInfo.anchorInfo.offsetY = x, 250
		self:ApplySystemAnchor()
	end
	f.GetEffectiveScale = function(self) return self._eff or self:GetScale() end
	-- its sides, from its point: both frames are 232 x 100
	local function side(self) return (800 + self._point[4] * self:GetScale()) / self:GetScale() end
	f.GetRight = function(self) return x < 0 and side(self) or side(self) + 232 end
	f.GetLeft = function(self) return x < 0 and side(self) - 232 or side(self) end
	f.GetBottom = function(self) return self._point[5] end
	f.GetTop = function(self) return self._point[5] + 100 end
end
UIParent.GetTop = function() return 900 end
PlayerBottomManagedFrameContainer = frameStub("PlayerBottomManagedFrameContainer")
GetPlayerBottomManagedFrameContainer = function() return PlayerBottomManagedFrameContainer end
PetFrame._parent = PlayerBottomManagedFrameContainer
PetFrame.UpdateSystemSettingFrameSize = function(self) self:SetScale(gameSize.PetFrame / PlayerFrame:GetScale()) end
PlayerFrame:SetPointBase("BOTTOMRIGHT", UIParent, "BOTTOM", -300, 250)
TargetFrame:SetPointBase("BOTTOMLEFT", UIParent, "BOTTOM", 300, 250)
local targetBar = TargetFrame.TargetFrameContent.TargetFrameContentMain.HealthBarsContainer.HealthBar
local targetName = TargetFrame.TargetFrameContent.TargetFrameContentMain.Name
local tot, focusTot = TargetFrame.totFrame, FocusFrame.totFrame
PetFrameTexture, PetFrameHealthBar, PetName = tex(), healthBar("pet"), text()
PartyFrame = frameStub("PartyFrame")
PartyFrame.Selection = frameStub()
PartyFrame.Background = frameStub()
PartyFrame.UpdateSystemSettingFrameSize = function() end
PartyFrame.UpdatePartyMemberBackground = function() end
-- What the game shows and hides by itself, in a fight too: units that are there, and a frame by a macro condition.
theGame = false
local watched, driven, inRaid = {}, {}, false
RegisterUnitWatch = function(f) watched[f] = true end
UnregisterUnitWatch = function(f) watched[f] = nil end
RegisterStateDriver = function(f, what, condition) driven[f] = { what, condition } end
UnregisterStateDriver = function(f) driven[f] = nil end
UpdateRaidAndPartyFrames = function() end
local function gameWatches()
	theGame = true
	for f in pairs(watched) do f:SetShown(UnitExists(f:GetAttribute("unit"))) end
	for f in pairs(driven) do f:SetShown(not inRaid and UnitExists("party1")) end
	theGame = false
end
-- Values the game hides from addons: nothing can be done with one but hand it on.
local function hush() error("a secret value was used", 0) end
local HIDDEN = setmetatable({ isSecret = true }, { __lt = hush, __le = hush, __add = hush, __concat = hush, __sub = hush, __mul = hush, __div = hush })
issecretvalue = function(v) return rawequal(v, HIDDEN) end
local cvars = { statusText = "1", statusTextDisplay = "BOTH" }
GetCVar = function(name) return cvars[name] end
UnitHealth = function() return HIDDEN end
UnitHealthMax = function() return 2400 end
UnitLevel = function(u) return units[u].level or 0 end
local asCurve -- the curve of the last question
UnitHealthPercent = function(_, _, curve)
	asCurve = curve
	return HIDDEN
end
UnitIsFriend = function(_, u) return units[u].friend == true end
UnitGetIncomingHeals = function() return HIDDEN end
AbbreviateNumbers = function(v) return v end
UnitPower, UnitPowerMax = function() return 60 end, function() return 100 end
UnitPowerType = function(u) return 0, units[u].power or "MANA" end
UnitName = function(u) return units[u].name or u end
UnitIsGhost = function() return false end
UnitIsDeadOrGhost = function(u) return units[u].dead == true end
UnitIsGroupLeader = function(u) return units[u].leader == true end
UnitGroupRolesAssignedEnum = function(u) return units[u].role end
UnitThreatSituation = function(u) return units[u].threat end
UnitPhaseReason = function(u) return units[u].phase end
UnitInRange = function() return HIDDEN, HIDDEN end
GetRaidTargetIndex = function(u) return units[u].mark end
SetRaidTargetIconTexture = function(t, i) t._mark = i end
GetThreatStatusColor = function() return 1, 0, 0 end
GetReadyCheckStatus = function(u) return units[u].ready end
SetPortraitTexture = function(t, u) t._atlas = "face of " .. u end
C_CurveUtil = { CreateCurve = function()
	return { points = {}, AddPoint = function(self, x, y) self.points[#self.points + 1] = { x, y } end }
end,
	EvaluateColorValueFromBoolean = function(v, yes, no) return { v, yes, no } end }
C_UnitAuras = {
	GetUnitAuraInstanceIDs = function(u, _, most)
		if units[u].hushed then error("no access") end
		local ids = {}
		for id in ipairs(units[u].debuffs or {}) do if id <= most then ids[id] = id end end
		return ids
	end,
	GetAuraDataByAuraInstanceID = function(u, id) return units[u].debuffs[id] end,
	GetAuraApplicationDisplayCount = function() return HIDDEN end,
	GetAuraDuration = function() return {} end,
}
local function member(unit)
	local m = frameStub()
	m.Texture, m.Name = tex(), text()
	m.HealthBarContainer = { HealthBar = healthBar(unit) }
	m.ManaBar, m.NotPresentIcon, m.AuraFrameContainer, m.PetFrame = frameStub(), frameStub(), frameStub(), frameStub()
	m.ManaBar._click = false -- (one that only looks where the mouse is stays so)
	m.AuraFrameContainer:SetPoint("TOPLEFT", m, "TOPLEFT", 48, -43)
	m.PetFrame.HealthBar, m.PetFrame.AuraFrameContainer = frameStub(), frameStub()
	m.UpdateOnlineStatus = function(self) -- the game's: grey while offline
		self.HealthBarContainer.HealthBar:SetStatusBarDesaturated(not UnitIsConnected(unit))
	end
	return m
end

-- action bars, as in Blizzard_ActionBar
local ranges = {} -- action slot -> false while its target is out of range (nil: the game cannot say)
C_ActionBar = { IsUsableAction = function() return true, false end, IsActionInRange = function(a) return ranges[a] end }
ActionButton_UpdateRangeIndicator = function() end
for i = 1, 12 do
	local b = frameStub("ActionButton" .. i)
	b.NormalTexture, b.SlotArt, b.icon, b.Name, b.HotKey, b.action = tex(), tex(), tex(), text(), text(), i
	b.UpdateUsable = function(self) self.icon:SetVertexColor(1, 1, 1) end
	b.SlotBackground, b.IconMask, b.container, b.index = tex(), tex(), frameStub(), i
	b.container.GetWidth, b.container.GetHeight = function() return 45 end, function() return 45 end
	b.icon._mask = b.IconMask
	b.NormalTexture:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
	b.UpdateButtonArt = function(self) -- the game's: the frame again, in its own size
		self.NormalTexture:SetAtlas("UI-HUD-ActionBar-IconFrame")
		self.NormalTexture:SetSize(46, 45)
	end
	b:UpdateButtonArt()
	_G["ActionButton" .. i] = b
end
PetActionButton1 = frameStub("PetActionButton1")
PetActionButton1.NormalTexture, PetActionButton1.icon = tex(), tex()
ActionButton2.PushedTexture = tex()
local totemButton = frameStub("MultiCastActionButton1") -- a button with an action that is not on our list
totemButton.icon, totemButton.action = tex(), 133
local activeDividers = {}
local function divider()
	local a, b = tex(), tex()
	return { GetRegions = function() return a, b end, a = a, SetAlpha = function(self, v) self._alpha = v end }
end
MainActionBar = frameStub("MainActionBar")
MainActionBar.BorderArt = tex()
MainActionBar.EndCaps = { LeftEndCap = { Texture = tex() }, RightEndCap = { Texture = tex() } }
MainActionBar.HorizontalDividersPool = { EnumerateActive = function() return pairs(activeDividers) end }
MainActionBar.UpdateDividers = function() end
-- The bar shows the containers of its places, a button in one only while it has something in it.
local function barOf(bar, prefix, count)
	bar.actionButtons = {}
	for i = 1, 12 do bar.actionButtons[i] = _G[prefix .. i] end
	bar.count = count
	bar.UpdateShownButtons = function(self)
		self.shownButtonContainers = {}
		for i, b in ipairs(self.actionButtons) do
			b.container:SetShown(i <= self.count)
			if i <= self.count then self.shownButtonContainers[i] = b.container end
		end
	end
	bar.numRows, bar.isHorizontal, bar.addButtonsToRight, bar.addButtonsToTop = 1, true, true, true
	bar.minButtonPadding, bar.buttonPadding = 2, 2
	bar.UpdateGridLayout = function(self) -- the game's, with the gap of Edit Mode
		for i, c in ipairs(self.shownButtonContainers) do
			c:ClearAllPoints()
			c:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", (i - 1) * (45 + self.buttonPadding), 0)
		end
	end
	bar:UpdateShownButtons()
	bar:Show()
	return bar
end
barOf(MainActionBar, "ActionButton", 12)
-- a second bar, standing: two columns on the right of the screen
for i = 1, 12 do
	local b = frameStub("MultiBarRightButton" .. i)
	b.SlotArt, b.SlotBackground, b.container = tex(), tex(), frameStub()
	b.container.GetWidth, b.container.GetHeight = function() return 45 end, function() return 45 end
	_G["MultiBarRightButton" .. i] = b
end
MultiBarRight = barOf(frameStub("MultiBarRight"), "MultiBarRightButton", 12)
MultiBarRight.numRows, MultiBarRight.isHorizontal, MultiBarRight.addButtonsToRight, MultiBarRight.addButtonsToTop = 2, false, false, false
MainActionBar._rect, MultiBarRight._rect = { 700, 40, 562, 45 }, { 1800, 200, 100, 600 }
MainActionBar.BorderArt:Show()
MainActionBar.UpdateEndCaps = function(self) -- the game's: by faction, every time
	self.EndCaps.LeftEndCap.Texture:SetAtlas("ui-hud-actionbar-gryphon-left")
	self.EndCaps.RightEndCap.Texture:SetAtlas("ui-hud-actionbar-gryphon-right")
end
MainActionBar:UpdateEndCaps()
UnitFactionGroup = function() return "Alliance" end

-- the bag bar, the micro menu and a vehicle's bar
local bagDivider = { GetRegions = function(self) return self.a end, a = tex() }
BagsBar = frameStub("BagsBar")
BagsBar.BorderArt = tex()
BagsBar.VerticalDividersPool = { EnumerateActive = function() return pairs({ [bagDivider] = true }) end }
BagsBar.UpdateDividers = function() end
local function itemButton(name)
	local b = frameStub(name)
	b.icon, b.normal, b.pushed = tex(), tex(), tex()
	b.GetNormalTexture = function(self) return self.normal end
	b.GetPushedTexture = function(self) return self.pushed end
	_G[name] = b
	return b
end
itemButton("MainMenuBarBackpackButton"); itemButton("CharacterBag0Slot")
MicroMenu = frameStub("MicroMenu")
MicroMenu.BorderArt, MicroMenu.BackgroundArt = tex(), tex()
CharacterMicroButton = itemButton("CharacterMicroButton")
CharacterMicroButton.Background, CharacterMicroButton.PushedBackground = tex(), tex()
OverrideActionBar = frameStub("OverrideActionBar")
local vehicleArt = tex()
OverrideActionBar.GetRegions = function() return vehicleArt end
-- Cast bars, as in Blizzard_UIPanels_Game: the icon is shown by the game's own rule, and asked again at every cast.
local function castBar(unit, look)
	local b = frameStub()
	b.unit, b.look = unit, look
	b.Border, b.TextBorder, b.Background, b.BorderShield, b.Icon = tex(), tex(), tex(), tex(), tex()
	b.Icon.GetWidth = function(self) return self._size and self._size[1] or 20 end
	b.Icon.GetHeight = function(self) return self._size and self._size[2] or 20 end
	b.Icon:SetPoint("RIGHT", b, "LEFT", -2, -5)
	b.ShouldIconBeShown = function(self) return self.look == nil or self.look == "UNITFRAME" end
	b.UpdateIconShown = function(self) self.Icon:SetShown(self:ShouldIconBeShown()) end
	b.SetLook = function(self, to) self.look = to; self:UpdateIconShown() end
	b.UpdateShownState = function() end
	b.SetCastTimeTextShown = function(self, on) self.showCastTimeSetting = on end
	b:SetScript("OnEvent", function(self, event)
		if event == "UNIT_SPELLCAST_START" then
			self.casting = true
			self.Icon._file = "icon of the spell"
			self:UpdateIconShown()
		elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
			self.channeling = true
			self:UpdateIconShown()
		else
			self.casting, self.channeling = nil, nil
		end
	end)
	b:UpdateIconShown()
	return b
end
PlayerCastingBarFrame = castBar("player", "CLASSIC")
-- A target's hangs under its frame, further down with a target's target and with more than two rows of debuffs. Its script has
-- the function itself: a hook of the function does not see it.
local function hanging(frame, unit)
	local b = castBar(unit)
	b._parent = frame
	b.AdjustPosition = function(self)
		self:ClearAllPoints()
		if frame.rows then
			self:SetPoint("TOPLEFT", frame.rows, "BOTTOMLEFT", 18, -10)
		else
			self:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", frame.smallSize and 38 or 43, frame.haveToT and -46 or 5)
		end
	end
	b:SetScript("OnShow", b.AdjustPosition)
	b:Hide()
	b:AdjustPosition()
	return b
end
TargetFrame.spellbar, FocusFrame.spellbar = hanging(TargetFrame, "target"), hanging(FocusFrame, "focus")
UnitCastingDuration = function(unit) return { of = unit, left = "1.5" } end
UnitChannelDuration = function(unit) return { of = unit, left = "4.0" } end
C_StringUtil = { CreateNumericRuleFormatter = function() return { SetBreakpoints = function(self, list) self.format = list[1].format end } end }
C_DurationUtil = { CreateDurationTextBinding = function()
	local t = frameStub()
	t.SetFontString = function(self, line) self.line = line end
	t.SetDuration = function(self, d) self.duration = d end
	t.SetEnabled = function(self, on) self.on = on end
	t.UpdateFontString = function(self) if self.on then self.line:SetText(self.duration.left) end end
	return t
end }

-- buffs, as in Blizzard_BuffFrame
local function auraButton()
	local b = frameStub()
	b.Icon = tex()
	return b
end
BuffFrame = frameStub("BuffFrame")
BuffFrame.auraFrames = { auraButton(), { isAuraAnchor = true, Icon = frameStub() } }
BuffFrame.UpdateAuraButtons = function() end

-- experience and reputation, as in Blizzard_StatusTrackingBar; the minimap
local cvarText = false
local function trackingBar()
	local b = frameStub()
	b.OverlayFrame = frameStub()
	b.OverlayFrame.Text = text()
	b.UpdateTextVisibility = function(self) self.OverlayFrame.Text:SetShown(cvarText) end
	b.SetBarText = function(self, s) self.OverlayFrame.Text:SetText(s) end
	b.StatusBar = frameStub()
	b.StatusBar.fill, b.StatusBar.from, b.StatusBar.to = tex(), 0, 41400
	b.StatusBar.GetStatusBarTexture = function(self) return self.fill end
	b.StatusBar.SetStatusBarTexture = function(self, art) self.fill:SetAtlas(art) end
	b.StatusBar.GetMinMaxValues = function(self) return self.from, self.to end
	b.StatusBar.GetHeight = function() return 14 end
	b.StatusBar:SetStatusBarTexture("UI-HUD-ExperienceBar-Fill-Rested")
	b.StatusBar:SetValue(17443)
	b.StatusBar.fill.SetGradient = function(self, way, from, to) self._gradient = { way, from, to } end
	b.StatusBar.fill.SetVertexColor = function(self, r, g, bl, a) self._gradient, self._color = nil, { r, g, bl, a } end
	b.ExhaustionLevelFillBar, b.ExhaustionTick = tex(), frameStub()
	b.ExhaustionLevelFillBar:SetAtlas("UI-HUD-ExperienceBar-Fill-Prediction")
	b.ExhaustionTick.UpdateTickPosition = function(self) self.placed = (self.placed or 0) + 1 end
	b:SetBarText("XP: 17443/41400")
	return b
end
CreateColor = CreateColor or function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
BreakUpLargeNumbers = function(n)
	local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (s:gsub("^,", ""))
end
StatusTrackingBarInfo = { BarsEnum = { None = -1, Reputation = 1, Honor = 2, Experience = 4 } }
MainStatusTrackingBarContainer = { BarFrameTexture = tex(), bars = { [4] = trackingBar() } }
local xpTicks = { [frameStub()] = true, [frameStub()] = true }
MainStatusTrackingBarContainer.HorizontalDividersPool = { EnumerateActive = function() return pairs(xpTicks) end }
MainStatusTrackingBarContainer.UpdateDividers = function() end
do -- which bar it holds, and how it fades: as in StatusTrackingManager.lua
	local c = MainStatusTrackingBarContainer
	c.bars[4].isExpBar, c.bars[2] = true, trackingBar()
	c.bars[2].barIndex, c.bars[4].barIndex = 2, 4
	c.bars[2]:Hide()
	c.bars[4]:Show()
	for _, f in ipairs({ c.bars[4], c.bars[4].ExhaustionTick }) do
		f._motion = true
		f.IsMouseMotionEnabled = function(self) return self._motion end
		f.SetMouseMotionEnabled = function(self, on) self._motion = on end
	end
	c.alpha = 1
	c.SetAlpha = function(self, a) self.alpha = a end
	c.GetAlpha = function(self) return self.alpha end
	local step = { to = 1, SetToAlpha = function(self, a) self.to = a end }
	c.FadeInAnimation = { GetAnimations = function() return step end, HookScript = function(self, _, fn) self.done = fn end }
	c.ApplyPendingBarToShow = function(self)
		for i, bar in pairs(self.bars) do bar:SetShown(i == self.pending) end
	end
	c.FadeIn = function(self)
		self:ApplyPendingBarToShow()
		self.alpha = step.to
		self.FadeInAnimation.done()
	end
	c.step = step
end
local xpText = MainStatusTrackingBarContainer.bars[4].OverlayFrame.Text
Minimap = frameStub("Minimap")
Minimap.GetWidth = function() return 198 end
Minimap.GetHeight = Minimap.GetWidth
Minimap.SetMaskTexture = function(self, m) self._mask = m end
local function childrenOf(self) -- what was hung on it, like the game
	local list = {}
	for _, f in ipairs(frames) do if f._parent == self and not f._type then list[#list + 1] = f end end
	return unpack(list)
end
Minimap.GetChildren = childrenOf
MinimapBackdrop = frameStub("MinimapBackdrop")
MinimapBackdrop.GetChildren = childrenOf
MinimapCompassTexture, MinimapCompassTextureUnderlay = tex(), tex()
for name, at in pairs({ ZoomIn = { 88, -68 }, ZoomOut = { 72, -84 }, ZoomHitArea = { 77, -77 } }) do
	local b, art = frameStub(), tex()
	b:SetPoint("CENTER", Minimap, "CENTER", at[1], at[2])
	b.GetNormalTexture = function() return art end
	Minimap[name] = b
end
-- The windows of a loot roll: their holder stands in the game's stack over the bars, laid out in one go.
BottomManagedFrameContainer = frameStub("BottomManagedFrameContainer")
BottomManagedFrameContainer._center = { 800, 300 }
BottomManagedFrameContainer.GetBottom = function() return 220 end
function GetBottomManagedFrameContainer() return BottomManagedFrameContainer end
GroupLootContainer = frameStub("GroupLootContainer")
GroupLootContainer.reservedSize, GroupLootContainer.rollFrames = 100, {}
GroupLootContainer.IsProtected = function() return false end
BottomManagedFrameContainer.Layout = function(self)
	if not GroupLootContainer:IsShown() then return end
	GroupLootContainer:ClearAllPoints()
	GroupLootContainer:SetPoint("TOPLEFT", self, "TOPLEFT", 12, -7)
end
function rollLoot(n) -- GroupLootContainer_Update
	local holder = GroupLootContainer
	for i = 1, n do
		holder.rollFrames[i] = holder.rollFrames[i] or frameStub("GroupLootFrame" .. i)
		holder.rollFrames[i]:SetPoint("CENTER", holder, "BOTTOM", 0, 100 * (i - 0.5))
	end
	for i = n + 1, #holder.rollFrames do holder.rollFrames[i] = nil end
	holder:SetShown(n > 0)
	BottomManagedFrameContainer:Layout()
end
MinimapCluster = frameStub("MinimapCluster")
MinimapCluster.ZoneTextButton = { StateTexture = tex() }
MinimapCluster.MinimapContainer = frameStub()
MinimapCluster.DielFrame = frameStub()
MinimapCluster.DielFrame:SetPoint("CENTER", MinimapCluster.MinimapContainer, "CENTER", 55, 86)
local sunRing, sunFace = tex(), tex()
sunRing._atlas, sunFace._atlas = "UI-HUD-Minimap-Frame-Cycle", "UI-HUD-Minimap-DayCycle"
MinimapCluster.DielFrame.GetRegions = function() return sunFace, sunRing end
MinimapCluster.UpdateMinimapConfig = function() Minimap:SetMaskTexture("ui-hud-minimap-frame-generic-mask") end
MinimapCluster.SetEditModeScale = function(self, k)
	self.MinimapContainer:SetScale(k)
	self.DielFrame:SetPoint("CENTER", self.MinimapContainer, "CENTER", 55 * k, 86 * k)
end
GameTimeFrame = { StateTexture = tex() }
AddonCompartmentFrame = frameStub("AddonCompartmentFrame")
AddonCompartmentFrame.StateTexture = tex()
AddonCompartmentFrame.registeredAddons = { {} }
AddonCompartmentFrame.UpdateDisplay = function(self) self:SetShown(#self.registeredAddons > 0) end

-- ---------------------------------------------------------------------------------------------
-- Load the addon like the game: every file gets (addon name, shared namespace table)

-- windows, as in Blizzard_SharedXML (a frame cut in nine) and Blizzard_UIPanels_Game
local function nine()
	return { TopLeftCorner = tex(), TopRightCorner = tex(), BottomLeftCorner = tex(), BottomRightCorner = tex(),
		TopEdge = tex(), BottomEdge = tex(), LeftEdge = tex(), RightEdge = tex() }
end
local function tabButton(name)
	local t = frameStub(name)
	t.Left, t.Middle, t.Right, t.LeftActive, t.MiddleActive, t.RightActive, t.LeftHighlight = tex(), tex(), tex(), tex(), tex(), tex(), tex()
	if name then _G[name] = t end
	return t
end
local function window(name)
	local f = frameStub(name)
	f.NineSlice = nine()
	_G[name] = f
	return f
end
window("CharacterFrame").ModeTabs = { Tabs = { { Background = tex(), Icon = tex() } } }
CharacterFrame._movable = true -- movable="true" in the game's own file, and still nothing there moves it
PaperDollFrame = frameStub("PaperDollFrame") -- its first page lies over the title and takes the mouse
window("MerchantFrame")
MerchantFrame.Bg, MerchantFrame.TopTileStreaks, MerchantFrame.Inset = tex(), tex(), { NineSlice = nine(), Bg = tex() }
MerchantFrame.numTabs = 2
tabButton("MerchantFrameTab1"); tabButton("MerchantFrameTab2")
window("QuestLogPopupDetailFrame").Bg = tex() -- parchment: it belongs to what is read, not to the frame
window("ContainerFrame1").Bg = frameStub()    -- a "flat" window: its background is a frame the game colours itself
window("TradeFrame").IsForbidden = function() return true end
window("BankFrame").Tabs = {}
GameMenuFrame = frameStub("GameMenuFrame")
GameMenuFrame.Border = nine()
GameMenuFrame.Header = { LeftBG = tex(), RightBG = tex(), CenterBG = tex(), Text = text() }
WorldMapFrame = frameStub("WorldMapFrame")
WorldMapFrame.BorderFrame = { NineSlice = nine(), Bg = tex() }
ShowUIPanel = function(f) f:Show() end
UpdateContainerFrameAnchors = function() end -- the game stands the open bags on each other
-- an addon's window: a plain frame that Esc closes, with the game's window as a child in it
AddonWindow = frameStub("AddonWindow")
local addonInner = frameStub()
addonInner.NineSlice, addonInner.Bg = nine(), tex()
-- (deeper in it: a page with the game's tabs)
local addonPage = frameStub()
addonPage.TabSystem = { tabs = { tabButton() } }
addonInner.GetChildren = function() return addonPage end
-- another one with a backdrop of its own: two of its corners have the names of the old window's
BackdropWindow = frameStub("BackdropWindow")
BackdropWindow.backdropInfo, BackdropWindow.TopLeftCorner, BackdropWindow.BottomLeftCorner = {}, tex(), tex()
local addonInset = frameStub()
addonInset.NineSlice, addonInset.Bg, addonInset.layoutType = nine(), tex(), "InsetFrameTemplate"
AddonWindow.GetChildren = function() return addonInner, addonInset end
ItemRefTooltip = frameStub("ItemRefTooltip")
ItemRefTooltip._type, ItemRefTooltip.NineSlice = "GameTooltip", nine()

-- Edit Mode, as the addon meets it: the game's manager and enums. The library itself is not loaded here (embed.xml);
-- these are its functions, keeping what the addon gives them.
EditModeManagerFrame = frameStub("EditModeManagerFrame")
EditModeManagerFrame._shown = false
SLASH_EDITMODE1 = "/editmode"
-- The game's own: callbacks by name; a callback gets its owner first.
EventRegistry = { list = {} }
function EventRegistry:RegisterCallback(event, fn, owner)
	self.list[event] = self.list[event] or {}
	table.insert(self.list[event], { fn = fn, owner = owner })
end
function EventRegistry:TriggerEvent(event, ...)
	for _, c in ipairs(self.list[event] or {}) do c.fn(c.owner, ...) end
end
Enum = { EditModeSystem = { UnitFrame = 3, ActionBar = 0, CastBar = 1 }, EditModeActionBarSystemIndices = { MainBar = 1, Bar2 = 2, Bar3 = 3, RightBar1 = 4,
	RightBar2 = 5, ExtraBar1 = 6, ExtraBar2 = 7, ExtraBar3 = 8, StanceBar = 11, PetActionBar = 12 }, EditModeUnitFrameSystemIndices = { Player = 1, Target = 2, Focus = 3, Party = 4, Pet = 8 } }
local function library(lem)
	lem.SettingType = { Checkbox = "check", Slider = "slider", Dropdown = "dropdown", Expander = "expander" }
	lem.systems, lem.systemButtons, lem.boxes, lem.callbacks, lem.frameSelections = {}, {}, {}, {}, {}
	lem.bars, lem.barButtons = {}, {}
	function lem:AddSystemSettings(system, settings, index)
		if system == Enum.EditModeSystem.ActionBar then self.bars[index] = settings return end
		if system == Enum.EditModeSystem.CastBar then self.castBar = settings return end
		self.systems[index] = settings
		self.system = system
	end
	function lem:AddSystemSettingsButtons(system, buttons, index)
		if system == Enum.EditModeSystem.ActionBar then self.barButtons[index] = buttons return end
		if system == Enum.EditModeSystem.CastBar then self.castBarButtons = buttons return end
		self.systemButtons[index] = buttons
	end
	function lem:AddFrame(frame, callback, default, name)
		self.boxes[#self.boxes + 1] = { frame = frame, callback = callback, default = default, name = name }
	end
	local function boxOf(self, frame)
		for _, b in ipairs(self.boxes) do if b.frame == frame then return b end end
		error("frame must be registered")
	end
	function lem:AddFrameSettings(frame, settings) boxOf(self, frame).settings = settings end
	function lem:AddFrameSettingsButtons(frame, buttons) boxOf(self, frame).buttons = buttons end
	function lem:RegisterCallback(event, fn)
		local before = self.callbacks[event]
		self.callbacks[event] = before and function(...) before(...) fn(...) end or fn
	end
	function lem:IsInEditMode() return self.editing == true end
	function lem:GetActiveLayoutName() return "Modern" end
end

-- The rest of the game's interface: frames under UIParent, each with children and textures. `art` of a texture: an atlas,
-- or a file of the older kind.
local function painted(art)
	local t = tex()
	if art:find("\\", 1, true) then t._file = art else t._atlas = art end
	return t
end
local function tree(name, arts, children)
	local f = frameStub(name)
	local regions = {}
	for i, art in ipairs(arts) do regions[i] = painted(art) end
	f.regions, f.children = regions, children or {}
	f.GetRegions = function(self) return unpack(self.regions) end
	f.GetChildren = function(self) return unpack(self.children) end
	if name then _G[name] = f end
	return f
end
local meterRow = tree(nil, { "UI-DamageMeters-Bar-Shadow", "ui-damagemeters-bar-fill" })
local meter = tree("DamageMeterSessionWindow1", { "UI-DamageMeters-Header-Bar" }, { meterRow, tree(nil, { "common-dropdown-c-button" }) })
tree("DamageMeter", {}, { meter })
DamageMeter.SetupSessionWindow = function() end
tree("ObjectiveTrackerFrame", {}, { tree(nil, { "UI-QuestTracker-Primary-Objective-Header" }) })
CHAT_FRAMES = { "ChatFrame1" }
tree("ChatFrame1", { "Interface\\ChatFrame\\ChatFrameBackground", "Interface\\ChatFrame\\UI-ChatFrame-BorderTop" }, {
	tree("ChatFrame1EditBox", { "Interface\\ChatFrame\\UI-ChatInputBorder-Left2", "Interface\\ChatFrame\\UI-ChatInputBorderFocus-Left" }) })
tree("ChatFrame1Tab", { "Interface\\ChatFrame\\ChatFrameTab-BGLeft", "Interface\\ChatFrame\\ChatFrameTab-SelectedLeft",
	"Interface\\ChatFrame\\ChatFrameTab-HighlightLeft" })
tree("ChatFrameMenuButton", { "Interface\\ChatFrame\\UI-ChatIcon-Chat-Up" })
local newPage = tree(nil, { "_UI-Frame-InnerTopTile" })
newPage._shown = true
local content = tree(nil, { "minimal-scrollbar-track-top", "ui-character-info-general-bg", "questbg-parchment", "RedButton-Exit",
	"UI-Frame-Metal-PortraitIcon" })
tree("NewWindow", { "UI-Frame-Metal-CornerTopLeft", "!UI-Frame-Metal-EdgeLeft" }, { content }) -- no line of ours names it
NewWindow._parent = UIParent
PageFrame = frameStub("PageFrame") -- a page of the character window that is on the game's list of windows too
PageFrame._parent = CharacterFrame
tree("AddonThing", { "UI-Frame-Metal-CornerTopLeft" })
DEFAULT_TAB_SELECTED_COLOR_TABLE = { r = 1, g = 0.5, b = 0.25 }
issecurevariable = function(t, name) -- (a table may come first)
	name = type(t) == "table" and name or t
	return name ~= "AddonThing" and not addonMade[name]
end
UIParent.GetChildren = function() return NewWindow, AddonThing, CharacterFrame, PlayerFrame, DamageMeter end
UIPanelWindows = { NewWindow = { area = "left" }, CharacterFrame = { area = "left" }, PageFrame = { area = "left" }, CinematicFrame = { area = "full" } }

-- Questie's list of quests, made some seconds after the login: 300 wide, beside the bars on the right
C_AddOns = { IsAddOnLoaded = function(name) return name == "Questie" end }

local function load(real) -- real: a function that loads the library itself instead
	local ns = {}
	for i, f in ipairs(files) do
		local chunk, err = loadfile(dir .. "/" .. f)
		if not chunk then error("load " .. f .. ": " .. tostring(err)) end
		chunk(ADDON, ns)
		if i == 1 and real then real(ns) end -- (the first one only makes its table)
	end
	if EditModeManagerFrame and type(ns.LibEditMode) == "table" and not real then library(ns.LibEditMode) end
	fire("ADDON_LOADED", ADDON)
	fire("PLAYER_LOGIN")
	fire("PLAYER_ENTERING_WORLD", true, false)
	runTimers()
	return ns
end
local ns = load()
local db = PWuiForeverDB
local function slash(msg) SlashCmdList.PWUIFOREVER(msg) end

-- ---------------------------------------------------------------------------------------------
-- Scenarios (one block per feature)

expect(#errors == 0 and ns.db == db, "the addon loaded and PLAYER_LOGIN ran")
expect(db.frames.player.shape == "joined" and db.frames.focus.shape == "joined" and playerArt._alpha == 0 and TargetFrame.TargetFrameContainer.FrameTexture._alpha == 0,
	"a new install has the portrait and the bars in one piece")
ns.frameSet("player", "shape", "game") -- (what follows is about the game's own; the shapes: "The portrait")
ns.frameSet("focus", "shape", "game")
expect(db.frames.target.shape == "game" and playerArt._alpha == 1 and TargetFrame.TargetFrameContainer.FrameTexture._alpha == 1, "the game's own again, your target's with yours")

print("Theme")
expect(playerArt._grey == true and same(playerArt._color, 0.3, 0.3, 0.3), "the player frame's art is darkened at login")
expect(same(TargetFrame.TargetFrameContainer.FrameTexture._color, 0.3, 0.3, 0.3) and same(TargetFrame.totFrame.FrameTexture._color, 0.3, 0.3, 0.3)
	and same(PetFrameTexture._color, 0.3, 0.3, 0.3), "so are the target's, its target's and the pet's")
expect(same(ActionButton1.NormalTexture._color, 0.3, 0.3, 0.3) and same(ActionButton12.SlotArt._color, 0.65, 0.65, 0.65)
	and same(PetActionButton1.NormalTexture._color, 0.3, 0.3, 0.3), "the action buttons' edges; the picture in an empty box only half as dark, or nothing of it was left")
expect(same(MainActionBar.BorderArt._color, 0.3, 0.3, 0.3) and same(MainActionBar.EndCaps.LeftEndCap.Texture._color, 0.3, 0.3, 0.3)
	and same(MainActionBar.EndCaps.RightEndCap.Texture._color, 0.3, 0.3, 0.3), "the main bar's art and both end caps")
expect(same(MainStatusTrackingBarContainer.BarFrameTexture._color, 0.3, 0.3, 0.3) and same(MinimapCompassTexture._color, 0.3, 0.3, 0.3)
	and same(MinimapCluster.ZoneTextButton.StateTexture._color, 0.3, 0.3, 0.3), "the experience bar's frame and the minimap's edge")
expect(same(ActionButton2.PushedTexture._color, 0.3, 0.3, 0.3) and same(MinimapCompassTextureUnderlay._color, 0.3, 0.3, 0.3),
	"a pressed button's edge and the ring of a rotating minimap")
expect(ActionButton1.icon._color == nil and ActionButton1.icon._grey == nil, "an icon is never darkened")
playerArt:SetVertexColor(1, 1, 1) -- the game colours it again (a new atlas, a vehicle)
expect(same(playerArt._color, 0.3, 0.3, 0.3), "art the game coloured again is dark again at once")
playerArt:SetVertexColor(1, 1, 1, 0.5)
expect(playerArt._color[4] == 0.5 and same(playerArt._color, 0.3, 0.3, 0.3), "and keeps the alpha the game gave it")
ns.set("brightness", 0.5)
expect(same(playerArt._color, 0.5, 0.5, 0.5) and same(ActionButton3.NormalTexture._color, 0.5, 0.5, 0.5), "the brightness slider changes all of them")
slash("dark")
expect(db.theme == "off" and playerArt._grey == false and same(playerArt._color, 1, 1, 1) and same(MinimapCompassTexture._color, 1, 1, 1),
	"/pwui dark: everything is as the game draws it")
playerArt:SetVertexColor(0.7, 0.7, 0.7)
expect(same(playerArt._color, 0.7, 0.7, 0.7), "off, a colour the game gives its art is left alone")
slash("dark")
expect(db.theme == "dark" and playerArt._grey == true and same(playerArt._color, 0.5, 0.5, 0.5), "/pwui dark again: the theme that was on")
ns.set("brightness", 0.3)
ns.set("theme", "bronze")
expect(playerArt._grey == false and same(playerArt._color, 0.3, 0.3, 0.3), "Forever bronze: the game's own colours stay, only darker")
ns.set("theme", "class")
local k = math.sqrt(0.3)
expect(playerArt._grey == true and same(playerArt._color, 0.25 * k, 0.78 * k, 0.92 * k), "your class colour: the frames take a mage's blue")
ns.set("theme", "custom")
ns.setColor(1, 0.5, 0)
expect(same(playerArt._color, 1 * k, 0.5 * k, 0) and same(ActionButton1.NormalTexture._color, 1 * k, 0.5 * k, 0), "a colour of your own, on everything")
slash("dark")
slash("dark")
expect(db.theme == "custom", "/pwui dark twice comes back to the theme you had")
ns.set("theme", "dark")
ns.set("areas.bars", false)
expect(same(ActionButton1.NormalTexture._color, 1, 1, 1) and ActionButton1.NormalTexture._grey == false and same(playerArt._color, 0.3, 0.3, 0.3),
	"the theme off for the action bars only: they are the game's, the unit frames stay themed")
ActionButton1.NormalTexture:SetVertexColor(1, 1, 1, 0.5)
expect(same(ActionButton1.NormalTexture._color, 1, 1, 1) and ActionButton1.NormalTexture._color[4] == 0.5, "and what the game does to them there is left alone")
ns.set("areas.bars", true)
expect(same(ActionButton1.NormalTexture._color, 0.3, 0.3, 0.3), "on for them again")
expect(same(BagsBar.BorderArt._color, 0.3, 0.3, 0.3) and same(bagDivider.a._color, 0.3, 0.3, 0.3)
	and same(MainMenuBarBackpackButton.normal._color, 0.3, 0.3, 0.3) and same(CharacterBag0Slot.pushed._color, 0.3, 0.3, 0.3)
	and CharacterBag0Slot.icon._color == nil, "the bag bar: its frame, its dividers and its buttons' frames, not the bags' pictures")
expect(same(MicroMenu.BorderArt._color, 0.3, 0.3, 0.3) and same(MicroMenu.BackgroundArt._color, 0.3, 0.3, 0.3)
	and same(CharacterMicroButton.Background._color, 0.3, 0.3, 0.3) and same(CharacterMicroButton.PushedBackground._color, 0.3, 0.3, 0.3)
	and CharacterMicroButton.normal._color == nil, "the micro menu: its frames, not the pictures on the buttons")
expect(same(vehicleArt._color, 0.3, 0.3, 0.3), "a vehicle's bar")
expect(same(PlayerCastingBarFrame.Border._color, 0.3, 0.3, 0.3) and same(PlayerCastingBarFrame.TextBorder._color, 0.3, 0.3, 0.3)
	and same(TargetFrame.spellbar.Border._color, 0.3, 0.3, 0.3) and TargetFrame.spellbar.BorderShield._color == nil,
	"the cast bars, without the shield that says 'cannot be interrupted'")
do -- the dragons on a portrait say what a creature is
	local dragon = TargetFrame.TargetFrameContainer.BossPortraitFrameTexture
	expect(dragon._grey ~= true and (dragon._color == nil or same(dragon._color, 1, 1, 1)), "an elite's gold dragon keeps its gold")
	ns.set("areas.elite", true)
	expect(same(dragon._color, 0.65, 0.65, 0.65), "and follows the theme where the player wants it")
	ns.set("areas.elite", false)
	expect(same(dragon._color, 1, 1, 1) and dragon._grey == false, "gold again")
end
local late = divider()
activeDividers[late] = true
MainActionBar:UpdateDividers()
expect(same(late.a._color, 0.3, 0.3, 0.3), "dividers the main bar makes later are darkened when it lays them out")
local own = tex()
PWui.Dark(own)
expect(same(own._color, 0.3, 0.3, 0.3) and select(1, PWui.IsDark()) == true, "PWui.Dark: another addon's art follows the dark frames")
do -- another addon's bar: its art under the player's "Action bars" box, its backdrop's border coloured by itself
	local barArt, calls, on, grey, r = tex(), 0
	PWui.Dark(barArt, "bars")
	PWui.OnChange(function() calls = calls + 1; on, grey, r = PWui.Tint("bars") end)
	expect(calls == 1 and on == true and grey == true and r == 0.3, "PWui.OnChange: told at once what the theme is")
	ns.set("areas.bars", false)
	expect(calls == 2 and on == false and r == 1 and same(barArt._color, 1, 1, 1) and same(own._color, 0.3, 0.3, 0.3),
		"the theme off for action bars: that addon's bar too, art without an area stays")
	ns.set("areas.bars", true)
	expect(calls == 3 and on == true and same(barArt._color, 0.3, 0.3, 0.3), "and on again")
	ns.set("hideMacroNames", true)
	ns.set("hideMacroNames", false)
	expect(calls == 3, "a setting that is not the theme's tells nobody")
	local before, broken = #errors, true
	PWui.OnChange(function() if broken then error("theirs") end end)
	expect(#errors == before + 1, "an error of theirs is printed")
	ns.set("theme", "bronze")
	expect(calls == 4 and grey == false, "and does not keep it from the others")
	broken = false
	ns.set("theme", "dark")
	for i = #errors, before + 1, -1 do errors[i] = nil end
end

print("Health bars")
expect(same(playerBar._bar, 0.25, 0.78, 0.92) and playerBar._barGrey == true, "your own health bar has your class colour at login")
expect(targetBar._bar == nil and targetBar._barGrey == nil, "with no target its bar is untouched")
units.target = { reaction = 2, online = true }
fire("PLAYER_TARGET_CHANGED")
expect(same(targetBar._bar, 0.8, 0.3, 0.22) and targetBar._barGrey == true, "a hostile creature: red")
units.target.tapped = true
TargetFrame:CheckFaction()
expect(same(targetBar._bar, 0.5, 0.5, 0.5), "tapped by someone else: grey")
units.target = { player = true, class = "ROGUE", online = true }
UnitFrameHealthBar_Update(targetBar, "target") -- the game fills the bar for the new target
expect(same(targetBar._bar, 1, 0.96, 0.41), "a rogue: yellow, as soon as the game filled the bar")
units.targettarget = { player = true, class = "MAGE", online = true }
UnitFrameHealthBar_Update(TargetFrame.totFrame.HealthBar, "targettarget")
expect(same(TargetFrame.totFrame.HealthBar._bar, 0.25, 0.78, 0.92), "the target's target too")
local sets = 0
local realSet = targetBar.SetStatusBarColor
targetBar.SetStatusBarColor = function(...) sets = sets + 1; return realSet(...) end
for _ = 1, 20 do UnitFrameHealthBar_Update(targetBar, "target") end
expect(sets == 0, "the same colour is not set again with every update")
targetBar.SetStatusBarColor = nil
ns.set("frames.target.classHealth", false)
expect(same(targetBar._bar, 1, 1, 1) and targetBar._barGrey == false and same(playerBar._bar, 0.25, 0.78, 0.92),
	"class colours off for the target frame only: your own frame keeps its colour")
ns.setAll("classHealth", false)
expect(same(playerBar._bar, 1, 1, 1) and playerBar._barGrey == false and same(TargetFrame.totFrame.HealthBar._bar, 1, 1, 1),
	"off for all frames: players' bars are the game's green again")
units.target = { reaction = 4, online = true }
fire("PLAYER_TARGET_CHANGED")
expect(same(targetBar._bar, 0.9, 0.7, 0), "(a creature still has its reaction's colour)")
ns.setAll("reactionHealth", false)
expect(same(targetBar._bar, 1, 1, 1) and targetBar._barGrey == false, "reaction colours off: the game's own")
ns.setAll("classHealth", true)
ns.setAll("reactionHealth", true)
units.target = nil
fire("PLAYER_TARGET_CHANGED")
expect(same(targetBar._bar, 1, 1, 1) and targetBar._barGrey == false, "no target: the bar is the game's plain one for the next unit")
units.target = { player = true, class = "MAGE", online = true }
fire("PLAYER_TARGET_CHANGED")
units.target = { player = true, class = "ROGUE", online = true, secret = true }
fire("PLAYER_TARGET_CHANGED")
expect(#errors == 0 and same(targetBar._bar, 1, 1, 1) and targetBar._barGrey == false,
	"a unit the game hides in a fight: no error, and not the colour of the target before")
units.target = { player = true, class = "ROGUE", online = false }
fire("PLAYER_TARGET_CHANGED")
expect(same(targetBar._bar, 1, 1, 1) and targetBar._barGrey == true, "an offline player: grey")
ns.setAll("reactionHealth", false)
units.target = { reaction = 2, online = true }
fire("PLAYER_TARGET_CHANGED")
expect(same(targetBar._bar, 1, 1, 1) and targetBar._barGrey == false, "the next target without a colour of ours is not left grey")
ns.setAll("reactionHealth", true)
units.target = nil
fire("PLAYER_TARGET_CHANGED")

print("Party")
units.party1 = { player = true, class = "ROGUE", online = true }
local m1 = member("party1")
PartyFrame.MemberFrame1 = m1
fire("GROUP_ROSTER_UPDATE")
local partyBar = m1.HealthBarContainer.HealthBar
expect(same(partyBar._bar, 1, 0.96, 0.41) and same(m1.Texture._color, 0.3, 0.3, 0.3), "a party member that joins: class colour, dark art")
units.party1.online = false
m1:UpdateOnlineStatus()
expect(same(partyBar._bar, 1, 1, 1) and partyBar._barGrey == true, "offline: our colour is gone, the game's grey stays")
units.party1.online = true
m1:UpdateOnlineStatus()
expect(same(partyBar._bar, 1, 0.96, 0.41) and partyBar._barGrey == true, "back online: the class colour again")

print("The name in the health bar")
do
	local mine = PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.HealthBarsContainer
	local theirs = TargetFrame.TargetFrameContent.TargetFrameContentMain.HealthBarsContainer
	local art, bar = TargetFrame.TargetFrameContainer, theirs.HealthBar
	local strip = TargetFrame.TargetFrameContent.TargetFrameContentMain.ReputationColor
	local function ground(of) -- ours, behind the bar where it is empty
		for _, f in ipairs(frames) do if f._parent == of and f._atlas == "UI-CastingBar-Background" then return f end end
	end
	local function near(a, b) return math.abs(a - b) < 0.05 end
	local function standIn() -- ours, over your bar while the game keeps us from it
		for _, f in ipairs(frames) do if f._parent == mine and f.unit == "player" then return f end end
	end
	local function standsFrom(first, last)
		local s = standIn()
		if not (s and s._shown) then return false end
		local top, high = 46 - s._point[5], s._size[2]
		return math.abs(top + high * 3.5 / 20 - first) < 0.3 and math.abs(top + high * 16.5 / 20 - last) < 0.3
	end
	-- From the top of the frame to what is seen of a bar, and to the shape it is cut in: they have to be the same strip.
	local function seen(top, high) return top + high * 3.5 / 20, top + high * 16.5 / 20 end
	local function check(box, top, first, last, what)
		local high = box.HealthBar.high
		local from, to = seen(top, high)
		expect(math.abs(from - first) < 0.3 and math.abs(to - last) < 0.3, what)
	end
	local function myTop() return 46 - mine.HealthBar.points.TOPLEFT[4] end
	local function theirTop() return (theirs.points.TOPLEFT and -theirs.points.TOPLEFT[4] or 44) - bar.points.TOPLEFT[4] end
	fire("PLAYER_TARGET_CHANGED")
	TargetFrame:UpdateHealthBarVisuals()
	check(mine, myTop(), 28.5, 60.4, "a new install: nothing between the two bars")
	ns.frameSet("player", "between", "metal")
	check(mine, myTop(), 28.5, 59.5, "your bar fills the room of the name and its own")
	check(theirs, theirTop(), 27, 57.3, "your target's too")
	expect(near(mine.HealthBarMask.high / 32, mine.HealthBar.high / 20) and near(mine.HealthBarMask.points.TOPLEFT[4], 6 * mine.HealthBar.high / 20)
		and near(theirs.HealthBarMask.high / 32, bar.high / 20) and near(theirs.HealthBarMask.points.TOPLEFT[4] - 3, 6 * bar.high / 20),
		"the shape they are cut in grew with them")
	expect(ground(PlayerFrame.PlayerFrameContainer)._shown == true and ground(art)._shown == true and same(ground(art)._color, 0.24, 0.24, 0.24), "the game's own ground behind them, nearly black")
	expect(PlayerName._font == GameFontNormalSmallOutline and same(PlayerName._textColor, 1, 1, 1) and same(targetName._textColor, 1, 1, 1)
		and strip._alpha == 0, "the names are white with an edge, and there is no strip behind them")
	local middle = (-theirs.points.TOPLEFT[4] + 59) / 2
	expect(near(middle - theirs.RightText.points.RIGHT[4], 51.5) and near(middle - theirs.DeadText.points.CENTER[4], 51.5)
		and theirs.RightText.points.RIGHT[3] == -3 and mine.RightText.points.RIGHT[4] == 0, "the numbers stay in the lower half")
	do -- how much is left
		local BRIGHT = "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health-Status"
		local function piece(parent, atlas)
			for _, f in ipairs(frames) do if f._parent == parent and f._type == "Texture" and f._atlas == atlas then return f end end
		end
		local mineFill, theirFill = mine.HealthBar._fill, bar._fill
		local before = units.target
		units.target = { reaction = 2, online = true }
		fire("PLAYER_TARGET_CHANGED")
		expect(mineFill._atlas == BRIGHT and mineFill._mask._atlas == "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health" and theirFill._atlas == BRIGHT,
			"a bar in a colour has the bright picture, cut to the shape of the game's")
		theirFill:SetAtlas("UI-HUD-UnitFrame-Target-MinusMob-PortraitOn-Bar-Health")
		expect(theirFill._atlas == BRIGHT and theirFill._mask._atlas == "UI-HUD-UnitFrame-Target-MinusMob-PortraitOn-Bar-Health", "the game gives it another one: bright again, in the new shape")
		theirFill:SetAtlas("UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health")
		ns.frameSet("player", "classHealth", false)
		expect(mineFill._atlas == "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health" and mineFill._mask == nil, "without a colour: the game's green")
		ns.frameSet("player", "classHealth", true)
		expect(mineFill._atlas == BRIGHT and mineFill._mask ~= nil, "and back")
		local light = piece(mine.HealthBar, "UI-CastingBar-Pip")
		expect(light._shown == true and light._point[2] == mineFill and light._mask == mineFill._mask, "a light at its end")
		local red, theirRed = piece(PlayerFrame.PlayerFrameContainer, "widgetstatusbar-fill-white"), piece(art, "widgetstatusbar-fill-white")
		mine.HealthBar:SetValue(700)
		expect(red._shown == true and red._alpha == HIDDEN and #errors == 0, "what is empty is as red as the game says, by a number we never see")
		local function at(x)
			local last
			for _, p in ipairs(asCurve.points) do
				if last and x <= p[1] then return last[2] + (p[2] - last[2]) * (x - last[1]) / (p[1] - last[1]) end
				last = p
			end
			return last[2]
		end
		expect(at(0) == 0 and at(0.1) == 0.85 and at(0.25) == 0.85 and at(0.4) > 0.2 and at(0.4) < 0.5 and at(0.5) == 0 and at(1) == 0,
			"from half of the health on, all of it at a quarter, not on the dead")
		expect(theirRed._alpha == 0, "an enemy with little left is no warning")
		units.target.friend = true
		TargetFrame:UpdateHealthBarVisuals()
		expect(theirRed._alpha == HIDDEN, "a friend is")
		units.target.friend = HIDDEN
		bar:SetValue(5)
		expect(theirRed._alpha == 0 and #errors == 0, "nor one the game tells nothing about")
		units.target.friend = nil
		ns.frameSet("player", "lowHealth", false)
		expect(red._alpha == 0, "it can be turned off")
		ns.frameSet("player", "lowHealth", true)
		expect(red._alpha == HIDDEN, "and on")
		units.target = before
		fire("PLAYER_TARGET_CHANGED")
	end
	combat = true
	TargetFrame:UpdateHealthBarVisuals()
	check(theirs, theirTop(), 27, 57.3, "another target in a fight: the game lays the bar anew, it stays as tall")
	expect(near(theirs.HealthBarMask.high / 32, bar.high / 20) and near(theirs.HealthBarMask.points.TOPLEFT[4] - 3, 6 * bar.high / 20)
		and near(middle - theirs.RightText.points.RIGHT[4], 51.5), "with its shape and its numbers")
	do
		local behind, red = ground(PlayerFrame.PlayerFrameContainer), nil
		for _, f in ipairs(frames) do if f._parent == PlayerFrame.PlayerFrameContainer and f._atlas == "widgetstatusbar-fill-white" then red = f end end
		expect(standIn() == nil, "(no bar of ours stands over yours as long as yours is tall)")
		PlayerFrame_UpdateHealthBarVisuals()
		local s = standIn()
		expect(#errors == 0 and mine.HealthBar.high == 20 and standsFrom(28.5, 59.5) and behind._shown == true, "yours laid anew in a fight: the game's waits, one of ours stands over it as tall as it was")
		local a, b = s._bar, mine.HealthBar._bar
		expect(same(a, b[1], b[2], b[3]) and s._fill._atlas == mine.HealthBar._fill._atlas and s._fill._mask._atlas == "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health"
			and s:GetFrameLevel() == mine.HealthBar:GetFrameLevel(), "in its colour, its picture and its shape")
		s._value, red._alpha = nil, 0
		mine.HealthBar:SetValue(300)
		expect(#errors == 0 and s._value == HIDDEN and s._most == 2400 and red._shown == true and red._alpha == HIDDEN, "it follows your health, and the red warns as before")
		ns.frameSet("player", "classHealth", false)
		expect(same(s._bar, 1, 1, 1) and s._fill._atlas == "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health", "without a colour: the game's green")
		ns.frameSet("player", "classHealth", true)
		ns.frameSet("player", "bigHealth", false)
		expect(#errors == 0 and s._shown == false and behind._shown == false, "the tall bar switched off in a fight: the game's")
		ns.frameSet("player", "bigHealth", true)
		expect(standsFrom(28.5, 59.5) and behind._shown == true, "and on")
		PlayerFrame.state = "vehicle"
		PlayerFrame_UpdateHealthBarVisuals()
		expect(#errors == 0 and s._shown == false and behind._shown == false and red._shown == false, "into a vehicle: the game's frame, nothing of ours")
		PlayerFrame.state = "player"
		PlayerFrame_UpdateHealthBarVisuals()
		expect(#errors == 0 and standsFrom(28.5, 59.5) and behind._shown == true and red._shown == true, "out of it in the same fight: tall again")
	end
	ns.frameSet("target", "bigHealth", false)
	expect(#errors == 0 and bar.high > 40 and theirs.points.TOPLEFT ~= nil, "switched off in a fight: nothing that is protected moves")
	combat = false
	fire("PLAYER_REGEN_ENABLED")
	check(mine, myTop(), 28.5, 59.5, "after the fight yours is tall again")
	expect(standIn()._shown == false and ground(PlayerFrame.PlayerFrameContainer)._shown == true, "and the one of ours is gone")
	expect(bar.high == 20 and theirs.points.TOPLEFT == nil and theirs.points.BOTTOMRIGHT[3] == 147 and theirs.HealthBarMask.high == 32
		and theirs.HealthBarMask.points.TOPLEFT[4] == 9 and theirs.RightText.points.RIGHT[4] == 0 and ground(art)._shown == false, "and your target's as the game made it")
	expect(targetName._font == GameFontNormalSmall and same(targetName._textColor, 1, 0.82, 0) and strip._alpha == 1 and PlayerName._font == GameFontNormalSmallOutline,
		"with its name in the game's gold, on its strip")
	TargetFrame:UpdateHealthBarVisuals()
	expect(theirs.HealthBarMask.high == 32 and theirs.RightText.points.RIGHT[4] == 0, "and the game's stays the game's")
	PlayerFrame.state = "vehicle"
	PlayerFrame_UpdateHealthBarVisuals()
	expect(mine.HealthBar.high == 20 and ground(PlayerFrame.PlayerFrameContainer)._shown == false, "in a vehicle the frame is another picture: as the game has it")
	PlayerFrame.state = "player"
	PlayerFrame_UpdateHealthBarVisuals()
	check(mine, myTop(), 28.5, 59.5, "out of it: tall again")
	do
		local power, his = PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.ManaBarArea.ManaBar, TargetFrame.TargetFrameContent.TargetFrameContentMain.ManaBar
		local container = PlayerFrame.PlayerFrameContainer
		-- the shape is cut to the bar: 3 of its 16 over it, 10 of them seen
		local function fits(b, high)
			local m = b.ManaBarMask
			return near(b.high, high) and near(m.high * 10 / 16, high) and near(m.points.TOPLEFT[4], m.high * 3 / 16)
		end
		-- from the top of the frame: where a mana bar begins and ends
		local function mineAt(from, to) return fits(power, to - from) and near(-power.points.TOPLEFT[4], from) end
		local function hisAt(from, to) return fits(his, to - from) and near(59 - his.points.TOPRIGHT[4], from) end
		-- the pieces of a frame's foot that are seen: the corners and the edge are 6.5 high; how far down is the edge
		local function feet(of)
			local n, low = 0, nil
			for _, f in ipairs(frames) do
				if f._parent == of and f._shown and f._size and f._size[2] == 6.5 and f._coords then n, low = n + 1, -f._point[5] end
			end
			return n, low
		end
		local function under(of) -- the second ground, behind the mana bar
			local seen = 0
			for _, f in ipairs(frames) do
				if f._parent == of and f._atlas == "UI-CastingBar-Background" then seen = seen + 1 if seen == 2 then return f end end
			end
		end
		expect(mineAt(61, 71) and hisAt(60, 70), "(the target's name is on its strip here: its mana bar is the game's)")
		ns.frameSet("target", "bigHealth", true)
		expect(ns.db.frames.player.between == "metal" and mineAt(61, 71) and hisAt(60, 70) and not under(container)._shown and feet(container) == 0, "with the border between them the mana bars are the game's")
		ns.frameSet("player", "manaTall", 1.6)
		expect(ns.db.frames.target.manaTall == 1.6 and ns.db.frames.focus.manaTall == 1, "one step for you and your target, not for your focus")
		expect(mineAt(61, 77) and near(power.FullPowerFrame.high, 16) and hisAt(60, 76) and theirs.points.BOTTOMRIGHT[4] == -9, "taller: their heads where they were, their feet lower")
		check(mine, myTop(), 28.5, 59.5, "and the health bar stays as it was")
		check(theirs, theirTop(), 27, 57.3, "your target's too")
		expect(mine.RightText.points.RIGHT[4] == 0 and under(container)._shown and near(under(container)._size[2], 16), "with its numbers; a ground behind what is new")
		local n, low = feet(container)
		expect(n == 3 and near(low, 75.5), "the foot of your frame goes down with it")
		n, low = feet(art)
		expect(n == 3 and near(low, 73.5), "and that of your target's")
		combat = true
		TargetFrame:UpdateHealthBarVisuals()
		expect(#errors == 0 and hisAt(60, 76) and feet(art) == 3, "another target in a fight: nothing slips")
		check(theirs, theirTop(), 27, 57.3, "neither does the health bar")
		art.FrameTexture:SetAtlas("UI-HUD-UnitFrame-Target-MinusMob-PortraitOn")
		expect(feet(art) == 0 and not under(art)._shown and #errors == 0, "a small creature has no mana: no foot, in a fight too")
		art.FrameTexture:SetAtlas("UI-HUD-UnitFrame-Target-Rare-PortraitOn")
		expect(feet(art) == 3 and under(art)._shown, "a rare one has")
		art.FrameTexture:SetAtlas("UI-HUD-UnitFrame-Target-PortraitOn")
		PlayerFrame_UpdateHealthBarVisuals()
		PlayerFrame_UpdateManaBarVisuals()
		expect(#errors == 0 and mineAt(61, 71) and feet(container) == 0, "the game lays yours anew in a fight: its mana bar until the end of it, foot and all")
		expect(standsFrom(28.5, 59.5), "with a tall health bar over it")
		PlayerFrame.activeAlternatePowerBar = {}
		PlayerFrame_UpdateHealthBarVisuals()
		PlayerFrame_UpdateManaBarVisuals()
		expect(#errors == 0 and standsFrom(28.5, 59.5) and feet(container) == 0, "with a third bar too")
		PlayerFrame.activeAlternatePowerBar = nil
		PlayerFrame_UpdateHealthBarVisuals()
		PlayerFrame_UpdateManaBarVisuals()
		combat = false
		fire("PLAYER_REGEN_ENABLED")
		expect(mineAt(61, 77) and feet(container) == 3, "then taller again")
		check(mine, myTop(), 28.5, 59.5, "with the health bar over it")
		-- what the game hangs under the frames
		local buffs = TargetFrame.TargetFrameContent.TargetFrameContentContextual.Auras
		TargetFrame:AnchorAuraContainer()
		expect(buffs._point[1] == "TOPLEFT" and near(buffs._point[5], 3), "your target's buffs go down with the foot")
		TargetFrame.buffsOnTop = true
		TargetFrame:AnchorAuraContainer()
		expect(buffs._point[1] == "BOTTOMLEFT" and buffs._point[5] == -10, "not those over the frame")
		TargetFrame.buffsOnTop = nil
		TargetFrame:AnchorAuraContainer()
		PlayerFrame_ToPlayerArt()
		expect(near(PlayerBottomManagedFrameContainer._point[5], 19), "and what is under yours")
		buffs.IsProtected = function() return true end
		combat = true
		TargetFrame:AnchorAuraContainer()
		expect(buffs._point[5] == 9 and #errors == 0, "where the game protects it, it waits for the end of a fight")
		combat = false
		fire("PLAYER_REGEN_ENABLED")
		expect(near(buffs._point[5], 3), "and goes then")
		buffs.IsProtected = nil
		PlayerFrame.activeAlternatePowerBar = {}
		PlayerFrame_UpdateHealthBarVisuals()
		PlayerFrame_UpdateManaBarVisuals()
		expect(mineAt(61, 71) and feet(container) == 0, "a druid in a form has a third bar there: the game's room for it")
		PlayerFrame.activeAlternatePowerBar = nil
		PlayerFrame.state = "vehicle"
		PlayerFrame_UpdateHealthBarVisuals()
		PlayerFrame_UpdateManaBarVisuals()
		expect(mineAt(61, 71) and near(power.FullPowerFrame.high, 10) and feet(container) == 0, "in a vehicle: as the game has it")
		PlayerFrame.state = "player"
		PlayerFrame_UpdateHealthBarVisuals()
		PlayerFrame_UpdateManaBarVisuals()
		expect(mineAt(61, 77), "and out of it")
		ns.frameSet("player", "bigHealth", false)
		expect(mineAt(61, 71) and mine.HealthBar.high == 20 and feet(container) == 0, "the name in its strip: the game's frame")
		ns.frameSet("player", "bigHealth", true)
		expect(mineAt(61, 77), "the name in the bar again: taller")
		-- what is between the two bars
		ns.frameSet("player", "between", "none")
		expect(ns.db.frames.target.between == "none" and ns.db.frames.focus.between == "none", "what is between them is one step for the two as well")
		check(mine, myTop(), 28.5, 60.4, "nothing: the health bar goes to the middle of the metal")
		expect(mineAt(59.4, 77) and hisAt(57.4, 76) and near(under(container)._size[2], 77 - 60.4), "the mana bar from there on")
		ns.frameSet("target", "manaTall", 1)
		expect(mineAt(59.4, 71) and hisAt(57.4, 70) and under(container)._shown and feet(container) == 0 and feet(art) == 0, "at the game's height too, and there the foot is the game's")
		ns.frameSet("player", "between", "line")
		expect(mineAt(60.5, 71), "a line: a little apart")
		check(mine, myTop(), 28.5, 60, "both of them")
		ns.frameSet("player", "between", "none")
		expect(near(PlayerBottomManagedFrameContainer._point[5], 25) and near(buffs._point[5], 9), "and what hangs under them is back")
	end
	ns.setAll("bigHealth", false)
	expect(mine.HealthBar.high == 20 and mine.HealthBar.points.TOPLEFT[4] == 3 and mine.HealthBarMask.high == 32 and same(PlayerName._textColor, 1, 0.82, 0), "off for all")
	targetName._textColor, PlayerName._textColor = nil, nil
end

print("Our party frames")
do
	local party, box = ns.Party.members, PWuiForeverParty
	local theirs = PartyFrame.MemberFrame1
	local one, two = party[1], party[2]
	expect(db.frames.party.shape == "joined" and one.now ~= nil and not one.art._shown and not one.face._shown, "a portrait of ours, as on your own frame")
	ns.frameSet("party", "shape", "game") -- (what follows is about the game's own; the themes: below)
	expect(one.now == nil and one.art._shown and one.face._shown and one.button._size[1] == 198 and one.button._size[2] == 71, "and the game's")
	expect(#party == 4 and PartyFrame._alpha == 0 and theirs._shown ~= false, "the game's own are out of sight")
	for _, part in ipairs({ theirs, theirs.HealthBarContainer.HealthBar, theirs.ManaBar, theirs.PetFrame, theirs.PetFrame.HealthBar, theirs.NotPresentIcon, PartyFrame.Background }) do
		expect(part._click == false and part._motion == false, "the mouse goes through them, and through what takes it on its own")
	end
	expect(theirs.NotPresentIcon._ownAlpha == false and theirs.AuraFrameContainer._point[2] == UIParent and theirs.AuraFrameContainer._shown ~= false,
		"their sign and their debuffs are gone too, without hiding what would lay itself out again")
	expect(driven[box][2] == "[group:raid] hide; [group:party] show; hide" and watched[one.button] and one.button["@unit"] == "party1"
		and one.button["@*type1"] == "target" and one.button["@*type2"] == "togglemenu" and ClickCastFrames[one.button],
		"the game says who is seen; a click targets, a right click opens the menu")
	expect(box._point[2] == PartyFrame and math.abs(box._scale - 0.85) < 0.001, "they hang where Edit Mode has the party")
	do -- a member's bars, in the units of the game's frame (what is seen of them: 13 of the 20 of the health bar)
		local function rooms(last, from, foot)
			local h, p = one.health, one.power
			local top, head = 14.5 - h._point[5], 14.5 - p._point[5]
			return math.abs(head - from) < 0.01 and math.abs(head + p._size[2] - foot) < 0.01 and math.abs(top + h._size[2] * 3.5 / 20 - 28.5) < 0.01
				and math.abs(top + h._size[2] * 16.5 / 20 - last) < 0.01 and math.abs(p.mask._size[2] - (foot - from) * 1.6) < 0.01 and one.heal._size[2] == h._size[2]
		end
		expect(rooms(60.4, 59.4, 71) and one.under._shown and not one.foot.list[5]._shown, "their two bars, as on your own frame")
		ns.frameSet("party", "between", "metal")
		expect(rooms(59.5, 61, 71) and not one.under._shown, "with the border between them")
		ns.frameSet("party", "manaTall", 1.5)
		expect(rooms(59.5, 61, 76) and one.under._shown and one.foot.list[5]._shown and math.abs(14.5 - one.foot.list[5]._point[5] - 74.5) < 0.01, "a taller mana bar, the foot of the frame with it")
		expect(one.threat.parts[1]._atlas == "UI-HUD-UnitFrame-Target-PortraitOn-OuterGlow" and #one.threat.parts == 6, "and the glow")
		ns.frameSet("party", "manaTall", 1)
		ns.frameSet("party", "between", "none")
		expect(rooms(60.4, 59.4, 71) and not one.foot.list[5]._shown, "and back")
	end
	units.party1 = { player = true, class = "ROGUE", online = true, name = "Longnamedrogue", leader = true, role = 1, power = "ENERGY" }
	Enum.LFGRole = { Tank = 0, Healer = 1, Damage = 2 }
	gameWatches()
	fire("GROUP_ROSTER_UPDATE")
	expect(box._shown and one.button._shown and not two.button._shown, "one of them is there")
	local ground, backed = box.ground, true
	expect(not ground._shown, "nothing behind it: the game's box for that is not ticked in Edit Mode")
	EditModeManagerFrame.ShouldShowPartyFrameBackground = function() return backed end
	PartyFrame:UpdatePartyMemberBackground()
	expect(ground._shown and ground._point[2] == one.button and ground._point[5] == -1 and ground._point[4] == 5 and ground.looks["game round"]._shown,
		"with the game's own behind that one")
	ns.frameSet("party", "partyStoneShape", "round")
	ns.frameSet("party", "partyStone", "shadow")
	expect(ground.looks["shadow round"]._shown and not ground.looks["game round"]._shown and ground._point[5] == -2 and ground._point[4] == 11, "or a shade")
	do -- the shade: darkest under the portrait, and no jump from one column to the next
		local cells, from = {}, {}
		for _, f in ipairs(frames) do
			if f._parent == ground.looks["shadow round"] and f._type == "Texture" and f._shown ~= false then
				cells[#cells + 1] = f
				if f._gradient and f._gradient[1] == "HORIZONTAL" then from[#from + 1] = f._gradient end
			end
		end
		expect(#cells == 3 * (1 + 4 + 12) and #from == 17, "one column in the middle, four towards the edge of the screen and twelve away from it")
		local ends = 0
		for _, g in ipairs(from) do if g[2].a == 0 or g[3].a == 0 then ends = ends + 1 end end
		expect(ends == 2, "clear at both ends")
		local function shorter() -- how much each column that hangs beside another is shorter than that one, all together
			local sum = 0
			for _, f in ipairs(frames) do
				if f._parent and (f._parent == ground.looks["shadow round"] and f._parent._shown or f._parent == ground.looks.shadow and f._parent._shown)
					and f._type == "Texture" and f._shown ~= false and f._point and f._point[1] == "BOTTOMLEFT" and f._point[3] == "BOTTOMRIGHT" then sum = sum + (f._point[5] or 0) end
			end
			return sum
		end
		expect(shorter() > 20 and shorter() < 30, "round: shorter and shorter away from the edge of the screen")
		ns.frameSet("party", "partyStoneShape", "square")
		expect(ground.looks.shadow._shown and not ground.looks["shadow round"]._shown and shorter() == 0, "square: all as high as each other")
	end
	ns.frameSet("party", "partyStone", "metal")
	expect(ground.looks.metal._shown and not ground.looks.shadow._shown and ground._point[4] == 1 and ground._point[5] == 1, "or the metal of the action bars, closer round them")
	ns.frameSet("party", "partyStone", "carved")
	expect(ground.looks.carved._shown and not ground.looks.metal._shown and ground._point[4] == 4 and ground._point[5] == -2.5, "or the carved frame")
	do -- the two with a ring of the game's round them
		local function under(f, of) while f do if f == of then return true end f = f._parent end end
		local function has(look, what)
			local n = 0
			for _, f in ipairs(frames) do if f._type == "Texture" and under(f, look) and what(f) then n = n + 1 end end
			return n
		end
		-- the picture stands there in eight pieces, four of them its corners in this size: never in one, which the game squeezes
		local function inPieces(look, art, times, size)
			return has(look, function(f) return f._file == art end) == 8 * times and has(look, function(f) return f._atlas == art end) == 0
				and has(look, function(f) return f._file == art and f._size and math.abs(f._size[1] - size) < 0.01 and f._size[2] == f._size[1] end) == 4 * times
		end
		expect(inPieces(ground.looks.carved, "common-insideframe", 2, 20.5), "the carved frame in its pieces, twice")
		ns.frameSet("party", "partyStoneShape", "round")
		local carved = ground.looks["carved round"]
		expect(carved._shown and not ground.looks.carved._shown and inPieces(carved, "UI-HUD-Minimap-Frame-Circle", 1, 31.625)
			and inPieces(carved, "common-insideframe", 2, 20.5) and has(carved, function(f) return f._mask ~= nil end) == 2,
			"each of them round too: the carved frame goes on in the minimap's ring, two corners of its stone are cut")
		ns.frameSet("party", "partyStone", "metal")
		local metal = ground.looks["metal round"]
		expect(metal._shown and not carved._shown and inPieces(metal, "UI-HUD-Minimap-Frame-Circle", 1, 44.275)
			and has(metal, function(f) return f._mask ~= nil end) == 2 and ground._point[4] == 1, "the metal in the same ring, as wide as the square one")
		local known = C_Texture.GetAtlasInfo
		C_Texture.GetAtlasInfo = function(name) if name ~= "UI-HUD-Minimap-Frame-Circle" then return {} end end
		UpdateRaidAndPartyFrames()
		expect(ground.looks["game round"]._shown and not metal._shown, "without that ring: the game's own")
		C_Texture.GetAtlasInfo = known
		ns.frameSet("party", "partyStoneShape", "square")
		ns.frameSet("party", "partyStone", "carved")
	end
	do
		local known = C_Texture.GetAtlasInfo
		C_Texture.GetAtlasInfo = function(name) if name ~= "common-insideframe" then return {} end end
		UpdateRaidAndPartyFrames()
		expect(ground.looks.game._shown and not ground.looks.carved._shown, "which a client without that art shows as the game's own")
		C_Texture.GetAtlasInfo = known
	end
	ns.frameSet("party", "partyStone", "game")
	ns.frameSet("party", "partyStoneShape", "round")
	expect(ground.looks["game round"]._shown and not ground.looks.carved._shown and ground._point[4] == 5 and ground._point[5] == -1, "or the game's own")
	local middle = PartyFrame._center
	-- (its pieces: the left, the right, the top and the lower edge, the four corners, what is inside; the round corners are the
	-- fifth and the seventh in the picture)
	local pieces = {}
	for _, f in ipairs(frames) do if f._parent == ground.looks["game round"] and f._type == "Texture" then pieces[#pieces + 1] = f end end
	local function from(i) -- which one it is cut out of, and is it turned round
		local u1, u2 = pieces[i]._coords[1], pieces[i]._coords[2]
		return math.floor(math.min(u1, u2) * 8) + 1, u1 > u2
	end
	local function corners(...)
		for i, want in ipairs({ ... }) do
			local which, turned = from(i + 4)
			if which ~= math.abs(want) or turned ~= (want < 0) then return false end
		end
		return true
	end
	expect(#pieces == 9 and pieces[1]._color == nil and corners(-6, -5, -8, -7) and ground._point[4] == 5, "at the left edge of the screen: its round corners on the right, in the game's colour")
	ns.frameSet("party", "partyStoneShape", "game")
	expect(ground.looks["game round"]._shown and corners(5, 6, 7, 8) and ground._point[4] == 5, "or by the portraits, as the game has them")
	PartyFrame._center = { 1500, 400 }
	UpdateRaidAndPartyFrames()
	expect(corners(5, 6, 7, 8) and ground._point[4] == 5, "there on both sides of the screen")
	PartyFrame._center = middle
	ns.frameSet("party", "partyStoneShape", "round")
	expect(corners(-6, -5, -8, -7), "and back")
	PartyFrame._center = { 1500, 400 }
	UpdateRaidAndPartyFrames()
	expect(corners(5, 6, 7, 8) and ground._point[4] == -1, "at the right edge on the left, as the game has them")
	do
		local round = pieces
		pieces = {}
		ns.frameSet("party", "partyStoneShape", "square")
		for _, f in ipairs(frames) do if f._parent == ground.looks.game and f._type == "Texture" then pieces[#pieces + 1] = f end end
		expect(#pieces == 9 and corners(-6, 6, -8, 8), "square: its small corners on both sides")
		pieces = round
		ns.frameSet("party", "partyStoneShape", "round")
	end
	PartyFrame._center = middle
	UpdateRaidAndPartyFrames()
	expect(one.name._text == "Longnamedrogue" and one.health._value == HIDDEN and one.health._most == 2400 and one.percent._with[1] == HIDDEN
		and one.value._text == HIDDEN and one.heal._value == HIDDEN, "name, health and what is healed, though the game hides the numbers")
	expect(same(one.health._bar, 1, 0.96, 0.41) and one.health._barGrey == true and one.power._value == 60
		and one.power.fill._atlas:lower() == "ui-hud-unitframe-player-portraiton-bar-energy", "in the class colour, with the bar of their power")
	expect(one.leader._shown and one.role._shown and one.role._atlas == "roleicon-tiny-healer" and not one.mark._shown and not one.sign._shown and not one.threat._shown,
		"leader and role")
	expect(one.view._alphaBy[1] == HIDDEN and one.view._alphaBy[3][1] == HIDDEN and one.view._alphaBy[3][2] < 1 and one.view._alphaBy[3][3] == 1,
		"out of reach they fade, by values we never see; not where the game cannot tell")
	combat = true
	units.party2 = { player = true, class = "MAGE", online = true, debuffs = { { icon = HIDDEN, dispelName = "Magic" }, { icon = "x", dispelName = HIDDEN } } }
	gameWatches()
	fire("GROUP_ROSTER_UPDATE")
	UpdateRaidAndPartyFrames()
	expect(#errors == 0 and two.button._shown and two.name._text == "party2" and same(two.health._bar, 0.25, 0.78, 0.92), "another one joins in a fight")
	expect(ground._point[2] == two.button, "and the stone grows with the party, in the fight too")
	expect(two.debuffs[1]._shown and two.debuffs[2]._shown and not two.debuffs[3]._shown and two.debuffs[1].icon._file == HIDDEN
		and two.debuffs[1].edge._atlas == "ui-debuff-border-magic-icon" and two.debuffs[2].edge._atlas == "ui-debuff-border-none-icon", "with their debuffs")
	units.party2.hushed = true
	fire("UNIT_AURA", "party2")
	expect(#errors == 0 and not two.debuffs[1]._shown, "where the game tells nothing about them there are none")
	units.party2.hushed = nil
	units.party1.threat, units.party1.mark, units.party1.ready = 3, 8, "ready"
	fire("UNIT_THREAT_SITUATION_UPDATE", "party1")
	fire("RAID_TARGET_UPDATE")
	fire("READY_CHECK")
	expect(one.threat.parts[1]._shown and one.threat.parts[1]._atlas == "UI-HUD-UnitFrame-Target-PortraitOn-OuterGlow" and one.mark._mark == 8 and one.mark._shown and one.sign._atlas == "UI-LFG-ReadyMark-Raid", "threat, mark, ready check")
	units.party1.ready = "waiting"
	fire("READY_CHECK_CONFIRM")
	units.party1.ready = nil
	fire("READY_CHECK_FINISHED")
	expect(one.sign._shown and one.sign._atlas == "UI-LFG-DeclineMark-Raid", "the check is over: no answer is a no, and it can be read for a while")
	runTimers()
	expect(not one.sign._shown, "then it goes")
	units.party1.threat, units.party1.mark, units.party1.ready, units.party1.leader = HIDDEN, HIDDEN, HIDDEN, HIDDEN
	fire("GROUP_ROSTER_UPDATE")
	expect(#errors == 0 and not one.threat._shown and not one.mark._shown and not one.sign._shown and not one.leader._shown, "hidden: not shown, no error")
	units.party1.threat, units.party1.mark, units.party1.ready, units.party1.leader = nil, nil, nil, nil
	expect(one.red._alpha == HIDDEN and one.health.fill._atlas == "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health-Status" and one.heal.fill._atlas == one.health.fill._atlas
		and same(one.name._textColor, 1, 1, 1), "bright, with a white name, and red where it is empty when little is left")
	units.party1.dead = true
	fire("UNIT_HEALTH", "party1")
	expect(one.red._alpha == 0, "not on the dead")
	expect(one.state._text == "Dead" and one.percent._text == "" and one.value._text == "", "dead: a word in place of the numbers")
	units.party1.dead, units.party1.online = nil, false
	fire("UNIT_CONNECTION", "party1")
	expect(one.state._text == "Offline" and one.health._value == 2400 and one.health._barGrey == true and same(one.health._bar, 1, 1, 1)
		and one.view._alpha == 1, "offline: a full bar without colour")
	units.party1.online = true
	fire("UNIT_CONNECTION", "party1")
	expect(one.state._text == "" and same(one.health._bar, 1, 0.96, 0.41), "and back")
	ns.frameSet("party", "partySize", 1.5)
	expect(#errors == 0 and math.abs(box._scale - 0.85) < 0.001, "a new size in a fight waits")
	combat = false
	fire("PLAYER_REGEN_ENABLED")
	expect(math.abs(box._scale - 0.85 * 1.5) < 0.001, "for its end")
	ns.frameSet("party", "partyGap", 20)
	expect(two.button._point[5] == -91, "the gap between them")
	ns.frameSet("party", "manaTall", 1.5)
	ns.frameSet("party", "partyStoneAlpha", 0.5)
	expect(ground._point[5] == -6 and ground._alpha == 0.5, "it reaches below a taller mana bar, as solid as it is set")
	ns.frameSet("party", "partyStoneRoom", 10)
	expect(ground._point[5] == -14 and ground._point[4] == 13, "with as much room as is set")
	ns.frameSet("party", "partyStoneRoom", 2)
	ns.frameSet("party", "manaTall", 1)
	ns.frameSet("party", "partyStoneAlpha", 1)
	backed = false
	PartyFrame:UpdatePartyMemberBackground()
	expect(not ground._shown and one.button._shown, "switched off there: only the frames")
	backed = true
	PartyFrame:UpdatePartyMemberBackground()
	expect(ground._shown and ground._point[2] == two.button, "and on")
	cvars.statusTextDisplay = "NONE"
	fire("CVAR_UPDATE", "statusTextDisplay")
	expect(one.percent._text == "" and one.value._text == "", "the game's own option says which numbers there are")
	cvars.statusTextDisplay = "BOTH"
	-- Edit Mode: its example of a party
	EditModeManagerFrame.ArePartyFramesForcedShown = function() return ns.LibEditMode.editing end
	ns.LibEditMode.editing = true
	ns.LibEditMode.callbacks.enter()
	expect(party[4].button._shown and party[4].button["@unit"] == "player" and party[4].name._text == "player" and one.button["@unit"] == "party1"
		and driven[box] == nil and box._shown, "Edit Mode: you stand in for who is missing")
	expect(ground._shown and ground._point[2] == party[4].button, "the stone behind all four")
	fire("PLAYER_REGEN_DISABLED")
	expect(party[4].button["@unit"] == "party4" and watched[party[4].button] and driven[box] ~= nil, "a fight starts: the real ones are back in time")
	fire("PLAYER_REGEN_ENABLED")
	expect(party[4].button["@unit"] == "player", "after it the example again")
	ns.LibEditMode.editing = false
	ns.LibEditMode.callbacks.exit()
	gameWatches()
	expect(party[4].button["@unit"] == "party4" and not party[4].button._shown and one.button._shown, "and gone with Edit Mode")
	expect(ground._point[2] == two.button, "the stone with them")
	do -- the portrait in one piece with the bars; where things are: in the units of the game's frame, whose picture is what `view` is as big as
		local function near(a, b) return a ~= nil and math.abs(a - b) < 0.05 end
		local function middle(f) return f._point[4] + f._size[1] / 2 + 17, 14.5 - f._point[5] + f._size[2] / 2 end
		local function face() return one.pieces.face end
		units.party1.level = 27
		ns.frameSet("party", "shape", "joined")
		local x, y = middle(face())
		expect(near(x, 69) and near(y, 47.5) and face()._shown and face()._atlas == "face of party1" and not one.face._shown and not one.art._shown
			and face()._parent == one.over and one.over ~= one.view, "joined: the face over the end of the bars, in front of them")
		expect(near(one.button._size[1], 181.8) and near(one.button._size[2], 71.6) and near(one.view._point[4], -16.2) and near(one.view._point[5], -2.8),
			"the button is as big as what is seen, without the room the portrait left")
		expect(near(two.button._point[5], -91.6) and near(box._size[2], 4 * 71.6 + 60), "and the next one stands closer to it")
		expect(one.role._shown and near(one.name._point[4] + one.name._wide / 2, 193 - 17) and one.name._wide < 91 and one.percent._point[4] > 92 - 17 + 10,
			"the texts keep clear of it, and the name of the role's icon")
		expect(not one.level._shown and one.threat.Fitted(), "no level, and the glow goes round this shape")
		local sx, sy = middle(one.sign)
		expect(near(sx, 69) and near(sy, 47.5), "the signs are on it")
		ns.frameSet("party", "shape", "medal")
		expect(one.level._shown and one.level._text == 27 and near(one.level._point[4] + 17, 67.9) and near(14.5 - one.level._point[5], 75.3), "a medallion has a socket: their level")
		units.party1.level = HIDDEN
		fire("UNIT_LEVEL", "party1")
		expect(#errors == 0 and one.level._text == "", "a hidden one is left out")
		units.party1.level = nil
		ns.frameSet("party", "shape", "square")
		expect(near(one.button._size[2], 56.4) and not one.level._shown and face()._mask == nil, "a square one makes a low frame")
		ns.frameSet("party", "faceSize", 2)
		x, y = middle(face())
		expect(near(y, 49.5) and near(one.button._size[2], 2 * 48 * 1.05 + 6) and near(two.button._point[5], -(one.button._size[2] + 20)), "at 200% the members stand further apart: none lies on the next")
		ns.frameSet("party", "faceSize", 1)
		ns.frameSet("party", "manaTall", 1.5)
		expect(ground._point[5] == -1 and near(one.button._size[2], 61.65) and one.foot.list[5]._shown, "a taller mana bar belongs to the frame, the stone ends below it")
		ns.frameSet("party", "manaTall", 1)
		units.party1.online = false
		fire("UNIT_CONNECTION", "party1")
		expect(face()._grey == true or face()._desaturated == true, "offline: a grey face")
		units.party1.online = true
		fire("UNIT_CONNECTION", "party1")
		combat = true
		ns.frameSet("party", "shape", "vine")
		expect(#errors == 0 and one.now.shape.flush, "another one in a fight waits")
		combat = false
		fire("PLAYER_REGEN_ENABLED")
		expect(not one.now.shape.flush and one.now.shape.turn, "for its end")
		ns.frameSet("party", "shape", "game")
		expect(one.now == nil and not face()._shown and one.face._shown and one.art._shown and one.button._size[2] == 71 and two.button._point[5] == -91 and one.name._wide == 101
			and not one.threat.Fitted() and one.view._point[4] == 0, "the game's own again, all of it where it was")
	end
	-- the game's instead of ours
	ns.frameSet("party", "own", false)
	expect(PartyFrame._alpha == 1 and theirs._click == true and PartyFrame.Background._click == true and theirs.HealthBarContainer.HealthBar._motion == true and theirs.ManaBar._motion == true
		and theirs.ManaBar._click == false and theirs.NotPresentIcon._ownAlpha == true and theirs.AuraFrameContainer._point[4] == 48
		and not box._shown and driven[box] == nil
		and not watched[one.button] and one.view._events == nil, "switched off: the game's own, and ours do nothing")
	ns.frameSet("party", "own", true)
	EditModeManagerFrame.UseRaidStylePartyFrames = function() return true end
	UpdateRaidAndPartyFrames()
	expect(PartyFrame._alpha == 1 and not box._shown, "with raid-style party frames in Edit Mode: those")
	EditModeManagerFrame.UseRaidStylePartyFrames = function() return false end
	UpdateRaidAndPartyFrames()
	expect(PartyFrame._alpha == 0 and driven[box] ~= nil, "and ours again without")
	ns.frameSet("party", "partySize", 1)
	ns.frameSet("party", "partyGap", 8)
	units.party1, units.party2 = { player = true, class = "ROGUE", online = true }, nil
	gameWatches()
end

print("Names")
units.target = { player = true, class = "ROGUE", online = true }
fire("PLAYER_TARGET_CHANGED")
expect(targetName._textColor == nil, "names are left alone by default")
ns.set("frames.target.classNames", true)
expect(same(targetName._textColor, 1, 0.96, 0.41) and PlayerName._textColor == nil, "names in class colours, on the target frame only")
ns.setAll("classNames", true)
expect(same(PlayerName._textColor, 0.25, 0.78, 0.92), "and on all frames")
units.target = { reaction = 2, online = true }
fire("PLAYER_TARGET_CHANGED")
expect(same(targetName._textColor, 1, 0.82, 0), "a creature's name is the game's gold again")
ns.setAll("classNames", false)
expect(same(PlayerName._textColor, 1, 0.82, 0), "off: gold again")
ns.setAll("bigHealth", true)
ns.frameSet("target", "classNames", true)
expect(same(targetName._textColor, 1, 1, 1), "in the bar a creature's name is white")
units.target = { player = true, class = "ROGUE", online = true }
fire("PLAYER_TARGET_CHANGED")
expect(same(targetName._textColor, 1, 1, 1), "a player's too, on a bar in the same colour: it could not be read")
ns.frameSet("target", "classHealth", false)
expect(same(targetName._textColor, 1, 0.96, 0.41), "on the game's green in the class colour, where that is asked for")
ns.frameSet("target", "classHealth", true)
ns.setAll("classNames", false)
expect(same(targetName._textColor, 1, 1, 1), "off: white")
ns.setAll("bigHealth", false)
units.target = nil

print("Action buttons")
local b = ActionButton1
ranges[1] = false
ActionButton_UpdateRangeIndicator(b, true, false)
expect(same(b.icon._color, 0.9, 0.15, 0.15), "out of range: the whole icon is red")
b:UpdateUsable()
expect(same(b.icon._color, 0.9, 0.15, 0.15), "the game paints it usable meanwhile: still red")
C_ActionBar.IsUsableAction = function() return false, true end
ranges[1] = true
ActionButton_UpdateRangeIndicator(b, true, true)
expect(same(b.icon._color, 0.5, 0.5, 1), "in range again: the game's colour for it (here: not enough mana)")
C_ActionBar.IsUsableAction = function() return true, false end
ranges[1] = false
ActionButton_UpdateRangeIndicator(b, true, false)
ns.set("rangeTint", false)
expect(same(b.icon._color, 1, 1, 1), "the option off while a button is red: the game's colour at once")
ActionButton_UpdateRangeIndicator(b, true, false)
expect(same(b.icon._color, 1, 1, 1), "and no red after that")
ns.set("rangeTint", true)
expect(same(b.icon._color, 0.9, 0.15, 0.15), "on again while it is still out of range: red")
ranges[1] = nil
ActionButton_UpdateRangeIndicator(b, false, false)
expect(same(b.icon._color, 1, 1, 1), "an action without a range: not red")
ranges[1] = false
ActionButton_UpdateRangeIndicator(b, true, false)
b.action = 7 -- a stance or another page: the button has another action now, and the game paints it
b:UpdateUsable()
expect(same(b.icon._color, 1, 1, 1), "a button that gets another action is not left red")
b.action = 1
b:UpdateUsable()
expect(same(b.icon._color, 0.9, 0.15, 0.15), "back on the action that is out of range: red, without a new range event")
ranges[1] = nil
b:UpdateUsable()
ActionButton_UpdateRangeIndicator(totemButton, true, false)
expect(totemButton.icon._color == nil, "a button that is not on our bars is left to the game")
ActionButton_UpdateRangeIndicator(PetActionButton1, true, false)
expect(PetActionButton1.icon._color == nil, "pet buttons are left to the game")
ns.set("hideMacroNames", true)
ns.set("hideHotkeys", true)
expect(ActionButton5.Name._alpha == 0 and ActionButton5.HotKey._alpha == 0, "macro and key names hidden")
ns.set("hideMacroNames", false)
ns.set("hideHotkeys", false)
expect(ActionButton5.Name._alpha == 1 and ActionButton5.HotKey._alpha == 1, "and shown again")

print("Behind the bars")
local function artOf(file, atlas)
	local list = {}
	local function under(f, top)
		while f and f ~= top do f = f._parent end
		return f ~= nil
	end
	for _, f in ipairs(frames) do
		local other = PWuiForeverMinimapBox and f._parent == PWuiForeverMinimapBox.ground or under(f, PWuiForeverParty.ground) -- (not a bar's)
		if f._type == "Texture" and not other and ((file and f._file == file) or (atlas and f._atlas == atlas)) then list[#list + 1] = f end
	end
	return list
end
do
	local ROCK = "Interface\\FrameGeneral\\UI-Background-Rock"
	local one, right = ActionButton1, MultiBarRightButton1
	expect(#artOf(ROCK) == 0 and (one.SlotArt._alpha or 1) == 1 and (right.SlotArt._alpha or 1) == 1,
		"a new install: the game's picture in the boxes, nothing behind the bars")
	ns.barSet("main", "slotsAlpha", 0.5)
	expect(one.SlotArt._alpha == 0.5 and one.SlotBackground._alpha == 0.5 and (right.SlotArt._alpha or 1) == 1, "the boxes of one bar can be seen through, the other bar's stay")
	one.SlotArt:SetAlpha(1)
	expect(one.SlotArt._alpha == 0.5, "also after the game set them again")
	ns.barSet("main", "slots", false)
	expect(one.SlotArt._alpha == 0 and db.bars.bar4.slots == true, "off: no picture in the boxes of that bar")
	ns.barSet("main", "slots", true)
	ns.barSet("main", "slotsAlpha", 1)
	expect(one.SlotArt._alpha == 1, "and all of it again")

	ns.barSet("main", "stone", true)
	local rock = artOf(ROCK)
	local back = rock[1]:GetParent()
	expect(#rock == 5 and back:IsShown() and back:GetParent() == UIParent and same(rock[1]._color, 0.3, 0.3, 0.3),
		"a background behind the whole bar, only that one, in the theme; it is no child of the game's bar")
	local steps = 0
	for i = 2, 5 do
		local x = rock[i]._point[4]
		if x ~= 0 and rock[i]._point[2] == rock[(i == 2 or i == 4) and 1 or i - 1] then steps = steps + 1 end
	end
	expect(steps == 4, "its corners are cut as those of the metal round it: narrower towards the top and the foot")
	local edge = artOf(nil, "UI-HUD-ActionBar-Frame")
	expect(#edge == 1 and not edge[1]:IsShown(), "no second frame round a bar that has the game's")
	MainActionBar.BorderArt:SetShown(false) -- "Hide Bar Art" in Edit Mode
	expect(edge[1]:IsShown(), "ours while the game's is hidden")
	MainActionBar.BorderArt:SetShown(true)
	expect(not edge[1]:IsShown(), "and gone when it is back")
	combat = true
	MainActionBar:Hide()
	expect(not back:IsShown(), "the bar goes (a vehicle, in a fight too): so does what is behind it")
	MainActionBar:Show()
	combat = false
	expect(back:IsShown(), "and comes with it")
	ns.barSet("main", "stoneAlpha", 0.5)
	expect(back._alpha == 0.5, "the stone can be seen through")
	ns.setLook("night")
	expect(back:IsShown() and one.SlotArt._alpha == 1 and same(rock[1]._color, 0.25 * math.sqrt(0.35), 0.45 * math.sqrt(0.35), 0.95 * math.sqrt(0.35)),
		"another ready look: the background stays as it was picked, in the new colour")
	ns.setLook("game")
	expect(back:IsShown() and same(rock[1]._color, 1, 1, 1) and ns.getLook() == "game", "also with the game's own look")
	ns.setLook("dark")
	ns.barSet("all", "stone", true)
	expect(#artOf(ROCK) == 10 and ns.barGet("all", "stone") == true, "'All bars': every bar at once")
	ns.barSet("all", "stone", false)
	ns.barSet("all", "stoneAlpha", 1)
	expect(not back:IsShown() and ns.barGet("all", "stone") == false, "and off again")
end

print("The gap between the boxes")
do
	local bar, right = MainActionBar, MultiBarRight
	local function x(i) return bar.shownButtonContainers[i]._point[4] end
	bar:UpdateGridLayout()
	expect(x(2) == 47 and bar._size == nil, "the game's gap while it is not the player's")
	ns.barSet("main", "gap", 10)
	expect(x(2) == 47, "a value that is not switched on changes nothing")
	ns.barSet("main", "ownGap", true)
	expect(x(2) == 55 and x(12) == 605 and bar._size[1] == 650 and bar._size[2] == 45 and right._size == nil,
		"10 between the boxes of one bar, which grows with it; the other bar is left alone")
	local late = divider()
	activeDividers[late] = true
	bar:UpdateDividers()
	expect(late._alpha == 0, "the game's dividers do not fit a wide gap: they go")
	bar:UpdateGridLayout() -- another number of buttons, another setting in Edit Mode
	expect(x(2) == 55, "also after the game laid the bar out again")
	combat = true
	bar:UpdateGridLayout()
	expect(x(2) == 47, "in a fight the bar is the game's")
	combat = false
	fire("PLAYER_REGEN_ENABLED")
	expect(x(2) == 55, "after it: the player's gap")
	ns.barSet("bar4", "gap", 0)
	ns.barSet("bar4", "ownGap", true)
	local boxes = right.shownButtonContainers
	expect(boxes[2]._point[1] == "TOPRIGHT" and boxes[2]._point[4] == 0 and boxes[2]._point[5] == -45 and boxes[7]._point[4] == -45
		and boxes[7]._point[5] == 0 and right._size[1] == 90 and right._size[2] == 270, "a bar that stands: down first, then the next column, none between them")
	ns.barSet("main", "ownGap", false)
	expect(x(2) == 47 and bar._size[1] == 562 and late._alpha == 1 and boxes[2]._point[5] == -45, "off: the game's gap, size and dividers; the other bar keeps its own")
	ns.barSet("bar4", "ownGap", false)
	activeDividers[late] = nil

	local above, dragged = frameStub("MultiBarBottomLeft"), frameStub("MultiBarBottomRight")
	for i, f in ipairs({ bar, above, dragged }) do
		f.IsInDefaultPosition = function() return f ~= dragged end
		f.ClearAllPointsBase = function() end
		f.SetPointBase = f.SetPoint
		f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 45 * i)
		f:Show()
	end
	EditModeUtil = { GetBottomActionBars = function() return { bar, above, dragged } end }
	EditModeManagerFrame.GetDefaultAnchor = function() return {} end
	EditModeManagerFrame.GetRightActionBars = function() return {} end
	bar.numRows, bar._size = 2, { 280, 92 }
	bar.GetWidth, bar.GetHeight = function(self) return self._size[1] end, function(self) return self._size[2] end
	ns.barSet("main", "ownGap", true)
	expect(bar._size[2] == 100 and above._point[5] == 98 and dragged._point[5] == 135 and bar._point[5] == 45,
		"two rows further apart: the bar the game stacked on it goes up with it, one the player placed does not")
	bar:UpdateGridLayout()
	expect(above._point[5] == 98, "only once")
	ns.barSet("main", "ownGap", false)
	expect(bar._size[2] == 92 and above._point[5] == 90, "and down again")
	bar.numRows, bar._size, bar.GetWidth, bar.GetHeight = 1, nil, nil, nil
	bar.IsInDefaultPosition, EditModeUtil = nil, nil
end

print("The quest list beside the bars")
do
	local list = frameStub("Questie_BaseFrame")
	list._wide, list._shown = 300, true
	list:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 1450, -200)
	list.GetRect = function(self) return self._point[4], 300, self._wide, 500 end
	list.SetWidth = function(self, w) self._wide = w end
	list.SetHeight, list.SetSize = function() end, function() end
	UIParent.GetWidth, UIParent.GetHeight = function() return 1920 end, function() return 1080 end
	Questie_BaseFrame = list
	runTimers()
	expect(list._point[4] == 1450, "a list that lies on no bar is where Questie put it")
	list:SetWidth(420) -- a long quest name: now it reaches 1870, over the bar that starts at 1800
	runTimers()
	expect(list._point[1] == "TOPLEFT" and list._point[4] == 1450 - (1870 - 1792), "a long quest name: it moves to the left, off the bar")
	list:ClearAllPoints()
	list:SetPoint("TOPLEFT", UIParent, "TOPLEFT", list._wide + 952, -200) -- a click on it: Questie reads its place and sets it again
	runTimers()
	expect(list._point[4] == 1372, "a click on the list does not move it")
	list:SetWidth(300)
	runTimers()
	expect(list._point[4] == 1450, "a short one again: back to its place, also after that click")
	combat = true
	list:SetWidth(420)
	runTimers()
	expect(list._point[4] == 1450, "nothing moves in a fight")
	combat = false
	fire("PLAYER_REGEN_ENABLED")
	expect(list._point[4] == 1372, "after it, it does")
	ns.set("questListClear", false)
	runTimers()
	expect(list._point[4] == 1450, "the setting off: Questie's own place")
	ns.set("questListClear", true)
	runTimers()
	list:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -200) -- the player drags it elsewhere
	runTimers()
	expect(list._point[4] == 100, "dragged to a free place, it stays there")
	MultiBarRight:Hide()
	list:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 1450, -200)
	runTimers()
	expect(list._point[4] == 1450, "a bar that is hidden is in nobody's way")
	MultiBarRight:Show()
	runTimers()
	expect(list._point[4] == 1372, "and when it comes, the list goes aside")
	list:Hide()
end

print("Skins")
do
	local one = ActionButton1
	ns.set("buttonFrame", "classic")
	expect(one.NormalTexture._file == "Interface\\Buttons\\UI-Quickslot2" and math.abs(one.NormalTexture._size[1] - 100 * 66 / 36) < 0.01
		and one.icon._mask == nil, "the classic frame: its art, its size next to the button, square icons")
	expect(one.icon._layer == "BACKGROUND 1", "a square icon lies over the picture of the empty box")
	expect(ActionButton2.PushedTexture._file == "Interface\\Buttons\\UI-Quickslot-Depress" and ActionButton2.PushedTexture._size[1] == 100,
		"a pressed button has the pressed picture of it")
	expect(same(one.NormalTexture._color, 0.3, 0.3, 0.3), "in the theme")
	one:UpdateButtonArt()
	expect(one.NormalTexture._file == "Interface\\Buttons\\UI-Quickslot2", "the game draws its own frame again: the player's stays")
	ns.set("buttonFrame", "plunder")
	expect(one.NormalTexture._atlas == "plunderstorm-actionbar-slot-border" and one.icon._mask == one.IconMask
		and math.abs(one.NormalTexture._size[1] - 100 * 60 / 45) < 0.01, "another one: round icons again")
	expect(one.icon._layer == "BACKGROUND 0", "in the game's layer")
	ns.set("buttonFrame", "none")
	expect(one.NormalTexture._alpha == 0 and one.NormalTexture._atlas == "UI-HUD-ActionBar-IconFrame", "no frame at all")
	ns.set("buttonFrame", "game")
	expect(one.NormalTexture._alpha == 1 and one.NormalTexture._atlas == "UI-HUD-ActionBar-IconFrame" and one.NormalTexture._size[1] == 46
		and one.NormalTexture._point[1] == "TOPLEFT" and one.icon._mask == one.IconMask, "the game's again: its frame, size, place and corners")
	local left = MainActionBar.EndCaps.LeftEndCap.Texture
	ns.set("endCaps", "wyvern")
	expect(left._atlas == "ui-hud-actionbar-wyvern-left", "a wyvern at the ends of an Alliance player's bar")
	MainActionBar:UpdateEndCaps()
	expect(left._atlas == "ui-hud-actionbar-wyvern-left", "also after the game set its own")
	ns.set("endCaps", "game")
	expect(left._atlas == "ui-hud-actionbar-gryphon-left", "and the gryphon back")
	expect(ns.getLook() == "dark", "the settings are a ready look: Forever dark")
	ns.setLook("night")
	expect(db.theme == "custom" and db.color.b == 0.95 and ns.getLook() == "night" and same(playerArt._color, 0.25 * math.sqrt(0.35),
		0.45 * math.sqrt(0.35), 0.95 * math.sqrt(0.35)), "a ready look: all of it at once")
	ns.setColor(0, 1, 0)
	expect(ns.getLook() == nil and ns.LOOKS[5].set.color.b == 0.95, "changed after it: a mix of your own, the ready look itself is as it was")
	ns.setLook("game")
	expect(db.theme == "off" and ns.getLook() == "game", "the game's own")
	ns.setColor(1, 0.5, 0)
	ns.setLook("dark")
	expect(db.color.g == 0.5, "a look that needs no colour leaves the player's alone")
end

print("Elite frame")
do
	local ring = PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.LevelBackgroundCircle
	expect(#artOf(nil, "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold") == 0 and same(ring._color, 0.3, 0.3, 0.3), "none until it is asked for")
	ns.frameSet("player", "eliteDark", false)
	ns.frameSet("player", "ornament", "elite")
	local dragon = artOf(nil, "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold")[1]
	expect(dragon and dragon:IsShown() and dragon._coords[1] == 1 and dragon._coords[2] == 0, "the elite's dragon, mirrored to your side")
	local p, to, _, x, y = dragon:GetPoint()
	expect(p == "TOPLEFT" and to == PlayerFrame.PlayerFrameContent.PlayerFrameContentMain and x == -1 and y == 0, "round your portrait")
	expect(not dragon._grey and same(dragon._color, 1, 1, 1) and playerArt._grey and same(playerArt._color, 1, 0.8, 0.35) and same(ring._color, 1, 0.8, 0.35),
		"in its own gold, and the whole frame with it: the edges and the ring of your level, in a dark theme too")
	ns.frameSet("player", "eliteDark", true)
	expect(dragon._grey and same(dragon._color, 0.65, 0.65, 0.65) and same(playerArt._color, 0.3, 0.3, 0.3) and same(ring._color, 0.3, 0.3, 0.3),
		"its dark one: the frame in the theme, the dragon half as dark")
	ns.set("theme", "bronze")
	expect(not dragon._grey and playerArt._grey and same(playerArt._color, 0.3, 0.3 * 0.8, 0.3 * 0.35), "the theme that keeps the colours: gold, only darker")
	ns.set("theme", "off")
	expect(not dragon._grey and same(dragon._color, 1, 1, 1) and same(playerArt._color, 1, 0.8, 0.35), "no theme: gold")
	playerArt:SetVertexColor(1, 1, 1) -- the game draws its frame again
	expect(same(playerArt._color, 1, 0.8, 0.35), "also after the game drew its frame again")
	PlayerFrame_ToVehicleArt()
	expect(not dragon:IsShown() and playerArt._grey == false and same(playerArt._color, 1, 1, 1), "not on a vehicle")
	ns.frameSet("player", "ornament", "rare")
	expect(not dragon:IsShown() and dragon._atlas == "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver-Winged", "also when it is changed in one")
	PlayerFrame_ToPlayerArt()
	expect(dragon:IsShown() and playerArt._grey and same(playerArt._color, 1, 1, 1), "back on you: the silver one, and the frame in silver")
	ns.frameSet("player", "ornament", "none")
	expect(not dragon:IsShown() and playerArt._grey == false and same(playerArt._color, 1, 1, 1) and ring._grey == false, "and none again: the game's bronze")
	ns.set("theme", "dark")
	expect(same(playerArt._color, 0.3, 0.3, 0.3), "in the theme as before")
end

print("Buffs")
local buff = BuffFrame.auraFrames[1]
local function borderOf(button)
	for _, f in ipairs(frames) do
		if f._parent == button and f._type == "Texture" and f._atlas == "UI-HUD-ActionBar-IconFrame" then return f end
	end
end
local border = borderOf(buff)
expect(border ~= nil and border:IsShown() and same(border._color, 0.3, 0.3, 0.3), "a buff has the action buttons' frame, darkened")
expect(buff.Icon._mask ~= nil and buff.Icon._mask._atlas == "UI-HUD-ActionBar-IconFrame-Mask", "and their rounded corners")
expect(buff.Icon._mask._size[1] == 150 and buff.Icon._mask._point[1] == "CENTER",
	"the mask is half as large again as the icon, as the game sizes it: the whole icon shows")
local newBuff = auraButton()
table.insert(BuffFrame.auraFrames, newBuff)
BuffFrame:UpdateAuraButtons()
expect(borderOf(newBuff) ~= nil and newBuff.Icon._mask ~= nil, "a button the game makes later is dressed when it lays the buffs out")
local count = 0
for _, f in ipairs(frames) do if f._parent == buff and f._type == "Texture" then count = count + 1 end end
expect(count == 1, "a button is dressed once, however often the buffs change")
newBuff.auraType = "TempEnchant"
BuffFrame:UpdateAuraButtons()
expect(not borderOf(newBuff):IsShown() and newBuff.Icon._mask == nil, "a weapon enchant keeps the game's own border")
newBuff.auraType = "Buff"
BuffFrame:UpdateAuraButtons()
expect(borderOf(newBuff):IsShown() and newBuff.Icon._mask ~= nil, "the same button with a buff again: ours")
ns.set("auraBorders", false)
expect(not border:IsShown() and buff.Icon._mask == nil, "off: no frame and square corners, as the game draws them")
ns.set("auraBorders", true)
expect(border:IsShown() and buff.Icon._mask ~= nil, "on again")

print("Experience bar")
local xp = MainStatusTrackingBarContainer.bars[4]
expect(xpText:IsShown(), "the numbers show at login")
xp:UpdateTextVisibility() -- the mouse left the bar: the game hides the text
expect(xpText:IsShown(), "and stay when the game would hide them")
ns.set("statusText", false)
expect(not xpText:IsShown(), "off: the game's own rule (hidden)")
cvarText = true
xp:UpdateTextVisibility()
expect(xpText:IsShown(), "(the game's own setting still shows them)")
cvarText = false
ns.set("statusText", true)
do
	local sb, rest, tick = xp.StatusBar, xp.ExhaustionLevelFillBar, xp.ExhaustionTick
	local function ticks(alpha) -- (hidden: a fade of the bar's gives them an alpha of their own)
		for t in pairs(xpTicks) do if t:IsShown() ~= (alpha == 1) then return false end end
		return true
	end
	local light
	for _, f in ipairs(frames) do if f._parent == xp.OverlayFrame and f._atlas == "UI-CastingBar-Pip" then light = f end end
	expect(ticks(0) and tick._alpha == 0, "no ticks on it, and no bracket")
	xpTicks[frameStub()] = true
	MainStatusTrackingBarContainer:UpdateDividers()
	expect(ticks(0), "nor on one the game divides anew")
	expect(sb.fill._atlas == "widgetstatusbar-fill-white" and sb.fill._mask ~= nil and sb.fill._gradient[3].b > sb.fill._gradient[2].b
		and sb.fill._gradient[3].b > sb.fill._gradient[3].r, "a smooth fill in the blue of rested experience, cut like the bar's frame")
	expect(rest._atlas == "widgetstatusbar-fill-white" and rest._color[3] < sb.fill._gradient[3].b * 0.7 and rest._mask == sb.fill._mask, "how far the rest goes: the same, darker")
	expect(light._shown == true and light._point[2] == sb.fill, "a light at the end of the fill")
	sb:SetValue(0)
	expect(light._shown == false, "none on an empty bar")
	sb:SetValue(41400)
	expect(light._shown == false, "nor on a full one")
	sb:SetValue(17443)
	expect(xpText._text == "XP  17,443 / 41,400  \194\183  42%", "numbers that can be read, and the percentage")
	xp:SetBarText("Orgrimmar 4200 / 12000")
	expect(xpText._text == "Orgrimmar  4,200 / 12,000  \194\183  35%", "a reputation's too")
	xp:SetBarText("Orgrimmar")
	expect(xpText._text == "Orgrimmar", "one at its end is only a name")
	xp:SetBarText(HIDDEN)
	expect(xpText._text == HIDDEN and #errors == 0, "a hidden text is left alone")
	xp:SetBarText("XP: 17443/41400")
	sb:SetStatusBarTexture("UI-HUD-ExperienceBar-Fill-Experience")
	expect(sb.fill._atlas == "widgetstatusbar-fill-white" and sb.fill._gradient[3].r > sb.fill._gradient[3].g, "no longer rested: purple, as the game's")
	ns.set("plainStatus", false)
	expect(ticks(1) and tick._alpha == 1 and sb.fill._atlas == "UI-HUD-ExperienceBar-Fill-Experience" and sb.fill._gradient == nil and sb.fill._mask == nil
		and rest._atlas == "UI-HUD-ExperienceBar-Fill-Prediction" and rest._mask == nil and tick.placed == 1 and light._shown == false
		and xpText._text == "XP: 17443/41400", "off: the game's own bar, piece for piece")
	sb:SetStatusBarTexture("UI-HUD-ExperienceBar-Fill-Rested")
	expect(sb.fill._atlas == "UI-HUD-ExperienceBar-Fill-Rested", "and the game's fills stay the game's")
	ns.set("plainStatus", true)
	expect(sb.fill._atlas == "widgetstatusbar-fill-white" and light._shown == true and ticks(0), "on again")
end

print("No experience bar in a battleground")
do
	local c, before = MainStatusTrackingBarContainer, IsInInstance
	local honor, tick = c.bars[2], xp.ExhaustionTick
	expect(c.alpha == 1 and xp._motion, "seen in the world")
	IsInInstance = function() return true, "party" end
	fire("PLAYER_ENTERING_WORLD", false, false)
	expect(c.alpha == 1, "and in a dungeon")
	IsInInstance = function() return true, "pvp" end
	fire("PLAYER_ENTERING_WORLD", false, false)
	expect(c.alpha == 0 and c.step.to == 0 and not xp._motion and not tick._motion and xp:IsShown(), "in a battleground it is clear and does not notice the mouse; the game still has it")
	c.pending = 2
	c:FadeIn()
	expect(c.alpha == 1 and honor:IsShown() and not xp:IsShown() and xp._motion, "the honor bar the game puts there is seen")
	honor.StatusBar:SetValue(0)
	fire("PLAYER_ENTERING_WORLD", false, false)
	expect(c.alpha == 0 and c.step.to == 0, "but not while it is empty")
	honor.StatusBar:SetValue(150)
	expect(c.alpha == 1 and c.step.to == 1, "the first honor brings it back")
	honor.StatusBar:SetValue(HIDDEN)
	fire("PLAYER_ENTERING_WORLD", false, false)
	expect(c.alpha == 1 and #errors == 0, "and one the game keeps secret is seen")
	c.pending = 4
	c:FadeIn()
	expect(c.alpha == 0 and not xp._motion, "the experience bar the game fades in there is not")
	ns.LibEditMode.editing = true
	ns.LibEditMode.callbacks.enter()
	expect(c.alpha == 1 and xp._motion, "Edit Mode shows it")
	ns.LibEditMode.editing = false
	ns.LibEditMode.callbacks.exit()
	expect(c.alpha == 0, "until it closes")
	ns.set("hideXpPvp", false)
	expect(c.alpha == 1 and c.step.to == 1, "switched off: seen there too")
	ns.set("hideXpPvp", true)
	expect(c.alpha == 0, "on again")
	c.alpha, c.pending = 0, nil
	c:ApplyPendingBarToShow()
	IsInInstance = before
	fire("PLAYER_ENTERING_WORLD", false, false)
	expect(c.alpha == 0 and c.step.to == 1, "outside again, with no bar there: the empty frame is not shown")
	c.pending = 4
	c:FadeIn()
	expect(c.alpha == 1 and xp._motion and tick._motion and #errors == 0, "and the game fades its bar in as before")
end

print("The glow of a fight")
do
	local container, theirArt = PlayerFrame.PlayerFrameContainer, TargetFrame.TargetFrameContainer
	local flash, theirFlash = container.FrameFlash, theirArt.Flash
	local function glowOf(parent)
		for _, f in ipairs(frames) do if f._parent == parent and f._atlas == "UI-HUD-UnitFrame-Target-PortraitOn-OuterGlow" then return f end end
	end
	local mine, his = glowOf(container), glowOf(theirArt)
	local function beats()
		for _, f in ipairs(frames) do if f._parent == mine and f._type == "AnimationGroup" then return f._playing == true end end
		return false
	end
	-- PlayerFrame_UpdateStatus
	local function status(fight, rest)
		PlayerFrame.inCombat = fight
		if fight then playerGlow:SetVertexColor(1, 0, 0, 1) elseif rest then playerGlow:SetVertexColor(1, 0.88, 0.25, 1) end
		playerGlow:SetShown(fight or rest or false)
	end
	expect(mine ~= nil and not mine._shown and mine._coords[1] == 1 and mine._coords[2] == 0 and his._coords == nil, "a glow round the frame, on your side mirrored; dark as long as nothing happens")
	status(true)
	playerGlow:SetAlpha(0.6)
	expect(mine._shown == true and same(mine._color, 1, 0, 0) and beats() and playerGlow._alpha == 0, "a fight: red and beating, and no line through the health bar")
	flash:SetVertexColor(1, 0.6, 0)
	flash:Show()
	expect(same(mine._color, 1, 0.6, 0) and flash._alpha == 0, "a threat on you: in its colour")
	flash:Hide()
	expect(same(mine._color, 1, 0, 0), "gone: red again")
	status(false, true)
	expect(mine._shown == true and same(mine._color, 1, 0.88, 0.25) and not beats() and mine._alpha == 0.5, "a rest: gold, and calm")
	status(true)
	do -- a frame with a lower foot
		ns.frameSet("player", "bigHealth", true)
		ns.frameSet("player", "manaTall", 1.8)
		local parts, beating = {}, 0
		for _, f in ipairs(frames) do
			if f._parent == container and f ~= mine and f._shown and f._size and f._coords and same(f._color or {}, 1, 0, 0) then
				parts[#parts + 1] = f
				if f.beat and f.beat._playing then beating = beating + 1 end
			end
		end
		expect(not mine._shown and #parts == 5 and beating == 5, "a lower foot: the glow in five pieces that beat as one")
		expect(math.abs(parts[3]._point[5] + 68) < 0.01 and parts[4]._size[2] == 8 and parts[1]._coords[1] > parts[1]._coords[2] and parts[5]._coords[1] < parts[5]._coords[2],
			"lower under the bars, and round the corner at the portrait")
		status(false, true)
		expect(parts[1]._alpha == 0.5 and not parts[1].beat._playing and same(parts[3]._color, 1, 0.88, 0.25), "calm in a rest")
		ns.frameSet("player", "manaTall", 1)
		expect(mine._shown and not parts[1]._shown and mine._alpha == 0.5, "in one piece again")
		ns.frameSet("player", "bigHealth", false)
	end
	status(false)
	expect(mine._shown == false, "nothing: dark")
	status(true)
	playerGlow:SetAlpha(0.6)
	ns.frameSet("player", "hideGlow", true)
	expect(mine._shown == false and not beats() and playerGlow._alpha == 0, "hidden: neither ours nor the game's")
	ns.frameSet("player", "hideGlow", false)
	ns.frameSet("player", "outerGlow", false)
	expect(mine._shown == false and playerGlow._alpha == 0.6, "off: the game's own")
	ns.frameSet("player", "outerGlow", true)
	PlayerFrame_ToVehicleArt()
	expect(mine._shown == false and playerGlow._alpha == 0.6, "a vehicle has a frame of another shape: the game's own")
	PlayerFrame_ToPlayerArt()
	expect(mine._shown == true and playerGlow._alpha == 0, "out of it: ours")
	status(false)
	theirFlash:SetAtlas("UI-HUD-UnitFrame-Target-PortraitOn-InCombat")
	theirFlash:SetVertexColor(HIDDEN, HIDDEN, HIDDEN)
	theirFlash:Show()
	expect(his._shown == true and his._color[1] == HIDDEN and theirFlash._alpha == 0 and #errors == 0, "a threat on your target, in a colour the game hides: handed on")
	theirFlash:SetAtlas("UI-HUD-UnitFrame-Target-MinusMob-PortraitOn-InCombat")
	expect(his._shown == false and theirFlash._alpha == 1, "a small creature's frame has the game's")
	theirFlash:SetAtlas("UI-HUD-UnitFrame-Target-PortraitOn-InCombat")
	theirFlash:Hide()
	expect(his._shown == false, "gone")
end

print("Crossed swords in a fight")
do
	local function of(parent)
		for _, f in ipairs(frames) do if f._parent == parent and f._atlas == "countdown-swords" then return f end end
	end
	local mine, his, focus = of(PlayerFrame.PlayerFrameContainer), of(TargetFrame.TargetFrameContainer), of(FocusFrame.TargetFrameContainer)
	local target, focused = units.target, units.focus
	local function flags(unit, on)
		units[unit].fighting = on
		fire("UNIT_FLAGS", unit)
	end
	expect(mine and his and focus and not mine._shown and not his._shown and not focus._shown, "nobody fights: none")
	units.player.fighting = true
	fire("PLAYER_REGEN_DISABLED")
	expect(mine._shown == true and mine._size[1] == 44 and mine._point[1] == "LEFT" and mine._point[4] == 216, "you: beside the end of your bars")
	units.target = { reaction = 2, online = true, fighting = true }
	fire("PLAYER_TARGET_CHANGED")
	expect(his._shown == false, "a creature has none")
	units.target = { player = true, class = "ROGUE", online = true }
	fire("PLAYER_TARGET_CHANGED")
	expect(his._shown == false, "nor a player who is in no fight")
	flags("target", true)
	expect(his._shown == true and his._point[1] == "RIGHT" and focus._shown == false, "a player who is: on the other side, mirrored to yours")
	flags("target", false)
	expect(his._shown == false and mine._shown == true, "out of it: gone, yours stays")
	units.focus = { player = true, class = "MAGE", online = true, fighting = true }
	fire("PLAYER_FOCUS_CHANGED")
	expect(focus._shown == true, "your focus too")
	units.focus.secret = true
	fire("UNIT_FLAGS", "focus")
	expect(focus._shown == false and #errors == 0, "one the game tells nothing about: none, and no error")
	units.focus.secret = nil
	fire("UNIT_FLAGS", "nameplate3")
	ns.frameSet("player", "fightSize", 1.5)
	expect(mine._size[1] == 66 and his._size[1] == 44, "a size for each frame")
	ns.frameSet("player", "fight", false)
	expect(mine._shown == false, "it can be turned off")
	ns.LibEditMode.callbacks.enter()
	expect(mine._shown == false and his._shown == true, "Edit Mode shows those that are on, to be set")
	ns.frameSet("player", "fight", true)
	expect(mine._shown == true, "and one that is turned on there")
	units.player.fighting = nil
	ns.LibEditMode.callbacks.exit()
	expect(mine._shown == false and his._shown == false, "closed: as it is")
	ns.frameSet("player", "fightSize", 1)
	units.target, units.focus = target, focused
	fire("PLAYER_REGEN_ENABLED")
	fire("PLAYER_TARGET_CHANGED")
	fire("PLAYER_FOCUS_CHANGED")
end

print("Pieces of a frame")
local playerLevel = PlayerLevelText
ns.frameSet("player", "outerGlow", false) -- (the game's own glow, to be hidden)
expect(PlayerName._alpha == nil and PlayerFrame._alpha == nil and tot._scale == nil and tot._point == nil,
	"a new install hides nothing and moves nothing")
ns.frameSet("player", "hideName", true)
expect(PlayerName._alpha == 0 and playerLevel._alpha == nil, "your name is out of sight, nothing else")
PlayerName:SetAlpha(1)
expect(PlayerName._alpha == 0, "it stays so when the game sets it again")
ns.frameSet("player", "hideGlow", true)
playerGlow:SetAlpha(0.5) -- the rest glow pulses
expect(playerGlow._alpha == 0 and PlayerFrame.PlayerFrameContainer.FrameFlash._alpha == 0, "the rest and combat glow too, while the game pulses it")
ns.frameSet("player", "hideGlow", false)
expect(playerGlow._alpha == 0.5, "shown again, it is as bright as the game last asked")
ns.frameSet("player", "outerGlow", true)
ns.frameSet("player", "hideName", false)
expect(PlayerName._alpha == 1, "your name is back")
local targetMain = TargetFrame.TargetFrameContent.TargetFrameContentMain
ns.frameSet("target", "hideLevel", true)
ns.frameSet("target", "hideRep", true)
expect(targetMain.LevelText._alpha == 0 and targetMain.LevelBackgroundCircle._alpha == 0 and targetMain.ReputationColor._alpha == 0
	and playerLevel._alpha == nil and FocusFrame.TargetFrameContent.TargetFrameContentMain.LevelText._alpha == nil,
	"the target's level and name strip, on the target frame only")
-- The game sets some alphas along with a colour: the strip on every new target, the glow when a fight starts.
targetMain.ReputationColor:SetVertexColor(1, 0, 0, 1)
targetMain.LevelText:SetTextColor(1, 0.82, 0, 1)
expect(targetMain.ReputationColor._alpha == 0 and targetMain.LevelText._alpha == 0, "they stay out of sight when the game colours them again")
ns.frameSet("target", "classNames", true)
ns.frameSet("target", "hideName", true)
units.target = { player = true, class = "MAGE", online = true }
fire("PLAYER_TARGET_CHANGED")
expect(targetName._alpha == 0 and same(targetName._textColor, 0.25, 0.78, 0.92), "a hidden name stays hidden when we colour it ourselves")
units.target = nil
ns.frameSet("target", "hideName", false)
ns.frameSet("target", "classNames", false)
ns.frameSet("target", "hideLevel", false)
ns.frameSet("target", "hideRep", false)
expect(targetMain.ReputationColor._alpha == 1 and targetMain.LevelText._alpha == 1, "shown again as the game last coloured them")
local swords = PlayerFrame.PlayerFrameContent.PlayerFrameContentContextual.AttackIcon
ns.frameSet("player", "hideCorner", true)
expect(swords._alpha == 0, "the corner of your portrait: the crossed swords of a fight too")
expect(PlayerFrame.PlayerFrameContainer.PlayerPortraitMask._atlas == "CircleMask", "the portrait is round then, without the square corner")
ns.frameSet("player", "hideCorner", false)
expect(PlayerFrame.PlayerFrameContainer.PlayerPortraitMask._atlas == "UI-HUD-UnitFrame-Player-Portrait-Mask", "and the game's shape again with it")

print("Opacity")
ns.frameSet("target", "alpha", 0.5)
expect(TargetFrame._alpha == 0.5 and PlayerFrame._alpha == nil and FocusFrame._alpha == nil, "the target frame at 50%, the others untouched")
ns.frameSet("target", "alpha", 1)
expect(TargetFrame._alpha == 1, "and solid again")

print("The portrait")
do
	local mineOf, theirsOf = PlayerFrame.PlayerFrameContainer, TargetFrame.TargetFrameContainer
	local mine, his = PlayerFrame.PlayerFrameContent.PlayerFrameContentMain, TargetFrame.TargetFrameContent.TargetFrameContentMain
	local extra, his2 = PlayerFrame.PlayerFrameContent.PlayerFrameContentContextual, TargetFrame.TargetFrameContent.TargetFrameContentContextual
	local function near(a, b) return a ~= nil and math.abs(a - b) < 0.05 end
	-- where the middle of a region is, in the units of its frame
	local function at(f, x, y)
		local p, k = f._point, f:GetScale()
		if p[1] == "CENTER" then return p[3] == "TOPLEFT" and near(p[4] * k, x) and near(-p[5] * k, y) end
		return p[1] == "TOPLEFT" and near(p[4] + f._size[1] / 2, x) and near(-p[5] + f._size[2] / 2, y)
	end
	local function on(parent, layer) -- what is shown of ours in this layer
		local list = {}
		for _, f in ipairs(frames) do if f._parent == parent and f._layer == layer and f._shown then list[#list + 1] = f end end
		return list
	end
	local badge, theirBadge = mine.PvpBackgroundIcon, his2.PvpBackgroundIcon
	playerArt:SetVertexColor(1, 1, 1, 1) -- (a test above had the game make it half as solid)
	expect(badge._layer == "OVERLAY 5" and theirBadge._layer == "OVERLAY 5" and at(badge, 18.6, 53) and at(theirBadge, 213.6, 52.6),
		"the game's own portrait: the faction icon lies over the ring of the level, and higher")
	expect(#on(mine, "ARTWORK 4") == 0 and #on(mineOf, "BACKGROUND 2") == 0 and mineOf.PlayerPortrait._point[4] == 0 and mineOf.PlayerPortrait._size[1] == 100, "nothing else of ours, its portrait back in its place")

	ns.frameSet("player", "shape", "joined")
	local face, theirFace = on(mine, "ARTWORK 4")[1], on(his, "ARTWORK 4")[1]
	expect(db.frames.target.shape == "joined" and db.frames.focus.shape == "game", "a shape for you and your target together, not for your focus")
	expect(#on(mineOf, "BACKGROUND 2") == 2 and #on(theirsOf, "BACKGROUND 2") == 2 and playerArt._alpha == 0, "the box of the bars, closed at the portrait, for the game's picture")
	expect(face._atlas == "face of player" and at(face, 69, 47.5) and at(theirFace, 163.5, 45.5) and near(face._size[1], 56.4),
		"the face over the end of the bars, as high for both")
	expect(at(mineOf.PlayerPortrait, 69, 47.5) and at(mineOf.PlayerPortraitMask, 69, 47.5) and near(mineOf.PlayerPortrait._size[1], 56.4), "the game's lies under it, for what hangs on it")
	expect(at(badge, 35.2, 44.5) and at(theirBadge, 197.3, 42.5) and badge._layer == "OVERLAY 5", "the faction icon at its side")
	expect(at(mine.LevelBackgroundCircle, 48, 71.2) and at(his.LevelBackgroundCircle, 184.5, 69.2), "the level at its corner")
	expect(#on(mine, "ARTWORK 5") == 1 and same(on(mine, "ARTWORK 5")[1]._color, 0.3, 0.3, 0.3) and same(face._color or { 1, 1, 1 }, 1, 1, 1), "the ring in the theme, the face as it is")
	expect(his.ManaBar._level == his:GetFrameLevel(), "no bar of your target's lies over its ring")
	local box = mine.HealthBarsContainer
	expect(box.LeftText.points.LEFT[3] > 12 and near(mine.ManaBarArea.ManaBar.LeftText.points.LEFT[3], box.LeftText.points.LEFT[3])
		and his.HealthBarsContainer.RightText.points.RIGHT[3] < -12
		and near(his.ManaBar.RightText.points.RIGHT[3] + 7, his.HealthBarsContainer.RightText.points.RIGHT[3] + 3)
		and PlayerName._wide < 110 and his.Name._wide < 110, "names and numbers keep clear of it, those of both bars in one line")

	-- the glow is drawn round the shape, whatever the switch for the game's own portrait says
	ns.frameSet("player", "outerGlow", false)
	PlayerFrame.inCombat = true
	playerGlow:SetVertexColor(1, 0, 0, 1)
	playerGlow:SetShown(true)
	local lit = on(mineOf, "BACKGROUND -8")
	expect(#lit == 8 and playerGlow._alpha == 0 and same(lit[1]._color, 1, 0, 0) and lit[1].beat._playing, "a fight: a glow round the bars and the ring, all of it in one beat")
	ns.frameSet("player", "shape", "square")
	expect(#on(mineOf, "BACKGROUND -8") == 12 and near(on(mineOf, "BACKGROUND -8")[1]._size[1], 45.4), "round a square one: corners and edges twice")
	PlayerFrame.inCombat = false
	playerGlow:SetShown(false)
	expect(#on(mineOf, "BACKGROUND -8") == 0, "out of it: dark")
	ns.frameSet("player", "outerGlow", true)

	-- each shape
	expect(at(face, 65, 49.5) and face._mask == nil and on(mine, "ARTWORK 5")[1]._size ~= nil and at(mine.LevelBackgroundCircle, 46, 68.5), "square: as high as the bars, the face not cut round")
	expect(box.LeftText.points.LEFT[3] == 2 and PlayerName._wide == 116 and PlayerName._point[4] == 149, "beside the bars: names and numbers where the game has them")
	ns.frameSet("player", "shape", "medal")
	expect(face._mask ~= nil and mine.LevelBackgroundCircle._alpha == 0 and at(mine.LevelBackgroundCircle, 67.9, 75.3), "a medallion: the level in the socket of its own art, without the game's disc")
	expect(same(on(mine, "ARTWORK 5")[1]._color, 0.65, 0.65, 0.65), "its dark metal gets more light in the theme")
	ns.frameSet("player", "shape", "jewel")
	local stone = on(mine, "ARTWORK 6")
	expect(#stone == 1 and stone[1]._color == nil and mine.LevelBackgroundCircle._alpha == 1, "a jewel: the stone keeps its colour in a dark theme")
	expect(same(on(mine, "ARTWORK 5")[1]._color, 0.3, 0.3, 0.3), "and its ring is as dark as the bars again")
	ns.frameSet("player", "shape", "vine")
	local leaves, hisLeaves = on(mine, "ARTWORK 5")[1], on(his, "ARTWORK 5")[1]
	expect(#on(mine, "ARTWORK 6") == 0 and leaves._coords[1] < leaves._coords[2] and hisLeaves._coords[1] > hisLeaves._coords[2], "vines on the outer side, mirrored for your target")

	-- size and height, in a fight too
	ns.frameSet("player", "shape", "joined")
	combat = true
	ns.frameSet("player", "faceSize", 1.5)
	expect(near(face._size[1], 84.6) and near(theirFace._size[1], 84.6) and box.HealthBar.high == 20 and PlayerFrame:GetScale() == 1 and #errors == 0,
		"half as big again: the portrait alone, in a fight too, your target's with it")
	ns.frameSet("player", "faceSize", 1)
	ns.frameSet("player", "faceHigh", 10)
	expect(at(face, 71, 37.5) and at(theirFace, 161.5, 35.5) and -badge._point[5] * badge:GetScale() < 35, "10 higher, with the icon and all")
	ns.frameSet("player", "faceHigh", 0)
	ns.frameSet("player", "together", false)
	ns.frameSet("target", "faceSize", 0.7)
	expect(near(theirFace._size[1], 39.5) and near(face._size[1], 56.4), "apart: a size for each")
	ns.frameSet("target", "faceSize", 1)
	ns.frameSet("player", "together", true)
	combat = false
	fire("PLAYER_REGEN_ENABLED")

	-- what the game does to the face
	mineOf.PlayerPortrait:SetVertexColor(0.5, 0.5, 0.5)
	expect(same(face._color, 0.5, 0.5, 0.5), "greyed by the game: ours too")
	mineOf.PlayerPortrait:SetVertexColor(1, 1, 1)
	units.target = { player = true, class = "ROGUE", online = true }
	ns.frameSet("target", "classPortrait", true)
	expect(theirFace._atlas == "classicon-rogue" and face._atlas == "face of player", "the icon of a class in it")
	units.target = { reaction = 2, online = true }
	UnitFramePortrait_Update(TargetFrame)
	expect(theirFace._atlas == "face of target", "and the face of a creature")
	ns.frameSet("target", "classPortrait", false)

	-- dragons
	ns.frameSet("player", "shape", "square")
	TargetFrame.dragon = { "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold", 0, 1 }
	TargetFrame:CheckClassification()
	local dragon = on(his, "ARTWORK 6")[1]
	expect(dragon and dragon._atlas == TargetFrame.dragon[1] and theirsOf.BossPortraitFrameTexture._alpha == 0 and theirFace._mask ~= nil and at(theirFace, 163.5, 45.5) and face._mask == nil,
		"an elite: its dragon over the bars, round a round portrait; yours stays square")
	expect(near(dragon._point[4], 132 - 15.1) and near(dragon._point[5], 1 + 4.1), "the dragon goes with the ring")
	TargetFrame.dragon = nil
	TargetFrame:CheckClassification()
	expect(not dragon._shown and theirFace._mask == nil, "a plain one: square again")
	ns.frameSet("player", "ornament", "elite")
	local own = on(mine, "ARTWORK 6")[1]
	expect(own and near(own._point[4], -1 + 15.4) and near(own._point[5], 2.5) and face._mask ~= nil and same(on(mineOf, "BACKGROUND 2")[1]._color, 0.3, 0.3, 0.3),
		"your own dragon too, with the ring")
	ns.frameSet("player", "eliteDark", false)
	expect(same(on(mineOf, "BACKGROUND 2")[1]._color, 1, 0.8, 0.35) and same(on(mine, "ARTWORK 5")[1]._color, 1, 0.8, 0.35), "in its gold: the box and the ring as well")
	ns.frameSet("player", "eliteDark", true)
	ns.frameSet("player", "ornament", "none")

	-- other pictures of the frame
	local third = mineOf.AlternatePowerFrameTexture
	local high = on(mineOf, "BACKGROUND 2")[1]._size[2]
	third:Show()
	PlayerFrame_ToPlayerArt()
	expect(third._alpha == 0 and near(on(mineOf, "BACKGROUND 2")[1]._size[2], high) and at(face, 59.5, 55), "a druid in a form: a third bar, a taller box and portrait")
	third:Hide()
	PlayerFrame_ToPlayerArt()
	expect(at(face, 65, 49.5), "and as before")
	PlayerFrame_ToVehicleArt()
	expect(playerArt._alpha == 1 and #on(mine, "ARTWORK 4") == 0 and #on(mineOf, "BACKGROUND 2") == 0 and mineOf.PlayerPortrait._size[1] == 100, "a vehicle has a frame of its own: the game's")
	PlayerFrame_ToPlayerArt()
	expect(playerArt._alpha == 0 and #on(mine, "ARTWORK 4") == 1, "out of it: ours")
	ns.frameSet("player", "bigHealth", true)
	ns.frameSet("player", "manaTall", 1.8)
	expect(at(face, 61, 53.5) and near(face._size[1], 51.5), "a taller mana bar: the square is as high as the box")
	ns.frameSet("player", "manaTall", 1)
	ns.frameSet("player", "bigHealth", false)

	ns.frameSet("player", "shape", "game")
	expect(playerArt._alpha == 1 and theirsOf.FrameTexture._alpha == 1 and #on(mine, "ARTWORK 4") == 0 and #on(his, "ARTWORK 5") == 0 and #on(mineOf, "BACKGROUND 2") == 0
		and mineOf.PlayerPortrait._size[1] == 100 and box.LeftText.points.LEFT[3] == 2 and PlayerName._wide == 116 and his.Name._wide == 117 and at(badge, 18.6, 53) and #errors == 0,
		"the game's own: everything where it was")
end

print("Class icons")
units.target = { player = true, class = "ROGUE", online = true }
ns.frameSet("target", "classPortrait", true)
expect(TargetFrame.portrait._atlas == "classicon-rogue" and PlayerFrame.portrait._atlas == nil, "the target shows the icon of its class, you keep your face")
UnitFramePortrait_Update(TargetFrame) -- the game draws the face again (a new target, a changed portrait)
expect(TargetFrame.portrait._atlas == "classicon-rogue", "and again after the game drew the face")
units.target = { reaction = 2, online = true }
UnitFramePortrait_Update(TargetFrame)
expect(TargetFrame.portrait._atlas == "face of target", "a creature keeps its face")
units.target = { player = true, class = "ROGUE", online = true, secret = true }
expect(pcall(UnitFramePortrait_Update, TargetFrame) and #errors == 0, "a unit hidden in a fight breaks nothing")
units.target = { player = true, class = "ROGUE", online = true }
UnitFramePortrait_Update(TargetFrame)
TargetFrame.portrait._atlas = "face of target" -- the game's own portrait option was changed: it draws them all its own way
fire("CVAR_UPDATE", "ReplaceOtherPlayerPortraits", "0")
runTimers()
expect(TargetFrame.portrait._atlas == "classicon-rogue", "ours again after the game's own portrait option changed")
ns.frameSet("target", "classPortrait", false)
expect(TargetFrame.portrait._atlas == "face of target", "off: the face again")
units.target = nil

print("A target's target")
local function at(frame, x, y)
	local p = frame._point
	return p ~= nil and p[1] == "TOPRIGHT" and p[3] == "BOTTOMRIGHT" and math.abs(p[4] - x) < 0.001 and math.abs(p[5] - y) < 0.001
end
ns.frameSet("targettarget", "scale", 1.5)
expect(tot._scale == 1.5 and tot._point[2] == TargetFrame and at(tot, 12 / 1.5, 10 / 1.5),
	"half as big again; its top right corner stays where the game hung it")
expect(focusTot._scale == nil and focusTot._point == nil, "the focus's target is another frame: untouched")
ns.frameSet("targettarget", "x", 30)
expect(at(tot, 42 / 1.5, 10 / 1.5), "30 to the right, in the same units at every size")
combat = true
ns.frameSet("targettarget", "y", -20)
expect(at(tot, 42 / 1.5, 10 / 1.5) and #errors == 0, "in a fight its frame cannot move: nothing is tried")
combat = false
fire("PLAYER_REGEN_ENABLED")
expect(at(tot, 42 / 1.5, -10 / 1.5), "it goes there when the fight ends")
TargetFrame._eff = 0.8
ns.UnitFrames.nudge("targettarget", 40, -16) -- dragged 40 px right and 16 down on the screen, the target frame at 80%
expect(db.frames.targettarget.x == 80 and db.frames.targettarget.y == -40, "a drag on the screen counts in the frame's own units")
TargetFrame._eff = nil
ns.frameSet("targettarget", "scale", 1)
ns.frameSet("targettarget", "x", 0)
ns.frameSet("targettarget", "y", 0)
expect(tot._scale == 1 and at(tot, 12, 10), "all three back: where and how big the game has it")
local cleared = tot._cleared
ns.apply()
expect(tot._cleared == cleared, "and from then on it is left to the game")
ns.frameSet("focustarget", "scale", 2)
expect(focusTot._scale == 2 and at(focusTot, 6, 5), "the focus's target, twice as big")
FocusFrame:SetSmallSize(true) -- Edit Mode: "Use Larger Frame" off
expect(math.abs(focusTot._scale - 2.666) < 0.001 and at(focusTot, 10, 4), "the game made the focus frame small: ours on top of its own")
FocusFrame:SetSmallSize(false)
ns.frameSet("focustarget", "scale", 1)
expect(focusTot._scale == 1 and at(focusTot, 12, 10), "back to the game's")

print("Size of you and your target")
do
	local function held(f, scale, point, x, y)
		local p = f._point
		return math.abs(f:GetScale() - scale) < 0.001 and p[1] == point and math.abs(p[4] - x) < 0.01 and math.abs(p[5] - y) < 0.01
	end
	expect(PlayerFrame._scale == nil and TargetFrame._scale == nil, "at 100% both are left to the game")
	PetFrame:SetPointBase("TOP", PlayerBottomManagedFrameContainer, "TOP", 0, -10)
	notes = 0
	ns.frameSet("player", "size", 1.5)
	expect(held(PlayerFrame, 1.5, "BOTTOMRIGHT", -200, 250 / 1.5) and held(TargetFrame, 1.5, "BOTTOMLEFT", 200, 250 / 1.5) and db.frames.target.size == 1.5,
		"your frame half as big again, and your target's with it; each grows from the corner it is held by")
	expect(held(PetFrame, 1 / 1.5, "TOP", 0, -15), "the pet frame below yours keeps its size")
	expect(FocusFrame:GetScale() == 1 and notes == 0, "the focus frame is another one, and Edit Mode's own notes are untouched")
	gameSize.PlayerFrame = 1.2
	PlayerFrame:UpdateSystemSettingFrameSize()
	expect(held(PlayerFrame, 1.8, "BOTTOMRIGHT", -300 / 1.8, 250 / 1.8) and math.abs(PetFrame:GetScale() - 1 / 1.8) < 0.001 and math.abs(TargetFrame:GetScale() - 1.5) < 0.001,
		"the game sizes your frame in Edit Mode: ours on top of it")
	gameSize.PlayerFrame = 1.5
	PlayerFrame:UpdateSystemSettingFrameSize() -- the very size ours came to before
	expect(math.abs(PlayerFrame:GetScale() - 2.25) < 0.001, "whatever that size is")
	gameSize.PlayerFrame = 1
	PlayerFrame:UpdateSystemSettingFrameSize()
	combat = true
	ns.frameSet("target", "size", 0.8)
	expect(math.abs(TargetFrame:GetScale() - 1.5) < 0.001 and math.abs(PlayerFrame:GetScale() - 1.5) < 0.001, "in a fight they are protected: nothing is tried")
	combat = false
	fire("PLAYER_REGEN_ENABLED")
	expect(held(TargetFrame, 0.8, "BOTTOMLEFT", 375, 312.5) and held(PlayerFrame, 0.8, "BOTTOMRIGHT", -375, 312.5), "after it both go, also from the target's side")
	ns.frameSet("target", "together", false)
	expect(db.frames.player.together == false, "the switch is one for the two")
	ns.frameSet("target", "size", 2)
	expect(math.abs(TargetFrame:GetScale() - 2) < 0.001 and math.abs(PlayerFrame:GetScale() - 0.8) < 0.001, "off: each has a size of its own")
	ns.frameSet("player", "together", true)
	expect(db.frames.target.together == true and math.abs(TargetFrame:GetScale() - 0.8) < 0.001, "on again: the other takes the size of the one it was ticked at")
	ns.frameSet("focus", "size", 1.4)
	FocusFrame:SetSmallSize(true)
	FocusFrame:UpdateSystemSettingFrameSize()
	expect(math.abs(FocusFrame:GetScale() - 0.75 * 1.4) < 0.001, "a small focus frame: ours on top of its 75%")
	FocusFrame:SetSmallSize(false)
	ns.frameSet("focus", "size", 1)
	ns.frameSet("player", "size", 1)
	expect(held(PlayerFrame, 1, "BOTTOMRIGHT", -300, 250) and held(TargetFrame, 1, "BOTTOMLEFT", 300, 250) and held(PetFrame, 1, "TOP", 0, -10)
		and FocusFrame:GetScale() == 1, "back at 100%: where and how big the game has them")
	gameSize.TargetFrame = 1.3
	TargetFrame:UpdateSystemSettingFrameSize()
	expect(math.abs(TargetFrame:GetScale() - 1.3) < 0.001, "and from then on it is the game's alone")
	gameSize.TargetFrame = 1
	TargetFrame:UpdateSystemSettingFrameSize()
end

print("The places of you and your target, by numbers")
do
	local function stands(f, point, x, y)
		local p, s = f._point, f:GetScale()
		return p[1] == point and p[3] == "BOTTOM" and math.abs(p[4] * s - x) < 0.6 and math.abs(p[5] * s - y) < 0.6
	end
	local function both(away, high) return stands(PlayerFrame, "BOTTOMRIGHT", -away, high) and stands(TargetFrame, "BOTTOMLEFT", away, high) end
	local own = PlayerFrame.systemInfo.anchorInfo
	own.offsetX, own.offsetY = -340, 300 -- dragged there before, in Edit Mode: not level with the target
	PlayerFrame:ApplySystemAnchor()
	expect(stands(PlayerFrame, "BOTTOMRIGHT", -340, 300) and stands(TargetFrame, "BOTTOMLEFT", 300, 250), "off: they stand where Edit Mode has them")
	notes = 0
	ns.frameSet("player", "byNumber", true)
	expect(db.frames.target.byNumber == true and db.frames.player.away == 340 and db.frames.target.away == 300 and db.frames.target.high == 300
		and stands(PlayerFrame, "BOTTOMRIGHT", -340, 300) and stands(TargetFrame, "BOTTOMLEFT", 300, 300) and notes == 0,
		"on: the numbers begin where they are now, and your target comes up to your line")
	ns.frameSet("target", "high", 180)
	expect(db.frames.player.high == 180 and stands(PlayerFrame, "BOTTOMRIGHT", -340, 180) and stands(TargetFrame, "BOTTOMLEFT", 300, 180), "one height for the two")
	ns.frameSet("player", "away", 260)
	expect(both(260, 180), "and one distance from the middle, while they are a pair")
	ns.frameSet("player", "size", 1.5)
	expect(both(260, 180), "the numbers hold at every size")
	PlayerFrame:ApplySystemAnchor()
	TargetFrame:UpdateSystemSettingFrameSize()
	expect(both(260, 180), "also after the game placed or sized them again")
	TargetFrame._point = { "BOTTOMLEFT", UIParent, "BOTTOM", 400 / 1.5, 220 / 1.5 }
	TargetFrame:OnSystemPositionChange()
	expect(both(400, 220) and db.frames.player.away == 400, "your target dragged in Edit Mode: the numbers go along, and your frame with it")
	combat = true
	ns.frameSet("player", "high", 100)
	expect(both(400, 220), "in a fight they stay")
	combat = false
	fire("PLAYER_REGEN_ENABLED")
	expect(both(400, 100), "after it they go")
	ns.frameSet("target", "together", false)
	ns.frameSet("target", "away", -200)
	ns.frameSet("target", "high", 90)
	expect(stands(PlayerFrame, "BOTTOMRIGHT", -400, 90) and stands(TargetFrame, "BOTTOMLEFT", -200, 90), "not a pair: each its own distance, still on one line")
	ns.frameSet("target", "away", 1500)
	expect(stands(TargetFrame, "BOTTOMLEFT", UIParent:GetWidth() / 2 - 60, 90), "a number too big for this screen leaves it at the edge")
	ns.frameSet("target", "together", true)
	PlayerFrame:ResetToDefaultPosition()
	expect(both(300, 250), "Reset To Default Position: the game's own numbers")
	ns.frameSet("player", "size", 1)
	own.offsetX, own.offsetY = -310, 260
	ns.frameSet("target", "byNumber", false)
	expect(stands(PlayerFrame, "BOTTOMRIGHT", -310, 260) and stands(TargetFrame, "BOTTOMLEFT", 300, 250), "off again: back where Edit Mode has them")
	own.offsetX, own.offsetY = -300, 250
	PlayerFrame:ApplySystemAnchor()
	ns.frameSet("player", "away", 300)
	ns.frameSet("player", "high", 250)
end

print("The spell on a cast bar")
do
	local mine, theirs = PlayerCastingBarFrame, TargetFrame.spellbar
	local function at(icon, x, y) return icon._point[1] == "RIGHT" and icon._point[3] == "LEFT" and icon._point[4] == x and icon._point[5] == y end
	local function pieces(bar) -- ours: the frame round the icon and the line with the time
		local edge, line
		for _, f in ipairs(frames) do
			if f._parent == bar and f._atlas == "UI-HUD-ActionBar-IconFrame" then edge = f end
			if f._parent == bar and f._type == "FontString" then line = f end
		end
		return edge, line
	end
	local edge, line = pieces(mine)
	local theirEdge, theirLine = pieces(theirs)
	expect(edge and line and theirEdge and theirLine and same(edge._color, 0.3, 0.3, 0.3), "your bar and your target's have a frame for the icon, in the theme")
	mine._OnEvent(mine, "UNIT_SPELLCAST_START")
	expect(mine.Icon._shown == true and edge._shown == true and mine.Icon._size[1] == 26 and at(mine.Icon, -5, -6), "you cast: the icon is beside the bar, where the game shows none")
	expect(line._text == "1.5" and mine.Icon._mask ~= nil, "with the time that is left")
	mine._OnEvent(mine, "UNIT_SPELLCAST_STOP")
	expect(line._text == "", "the cast is over: no time")
	theirs._OnEvent(theirs, "UNIT_SPELLCAST_CHANNEL_START")
	expect(theirLine._text == "4.0" and theirs.Icon._size[1] == 22 and theirs.BorderShield._size[1] > 22 and theirs.BorderShield._point[2] == theirs.Icon,
		"your target channels: the same there, with the shield of an uninterruptible cast round it")
	ns.frameSet("target", "castSize", 1.5)
	expect(theirs.Icon._size[1] == 33 and mine.Icon._size[1] == 26, "a size for each")
	mine:SetLook("UNITFRAME")
	expect(mine.Icon._size[1] == 20 and at(mine.Icon, -5, 0), "your bar hangs under your frame: smaller there")
	mine:SetLook("CLASSIC")
	expect(mine.Icon._shown == true and mine.Icon._size[1] == 26, "and free again")
	ns.frameSet("player", "castIcon", false)
	expect(mine.Icon._shown == false and edge._shown == false and mine.Icon._size[1] == 20 and at(mine.Icon, -2, -5) and mine.Icon._mask == nil
		and theirs.Icon._shown == true, "off: the game's own icon, where and as big as it was")
	mine._OnEvent(mine, "UNIT_SPELLCAST_START")
	expect(mine.Icon._shown == false and line._text == "1.5", "and it stays so at the next cast; the time is a setting of its own")
	ns.frameSet("player", "castTime", false)
	expect(line._text == "", "no time")
	ns.frameSet("player", "castTime", true)
	expect(line._text == "1.5", "on again, in the middle of a cast")
	mine:SetCastTimeTextShown(true)
	expect(line._text == "", "Edit Mode's own 'Show Cast Time' is on: not two of them")
	mine:SetCastTimeTextShown(false)
	mine._OnEvent(mine, "UNIT_SPELLCAST_STOP")
	ns.frameSet("player", "castIcon", true)
	mine.Icon._file, mine.isInEditMode = nil, true
	mine:UpdateShownState()
	expect(mine.Icon._file ~= nil and line._text == "1.5", "Edit Mode shows how it will look")
	mine.isInEditMode = false
	mine:UpdateShownState()
	expect(line._text == "", "and stops")
	theirs._OnEvent(theirs, "UNIT_SPELLCAST_STOP")
	ns.frameSet("target", "castSize", 1)

	-- Where a target's is: the third bar of its frame. The buffs begin where it does, and go down while it is there.
	local picture, buffs = TargetFrame.TargetFrameContainer.FrameTexture, TargetFrame.TargetFrameContent.TargetFrameContentContextual.Auras
	local function stands(x, y)
		local p = theirs._point
		return p[1] == "TOPLEFT" and p[2] == picture and p[3] == "BOTTOMLEFT" and math.abs(p[4] - x) < 0.001 and math.abs(p[5] - y) < 0.001
	end
	local function low(y) return math.abs(buffs._point[5] - y) < 0.001 end
	theirs:Hide()
	TargetFrame:AnchorAuraContainer()
	local usual = buffs._point[5]
	theirs:Show()
	expect(stands(32.5, 8.5) and theirs._wide == 92 and theirs._strata == "HIGH", "right under the bars of your target, as wide as they are, in front of the action bars")
	expect(low(usual - 25), "the buffs make room for it")
	TargetFrame:AnchorAuraContainer()
	expect(low(usual - 25), "also when the game lays them anew")
	TargetFrame.rows, TargetFrame.haveToT = frameStub(), true
	theirs:AdjustPosition()
	expect(stands(32.5, 8.5), "however many debuffs there are, and with a target's target")
	TargetFrame.rows, TargetFrame.haveToT = nil, nil
	theirs:Hide()
	expect(low(usual), "the cast is over: they are back")
	combat = true
	theirs:Show()
	expect(stands(32.5, 8.5) and low(usual - 25), "the same in a fight")
	theirs:Hide()
	combat = false
	fire("PLAYER_REGEN_ENABLED")
	theirs:Show()
	local big = db.frames.target.bigHealth
	ns.frameSet("target", "bigHealth", true)
	ns.frameSet("target", "manaTall", 1.5)
	expect(stands(32.5, 3.5) and low(usual - 30), "under a taller mana bar")
	ns.frameSet("target", "manaTall", 1)
	ns.frameSet("target", "bigHealth", big)
	local size, up = db.frames.target.faceSize, db.frames.target.faceHigh
	ns.frameSet("target", "shape", "joined")
	ns.frameSet("target", "faceSize", 2)
	expect(theirs._wide == 92, "as wide as the bars next to a big portrait")
	ns.frameSet("target", "faceHigh", -30)
	expect(theirs._wide < 85 and theirs._wide >= 70, "shorter where a low one comes in its way")
	ns.frameSet("target", "faceSize", size)
	ns.frameSet("target", "faceHigh", up)
	ns.frameSet("target", "shape", "game")
	ns.frameSet("target", "castSize", 1.5)
	expect(theirs._wide == 81 and at(theirs.Icon, -4, -11.5) and low(usual - 36), "a bigger icon: not over the mana bar, and the buffs lower")
	ns.frameSet("target", "castSize", 1)
	ns.frameSet("target", "castX", 10)
	ns.frameSet("target", "castY", 5)
	expect(stands(42.5, 13.5) and low(usual - 20), "moved by hand, and the buffs with it")
	ns.frameSet("target", "castY", -60)
	ns.apply()
	expect(stands(42.5, -51.5) and low(usual), "further away it needs none of their place")
	ns.frameSet("target", "castX", 0)
	ns.frameSet("target", "castY", 0)
	expect(stands(32.5, 8.5) and theirs._wide == 92 and #errors == 0, "back")
	theirs:Hide()
end

print("Edit Mode")
local lem = ns.LibEditMode
local function button_(label) -- is a line with these words on the page
	for _, f in ipairs(frames) do
		if f._type == "FontString" and f._text == label and f._parent and f._parent._shown then return true end
	end
	return false
end
local function line(list, name)
	for _, s in ipairs(list) do if s.name == name then return s end end
end
expect(ns.EditMode.ready == true and lem.system == 3 and lem.systems[1] and lem.systems[2] and lem.systems[3] and lem.systems[4] and lem.systems[8],
	"you, your target, focus, party and pet get our settings under the game's own window")
local classLine = line(lem.systems[1], "Health bar in the class colour")
expect(classLine.kind == "check" and classLine.get() == true and line(lem.systems[1], "Creatures by their reaction") == nil
	and line(lem.systems[8], "Creatures by their reaction") ~= nil and line(lem.systems[8], "Size") == nil,
	"each with the settings that frame has")
line(lem.systems[2], "Size").set("Modern", 1.25)
expect(line(lem.systems[1], "Size").get() == 1.25 and math.abs(PlayerFrame:GetScale() - 1.25) < 0.001 and line(lem.systems[1], "You and your target together").get() == true,
	"the size of your target there: your frame grows with it")
line(lem.systems[2], "Size").set("Modern", 1)
classLine.set("Modern", false)
expect(db.frames.player.classHealth == false and db.frames.target.classHealth == true and same(playerBar._bar, 1, 1, 1),
	"a box there changes that frame, at once")
classLine.set("Modern", true)
local hideLine, fold = line(lem.systems[1], "Hide the name"), line(lem.systems[1], "Pieces to hide")
expect(fold.kind == "expander" and hideLine.hidden() == true and line(lem.systems[1], "Size").hidden() == false, "the pieces to hide are folded away")
fold.set("Modern", true)
expect(hideLine.hidden() == false and line(lem.systems[2], "Hide the name").hidden() == true and classLine.hidden() == true, "unfolded for that frame only, and that part")
fold.set("Modern", false)
do
	local bars, cast = line(lem.systems[1], "Health, mana"), line(lem.systems[1], "Cast bar")
	expect(bars.kind == "expander" and cast == nil and line(lem.systems[2], "Cast bar") == nil, "the two bars are folded too (a cast bar has a box of its own)")
	bars.set("Modern", true)
	expect(classLine.hidden() == false and hideLine.hidden() == true and line(lem.systems[1], "Size").hidden() == true, "unfolded: what the two bars can be told, and only that")
	local look = line(lem.systems[1], "Look")
	look.set("Modern", false)
	expect(classLine.hidden() == false, "the window being drawn again says 'folded' of a part that is: nothing changes")
	look.set("Modern", true)
	expect(classLine.hidden() == true and line(lem.systems[1], "Size").hidden() == false and look.default == true, "one part open at a time")
	local seen = 0
	for _, s in ipairs(lem.systems[1]) do if not (s.hidden and s.hidden()) then seen = seen + 1 end end
	expect(seen <= 13, "folded, the list fits under the game's own settings (" .. seen .. " lines)")
end
local opacity = line(lem.systems[2], "Opacity")
opacity.set("Modern", 0.5200001)
expect(opacity.kind == "slider" and db.frames.target.alpha == 0.5 and opacity.formatter(0.5) == "50%", "a slider there, in its steps")
opacity.set("Modern", 1)
expect(line(lem.castBar, "Icon of the spell being cast") ~= nil and #lem.castBar == 3 and line(lem.systems[1], "Icon of the spell being cast") == nil
	and line(lem.systems[2], "Icon of the spell being cast") == nil, "your cast bar has a box of its own there: its settings are at that one")
lem.castBarButtons[1].click()
expect(ns.Window.isOpen() and button_("Icon of the spell being cast"), "the button there opens our window at the cast bar")
ns.Window.part("look")
slash("")
lem.systemButtons[2][1].click()
local nowPage, nowFrame = ns.Window.state()
expect(ns.Window.isOpen() and nowPage == "frames" and nowFrame == "target", "the button under it opens our window at that frame")
slash("")
do -- the action bars: our lines under the game's own for the bar that was clicked
	local gap, slots = line(lem.bars[1], "Gap between the boxes"), line(lem.bars[1], "Background in the boxes")
	expect(slots.kind == "check" and slots.get() == true and gap.kind == "slider" and gap.disabled() == true and lem.bars[4] ~= nil
		and lem.bars[2] ~= nil and lem.bars[12] ~= nil, "every action bar has its own there")
	slots.set("Modern", false)
	expect(db.bars.main.slots == false and db.bars.bar4.slots == true, "a box there changes that bar only")
	slots.set("Modern", true)
	line(lem.bars[1], "Set the gap between the boxes").set("Modern", true)
	expect(gap.disabled() == false, "a slider is usable once its box is ticked")
	line(lem.bars[1], "Set the gap between the boxes").set("Modern", false)
	lem.barButtons[4][1].click()
	local onPage, onBar = ns.Window.state()
	expect(ns.Window.isOpen() and onPage == "bars" and onBar == "bar4", "the button under it opens our window at that bar")
	ns.Window.pickBar("all")
	slash("")
end
local box, focusBox = lem.boxes[1], lem.boxes[2]
local function over(frame, real, low) -- there, but not hanging from it
	local p, x, y = frame._point, real:GetCenter()
	return p[1] == "CENTER" and p[2] == UIParent and p[3] == "BOTTOMLEFT" and math.abs(p[4] - x) < 0.001 and math.abs(p[5] - y + (low or 0) / 2) < 0.001
end
expect(#lem.boxes == 6 and box.name == "PWui · Target of target" and focusBox.name == "PWui · Focus target"
	and line(box.settings, "Size") ~= nil and line(box.settings, "Move right / left") ~= nil,
	"the two targets of targets get a box of their own, with size and place (the others are the cast bars', the minimap's and the loot rolls')")
expect(not box.frame:IsShown(), "it is not seen outside Edit Mode")
lem.editing = true
lem.callbacks.enter()
expect(not box.frame:IsShown(), "nor in Edit Mode while the game does not show the target frame")
tot._center, TargetFrame.spellbar._center = { 420, 310 }, { 600, 200 }
TargetFrame:Show()
expect(box.frame:IsShown() and not focusBox.frame:IsShown() and over(box.frame, tot), "with the target frame it stands where the real one comes")
tot._center, box.frame._center = { 400, 300 }, { 430, 280 } -- dragged 30 right and 20 down
box.callback()
expect(db.frames.targettarget.x == 30 and db.frames.targettarget.y == -20 and at(tot, 42, -10), "dragged: the real frame follows")
expect(over(box.frame, tot) and box.default.point == "BOTTOMLEFT" and math.abs(box.default.x - 320) < 0.001 and math.abs(box.default.y - 270) < 0.001,
	"the box is over the real one again, and Reset Position knows where the game would put it")
line(box.settings, "Size").set("Modern", 2.02)
expect(tot._scale == 2 and db.frames.targettarget.scale == 2, "its size from its own window in Edit Mode")
-- the target frame is dragged or sized in Edit Mode: the real one goes with it, and the box with the real one
tot._center, tot._eff = { 500, 350 }, 1.5
box.frame._OnUpdate(box.frame, 0.01)
expect(box.frame._scale == 1.5 and math.abs(box.default.x - (500 - 30 / 1.5 - 50)) < 0.001, "the box follows when the game moves or sizes the real one")
tot._eff = nil
local hidden = 0
EventRegistry:RegisterCallback("EditModeExternal.hideDialog", function() hidden = hidden + 1 end, "sim")
fire("PLAYER_REGEN_DISABLED") -- (the game tells it a moment before it locks)
combat = true
expect(hidden == 1, "a fight starts: the library's window is closed, so the keys are yours")
box.frame._point = { "CENTER", UIParent, "CENTER", 0, 0 } -- numbers typed during the fight move only the box
combat = false
fire("PLAYER_REGEN_ENABLED")
expect(over(box.frame, tot), "after the fight the box is over the real one again")
do
	local cast, bar = lem.boxes[3], TargetFrame.spellbar
	expect(cast.name == "PWui · Target: cast bar" and lem.boxes[4].name == "PWui · Focus: cast bar" and #cast.settings == 5 and line(cast.settings, "Move up / down").kind == "slider",
		"a box for the cast bar of your target and of your focus, with its settings")
	expect(cast.frame:IsShown() and not lem.boxes[4].frame:IsShown() and over(cast.frame, bar, 12) and cast.frame._size[2] == 112, "over the place where it comes, with the strip of the name")
	bar._center, cast.frame._center = { 400, 300 }, { 425, 274 } -- dragged 25 right and 20 down (its middle is 6 lower)
	cast.callback()
	expect(db.frames.target.castX == 25 and db.frames.target.castY == -20 and bar._point[4] == 57.5 and bar._point[5] == -11.5 and db.frames.focus.castX == 0, "dragged: the bar follows")
	expect(math.abs(cast.default.x - 325) < 0.001 and math.abs(cast.default.y - 258) < 0.001, "and Reset Position knows its place")
	-- a battleground: the game hides where that is
	local real = bar.GetCenter
	bar.GetCenter = function() return HIDDEN, HIDDEN end
	cast.callback()
	lem.callbacks.exit()
	lem.callbacks.enter()
	expect(#errors == 0 and not cast.frame:IsShown() and box.frame:IsShown() and cast.frame._point[2] == UIParent, "a place the game hides: no box, no error, and the others are there")
	bar.GetCenter = real
	lem.callbacks.enter()
	expect(cast.frame:IsShown() and over(cast.frame, bar, 12), "and back")
	local page = ns.Window.state()
	cast.buttons[1].click()
	expect(ns.Window.isOpen() and select(2, ns.Window.state()) == "target" and button_("Icon of the spell being cast"), "its button opens our window at the cast bar of that frame")
	ns.Window.part("look")
	ns.Window.show(page)
	slash("")
	ns.frameSet("target", "castX", 0)
	ns.frameSet("target", "castY", 0)
	expect(bar._point[4] == 32.5 and bar._point[5] == 8.5, "back")
end
lem.callbacks.exit()
lem.editing = false
expect(not box.frame:IsShown(), "leaving Edit Mode takes the box away")
TargetFrame:Hide()
tot._center, box.frame._center = nil, nil
ns.frameSet("targettarget", "scale", 1)
ns.frameSet("targettarget", "x", 0)
ns.frameSet("targettarget", "y", 0)

print("Windows")
local edge = CharacterFrame.NineSlice.TopEdge
expect(edge._grey == true and same(edge._color, 0.3, 0.3, 0.3) and same(CharacterFrame.NineSlice.BottomLeftCorner._color, 0.3, 0.3, 0.3),
	"the character window's frame is in the theme at login")
expect(same(MerchantFrame.Bg._color, 0.3, 0.3, 0.3) and same(MerchantFrame.TopTileStreaks._color, 0.3, 0.3, 0.3)
	and same(MerchantFrame.Inset.NineSlice.LeftEdge._color, 0.3, 0.3, 0.3) and MerchantFrame.Inset.Bg._color == nil,
	"a window's border, the stone behind its title and its inner border; what is inside is left")
expect(same(MerchantFrameTab1.Left._color, 0.3, 0.3, 0.3) and same(MerchantFrameTab2.MiddleActive._color, 0.3, 0.3, 0.3)
	and MerchantFrameTab1.LeftHighlight._color == nil and same(CharacterFrame.ModeTabs.Tabs[1].Background._color, 0.3, 0.3, 0.3)
	and CharacterFrame.ModeTabs.Tabs[1].Icon._color == nil, "its tabs at the bottom and at the side, not their icons or highlights")
expect(same(GameMenuFrame.Border.TopEdge._color, 0.3, 0.3, 0.3) and same(WorldMapFrame.BorderFrame.NineSlice.TopEdge._color, 0.3, 0.3, 0.3),
	"the game menu and the map, whose border is on a child")
expect(same(GameMenuFrame.Header.CenterBG._color, 0.3, 0.3, 0.3) and GameMenuFrame.Header.Text._textColor == nil,
	"the plate with a dialog's title, not the title")
expect(same(QuestLogPopupDetailFrame.NineSlice.TopEdge._color, 0.3, 0.3, 0.3) and QuestLogPopupDetailFrame.Bg._color == nil
	and ContainerFrame1.Bg._color == nil and same(ContainerFrame1.NineSlice.TopEdge._color, 0.3, 0.3, 0.3),
	"parchment stays parchment, and a bag's own background is the game's")
expect(TradeFrame.NineSlice.TopEdge._color == nil, "a window the game closes to addons is not touched")
expect(rawget(edge, "SetVertexColor") == nil, "nothing is hooked on a window's pieces")
window("PlayerSpellsFrame").TabSystem = { tabs = { tabButton() } } -- the spellbook loads when it is first opened
fire("ADDON_LOADED", "Blizzard_PlayerSpells")
expect(same(PlayerSpellsFrame.NineSlice.TopEdge._color, 0.3, 0.3, 0.3) and same(PlayerSpellsFrame.TabSystem.tabs[1].Left._color, 0.3, 0.3, 0.3),
	"a window that loads later is dressed when it comes")
BankFrame.Tabs[1] = tabButton() -- made when the bank opens
ShowUIPanel(BankFrame)
expect(same(BankFrame.Tabs[1].Middle._color, 0.3, 0.3, 0.3), "tabs made when a window opens")
ns.set("theme", "class")
expect(same(edge._color, 0.25 * k, 0.78 * k, 0.92 * k), "another theme: the windows too")
ns.set("theme", "dark")
ns.set("areas.windows", false)
expect(edge._grey == false and same(edge._color, 1, 1, 1) and same(playerArt._color, 0.3, 0.3, 0.3), "the theme off for windows only")
ns.set("areas.windows", true)
expect(same(edge._color, 0.3, 0.3, 0.3), "and on again")

print("Windows of addons")
do
	table.insert(UISpecialFrames, "ItemRefTooltip")
	table.insert(UISpecialFrames, "AddonWindow")
	table.insert(UISpecialFrames, "BackdropWindow")
	fire("ADDON_LOADED", "SomeAddon")
	expect(same(addonInner.NineSlice.TopEdge._color, 0.3, 0.3, 0.3) and same(addonInner.Bg._color, 0.3, 0.3, 0.3),
		"a window that Esc closes: the game's frame in it follows the theme")
	expect(same(addonInset.NineSlice.TopEdge._color, 0.3, 0.3, 0.3) and addonInset.Bg._color == nil, "an inset's border too, not what is in it")
	expect(ItemRefTooltip.NineSlice.TopEdge._color == nil, "a tooltip is not a window")
	expect(same(addonPage.TabSystem.tabs[1].Left._color, 0.3, 0.3, 0.3), "tabs one level deeper too")
	expect(BackdropWindow.TopLeftCorner._color == nil and BackdropWindow.BottomLeftCorner._color == nil,
		"a backdrop of its own is that addon's: not two of its corners")
	local theirs = frameStub()
	theirs.NineSlice = nine()
	PWui.Window(theirs)
	expect(same(theirs.NineSlice.LeftEdge._color, 0.3, 0.3, 0.3), "PWui.Window: one they hand over themselves")
	local r, g, b = PWui.Color("windows", 0.45, 0.36, 0.22)
	expect(r == g and g == b and r > 0.15 and r < 0.3, "PWui.Color: a bronze line goes grey and dark, and can still be seen")
	ns.set("areas.windows", false)
	r, g, b = PWui.Color("windows", 0.45, 0.36, 0.22)
	expect(r == 0.45 and g == 0.36 and b == 0.22, "their own colour where the theme does not apply")
	ns.set("areas.windows", true)
end

print("All of the game's windows and modules")
do
	local function dark(t, v) return same(t._color, v or 0.3, v or 0.3, v or 0.3) end
	expect(dark(meter.regions[1]) and dark(meter.children[2].regions[1]), "the damage meter: its header and its menus")
	expect(meterRow.regions[1]._color == nil and meterRow.regions[2]._color == nil, "not what fills its rows")
	expect(dark(ObjectiveTrackerFrame.children[1].regions[1]), "the headers of the quest list")
	local left, picked, glow = unpack(ChatFrame1Tab.regions)
	expect(dark(left) and dark(picked, 0.65) and glow._color == nil, "the chat's tabs, the picked one lighter, not their highlight")
	picked:SetVertexColor(1, 0.5, 0.25) -- the game: this tab was picked
	expect(dark(picked, 0.65) and picked._grey, "also after the game coloured the picked one: its orange is only the game's bronze")
	picked:SetVertexColor(1, 0.5, 1) -- a tab with the whispers of one player
	expect(same(picked._color, 1, 0.5, 1), "a whisper keeps its colour")
	picked:SetVertexColor(1, 0.5, 0.25)
	expect(dark(ChatFrame1EditBox.regions[1]) and ChatFrame1EditBox.regions[2]._color == nil, "the box to write in; not its border in the channel's colour")
	expect(ChatFrame1.regions[1]._color == nil and ChatFrame1.regions[2]._color == nil, "the chat's background has the colour the player gave it in the game")
	expect(dark(ChatFrameMenuButton.regions[1], 0.65), "its button: half as dark, there is a picture on it")
	expect(dark(NewWindow.regions[1]) and dark(NewWindow.regions[2]) and dark(content.regions[1]) and dark(content.regions[2], 0.65),
		"a window no list of ours names: border, scroll bar and the ground of a page")
	expect(content.regions[3]._color == nil and content.regions[4]._color == nil and content.regions[5]._color == nil, "parchment, red buttons and icons stay")
	expect(AddonThing.regions[1]._color == nil, "a frame of another addon is not the game's")
	NewWindow._shown = true
	content._shown = true
	table.insert(content.children, newPage) -- a page the game makes when it is first turned to
	fire("GLOBAL_MOUSE_UP", "LeftButton")
	runTimers()
	expect(dark(newPage.regions[1]), "what a click brings up")
	local row = tree(nil, { "common-dropdown-textholder" })
	table.insert(NewWindow.children, row)
	NewWindow:Hide()
	NewWindow:Show()
	runTimers()
	expect(dark(row.regions[1]), "what is new in a window when it opens")
	local second = tree("DamageMeterSessionWindow2", { "UI-DamageMeters-Header-Bar" })
	table.insert(DamageMeter.children, second)
	DamageMeter:SetupSessionWindow()
	runTimers()
	expect(dark(second.regions[1]), "a second window of the damage meter")
	local later = tree(nil, { "UI-Frame-Metal-EdgeRight" })
	later._shown = true
	table.insert(NewWindow.children, later)
	for _ = 1, 4 do tick() end
	runTimers()
	expect(dark(later.regions[1]), "what comes while it is open, two seconds later at the most")
	ns.set("areas.hud", false)
	expect(same(meter.regions[1]._color, 1, 1, 1) and same(left._color, 1, 1, 1) and dark(NewWindow.regions[1]), "the theme off for the modules only")
	ns.set("areas.hud", true)
	ns.set("areas.windows", false)
	expect(dark(meter.regions[1]) and same(NewWindow.regions[1]._color, 1, 1, 1), "and for the windows only")
	ns.set("areas.windows", true)
	expect(NewWindow._OnDragStart ~= nil and PageFrame._OnDragStart == nil, "it can be dragged like the others; a page of another window cannot")

	-- what is on the art itself
	local odd = tree(nil, { "UI-Frame-Metal-EdgeTop", "UI-Frame-Metal-EdgeTop", "UI-Frame-Metal-EdgeTop" })
	local adds, changes, tinge = unpack(odd.regions)
	adds.GetBlendMode = function() return "ADD" end
	tinge._color = { 0.5, 0.5, 1, 1 }
	odd._shown = true
	table.insert(NewWindow.children, odd)
	local function again()
		fire("GLOBAL_MOUSE_UP", "LeftButton")
		runTimers()
	end
	again()
	expect(adds._color == nil and dark(changes), "a light that says 'this one' is not frame art, though its picture is")
	expect(same(tinge._color, 0.15, 0.15, 0.3), "what the game gave a colour keeps it, darker")
	changes:SetAtlas("bags-glow-blue")
	changes:SetVertexColor(0, 0.44, 0.87)
	again()
	expect(changes._grey == false and same(changes._color, 0, 0.44, 0.87), "another picture on it, a rare item's border: the game's again, with its colour")
	ns.set("areas.windows", false)
	expect(same(tinge._color, 0.5, 0.5, 1), "the theme off: its own colour back")
	ns.set("areas.windows", true)

	-- a large window is not looked through in one go
	local spent = 0
	debugprofilestop = function()
		spent = spent + 10
		return spent
	end
	local deep = tree(nil, { "UI-Frame-Metal-EdgeRight" })
	table.insert(NewWindow.children, 1, deep)
	NewWindow:Hide()
	NewWindow:Show()
	runTimers(2)
	expect(deep.regions[1]._color == nil, "a walk that takes long stops for this frame of the game")
	runTimers(80)
	expect(dark(deep.regions[1]), "and goes on in the next")
	debugprofilestop = nil
	NewWindow:Hide()
end

print("Moving windows")
do
	local w = CharacterFrame
	UIParent.GetHeight = function() return 768 end
	w:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116) -- where the game puts it
	expect(w._point[4] == 16 and db.windows.CharacterFrame == nil, "a window nobody dragged is where the game puts it")
	w._OnDragStart(w, "LeftButton")
	expect(w._moving == true, "it can be dragged")
	w._left, w._top = 400, 700
	w._OnDragStop(w)
	expect(w._moving == nil and db.windows.CharacterFrame.x == 400 and db.windows.CharacterFrame.y == -68, "where it was left is kept")
	expect(w._point[1] == "TOPLEFT" and w._point[4] == 400 and w._point[5] == -68, "and it stands there")
	w:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116) -- another window opened: the game lays them out again
	expect(w._point[4] == 400 and w._point[5] == -68, "also after the game moved it")
	w.IsProtected = function() return true end
	combat = true
	w._cleared = 0
	w:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116)
	expect(w._point[4] == 16 and w._cleared == 0, "a protected window in a fight is left where the game puts it")
	w._OnDragStart(w, "LeftButton")
	expect(w._moving == nil, "and cannot be dragged")
	w:Show()
	combat = false
	fire("PLAYER_REGEN_ENABLED")
	expect(w._point[4] == 400, "after it: back to its place")
	w.IsProtected = nil
	w:Hide()
	expect(LootFrame == nil and WorldMapFrame._OnDragStart ~= nil, "the map can be dragged too")
	PaperDollFrame._OnDragStart(PaperDollFrame, "LeftButton")
	expect(w._moving == true, "a drag on the page that lies over the title moves the window")
	w._left, w._top = 400, 700
	PaperDollFrame._OnDragStop(PaperDollFrame)
	expect(w._moving == nil and w._point[4] == 400, "and leaves it where it was put")
	ns.set("moveWindows", false)
	expect(w._point[4] == 16, "the setting off: where the game had it")
	w._OnDragStart(w, "LeftButton")
	expect(w._moving == nil, "and it cannot be dragged")
	ns.set("moveWindows", true)
	expect(w._point[4] == 400, "on again: the place was not forgotten")
	ns.Windows.putBack()
	expect(w._point[4] == 16 and next(db.windows) == nil, "'Put the windows back' forgets all of them")

	-- the bags hang on the first one
	local first = ContainerFrame1
	local bags = {}
	for i = 2, 3 do
		local bag = window("ContainerFrame" .. i)
		bag.GetHeight = function() return 300 end
		bag:Show()
		bags[i] = bag
	end
	first.GetHeight = bags[2].GetHeight
	first:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -4, 100)
	first:Show()
	UpdateContainerFrameAnchors()
	expect(bags[2]._point == nil, "bags nobody dragged are where the game puts them")
	local function dropAt(x, y) -- its left and lower edge
		first._OnDragStart(first, "LeftButton")
		first._left, first._top, first._rect = x, y + 300, { x, y, 180, 300 }
		first._OnDragStop(first)
	end
	local function hangs(bag, p, to, rp) return bag._point[1] == p and bag._point[2] == to and bag._point[3] == rp end
	dropAt(900, 20)
	expect(hangs(bags[2], "BOTTOMRIGHT", first, "TOPRIGHT") and hangs(bags[3], "BOTTOMRIGHT", first, "BOTTOMLEFT"),
		"the first bag low on the screen: the next stands on it, then a new row on its left")
	dropAt(900, 450)
	expect(hangs(bags[2], "TOPRIGHT", first, "BOTTOMRIGHT") and hangs(bags[3], "BOTTOMRIGHT", first, "BOTTOMLEFT"),
		"at the top: the next hangs below it, none off the screen")
	dropAt(50, 230)
	expect(hangs(bags[2], "BOTTOMLEFT", first, "BOTTOMRIGHT") and hangs(bags[3], "BOTTOMLEFT", bags[2], "BOTTOMRIGHT"),
		"at the left edge: beside it, to the right")
	bags[2]._point = nil
	UpdateContainerFrameAnchors()
	expect(hangs(bags[2], "BOTTOMLEFT", first, "BOTTOMRIGHT"), "also after the game stood them up again")
	first._rect = { 1700, 100, 180, 300 }
	ns.Windows.putBack()
	expect(first._point[4] == -4 and hangs(bags[2], "BOTTOMRIGHT", first, "TOPRIGHT"), "put back: all of them")
	bags[2]._point = nil
	UpdateContainerFrameAnchors()
	expect(bags[2]._point == nil, "and then they are the game's")
	for _, bag in ipairs({ first, bags[2], bags[3] }) do bag:Hide() end
end

print("Window")
local function isOpen() return ns.Window.isOpen() end
slash("")
expect(isOpen(), "/pwui opens the window")
-- What is on it, by its words: a box, a tile or a button; a number with its "-" and "+" (they stand where a hand finds
-- them: in the line of its name).
local function seen(f)
	while f do
		if f._shown == false then return false end
		f = f._parent
	end
	return true
end
local function box(label)
	for _, f in ipairs(frames) do
		if f._type == "FontString" and f._text == label and f._parent and f._parent._OnClick and seen(f._parent) then return f._parent end
	end
end
local function button(label)
	for _, f in ipairs(frames) do
		if f._type == nil and f._text == label and f._OnClick and seen(f) then return f end
	end
end
local function tick(label, on)
	local b = box(label)
	b._checked = on
	b._OnClick(b)
end
local function click(f) f._OnClick(f) end
do -- the button that opens Edit Mode
	local edit = button("Edit Mode")
	expect(edit ~= nil and PWuiForeverEditModeButton == nil, "a button for Edit Mode, on every page")
	edit._rect = { 700, 500, 150, 22 }
	edit._OnEnter(edit)
	local cover = PWuiForeverEditModeButton
	expect(cover._shown and cover["@type"] == "macro" and cover["@macrotext"] == "/editmode" and cover._parent == UIParent
		and cover._point[4] == 700 and cover._point[5] == 500 and cover._size[1] == 150, "the mouse on it: the game's own command lies over it")
	cover._PostClick(cover)
	expect(cover._shown and isOpen(), "the first of the two clicks did not open it: nothing changes")
	EditModeManagerFrame:Show()
	cover._PostClick(cover)
	expect(not cover._shown and not isOpen(), "it is open: our window makes room for it")
	EditModeManagerFrame:Hide()
	slash("")
	edit._OnEnter(edit)
	cover._OnLeave(cover)
	expect(not cover._shown, "the mouse is gone: so is the cover")
	edit._OnEnter(edit)
	fire("PLAYER_REGEN_DISABLED")
	combat = true
	expect(not cover._shown, "a fight starts: gone, while it still can be")
	edit._OnEnter(edit)
	local before = #errors
	click(edit)
	slash("")
	expect(not cover._shown and #errors == before and not isOpen(), "in a fight it says so, and our window opens and closes as always")
	combat = false
	fire("PLAYER_REGEN_ENABLED")
	slash("")
end
local function number(label)
	for _, f in ipairs(frames) do
		if f._type == "FontString" and f._text == label and f._parent and f._parent.lines and f._shown and seen(f) then
			local n, x, y = {}, f._point[4], f._point[5]
			for _, other in ipairs(frames) do
				local p = other._point
				if other._parent == f._parent and other._shown and p and p[1] == "TOPLEFT" and p[5] <= y + 6 and p[5] >= y - 6 and p[4] > x and p[4] < x + 270 then
					if other._text == "-" then n.less = other elseif other._text == "+" then n.more = other elseif other._kind == "EditBox" then n.value = other end
				end
			end
			return n
		end
	end
end
local function press(b, times) for _ = 1, times or 1 do if b._enabled ~= false then b._OnClick(b) end end end
local tabSystem
for _, f in ipairs(frames) do if f._template == "TabSystemTemplate" then tabSystem = f end end
local function tab(label)
	for id, name in ipairs(tabSystem.tabs) do if name == label then tabSystem.click(id) end end
end
expect(#tabSystem.tabs == 6 and tabSystem.lit == 3 and ns.Window.state() == "bars", "the game's own tabs on top, at the page it was closed on")
tab("Theme")
expect(tabSystem.lit == 1 and ns.Window.state() == "theme", "a click on another turns to it")

local offButton, darkButton = button("The game's own"), button("Dark")
expect(darkButton.on == true and offButton.on == false, "the themes side by side, the one in use lit")
click(offButton)
expect(db.theme == "off" and same(playerArt._color, 1, 1, 1) and offButton.on == true and darkButton.on == false,
	"a click on another theme changes the game at once")
local areaBox, bright = box("Windows"), number("Brightness")
expect(areaBox._enabled == false and bright.less._enabled == false, "with no theme the lines that need one are greyed")
local swatch = box("Pick your colour")
expect(swatch._enabled == false, "and there is no colour to pick")
click(button("Your colour"))
expect(swatch._enabled == true, "with a colour of your own there is")
click(swatch)
picker.r, picker.g, picker.b = 0, 1, 0
picker.swatchFunc()
expect(db.color.g == 1 and same(playerArt._color, 0, math.sqrt(0.3), 0), "its box opens the game's colour picker")
picker.cancelFunc()
expect(math.abs(db.color.r - 1) < 0.001 and math.abs(db.color.g - 0.5) < 0.001, "Cancel there puts the colour back")
click(darkButton)
expect(db.theme == "dark" and same(playerArt._color, 0.3, 0.3, 0.3) and areaBox._enabled == true, "and back to dark")
expect(bright.value._text == "30%", "a number shows its value")
press(bright.more, 6)
expect(math.abs(db.brightness - 0.60) < 0.0001 and same(playerArt._color, 0.6, 0.6, 0.6) and bright.value._text == "60%", "the brightness, in steps of 5%")
IsShiftKeyDown = function() return true end
press(bright.more)
IsShiftKeyDown = function() return false end
expect(db.brightness == 1 and bright.more._enabled == false and bright.less._enabled == true, "with Shift ten at once, and not past its end")
tick("Windows", false)
expect(db.areas.windows == false, "a box: where the theme applies")
slash("reset")
expect(db.brightness == 0.3 and db.theme == "dark" and db.areas.windows == true and db.color.g == 0.45 and db.minimap == true and bright.value._text == "30%",
	"/pwui reset: the settings as they started")

tab("Skins")
expect(ns.Window.state() == "skins", "the page of the skins")
local lookTile = box("Blood red")
expect(box("Forever dark").on == true and lookTile.on == false, "the ready looks as tiles, the one in use in gold")
click(lookTile)
expect(db.theme == "custom" and db.endCaps == "wyvern" and box("Wyvern").on == true and lookTile.on == true, "a click on one: all its lines change with it")
click(box("Classic square"))
expect(db.buttonFrame == "classic" and lookTile.on == false, "one line changed: no ready look any more")
click(box("Forever dark"))
expect(db.theme == "dark" and db.buttonFrame == "game", "and back")

local function menu()
	for _, f in ipairs(frames) do if f._kind == "DropdownButton" and seen(f) then return f end end
end
tab("Bars")
local onBars, whichBar = ns.Window.state()
expect(onBars == "bars" and whichBar == "all" and menu()._text == "All bars", "the page of the bars, at all of them")
local stoneSolid, boxesSolid, gapNumber = number("Background opacity"), number("Opacity of the boxes"), number("Gap between the boxes")
expect(box("Background in the boxes")._checked == true and box("Background behind the bar")._checked == false
	and box("Set the gap between the boxes")._checked == false and stoneSolid.less._enabled == false and gapNumber.less._enabled == false
	and boxesSolid.less._enabled == true, "what every bar starts with; a number without its box is greyed")
tick("Background behind the bar", true)
expect(db.bars.main.stone == true and db.bars.pet.stone == true and stoneSolid.less._enabled == true, "a box there sets every bar")
menu().list["Bar 4"]()
expect(menu()._text == "Bar 4" and select(2, ns.Window.state()) == "bar4", "one bar picked in the game's own menu")
tick("Background behind the bar", false)
tick("Set the gap between the boxes", true)
press(gapNumber.more, 6)
expect(db.bars.bar4.stone == false and db.bars.main.stone == true and db.bars.bar4.gap == 12 and db.bars.main.gap ~= 12 and db.bars.main.ownGap == false,
	"with one bar picked only that one")
menu().list["All bars"]()
expect(box("Background behind the bar")._checked == false, "'All bars' is ticked only while all of them have it")
tick("Hide key names", true)
expect(db.hideHotkeys == true, "what holds for every bar is under it")
slash("reset")
expect(db.bars.main.stone == false and db.bars.bar4.ownGap == false and db.hideHotkeys == false, "/pwui reset: the bars too")

tab("Frames")
local nowOn, nowAt = ns.Window.state()
expect(nowOn == "frames" and nowAt == "target" and menu()._text == "Target", "the Frames page, at the frame that was picked last")
expect(box("Opacity") == nil and number("Opacity") and number("Size") and not box("Combat icon") and not number("Move up / down") and not box("Hide the strip behind the name")
	and button("Look").on == true, "it shows how the target frame looks")
local function headings() -- the gold ones that are seen on the page
	local seen = {}
	for _, f in ipairs(frames) do
		if (f._text == "Between health and mana" or f._text == "Elite frame") and f._shown ~= false then seen[#seen + 1] = f._text end
	end
	return table.concat(seen, ", ")
end
expect(headings() == "", "a target has no elite frame to pick: no heading for it (" .. headings() .. ")")
click(button("Health, mana"))
expect(headings() == "Between health and mana", "a heading only where its choice is (" .. headings() .. ")")
expect(box("Health bar in the class colour") and number("Height of the mana bar") and not number("Size"), "its second part: the two bars")
expect(button("Nothing").on == true and button("Border")._enabled == true, "nothing is between them")
click(button("Border"))
expect(db.frames.target.between == "metal" and db.frames.player.between == "metal" and button("Border").on == true and button("Nothing").on == false, "a click puts the border there, for the pair")
tick("Name inside the health bar", false)
expect(button("Border")._enabled == false and number("Height of the mana bar").less._enabled == false, "with the name on its strip there is nothing to pick")
tick("Name inside the health bar", true)
click(button("Nothing"))
expect(db.frames.player.between == "none", "and back")
click(button("Pieces to hide"))
expect(box("Hide the strip behind the name") and not box("Hide the resting icon") and not number("Size"), "its third: the pieces it can hide")
click(button("Cast bar"))
expect(box("Icon of the spell being cast") and number("Size of the icon") and not box("Hide the strip behind the name"), "its fourth: the cast bar")
click(button("Combat"))
expect(box("Glow around it in a fight") and box("Combat icon")._checked == true and number("Size of the combat icon") and not number("Size"), "its fifth: what a fight does")
tick("Combat icon", false)
expect(db.frames.target.fight == false and db.frames.player.fight == true and number("Size of the combat icon").less._enabled == false, "the icon off for this frame: its size is greyed")
tick("Combat icon", true)
click(button("Look"))
press(number("Size").more, 4)
expect(db.frames.target.size == 1.2 and db.frames.player.size == 1.2 and math.abs(PlayerFrame:GetScale() - 1.2) < 0.001
	and math.abs(TargetFrame:GetScale() - 1.2) < 0.001 and number("Size").value._text == "120%", "its size: your frame grows with it")
menu().list["Player"]()
expect(number("Opacity").value._text == "100%"
	and number("Size").value._text == "120%" and box("You and your target together")._checked == true, "another frame, its own settings")
do -- the places of the two, by typed numbers
	local away, high = number("Distance from the middle"), number("Height from the bottom")
	local function type_(line, what, esc)
		local v = line.value
		v._text = what
		v.ClearFocus = function(self) self._OnEditFocusLost(self) end -- as the game does
		if esc then v._OnEscapePressed(v) else v._OnEnterPressed(v) end
	end
	expect(away.value._enabled == false and away.less._enabled == false, "without 'Place by numbers' they cannot be typed")
	type_(away, "123")
	expect(db.frames.player.away == 300, "and what is typed then is not taken")
	tick("Place by numbers", true)
	expect(away.value._enabled == true and db.frames.target.byNumber == true, "with it they can, for the two at once")
	type_(away, "420")
	type_(high, " 180 ")
	expect(db.frames.player.away == 420 and db.frames.target.away == 420 and db.frames.player.high == 180 and db.frames.target.high == 180,
		"typed and Enter: the place of both")
	expect(PlayerFrame._point[5] * PlayerFrame:GetScale() == TargetFrame._point[5] * TargetFrame:GetScale()
		and math.abs(PlayerFrame._point[4] + TargetFrame._point[4]) < 0.001, "at one height, as far from the middle on both sides")
	type_(away, "777", true)
	expect(db.frames.player.away == 420 and away.value._text == "420", "Esc: not taken, the old number is back")
	type_(away, "999999")
	expect(db.frames.player.away == 1500, "more than there is room for: the most it can be")
	type_(away, "abc")
	expect(db.frames.player.away == 1500, "no number: nothing changes")
	type_(away, "300")
	local size = number("Size")
	type_(size, "135%")
	expect(math.abs(db.frames.player.size - 1.35) < 0.0001 and size.value._text == "135%", "a size is typed in percent")
	type_(size, "120")
	tick("Place by numbers", false)
	expect(db.frames.target.byNumber == false and db.frames.player.size == 1.2, "and off again")
end
click(button("Pieces to hide"))
expect(not box("Hide the strip behind the name") and box("Hide the resting icon"), "its own pieces to hide")
click(button("Portrait"))
local goldTile, eliteBox = box("Gold"), box("Dark elite frame")
expect(goldTile.on == false and box("None").on == true and eliteBox._enabled == false, "the elite frame as tiles, its switch greyed while there is none")
click(goldTile)
expect(db.frames.player.ornament == "elite" and goldTile.on == true and eliteBox._enabled == true, "a click puts it on")
do -- the pictures on the tiles are made of the same pieces, in the same colours
	local small = {}
	for _, f in ipairs(frames) do
		if f._parent == goldTile and f._atlas then small[f._atlas] = f end
	end
	local art, dragon = small["UI-HUD-UnitFrame-Player-PortraitOn"], small["UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold"]
	expect(same(art._color, 0.3, 0.3, 0.3) and same(dragon._color, 0.65, 0.65, 0.65), "its picture is in the theme")
	tick("Dark elite frame", false)
	expect(db.frames.player.eliteDark == false and same(art._color, 1, 0.8, 0.35) and same(dragon._color, 1, 1, 1), "and in gold with the switch off")
end
click(button("Health, mana"))
tick("Health bar in the class colour", false)
expect(db.frames.player.classHealth == false and db.frames.target.classHealth == true and db.frames.party.classHealth == true,
	"a box there changes the picked frame only")
menu().list["All frames"]()
expect(box("Health bar in the class colour")._checked == false and not number("Size") and not box("Gold"),
	"all frames at once: only what goes for all, ticked while all have it")
tick("Health bar in the class colour", true)
tick("Name in the class colour", true)
expect(db.frames.player.classHealth == true and db.frames.focustarget.classNames == true and db.frames.party.classNames == true, "a box there sets every frame")
menu().list["Target of target"]()
click(button("Look"))
expect(number("Move right / left") and not box("Gold") and number("Size").value._text == "100%" and button("Cast bar")._enabled == false
	and button("Pieces to hide")._enabled == true, "a target's target has a place here too, but no cast bar")
press(number("Size").more, 5)
expect(db.frames.targettarget.scale == 1.25 and tot._scale == 1.25 and db.frames.focustarget.scale == 1, "its size, in steps of 5%")
IsShiftKeyDown = function() return true end
press(number("Move right / left").less, 4)
IsShiftKeyDown = function() return false end
expect(db.frames.targettarget.x == -40 and at(tot, (12 - 40) / 1.25, 10 / 1.25), "and its place")
slash("reset")
expect(db.frames.targettarget.scale == 1 and db.frames.targettarget.x == 0 and tot._scale == 1 and at(tot, 12, 10) and number("Size").value._text == "100%"
	and PlayerFrame:GetScale() == 1 and TargetFrame:GetScale() == 1, "/pwui reset puts every frame back too")

tab("General")
expect(ns.Window.state() == "general", "the page for the rest")
local putBack = button("Put the windows back")
expect(putBack._enabled == false, "nothing to put back while no window was dragged")
db.windows.CharacterFrame = { x = 1, y = -1 }
ns.Window.refresh()
expect(putBack._enabled == true, "with one that was, there is")
click(putBack)
expect(next(db.windows) == nil and putBack._enabled == false, "a click puts them back")
local before = #popups
click(button("English"))
expect(db.lang == "tr" and #popups == before + 1 and button("T\195\188rk\195\167e") ~= nil, "the language: the other one, after a reload")
click(button("T\195\188rk\195\167e"))
expect(db.lang == "en" and #popups == before + 1, "back to the one in use: nothing to load again")
db.lang = nil

tab("Minimap")
expect(ns.Window.state() == "minimap" and button("Round").on == true, "the page of the minimap")
click(button("Square"))
expect(db.mapShape == "square" and GetMinimapShape() == "SQUARE", "square in one click")
click(box("Studded"))
expect(db.mapFrame == "diamond" and box("Studded").on == true, "and its frame in another")
do
	local _, _, low = ns.Window.state()
	expect(low >= -ns.Window.ROOM, "it fits with the frames too (" .. low .. ")")
end
click(button("Round"))
expect(box("Studded") == nil, "the round one has the game's ring: no frames to pick")
local rowOf, solid = number("Icons in a row"), number("Background opacity")
press(rowOf.less, 2)
expect(db.mapBoxRow == 3 and solid.less._enabled == true, "how the box of the icons looks")
tick("Background behind the icons", false)
expect(db.mapBoxStone == false and solid.less._enabled == false, "without a ground there is nothing to make clearer")
tick("A click elsewhere closes it", false)
expect(db.mapBoxAway == false, "the box can stay open")
tick("Hide the game's addon counter", false)
expect(db.mapHideList == false and AddonCompartmentFrame:IsShown(), "the game's counter can be had back here")
PWuiForeverMinimapBoxButton._OnClick(PWuiForeverMinimapBoxButton, "LeftButton")
expect(db.mapBoxOpen == true and PWuiForeverMinimapBox:IsShown(), "the bag opens it")
tick("Gather the icons in a box", false)
expect(rowOf.less._enabled == false and box("A click elsewhere closes it")._enabled == false and not PWuiForeverMinimapBox:IsShown(), "and with no box its lines are greyed")
tick("Show the minimap button", false)
expect(db.minimap == false and not PWuiForeverMinimapButton:IsShown(), "our minimap button is hidden here")
tick("Show the minimap button", true)
slash("reset")
expect(db.mapBox == true and db.mapBoxRow == 5 and db.mapBoxOpen == false and db.mapBoxAway == true and db.mapShape == "round", "/pwui reset: the minimap too")

-- every page has room for its lines, at every frame and bar
for _, def in ipairs(ns.PAGES) do
	local picks = def[1] == "frames" and { "all", unpack(ns.FRAMES) } or { "all" }
	for _, key in ipairs(picks) do
		for _, part in ipairs(def[1] == "frames" and { "look", "face", "bars", "combat", "cast", "hide" } or { "" }) do
			ns.Window.show(def[1], (def[1] == "frames" or def[1] == "bars") and key or nil)
			if def[1] == "frames" then ns.Window.part(part) end
			local at, _, low = ns.Window.state()
			expect(at == def[1] and low < 0 and low >= -ns.Window.ROOM + (def[1] == "general" and 18 or 0), "it fits: " .. def[1] .. " " .. key .. " " .. part .. " (" .. low .. ")")
		end
	end
end
ns.Window.part("look")
ns.Window.pick("target")
slash("")
expect(not isOpen(), "/pwui closes it again")
local listed = false
for _, n in ipairs(UISpecialFrames) do if n == "PWuiForeverWindow" then listed = true end end
expect(listed, "Esc closes it")
slash("lang tr")
expect(db.lang == "tr" and popups[#popups] == "PWUIFOREVER_RELOAD", "/pwui lang tr asks for a reload")
db.lang = nil

print("Minimap button")
local cursor = { 0, 0 }
Minimap.GetCenter = function() return 500, 500 end
Minimap.GetEffectiveScale = function() return 1 end
GetCursorPosition = function() return cursor[1], cursor[2] end
do
	local mb = PWuiForeverMinimapButton
	expect(mb:GetParent() == PWuiForeverMinimapBox and mb._OnDragStart == nil, "our own button is in the box with the others")
	local over = PWuiForeverMinimapBox
	expect(over._strata == "MEDIUM" and over._level > 110 and over.ground._level > 110 and mb._level > over.ground._level and mb._level < 1000,
		"the box and its ground lie over a list of quests, and under Edit Mode's box to drag it by")
	ns.set("mapBox", false)
	expect(mb._level == 8, "(back at the minimap a button has its own level again)")
	expect(mb and mb:GetParent() == Minimap and mb:IsShown(), "there is a button at the minimap")
	mb._OnClick(mb, "LeftButton")
	expect(isOpen(), "a click opens the window")
	mb._OnClick(mb, "LeftButton")
	expect(not isOpen(), "and closes it")
	local tip, old = {}, GameTooltip
	GameTooltip = setmetatable({ AddLine = function(_, s) tip[#tip + 1] = s end }, { __index = function() return function() end end })
	mb._OnEnter(mb)
	GameTooltip = old
	expect(table.concat(tip, "\n"):find("Shift + left click: hide this button", 1, true) ~= nil, "its tooltip says how to hide it")
	cursor[1], cursor[2] = 500, 900
	mb._OnDragStart(mb); mb._OnUpdate(mb); mb._OnDragStop(mb)
	local _, _, _, x, y = mb:GetPoint()
	expect(math.abs(db.minimapAngle - 90) < 0.01 and math.abs(x) < 0.01 and y > 50 and mb._OnUpdate == nil, "dragged, it stays there")
	IsShiftKeyDown = function() return true end
	mb._OnClick(mb, "LeftButton")
	IsShiftKeyDown = function() return false end
	expect(not mb:IsShown() and not isOpen() and db.minimap == false, "Shift + left click hides it and opens nothing")
	slash("minimap")
	expect(mb:IsShown() and db.minimap == true, "the slash command brings it back")
end

print("The minimap's icons in a box")
do
	local theBox, bag, mine = PWuiForeverMinimapBox, PWuiForeverMinimapBoxButton, PWuiForeverMinimapButton
	local function icon(name, x, y, kind)
		local f = CreateFrame(kind or "Button", name, Minimap)
		f.GetWidth = function() return 31 end
		f.GetHeight = f.GetWidth
		f._shown = true
		f:SetPoint("CENTER", Minimap, "CENTER", x, y)
		return f
	end
	local function near(f, point, rel, x, y)
		local p = f._point
		return p and p[1] == point and p[2] == rel and math.abs(p[4] - x) < 0.6 and math.abs(p[5] - y) < 0.6
	end
	mine.GetWidth = function() return 31 end
	mine.GetHeight = mine.GetWidth
	local round = icon("ZetaMinimapButton", 105, 0)
	round:SetScript("OnDragStart", function() end)
	local goldRing = tex()
	goldRing._file = 136430
	round.GetRegions = function() return goldRing end
	local libs = icon("LibDBIcon10_Alpha", 0, 105)
	libs.db = { minimapPos = 90 }
	do -- as LibDBIcon makes them: what is fixed stays, whatever it is given
		local fixedStrata, fixedLevel = true, true
		libs._level, libs._strata = 8, "MEDIUM"
		libs.HasFixedFrameStrata, libs.HasFixedFrameLevel = function() return fixedStrata end, function() return fixedLevel end
		libs.SetFixedFrameStrata, libs.SetFixedFrameLevel = function(_, on) fixedStrata = on end, function(_, on) fixedLevel = on end
		libs.SetFrameLevel = function(self, v) if not fixedLevel then self._level = v end end
		libs.SetFrameStrata = function(self, v) if not fixedStrata then self._strata = v end end
	end
	local pin, theirs, plain, guarded = icon("AlphaMinimapIcon12", 10, 10), icon("GameMinimapButton", 1, 1), icon("AlphaMinimapThing", 2, 2), icon("SafeMinimapButton", 3, 3)
	addonMade.GameMinimapButton = nil -- the game's own
	guarded.IsProtected = function() return true end
	local notAButton = icon("AlphaFrameMinimapIcon", 4, 4, "Frame")
	local dbicon = { SetButtonToPosition = function(_, f, angle)
		local w = GetMinimapShape and GetMinimapShape() == "SQUARE" and 104 or 101
		f:SetPoint("CENTER", Minimap, "CENTER", math.cos(math.rad(angle)) * w, math.sin(math.rad(angle)) * w)
	end }
	LibStub = setmetatable({}, { __call = function(_, name) return name == "LibDBIcon-1.0" and dbicon or nil end })

	db.mapOrder = {}
	ns.set("mapBox", true)
	expect(round:GetParent() == theBox and libs:GetParent() == theBox and mine:GetParent() == theBox, "the buttons of addons go into the box")
	expect(libs._level > theBox.ground._level and libs._strata == theBox._strata, "one that fixed its own level too: it lies on the ground of the box, not under it")
	expect(pin:GetParent() == Minimap and theirs:GetParent() == Minimap and plain:GetParent() == Minimap and guarded:GetParent() == Minimap
		and notAButton:GetParent() == Minimap and bag:GetParent() == Minimap, "a map's pins, the game's own, protected ones and the box's button do not")
	expect(same(goldRing._color, 0.3, 0.3, 0.3), "their gold ring is in the theme")
	expect(not theBox:IsShown() and bag:IsShown() and bag.count == 3, "the box is closed; its button is at the minimap's edge")
	bag._OnClick(bag, "LeftButton")
	expect(theBox:IsShown() and db.mapBoxOpen == true, "a click opens it")
	expect(near(libs, "CENTER", theBox, 22.5, -22.5) and near(mine, "CENTER", theBox, 56.5, -22.5) and near(round, "CENTER", theBox, 90.5, -22.5)
		and theBox._size[1] == 14 + 3 * 34 - 3 and theBox._size[2] == 45, "side by side, by their names, and the box as big as they are")
	do -- the game's own list of addons, under the calendar
		local list = AddonCompartmentFrame
		expect(not list:IsShown(), "the game's list of addons is not there beside the box")
		list.registeredAddons[2] = {}
		list:UpdateDisplay()
		expect(not list:IsShown(), "nor when another addon joins it")
		ns.set("mapHideList", false)
		expect(list:IsShown(), "it can be had back")
		ns.set("mapHideList", true)
		expect(not list:IsShown(), "and be gone again")
		ns.set("mapBox", false)
		expect(list:IsShown(), "without the box the game has it as before")
		ns.set("mapBox", true)
		expect(not list:IsShown(), "with it, not")
		for _, f in ipairs({ round, libs, mine }) do f:Hide() end
		runTimers()
		expect(not bag:IsShown() and list:IsShown(), "nothing in the box, so no bag either: the list is there")
		for _, f in ipairs({ round, libs, mine }) do f:Show() end
		runTimers()
		expect(bag:IsShown() and not list:IsShown(), "and gone when the bag is back")
		list.registeredAddons = {}
		ns.set("mapHideList", false)
		expect(not list:IsShown(), "an empty list is not brought up")
		ns.set("mapHideList", true)
		bag._OnClick(bag, "LeftButton") -- (it closed when there was no box)
		expect(theBox:IsShown() and db.mapBoxOpen == true, "the box opens as before")
	end
	ns.set("mapBoxRow", 2)
	expect(near(round, "CENTER", theBox, 22.5, -56.5) and theBox._size[1] == 79 and theBox._size[2] == 79, "two in a row: the third below")
	libs:SetPoint("CENTER", Minimap, "CENTER", 0, 105)
	expect(near(libs, "CENTER", theBox, 22.5, -22.5) and round._OnDragStart == nil, "its addon puts it at the edge again: back in the box; it is not dragged round the minimap from there")
	libs:Hide()
	runTimers()
	expect(near(mine, "CENTER", theBox, 22.5, -22.5) and bag.count == 2, "one its addon hides leaves no hole")
	libs:Show()
	runTimers()
	expect(near(libs, "CENTER", theBox, 22.5, -22.5) and bag.count == 3, "and comes back where it was")
	local late = icon("AardvarkMinimapButton", -105, 0)
	fire("ADDON_LOADED", "Aardvark")
	runTimers()
	expect(late:GetParent() == theBox and near(late, "CENTER", theBox, 56.5, -56.5) and db.mapOrder[4] == "AardvarkMinimapButton", "one that comes later goes to the end")
	late:SetParent(UIParent)
	runTimers()
	expect(late:GetParent() == UIParent and bag.count == 3, "another addon takes it: it is let go")
	bag._OnClick(bag, "RightButton")
	expect(ns.Window.isOpen() and ns.Window.state() == "minimap", "a right click opens its settings")
	ns.Window.toggle()
	bag._center = { 1500, 800 }
	UIParent.GetWidth, UIParent.GetHeight = function() return 1600 end, function() return 900 end
	ns.apply()
	expect(near(theBox, "TOPRIGHT", bag, -4, 0) and theBox._point[3] == "TOPLEFT", "it hangs beside its button, towards the middle of the screen")
	bag._center = { 100, 100 }
	ns.apply()
	expect(near(theBox, "BOTTOMLEFT", bag, 4, 0) and theBox._point[3] == "BOTTOMRIGHT", "also from the other corner")

	-- in Edit Mode
	local lem, mode = ns.LibEditMode
	for _, b in ipairs(lem.boxes) do if b.frame == theBox then mode = b end end
	expect(mode and mode.name:find("PWui", 1, true) and mode.settings[1].name == "Icons in a row" and #mode.settings == #ns.MAP_OPTIONS, "it has a box and its settings in Edit Mode")
	bag._OnClick(bag, "LeftButton")
	expect(not theBox:IsShown(), "closed")
	theBox._left = 300
	theBox.GetBottom = function() return 200 end
	lem.editing = true
	lem.callbacks.enter()
	expect(theBox:IsShown() and mode.default.x == 300 and mode.default.y == 200, "Edit Mode shows it, closed or not, and knows where it hangs")
	mode.settings[2].set(nil, 1.5)
	expect(db.mapBoxScale == 1.5 and theBox:GetScale() == 1.5, "its size there")
	theBox._left = 500
	mode.callback(theBox, "Modern", "TOPLEFT", 100, -40)
	expect(db.mapBoxPlaces.Modern.x == 150 and db.mapBoxPlaces.Modern.y == -60, "dragged: its place is kept for this layout, in the screen's units")
	ns.apply()
	expect(near(theBox, "TOPLEFT", UIParent, 100, -40), "and it stays there")
	ns.set("mapBoxScale", 1)
	expect(near(theBox, "TOPLEFT", UIParent, 150, -60), "at every size")
	lem.callbacks.create("Raid", 3, "Modern")
	expect(db.mapBoxPlaces.Raid.x == 150 and db.mapBoxPlaces.Raid ~= db.mapBoxPlaces.Modern, "a copied layout has it too")
	lem.callbacks.rename("Raid", "Raids", 3)
	expect(db.mapBoxPlaces.Raid == nil and db.mapBoxPlaces.Raids.x == 150, "renamed")
	lem.callbacks.delete("Raids")
	expect(db.mapBoxPlaces.Raids == nil, "and gone with it")
	mode.callback(theBox, "Modern", "BOTTOMLEFT", 500, 200) -- Reset Position: where it hangs
	expect(db.mapBoxPlaces.Modern == nil and near(theBox, "BOTTOMLEFT", bag, 4, 0), "Reset Position: beside its button again")
	local function escapable()
		local n = 0
		for _, name in ipairs(UISpecialFrames) do if name == "PWuiForeverMinimapBox" then n = n + 1 end end
		return n
	end
	expect(escapable() == 0, "Esc does not take it away in Edit Mode")
	fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	expect(theBox:IsShown(), "nor does a click")
	lem.editing = false
	lem.callbacks.exit()
	expect(not theBox:IsShown(), "after Edit Mode it is closed as before")

	do -- a click anywhere else closes it
		local on = {}
		local function mouse(f) on = { [f or 0] = true } end
		for _, f in ipairs({ theBox, bag, PWuiForeverWindow }) do f.IsMouseOver = function(self) return on[self] or false end end
		local function press(f, foci)
			mouse(f)
			GetMouseFoci = function() return foci or {} end
			fire("GLOBAL_MOUSE_DOWN", "LeftButton")
			return theBox:IsShown() == true
		end
		local function open()
			if not theBox:IsShown() then bag._OnClick(bag, "LeftButton") end
			return theBox:IsShown() == true
		end
		expect(db.mapBoxAway == true and open() and escapable() == 1, "it opens, and Esc knows it, once")
		ns.apply()
		expect(escapable() == 1, "still once")
		expect(press(theBox), "a click in it: it stays")
		expect(press(bag), "one on its own button is left to that button")
		bag._OnClick(bag, "LeftButton")
		expect(not theBox:IsShown() and db.mapBoxOpen == false, "which closes it, and does not open it again")
		open()
		local menu = made(nil, "Button")
		menu.GetFrameStrata = function() return "FULLSCREEN_DIALOG" end
		expect(press(nil, { menu }), "a click on a menu one of its icons has opened: the menu gets it")
		ns.Window.show("minimap")
		expect(press(PWuiForeverWindow), "one on its settings: what is changed there is seen")
		ns.Window.toggle()
		combat = true
		expect(not press() and db.mapBoxOpen == false, "one anywhere else closes it, in a fight too")
		combat = false
		expect(not press() and not theBox:IsShown(), "and does not open a closed one")
		open()
		theBox:Hide() -- as the game does at Esc
		expect(db.mapBoxOpen == false, "closed by Esc it is closed for the bag and the settings too")
		ns.set("mapBoxAway", false)
		expect(open() and escapable() == 0 and press(), "to stay open: no click and no Esc closes it")
		ns.set("mapBoxAway", true)
		expect(not press(), "and again")
		theBox.IsMouseOver, bag.IsMouseOver, PWuiForeverWindow.IsMouseOver, GetMouseFoci = nil, nil, nil, nil
	end

	print("The windows of a loot roll")
	do
		local holder, rolls, spot = GroupLootContainer, GroupLootContainer.rollFrames, PWuiForeverLootRollBox
		local own
		for _, b in ipairs(lem.boxes) do if b.frame == spot then own = b end end
		expect(own and own.name == "PWui · Loot rolls" and not spot:IsShown(), "they have a box in Edit Mode, not seen outside it")
		rollLoot(2)
		expect(near(holder, "TOPLEFT", BottomManagedFrameContainer, 12, -7) and near(rolls[2], "CENTER", holder, 0, 150), "never moved: they stay where the game has them")
		lem.editing = true
		lem.callbacks.enter()
		expect(spot:IsShown() and own.default.point == "BOTTOMLEFT" and own.default.x == 800 - 277 / 2 and own.default.y == 220
			and near(spot, "BOTTOMLEFT", UIParent, 800 - 277 / 2, 220), "Edit Mode shows the box where the game has them")
		spot._left, spot._center, spot.GetBottom = 40, { 180, 200 }, function() return 150 end
		own.callback(spot, "Modern", "BOTTOMLEFT", 40, 150)
		expect(db.rollPlaces.Modern.x == 40 and near(holder, "BOTTOM", spot, 0, 0) and near(rolls[1], "CENTER", holder, 0, 50) and near(rolls[2], "CENTER", holder, 0, 150),
			"dragged, with a roll open: they come along, one over the other")
		lem.editing = false
		lem.callbacks.exit()
		expect(not spot:IsShown() and near(holder, "BOTTOM", spot, 0, 0), "Edit Mode closed: they stay there")
		rollLoot(0)
		rollLoot(3)
		expect(near(holder, "BOTTOM", spot, 0, 0) and near(rolls[3], "CENTER", holder, 0, 250), "the next roll comes there too, whatever the game lays out")
		spot._center = { 180, 700 }
		own.callback(spot, "Modern", "TOPLEFT", 40, -100)
		expect(near(holder, "TOP", spot, 0, 0) and near(rolls[1], "CENTER", holder, 0, -50) and near(rolls[3], "CENTER", holder, 0, -250) and rolls[3]._point[3] == "TOP",
			"in the upper half of the screen the next one comes under the first")
		holder.IsProtected, combat = function() return true end, true
		rollLoot(2)
		expect(near(holder, "TOPLEFT", BottomManagedFrameContainer, 12, -7), "in a fight what the game protects is left alone")
		holder.IsProtected, combat = function() return false end, false
		rollLoot(2)
		lem.callbacks.create("Raid", 3, "Modern")
		lem.callbacks.rename("Raid", "Raids", 3)
		expect(db.rollPlaces.Raid == nil and db.rollPlaces.Raids.y == -100 and db.rollPlaces.Raids ~= db.rollPlaces.Modern, "a copied layout has the place too, and keeps it with a new name")
		lem.callbacks.delete("Raids")
		expect(db.rollPlaces.Raids == nil, "and it goes with the layout")
		spot._left, spot._center, spot.GetBottom = own.default.x, { 800, 270 }, function() return 220 end
		own.callback(spot, "Modern", own.default.point, own.default.x, own.default.y)
		expect(db.rollPlaces.Modern == nil and near(holder, "TOPLEFT", BottomManagedFrameContainer, 12, -7) and near(rolls[2], "CENTER", holder, 0, 150) and rolls[2]._point[3] == "BOTTOM",
			"Reset Position: where the game has them, at once")
		rollLoot(0)
	end

	print("A square minimap")
	local ringArt = MinimapCompassTexture
	expect(GetMinimapShape() == "ROUND" and (ringArt._alpha or 1) == 1, "round to begin with")
	ns.set("mapShape", "square")
	local pieces = 0
	for _, f in ipairs(frames) do
		if f._type == "Texture" and f._coords and f._parent and f._parent._parent == Minimap and f._parent.ignoreInLayout then pieces = pieces + 1 end
	end
	expect(Minimap._mask == "Interface\\Buttons\\WHITE8X8" and ringArt._alpha == 0 and pieces == 8, "another mask, the ring gone, a frame of eight pieces")
	do
		local border, corner
		for _, f in ipairs(frames) do
			if f._parent == Minimap and f.ignoreInLayout and f.dress then border = f end
			if f._type == "Texture" and f._parent == border and border and f._point[1] == "TOPLEFT" and f._size then corner = f end
		end
		local info, asked = C_Texture.GetAtlasInfo, nil
		C_Texture.GetAtlasInfo = function(name) asked = name; return { file = name } end
		local function now(file, out)
			return border._shown == true and corner._file == file and math.abs(border._point[4] - out) < 0.01
		end
		ns.set("mapFrame", "diamond")
		expect(now("UI-DiamondDialogBox-Border", 10), "a frame of your own choice")
		ns.set("mapFrame", "match")
		expect(now("heavybronze-frame-basic", 13.5), "like the buttons: with the game's, the metal of the ring")
		ns.set("buttonFrame", "plunder")
		expect(now("plunderstorm-actionbar-slot-border", 18.5), "with the pirate buttons, theirs, at once")
		ns.set("buttonFrame", "classic")
		expect(now("Interface\\Buttons\\UI-Quickslot2", 22), "with the classic ones, theirs")
		ns.set("buttonFrame", "none")
		expect(border._shown == false, "with none, none")
		ns.set("mapFrame", "ring")
		expect(now("heavybronze-frame-basic", 13.5) and same(corner._color, 0.3, 0.3, 0.3), "the ring's metal whatever the buttons are, in the theme")
		ns.set("mapFrame", "none")
		expect(border._shown == false, "or no frame")
		ns.set("mapFrame", "match")
		ns.set("buttonFrame", "game")
		C_Texture.GetAtlasInfo = info
	end
	expect(near(Minimap.ZoomIn, "CENTER", Minimap, 102, -78) and near(MinimapCluster.DielFrame, "CENTER", MinimapCluster.MinimapContainer, 99, 88),
		"the zoom buttons and the sun are at its corners")
	MinimapCluster:SetEditModeScale(1.5)
	expect(near(MinimapCluster.DielFrame, "CENTER", MinimapCluster.MinimapContainer, 148.5, 132), "at every size of the minimap")
	MinimapCluster:UpdateMinimapConfig()
	expect(Minimap._mask == "Interface\\Buttons\\WHITE8X8", "the game puts its round mask back: ours again")
	HybridMinimap = { CircleMask = tex() }
	fire("ADDON_LOADED", "Blizzard_HybridMinimap")
	expect(HybridMinimap.CircleMask._file == "Interface\\Buttons\\WHITE8X8", "the drawn map of a dungeon is square too")
	expect(math.abs(bag._point[4]) <= 105 and math.abs(math.max(math.abs(bag._point[4]), math.abs(bag._point[5])) - 105) < 0.01, "the box's button is on the edge")
	ns.set("mapBox", false)
	expect(round:GetParent() == Minimap and near(round, "CENTER", Minimap, 105, 0) and round._OnDragStart ~= nil and not bag:IsShown(),
		"no box: every button is back at the minimap, and can be dragged")
	expect(near(libs, "CENTER", Minimap, 0, 104), "LibDBIcon's by its own call")
	ns.set("mapShape", "round")
	round:SetPoint("CENTER", Minimap, "CENTER", 74.2, 74.2)
	ns.set("mapShape", "square")
	-- (10 px inside the corner's tip on the diagonal, like LibDBIcon's on a square minimap)
	expect(near(round, "CENTER", Minimap, 105 - 10 / math.sqrt(2), 105 - 10 / math.sqrt(2)), "one that does not follow by itself goes to the corner it was nearest")
	ns.set("mapShape", "round")
	expect(near(round, "CENTER", Minimap, 74.2, 74.2) and near(libs, "CENTER", Minimap, 0, 101), "and round again")
	expect(Minimap._mask == "ui-hud-minimap-frame-generic-mask" and ringArt._alpha == 1 and GetMinimapShape() == "ROUND"
		and near(Minimap.ZoomIn, "CENTER", Minimap, 88, -68) and near(MinimapCluster.DielFrame, "CENTER", MinimapCluster.MinimapContainer, 82.5, 129)
		and HybridMinimap.CircleMask._file == "Interface\\CharacterFrame\\TempPortraitAlphaMask", "the game's own minimap is back")
	expect(same(sunRing._color, 0.3, 0.3, 0.3) and sunFace._color == nil and same(AddonCompartmentFrame.StateTexture._color, 0.3, 0.3, 0.3)
		and same(GameTimeFrame.StateTexture._color, 0.65, 0.65, 0.65), "the sun's ring, the addon list and the calendar are in the theme")
	MinimapCluster:SetEditModeScale(1)
	ns.set("mapBox", true)
	LibStub, HybridMinimap = nil, nil
end

expect(#errors == 0, "no error was printed in all of this")

-- The game hides even where a text hangs once a hidden number is in it, and that is so from the start after a reload in a fight.
print("A reload in a fight")
do
	local saved, box = PWuiForeverDB, PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.HealthBarsContainer
	local texts = { box.LeftText, box.RightText, box.HealthBarText }
	local own = texts[1].GetPoint
	PlayerFrame_UpdateHealthBarVisuals()
	for _, t in ipairs(texts) do t.GetPoint = function() return HIDDEN, box, HIDDEN, HIDDEN, HIDDEN end end
	frames, timers, PWuiForeverDB, PWuiForeverMinimapButton = {}, {}, nil, nil
	combat = true
	local again = load()
	PlayerFrame_UpdateHealthBarVisuals()
	local over
	for _, f in ipairs(frames) do if f._parent == box and f.unit == "player" then over = f end end
	expect(#errors == 0 and box.HealthBar.high == 20 and over._shown == true and over._size[2] > 40, "the game's bar waits for the end of the fight, ours stands over it")
	combat = false
	fire("PLAYER_REGEN_ENABLED")
	PlayerFrame_UpdateHealthBarVisuals()
	expect(over._shown == false, "after it ours goes")
	expect(#errors == 0 and box.HealthBar.high > 40 and box.RightText.points.RIGHT[3] == -2 and box.RightText.points.RIGHT[4] == 0
		and box.LeftText.points.LEFT[3] > 12 and box.LeftText.points.LEFT[4] == 0, "then the bar is tall, with its numbers where the game has them, clear of the portrait")
	again.frameSet("player", "manaTall", 1.6)
	expect(#errors == 0 and box.RightText.points.RIGHT[4] == 0 and PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.ManaBarArea.ManaBar.high > 16, "and a taller mana bar does not move them")
	again.frameSet("player", "manaTall", 1)
	for _, t in ipairs(texts) do t.GetPoint = own end
	PWuiForeverDB = saved
end

-- Here with the library's own file: it asks each of its boxes, shown or not, to write its name, and the game's template asks
-- then whether the name is cut off. For a box that hangs from something whose place is hidden the answer is hidden too, and an
-- addon that looks at it gets an error, which ends the library's round: the boxes after it stay away, and so does all that
-- waits for Edit Mode to open.
print("Edit Mode in a battleground")
do
	local manager, plainFrame, saved = EditModeManagerFrame, CreateFrame, PWuiForeverDB
	local was = {}
	for _, k in ipairs({ "_OnShow", "_OnHide", "SelectSystem", "ShowNewLayoutDialog" }) do was[k] = rawget(manager, k) or false end
	local events = EventRegistry.list
	EventRegistry.list = {}
	EventRegistry.RegisterFrameEventAndCallback = EventRegistry.RegisterCallback
	EditModeSystemSettingsDialog = frameStub("EditModeSystemSettingsDialog")
	EDIT_MODE_MODERN_SYSTEM_MAP = {}
	C_EditMode = { GetLayouts = function() return { activeLayout = 1, layouts = {} } end }
	Enum.EditModeSettingDisplayType = { Dropdown = 0, Checkbox = 1, Slider = 2 }
	CopyTable = function(t) return Mixin({}, t) end
	securecallfunction = function(fn, ...) return fn(...) end

	local hides = {} -- what the game hides the place of; all that hangs from it is hidden with it
	local function hiddenPlace(f)
		while type(f) == "table" and f ~= UIParent do
			if hides[f] then return true end
			local p = f._point
			f = p and type(p[2]) == "table" and p[2] or f._parent
		end
		return false
	end
	-- Blizzard_EditMode's EditModeSystemSelectionTemplate, with the label of Blizzard_SharedXML's SecureUtil.lua
	CreateFrame = function(kind, name, parent, template)
		local f = plainFrame(kind, name, parent, template)
		if template ~= "EditModeSystemSelectionTemplate" then return f end
		f.parent, f.Label = parent, made(f, "FontString")
		f.Label.SetText = function(self, words)
			self._text = words
			if hiddenPlace(parent) then error("attempt to perform boolean test on a secret boolean value", 0) end
		end
		f.ShouldShowLabelText = function(self) return self.isSelected or self.instructionsShown end
		f.UpdateLabelVisibility = function(self)
			self.Label:SetText(self.isSelected and self.system:GetSystemName() or "Click to edit")
			self.Label:SetShown(self:ShouldShowLabelText())
		end
		f.ShowHighlighted = function(self) self.isSelected = false; self:UpdateLabelVisibility(); self:Show() end
		f.ShowSelected = function(self) self.isSelected = true; self:UpdateLabelVisibility(); self:Show() end
		return f
	end

	frames, timers, PWuiForeverDB, PWuiForeverMinimapButton = {}, {}, nil, nil
	local again = load(function(ns)
		assert(loadfile(dir .. "/libs/LibEditMode/LibEditMode.lua"))(ADDON, ns)
		local lib = ns.LibEditMode
		lib.SettingType.Expander = "expander" -- (the library's windows are not loaded: they are not what this is about)
		function lib.internal.CreateDialog() return frameStub() end
		function lib.internal.CreateExtension() return frameStub() end
	end)
	local lem = again.LibEditMode
	EventRegistry:TriggerEvent("EDIT_MODE_LAYOUTS_UPDATED", { activeLayout = 1 })
	local ours = { targettarget = PWuiForeverTargetTargetBox, focustarget = PWuiForeverFocusTargetBox, target = PWuiForeverTargetCastBox,
		focus = PWuiForeverFocusCastBox, map = PWuiForeverMinimapBox, rolls = PWuiForeverLootRollBox }
	local count = 0
	for _, f in pairs(ours) do if lem.frameSelections[f] then count = count + 1 end end
	expect(count == 6 and #errors == 0, "the library itself has the six boxes")
	local function drawn() -- by the library: how many of them
		local n = 0
		for _, box in pairs(lem.frameSelections) do if box:IsShown() then n = n + 1 end end
		return n
	end
	local pieces = { TargetFrame.totFrame, FocusFrame.totFrame, TargetFrame.spellbar, FocusFrame.spellbar }
	for i, f in ipairs(pieces) do f._center = { 100 * i, 300 } end
	TargetFrame:Show()
	FocusFrame:Show()
	manager:Show()
	expect(drawn() == 6 and ours.target:IsShown() and ours.targettarget:IsShown() and ours.rolls:IsShown(), "outside of one all of them are there")
	manager:Hide()
	expect(drawn() == 0 and not ours.rolls:IsShown(), "and gone with Edit Mode")

	local own = {}
	for _, f in ipairs(pieces) do
		hides[f], own[f] = true, { rawget(f, "GetCenter") or false, rawget(f, "GetWidth") or false, rawget(f, "GetHeight") or false }
		f.GetCenter = function() return HIDDEN, HIDDEN end
		f.GetWidth, f.GetHeight = function() return HIDDEN end, function() return HIDDEN end
	end
	local ok, err = pcall(manager.Show, manager)
	expect(ok, "in one, where the game hides the places round your target and your focus, it opens without an error (" .. tostring(err) .. ")")
	expect(drawn() == 6 and ours.rolls:IsShown() and not ours.target:IsShown() and not ours.focus:IsShown() and not ours.targettarget:IsShown()
		and not ours.focustarget:IsShown(), "the other boxes are there; the four whose place cannot be known are not")
	ok, err = pcall(manager.SelectSystem, manager, { system = 3, systemIndex = 2 })
	expect(ok and drawn() == 6, "a click on one of the game's boxes there: no error (" .. tostring(err) .. ")")
	manager:Hide()

	-- whatever else the game may hide one day: that box is without its name for as long, and that is all
	ours.rolls:SetPoint("CENTER", TargetFrame.spellbar, "CENTER", 0, 0)
	ours.rolls.SetPoint = function() end -- (it stays there)
	ours.rolls.ClearAllPoints = function() end
	ok, err = pcall(manager.Show, manager)
	expect(ok and hiddenPlace(ours.rolls) and drawn() == 6 and ours.rolls:IsShown(), "a box that hangs from a hidden place: no error, and it does not cost the others theirs (" .. tostring(err) .. ")")
	local box = lem.frameSelections[ours.rolls]
	ok = pcall(box.ShowSelected, box)
	expect(ok and box.Label:IsShown() and box.Label._text == "PWui · Loot rolls", "clicked, it still has its name")
	manager:Hide()
	expect(drawn() == 0 and #errors == 0, "and all are gone with Edit Mode")

	for _, f in ipairs(pieces) do
		f.GetCenter, f.GetWidth, f.GetHeight, f._center = own[f][1] or nil, own[f][2] or nil, own[f][3] or nil, nil
	end
	TargetFrame:Hide()
	FocusFrame:Hide()
	for k, v in pairs(was) do manager[k] = v or nil end
	EventRegistry.list, EventRegistry.RegisterFrameEventAndCallback = events, nil
	CreateFrame, PWuiForeverDB = plainFrame, saved
	EditModeSystemSettingsDialog, EDIT_MODE_MODERN_SYSTEM_MAP, C_EditMode, CopyTable, securecallfunction = nil, nil, nil, nil, nil
	Enum.EditModeSettingDisplayType = nil
end

-- A client where the game's frames are named another way (or not there): nothing breaks, nothing is dressed.
print("Without the game's frames")
logOut()
local kept = {}
for _, g in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame", "PartyFrame", "PetFrameTexture", "PetFrameHealthBar",
	"UnitFramePortrait_Update", "EditModeManagerFrame", "EventRegistry", "Enum", "MainActionBar", "BagsBar", "MicroMenu",
	"CharacterMicroButton", "OverrideActionBar", "PlayerCastingBarFrame", "MainMenuBarBackpackButton", "CharacterBag0Slot",
	"PlayerFrame_ToVehicleArt", "PlayerFrame_ToPlayerArt", "UnitFactionGroup", "BuffFrame", "CharacterFrame", "MerchantFrame",
	"QuestLogPopupDetailFrame", "ContainerFrame1", "TradeFrame", "BankFrame", "GameMenuFrame", "WorldMapFrame", "PlayerSpellsFrame", "ShowUIPanel",
	"MultiBarRight", "DamageMeter", "ObjectiveTrackerFrame", "ChatFrame1", "ChatFrame1Tab", "CHAT_FRAMES", "UIPanelWindows", "issecurevariable", "NewWindow",
	"Questie_BaseFrame", "C_AddOns", "PaperDollFrame", "MainStatusTrackingBarContainer", "MinimapCompassTexture", "MinimapCluster", "GroupLootContainer", "BottomManagedFrameContainer", "GetBottomManagedFrameContainer", "UnitFrameHealthBar_Update",
	"ActionButton_UpdateRangeIndicator", "C_Texture", "ActionButton1", "TabSystemMixin", "GetPlayerBottomManagedFrameContainer" }) do
	kept[g], _G[g] = _G[g], nil
end
frames, timers, PWuiForeverDB, PWuiForeverMinimapButton = {}, {}, nil, nil
local bare = load()
expect(#errors == 0 and bare.db ~= nil, "a login with none of them: no error")
SlashCmdList.PWUIFOREVER("dark")
SlashCmdList.PWUIFOREVER("")
expect(#errors == 0 and bare.Window.isOpen(), "the settings and the window still work")
bare.frameSet("targettarget", "scale", 2)
bare.frameSet("player", "hideName", true)
bare.frameSet("player", "size", 1.5)
bare.Window.show("frames", "focustarget")
expect(#errors == 0 and bare.EditMode.ready == nil, "a frame's settings too, with nothing to dress and no Edit Mode")
click(button("Bars"))
expect(bare.Window.state() == "bars" and button("Bars")._alpha == 1 and button("Frames")._alpha == 0.65, "plain buttons where the game has no tabs")
for g, v in pairs(kept) do _G[g] = v end

-- Settings saved before the themes (one switch for dark frames, one setting for all unit frames) keep their meaning.
print("Old settings")
logOut()
frames, timers, PWuiForeverMinimapButton = {}, {}, nil
PWuiForeverDB = { dark = false, darkness = 0.6, classHealth = false, classNames = true, minimap = false,
	frames = { party = { partyStone = true, shape = "square" }, player = { shape = "gone" }, target = { shape = "vine" } } }
local old = load()
expect(#errors == 0 and old.db.theme == "off" and old.db.brightness == 0.6, "dark frames that were off stay off, the brightness is kept")
expect(old.db.frames.target.classHealth == false and old.db.frames.party.classNames == true and old.db.frames.target.reactionHealth == true
	and old.db.frames.pet.classHealth == nil,
	"what was chosen for all unit frames is now each frame's own")
expect(old.db.dark == nil and old.db.darkness == nil and old.db.classHealth == nil and old.db.minimap == false, "the old keys are gone, the rest is untouched")
expect(old.db.frames.party.partyStone == "game" and old.db.frames.player.shape == "joined"
	and old.db.frames.party.shape == "square" and old.db.frames.target.shape == "vine", "a look that is not there (any more) is the usual one, the others stay")

-- Keep this one last: it logs in again from nothing. A new install speaks the game client's language, never Turkish on
-- an English client.
print("Language")
for client, want in pairs({ enUS = "en", deDE = "en", trTR = "tr" }) do
	logOut()
	frames, timers, locale, PWuiForeverDB, PWuiForeverMinimapButton = {}, {}, client, nil, nil
	local fresh = load()
	expect(fresh.lang == want and PWuiForeverDB.lang == nil, "a new install on a " .. client .. " client: " .. want)
end
expect(#errors == 0, "no error was printed")
print("SIM DONE")
