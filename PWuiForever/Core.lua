local ADDON, ns = ...

-- The core: the saved settings, the events and the list of modules. A module dresses one part of the game's own
-- interface (Skin.lua has the tools). It never replaces a frame of the game's: it only changes how one looks, after the
-- game drew it (hooksecurefunc / HookScript), so Edit Mode, key bindings and everything else stay the game's.
--
--   ns.module("Name", { setup = function() end,    once, at login: find the frames, install the hooks
--                       apply = function() end })  at login and after every change of a setting: dress them (again)
--   ns.db                    the saved settings (PWuiForeverDB)
--   ns.get(key)              one of them; "areas.unit" is db.areas.unit
--   ns.set(key, value)       change one and dress everything again
--   ns.setAll(name, value)   the same setting of every unit frame that has it; ns.getAll(name): are all on
--   ns.frameGet(key, name)   one unit frame's setting (db.frames[key][name]); ns.frameSet(key, name, value) changes it;
--                            key "all": setAll and getAll
--   ns.barGet(key, name)     one action bar's setting (db.bars[key][name]); ns.barSet(key, name, value) changes it; key
--                            "all": every bar at once
--   ns.setColor(r, g, b)     the colour of the "custom" theme
--   ns.on(event, fn)         an event; fn(...) gets the event's arguments
--   ns.afterCombat(fn)       now, or when the fight ends if we are in one (protected frames cannot change in a fight)

local frame = CreateFrame("Frame")
local handlers = {}
local modules = {}
local waiting = {}
ns.modules = modules

local function Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cffffd100PWui|r " .. ns.T(tostring(msg)))
end
ns.Print = Print

function ns.on(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		frame:RegisterEvent(event)
	end
	table.insert(handlers[event], fn)
end

frame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if not list then return end
	for i = 1, #list do
		local ok, err = pcall(list[i], ...)
		if not ok then Print("Error (" .. event .. "): " .. tostring(err)) end
	end
end)

local function copyDefaults(dst, src)
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then dst[k] = {} end
			copyDefaults(dst[k], v)
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
end

function ns.module(name, m)
	m.name = name
	modules[#modules + 1] = m
	return m
end

-- Runs one step of every module; a module that fails says so and the others go on.
local function each(step, only)
	for i = 1, #modules do
		local m = modules[i]
		if m[step] and not m.broken and (not only or only[m.name]) then
			local ok, err = pcall(m[step])
			if not ok then
				if step == "setup" then m.broken = true end
				Print("Error (" .. m.name .. "." .. step .. "): " .. tostring(err))
			end
		end
	end
end

-- What a setting of the frames or of the bars is for: a number dragged in Edit Mode changes many times in a second, and each time
-- only these are dressed again.
local READ_BY = {
	frames = { UnitFrames = true, HealthBar = true, Portrait = true, Party = true, CastBar = true },
	bars = { ActionBars = true },
}

-- part: "frames", "bars", or nil: everything.
function ns.apply(part)
	each("apply", READ_BY[part])
end

-- "areas.unit" -> db.areas, "unit"
local function resolve(key)
	local t, k = ns.db, key
	while true do
		local head, tail = k:match("^([^.]+)%.(.+)$")
		if not head then return t, k end
		if type(t[head]) ~= "table" then t[head] = {} end
		t, k = t[head], tail
	end
end

function ns.get(key)
	local t, k = resolve(key)
	return t[k]
end

-- The theme that is switched off is the one /pwui dark brings back, whatever switched it off.
local function leaving(theme)
	local db = ns.db
	if theme == "off" and db.theme ~= "off" then db.lastTheme = db.theme end
end

function ns.set(key, value)
	local t, k = resolve(key)
	if t[k] == value then return end
	if key == "theme" then leaving(value) end
	t[k] = value
	ns.apply()
end

function ns.getAll(name)
	for _, key in ipairs(ns.FRAMES) do
		if ns.frameHas(key, name) and not ns.db.frames[key][name] then return false end
	end
	return true
end

-- How high the portrait stands (`faceHigh`) belongs to the theme it was set for: in another one it would hang beside its bars.
-- Each keeps its own (`highs`: theme -> height); one that has none yet has its portrait in its own place.
local function heights(db)
	for _, key in ipairs(ns.FRAMES) do
		local cfg = db.frames[key]
		if cfg.shape and type(cfg.highs) ~= "table" then
			-- Before this there was one for all. It was set for a theme in the game's box: there it stays.
			cfg.highs = { before = cfg.faceHigh }
			if ns.BOXED[cfg.shape] then cfg.faceHigh = 0 end
		end
	end
end

local function theme(cfg, shape)
	local highs = cfg.highs
	highs[cfg.shape] = cfg.faceHigh
	cfg.shape = shape
	cfg.faceHigh = highs[shape] or not ns.BOXED[shape] and highs.before or 0
end

function ns.setAll(name, value)
	for _, key in ipairs(ns.FRAMES) do
		local cfg = ns.db.frames[key]
		if ns.frameHas(key, name) and cfg[name] ~= value then
			if name == "shape" then theme(cfg, value) else cfg[name] = value end
		end
	end
	ns.apply("frames")
end

function ns.frameGet(key, name)
	if key == "all" then return ns.getAll(name) end
	return ns.db.frames[key][name]
end

-- You and your target are a pair. These are one for the two always: with numbers for their places they stand on one line.
-- While `together` is on their size, their portrait's and its shape, their mana bar's, what is over it and their distance
-- from the middle are one too.
local TWIN = { player = "target", target = "player" }
local BOTH = { together = true, byNumber = true, high = true }
local AS_PAIR = { size = true, shape = true, faceSize = true, faceHigh = true, manaTall = true, between = true, away = true }

-- The numbers of a place were written here and not by hand: the settings open in Edit Mode still show the old ones.
local function shown()
	if ns.EditMode and ns.EditMode.redraw then C_Timer.After(0, ns.EditMode.redraw) end
end

function ns.frameSet(key, name, value)
	if key == "all" then
		ns.setAll(name, value)
		if ns.Window then ns.Window.refresh() end
		return
	end
	local t = ns.db.frames[key]
	if t[name] == value then return end
	if name == "shape" then theme(t, value) else t[name] = value end
	local twin = ns.db.frames[TWIN[key]]
	if twin and (BOTH[name] or AS_PAIR[name] and t.together) then
		if name == "shape" then
			theme(twin, value)
			twin.faceHigh = t.faceHigh
		else
			twin[name] = value
		end
		if name == "together" and value then
			for pair in pairs(AS_PAIR) do twin[pair] = t[pair] end
		elseif name == "byNumber" and value then
			-- The numbers begin with where the two are now; only the height of the other one changes.
			local away, high = ns.UnitFrames.here(key)
			local twinAway = ns.UnitFrames.here(TWIN[key])
			if away then t.away, t.high, twin.high = away, high, high end
			if twinAway then twin.away = twinAway end
			shown()
		end
	end
	ns.apply("frames")
	if ns.Window then ns.Window.refresh() end
end

-- One of the pair was put somewhere else in Edit Mode while numbers say where they are: the numbers go along.
function ns.framePlace(key, away, high)
	local t, twin = ns.db.frames[key], ns.db.frames[TWIN[key]]
	t.away, t.high, twin.high = away, high, high
	if t.together then twin.away = away end
	ns.apply("frames")
	if ns.Window then ns.Window.refresh() end
	shown()
end

-- "all": are all of them on; of a number the main bar's.
function ns.barGet(key, name)
	if key ~= "all" then return ns.db.bars[key][name] end
	local first = ns.db.bars[ns.BARS[1].key][name]
	if type(first) ~= "boolean" then return first end
	for _, bar in ipairs(ns.BARS) do
		if not ns.db.bars[bar.key][name] then return false end
	end
	return true
end

function ns.barSet(key, name, value)
	local changed = false
	for _, bar in ipairs(ns.BARS) do
		local t = ns.db.bars[bar.key]
		if (key == "all" or key == bar.key) and t[name] ~= value then
			t[name] = value
			changed = true
		end
	end
	if not changed then return end
	ns.apply("bars")
	if ns.Window then ns.Window.refresh() end
end

function ns.setColor(r, g, b)
	local c = ns.db.color
	c.r, c.g, c.b = r, g, b
	ns.apply()
end

-- A ready look (ns.LOOKS): all the settings it names at once. Every one of them can be changed after it.
local function same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(b) do
		if a[k] ~= v then return false end
	end
	return true
end

function ns.setLook(id)
	for _, look in ipairs(ns.LOOKS) do
		if look[1] == id then
			leaving(look.set.theme)
			for k, v in pairs(look.set) do
				if type(v) == "table" then
					ns.db[k] = {}
					copyDefaults(ns.db[k], v)
				else
					ns.db[k] = v
				end
			end
			ns.apply()
			return
		end
	end
end

-- The look the settings are now, or nil: a mix of the player's own.
function ns.getLook()
	for _, look in ipairs(ns.LOOKS) do
		local all = true
		for k, v in pairs(look.set) do all = all and same(ns.db[k], v) end
		if all then return look[1] end
	end
	return nil
end

-- The theme on or off, back to the one that was on (/pwui dark, and a quick way for a key binding).
function ns.toggleTheme()
	local db = ns.db
	if db.theme == "off" then
		ns.set("theme", db.lastTheme or "dark")
	else
		ns.set("theme", "off")
	end
end

function ns.afterCombat(fn)
	if InCombatLockdown() then
		waiting[#waiting + 1] = fn
	else
		fn()
	end
end

ns.on("PLAYER_REGEN_ENABLED", function()
	local list = waiting
	waiting = {}
	for i = 1, #list do
		local ok, err = pcall(list[i])
		if not ok then Print("Error (after combat): " .. tostring(err)) end
	end
end)

StaticPopupDialogs["PWUIFOREVER_RELOAD"] = {
	text = "%s",
	button1 = ACCEPT or "OK",
	button2 = CANCEL or "Cancel",
	OnAccept = function() ReloadUI() end,
	timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
function ns.askReload()
	StaticPopup_Show("PWUIFOREVER_RELOAD", ns.T(ns.L("Bunun için arayüz yeniden yüklenmeli. Şimdi yüklensin mi?",
		"This needs the interface to be loaded again. Reload now?")))
end

local function openWindow()
	if ns.Window then ns.Window.toggle() end
end

function PWuiForever_OnAddonCompartmentClick()
	openWindow()
end

local function help()
	local L = ns.L
	Print("PWui Forever " .. ns.VERSION)
	Print(L("/pwui: ayar penceresi", "/pwui: the settings window"))
	Print(L("/pwui dark: temayı aç / kapat", "/pwui dark: the theme on / off"))
	Print(L("/pwui minimap: minimap düğmesini göster / gizle", "/pwui minimap: show / hide the minimap button"))
	Print(L("/pwui lang tr|en: dil", "/pwui lang tr|en: language"))
	Print(L("/pwui harf: ş ğ ı harflerini olduğu gibi yaz", "/pwui harf: keep the Turkish letters ş ğ ı as they are"))
	Print(L("/pwui reset: bütün ayarları ilk haline getir", "/pwui reset: all settings back to how they started"))
end

SLASH_PWUIFOREVER1 = "/pwui"
SlashCmdList.PWUIFOREVER = function(msg)
	local db = ns.db
	if not db then return end
	local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
	if cmd == "" then
		openWindow()
	elseif cmd == "dark" then
		ns.toggleTheme()
		Print(db.theme ~= "off" and ns.L("Tema açık.", "The theme is on.") or ns.L("Tema kapalı: oyunun kendi görünümü.", "The theme is off: the game's own look."))
		if ns.Window then ns.Window.refresh() end
	elseif cmd == "minimap" then
		ns.MinimapButton.show(not db.minimap)
		if ns.Window then ns.Window.refresh() end
	elseif cmd == "lang" and (arg == "tr" or arg == "en") then
		db.lang = arg
		ns.askReload()
	elseif cmd == "harf" then
		db.realLetters = not db.realLetters
		ns.realLetters = db.realLetters
		ns.askReload()
	elseif cmd == "reset" then
		for k, v in pairs(ns.DEFAULTS) do
			if k ~= "minimap" and k ~= "minimapAngle" then
				if type(v) == "table" then
					db[k] = {}
					copyDefaults(db[k], v)
				else
					db[k] = v
				end
			end
		end
		db.lastTheme = nil
		heights(db)
		ns.apply()
		if ns.Window then ns.Window.refresh() end
		Print(ns.L("Ayarlar ilk haline döndü.", "The settings are back to how they started."))
	else
		help()
	end
end

ns.on("PLAYER_LOGIN", function()
	PWuiForeverDB = type(PWuiForeverDB) == "table" and PWuiForeverDB or {}
	local db = PWuiForeverDB
	ns.db = db
	-- Before the themes there was one switch, and one setting for all unit frames: what was chosen then stays.
	if db.dark ~= nil then
		if db.dark == false and db.theme == nil then db.theme = "off" end
		if db.darkness ~= nil and db.brightness == nil then db.brightness = db.darkness end
		db.frames = type(db.frames) == "table" and db.frames or {}
		for _, key in ipairs(ns.FRAMES) do
			db.frames[key] = type(db.frames[key]) == "table" and db.frames[key] or {}
			for _, name in ipairs({ "classHealth", "reactionHealth", "classNames" }) do
				if db.frames[key][name] == nil and db[name] ~= nil and ns.frameHas(key, name) then db.frames[key][name] = db[name] end
			end
		end
		db.dark, db.darkness, db.classHealth, db.reactionHealth, db.classNames = nil, nil, nil, nil, nil
	end
	db.barGround, db.groundAlpha = nil, nil -- one setting for all bars, before each had its own
	-- Up to 0.1.4 the metal box was what a cast bar came with, and nothing went with the skin or the frame: now that does.
	if not db.castMatch then
		for _, cfg in pairs(type(db.frames) == "table" and db.frames or {}) do
			if type(cfg) == "table" and cfg.castLook == "box" then cfg.castLook = "match" end
		end
		db.castMatch = true
	end
	copyDefaults(db, ns.DEFAULTS)
	for _, o in ipairs(ns.FRAME_OPTIONS) do -- (a choice this version does not have: what was a box before, or a look that is gone)
		if o.kind == "choice" then
			local there = {}
			for _, v in ipairs(o.values) do there[v[1]] = true end
			for key in pairs(o.on) do
				if not there[db.frames[key][o.name]] then db.frames[key][o.name] = ns.DEFAULTS.frames[key][o.name] end
			end
		end
	end
	heights(db)
	local known = false
	for _, t in ipairs(ns.THEMES) do known = known or t == db.theme end
	if not known then db.theme = ns.DEFAULTS.theme end
	if db.lang ~= "tr" and db.lang ~= "en" then db.lang = nil end
	ns.lang = db.lang or ((GetLocale and GetLocale() == "trTR") and "tr" or "en")
	ns.realLetters = db.realLetters and true or false

	each("setup")
	each("apply")

	ns.MinimapButton.build({ name = "PWuiForeverMinimapButton", title = "PWui Forever", icon = ns.LOGO, db = db,
		angle = ns.DEFAULTS.minimapAngle, slash = "/pwui minimap", open = openWindow,
		changed = function() if ns.Window then ns.Window.refresh() end end })
end)

-- Frames that the game builds late or again (a party that forms, the first target) are dressed when they come.
ns.on("PLAYER_ENTERING_WORLD", function()
	if ns.db then ns.apply() end
end)

-- A blocked action in the player's screenshot should name us when it is ours.
ns.on("ADDON_ACTION_BLOCKED", function(addon, what)
	if addon == ADDON then Print("Blocked: " .. tostring(what)) end
end)
