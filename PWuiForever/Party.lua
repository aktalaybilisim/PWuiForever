local ADDON, ns = ...

-- Your party in the shape of your own frame: the same art of the game's, the name in a tall health bar, debuffs beside it.
-- The game's own party frames are half as big, cut every longer name, and are laid anew at each change of the group, in a
-- fight too, so they cannot be made into this: these are four buttons of ours (settings: the `party` ones of
-- ns.FRAME_OPTIONS, in db.frames.party). Switched off, or with the raid-style party frames of Edit Mode, the game's are
-- back, in the theme (UnitFrames.lua).
--
-- The place stays Edit Mode's: ours hang from the game's party frame, which is still there but out of sight. Which of the
-- four are seen is the game's to say too (RegisterUnitWatch), also in a fight, where an addon can show and hide none.
--
-- In a fight the game may hide numbers, names and more from addons ("secret" values). They are only handed on here, to the
-- bars and texts that can show them; whatever has to be compared is asked with ns.secret first.
local Skin = ns.Skin
local path = Skin.path

local ART = "UI-HUD-UnitFrame-Player-PortraitOn"
local SCALE = 0.85          -- a member at 100%, next to your own frame at 100%
local WIDE, HIGH = 198, 71  -- the picture of the frame
local LEFT, TOP = 17, 14.5  -- where it is in the game's frame: all places below are in that one's units, like HealthBar.lua's
local ICONS = 4             -- debuffs

local AROUND = 7            -- how far the stone reaches past the frames

local box                   -- what holds the four; box.ground: the stone behind them
local members = {}          -- 1..4: { button, view, unit, and its pieces }
local editing = false       -- Edit Mode is open
local sample = false        -- its example is on: members who are not there are you
local hidden = false        -- the game's own are out of sight
local waiting = false

local function config() return ns.db.frames.party end

-- A value the game may hide: nil if it does (a hidden one cannot even be compared with nil).
local function known(v)
	if ns.secret(v) then return nil end
	return v
end

-- ---------------------------------------------------------------------------------------------
-- One member

local function at(region, view, x, y, w, h)
	region:SetPoint("TOPLEFT", view, "TOPLEFT", x - LEFT, TOP - y)
	if w then region:SetSize(w, h) end
	return region
end

local function picture(view, layer, sub, atlas, ...)
	local t = view:CreateTexture(nil, layer, nil, sub)
	if atlas then t:SetAtlas(atlas) end
	return at(t, view, ...)
end

local function bar(view, x, y, w, h, mask, mx, my, mw, mh)
	local b = CreateFrame("StatusBar", nil, view)
	at(b, view, x, y, w, h)
	b:SetFrameLevel(view:GetFrameLevel() + 1)
	b.fill = b:CreateTexture(nil, "BACKGROUND")
	b:SetStatusBarTexture(b.fill)
	b.mask = b:CreateMaskTexture()
	-- (outside its picture a mask hides everything, as the game's own are made: a heal past the end of the bar is cut off)
	b.mask:SetAtlas(mask, false, nil, nil, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	at(b.mask, view, mx, my, mw, mh)
	b.fill:AddMaskTexture(b.mask)
	return b
end

local function debuff(m, i)
	local f = CreateFrame("Frame", nil, m.view)
	f:SetSize(24, 24)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetAllPoints()
	f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.cooldown = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
	f.cooldown:SetAllPoints()
	f.cooldown:SetReverse(true)
	f.cooldown:SetHideCountdownNumbers(true)
	f.cooldown:EnableMouse(false)
	local over = CreateFrame("Frame", nil, f) -- above the dark of the cooldown
	over:SetAllPoints()
	over:SetFrameLevel(f.cooldown:GetFrameLevel() + 1)
	f.edge = over:CreateTexture(nil, "OVERLAY")
	f.edge:SetPoint("CENTER")
	f.edge:SetSize(29, 29)
	f.count = over:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	f.count:SetPoint("BOTTOMRIGHT", 3, -2)
	f:EnableMouse(true)
	if f.SetMouseClickEnabled then f:SetMouseClickEnabled(false) end
	f:SetScript("OnEnter", function(self)
		if not self.aura or GameTooltip:IsForbidden() then return end
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
		if GameTooltip.SetUnitDebuffByAuraInstanceID then
			pcall(GameTooltip.SetUnitDebuffByAuraInstanceID, GameTooltip, m.unit, self.aura)
		end
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f:Hide()
	m.debuffs[i] = f
end

local function tooltip(button)
	if GameTooltip:IsForbidden() then return end
	if type(GameTooltip_SetDefaultAnchor) == "function" then
		GameTooltip_SetDefaultAnchor(GameTooltip, button)
	else
		GameTooltip:SetOwner(button, "ANCHOR_BOTTOMRIGHT")
	end
	GameTooltip:SetUnit(button:GetAttribute("unit"))
	GameTooltip:Show()
end

local function build(i)
	local button = CreateFrame("Button", "PWuiForeverParty" .. i, box, "SecureUnitButtonTemplate")
	button:SetSize(WIDE, HIGH)
	button:SetAttribute("*type1", "target")
	button:SetAttribute("*type2", "togglemenu")
	button:SetAttribute("unit", "party" .. i)
	button:RegisterForClicks("AnyUp")
	button:HookScript("OnEnter", tooltip)
	button:HookScript("OnLeave", function() GameTooltip:Hide() end)
	-- Addons that cast by a click on a frame find it here.
	ClickCastFrames = ClickCastFrames or {}
	ClickCastFrames[button] = true

	-- All that is seen is in here: this frame is not protected, so it can fade in a fight.
	local view = CreateFrame("Frame", nil, button)
	view:SetAllPoints()
	local m = { button = button, view = view, own = "party" .. i, debuffs = {} }

	m.face = picture(view, "BACKGROUND", 1, nil, 24, 19, 60, 60)
	-- (your own portrait has a square corner at the bottom right, for the ornament that lies there: these have none)
	local round = view:CreateMaskTexture()
	round:SetAtlas("CircleMask")
	at(round, view, 24, 19, 60, 60)
	m.face:AddMaskTexture(round)
	Skin.dark(picture(view, "BACKGROUND", 2, ART, LEFT, TOP, WIDE, HIGH), "unit", true)
	m.ground = ns.HealthBar.empty(picture(view, "BACKGROUND", 3, "UI-CastingBar-Background", 89, 28.5, 119, 31))
	m.under = ns.HealthBar.empty(picture(view, "BACKGROUND", 3, "UI-CastingBar-Background", 89, 61, 119, 10))
	m.red = ns.HealthBar.red(picture(view, "BACKGROUND", 4, nil, 89, 28.5, 119, 31))
	m.foot = ns.HealthBar.foot(view, "player", LEFT, TOP)
	for _, tex in ipairs(m.foot.list) do Skin.dark(tex, "unit", true) end

	m.health = bar(view, 87, 20.15, 124, 47.7, ART .. "-Bar-Health-Mask", 85, 5.84, 128, 76.3) -- (rooms() gives them their size)
	m.health.fill:SetAtlas(ART .. "-Bar-Health")
	m.power = bar(view, 87, 61, 124, 10, ART .. "-Bar-Mana-Mask", 85, 58, 128, 16)
	-- What healers are casting on them right now, from the end of the health on; the shape of the bar cuts it off.
	m.heal = CreateFrame("StatusBar", nil, m.health)
	m.heal:SetFrameLevel(m.health:GetFrameLevel())
	m.heal:SetPoint("TOPLEFT", m.health.fill, "TOPRIGHT")
	m.heal:SetSize(124, 47.7)
	m.heal.fill = m.heal:CreateTexture(nil, "BACKGROUND")
	m.heal:SetStatusBarTexture(m.heal.fill)
	m.heal.fill:SetAtlas(ART .. "-Bar-Health")
	m.heal.fill:AddMaskTexture(m.health.mask)
	m.heal:SetAlpha(0.4)

	local over = CreateFrame("Frame", nil, view)
	over:SetAllPoints()
	over:SetFrameLevel(m.health:GetFrameLevel() + 2)
	m.name = over:CreateFontString(nil, "OVERLAY", "GameFontHighlightOutline")
	m.name:SetPoint("CENTER", view, "TOPLEFT", 149 - LEFT, TOP - 37)
	m.name:SetSize(114, 14)
	m.name:SetWordWrap(false)
	local function number(point, x)
		local t = over:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		t:SetPoint(point, view, "TOPLEFT", x - LEFT, TOP - 52)
		return t
	end
	m.percent, m.value, m.state = number("LEFT", 92), number("RIGHT", 206), number("CENTER", 149)

	m.threat = ns.UnitFrames.glow(view, true, LEFT, TOP) or picture(view, "OVERLAY", 0, ART .. "-InCombat", LEFT, TOP, WIDE, HIGH)
	m.leader = picture(over, "OVERLAY", 1, "UI-HUD-UnitFrame-Player-Group-LeaderIcon", 84, 10, 16, 16)
	m.role = picture(over, "OVERLAY", 1, nil, 194, 29, 13, 13)
	m.mark = picture(over, "OVERLAY", 1, nil, 43, 8, 22, 22)
	m.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	m.sign = picture(over, "OVERLAY", 2, nil, 38, 33, 32, 32)
	for _, name in ipairs({ "threat", "leader", "role", "mark", "sign" }) do m[name]:Hide() end
	for n = 1, ICONS do debuff(m, n) end
	return m
end

-- How tall the two bars are and what is between them: as on your own frame (HealthBar.lua), with settings of their own.
local function rooms(m)
	local last, from, foot, down = ns.HealthBar.rooms("party")
	local top, tall = ns.HealthBar.room(28.5, last)
	local high, metal = foot - from, config().between == "metal"
	at(m.ground, m.view, 89, 28.5, 119, last - 28.5)
	at(m.red, m.view, 89, 28.5, 119, last - 28.5)
	ns.HealthBar.light(m.health, true, last - 24.5)
	at(m.under, m.view, 89, metal and from or last, 119, foot - (metal and from or last))
	m.under:SetShown(down > 0 or not metal)
	m.foot.lay(ART, down)
	if m.threat.Lower then m.threat:Lower(down) end
	at(m.health, m.view, 87, top, 124, tall)
	at(m.health.mask, m.view, 85, top - tall * 0.3, 128, tall * 1.6)
	m.heal:SetSize(124, tall)
	at(m.power, m.view, 87, from, 124, high)
	at(m.power.mask, m.view, 85, from - high * 0.3, 128, high * 1.6)
end

-- ---------------------------------------------------------------------------------------------
-- What it shows

local percentage -- 0..1 -> 0..100: the game counts it, we may not

local function scale100()
	if percentage == nil then
		percentage = false
		if C_CurveUtil and C_CurveUtil.CreateCurve then
			percentage = C_CurveUtil.CreateCurve()
			percentage:AddPoint(0, 0)
			percentage:AddPoint(1, 100)
		end
	end
	return percentage
end

-- As the game's own frames show them: in percent, as a number, both or none ("Status Text" in the game's options).
local function numbers(m, on)
	local how = on and GetCVar("statusText") ~= "0" and GetCVar("statusTextDisplay") or "NONE"
	local percent, value = how == "PERCENT" or how == "BOTH", how == "NUMERIC" or how == "BOTH"
	if percent and scale100() then
		m.percent:SetFormattedText("%.0f%%", UnitHealthPercent(m.unit, true, scale100()))
	else
		m.percent:SetText("")
	end
	if value then m.value:SetText(AbbreviateNumbers(UnitHealth(m.unit))) else m.value:SetText("") end
end

local function condition(unit)
	if not UnitIsConnected(unit) then return PLAYER_OFFLINE or "Offline" end
	if UnitIsDeadOrGhost(unit) then return UnitIsGhost(unit) and ns.L("Hayalet", "Ghost") or DEAD or "Dead" end
	return nil
end

local DRAW = {} -- each paints one thing; events say which

function DRAW.health(m)
	local unit = m.unit
	local gone = condition(unit)
	local online = UnitIsConnected(unit)
	m.health:SetMinMaxValues(0, UnitHealthMax(unit))
	if online then
		m.health:SetValue(UnitHealth(unit))
	else
		m.health:SetValue(UnitHealthMax(unit)) -- a full bar without colour, as the game shows them
	end
	ns.HealthBar.warn(m.red, unit, config().lowHealth and not gone)
	m.state:SetText(gone or "")
	numbers(m, not gone)
	local coming
	if not gone then coming = UnitGetIncomingHeals(unit) end
	if ns.secret(coming) or coming then
		m.heal:SetMinMaxValues(0, UnitHealthMax(unit))
		m.heal:SetValue(coming)
		m.heal:Show()
	else
		m.heal:Hide()
	end
end

function DRAW.colour(m)
	local r, g, b
	local online = UnitIsConnected(m.unit)
	if online and config().classHealth then
		local ok, cr, cg, cb = pcall(Skin.classColor, m.unit)
		if ok then r, g, b = cr, cg, cb end
	end
	ns.HealthBar.bright(m.health, r ~= nil)
	ns.HealthBar.bright(m.heal, r ~= nil, m.health)
	for _, fill in ipairs({ m.health, m.heal }) do
		fill:SetStatusBarDesaturated((r or not online) and true or false)
		fill:SetStatusBarColor(r or 1, g or 1, b or 1)
	end
	m.face:SetDesaturated(not online)
end

function DRAW.power(m)
	local kind, token = UnitPowerType(m.unit)
	if m.kind ~= token then
		m.kind = token
		-- "MANA" -> the picture of a mana bar. A kind the game has none for: that one without its blue, in the kind's colour.
		local own = ART .. "-Bar-" .. tostring(token):lower()
		if not Skin.atlas(own) then own = nil end
		local c = not own and PowerBarColor and PowerBarColor[token]
		m.power.fill:SetAtlas(own or (ART .. "-Bar-Mana"))
		m.power:SetStatusBarDesaturated(c and true or false)
		m.power:SetStatusBarColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
	end
	m.power:SetMinMaxValues(0, UnitPowerMax(m.unit, kind))
	m.power:SetValue(UnitPower(m.unit, kind))
end

function DRAW.name(m)
	local cfg = config()
	m.name:SetText((UnitName(m.unit)))
	local r, g, b
	if cfg.classNames and not cfg.classHealth then -- (on a bar in the same colour it could not be read)
		local ok, cr, cg, cb = pcall(Skin.classColor, m.unit)
		if ok then r, g, b = cr, cg, cb end
	end
	m.name:SetTextColor(r or 1, g or 1, b or 1)
	m.name:SetShown(not cfg.hideName)
end

function DRAW.face(m)
	local atlas
	if config().classPortrait then
		local ok, found = pcall(ns.UnitFrames.classAtlas, m.unit)
		atlas = ok and found
	end
	if atlas then
		m.face:SetAtlas(atlas)
	else
		m.face:SetTexCoord(0, 1, 0, 1)
		SetPortraitTexture(m.face, m.unit, true)
	end
end

local ROLES = { "Tank", "Healer", "Damage" }
local TINY = { Tank = "roleicon-tiny-tank", Healer = "roleicon-tiny-healer", Damage = "roleicon-tiny-dps" }

function DRAW.rank(m)
	m.leader:SetShown(known(UnitIsGroupLeader(m.unit)) == true)
	local role, atlas = known(UnitGroupRolesAssignedEnum(m.unit)), nil
	if role then
		for _, name in ipairs(ROLES) do
			if role == Enum.LFGRole[name] then atlas = TINY[name] end
		end
	end
	if atlas then m.role:SetAtlas(atlas) end
	m.role:SetShown(atlas ~= nil)
	local mark = known(GetRaidTargetIndex(m.unit))
	if mark then
		SetRaidTargetIconTexture(m.mark, mark)
		m.mark:Show()
	else
		m.mark:Hide()
	end
end

function DRAW.threat(m)
	local level = known(UnitThreatSituation(m.unit)) or 0
	if level > 0 then m.threat:SetVertexColor(GetThreatStatusColor(level)) end
	m.threat:SetShown(level > 0)
end

local draw -- (below: one of these, on a member who is there)

-- One sign over the portrait: what matters most right now.
local READY = { ready = "UI-LFG-ReadyMark-Raid", notready = "UI-LFG-DeclineMark-Raid", waiting = "UI-LFG-PendingMark-Raid" }

local function sign(m)
	local unit = m.unit
	local ready = known(GetReadyCheckStatus(unit))
	m.answer = ready and READY[ready] or nil
	if m.answer or m.kept then return m.answer or m.kept end
	if C_IncomingSummon and known(C_IncomingSummon.HasIncomingSummon(unit)) then
		local status, kinds = known(C_IncomingSummon.IncomingSummonStatus(unit)), Enum.SummonStatus
		if status == kinds.Pending then return "Raid-Icon-SummonPending" end
		if status == kinds.Accepted then return "Raid-Icon-SummonAccepted" end
		if status == kinds.Declined then return "Raid-Icon-SummonDeclined" end
	end
	if UnitInOtherParty and UnitInOtherParty(unit) then return "groupfinder-eye-single" end
	if UnitIsConnected(unit) and UnitPhaseReason and known(UnitPhaseReason(unit)) then return "RaidFrame-Icon-Phasing" end
	return nil
end

function DRAW.sign(m)
	local atlas = sign(m)
	if atlas then m.sign:SetAtlas(atlas) end
	m.sign:SetShown(atlas ~= nil)
end

-- A ready check is over: the game forgets the answers at once, but its own frames leave them to be read for a while. Who
-- has not answered by then was not ready.
local function keep(m)
	local kept = m.answer == READY.waiting and READY.notready or m.answer
	m.kept = kept
	if not kept then return end
	C_Timer.After(DEFAULT_READY_CHECK_STAY_TIME or 10, function()
		m.kept = nil
		draw(m, "sign")
	end)
end

-- Too far away to be healed: half gone. The game tells it only as values to hand on: are they near, and could it tell at all.
function DRAW.range(m)
	if sample or not UnitIsConnected(m.unit) then
		m.view:SetAlpha(1)
		return
	end
	local near, checked = UnitInRange(m.unit)
	if m.view.SetAlphaFromBoolean and C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean then
		m.view:SetAlphaFromBoolean(near, 1, C_CurveUtil.EvaluateColorValueFromBoolean(checked, 0.45, 1))
	elseif not (ns.secret(near) or ns.secret(checked)) then
		m.view:SetAlpha(checked and not near and 0.45 or 1)
	end
end

local BORDER = "ui-debuff-border-%s-icon"
local PLAIN = "ui-debuff-border-default-noicon"

function DRAW.debuffs(m)
	local ids
	if config().partyDebuffs and not sample then
		-- (where the game hides them altogether this is an error: none then)
		local ok, found = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, m.unit, "HARMFUL", ICONS)
		ids = ok and found
	end
	for i = 1, ICONS do
		local f, id = m.debuffs[i], ids and ids[i]
		local aura = id and C_UnitAuras.GetAuraDataByAuraInstanceID(m.unit, id)
		f.aura = aura and id or nil
		if aura then
			f.icon:SetTexture(aura.icon)
			local border = BORDER:format((known(aura.dispelName) or "none"):lower())
			f.edge:SetAtlas(Skin.atlas(border) and border or PLAIN)
			f.count:SetText(C_UnitAuras.GetAuraApplicationDisplayCount(m.unit, id, 2, 99))
			f.cooldown:SetCooldownFromDurationObject(C_UnitAuras.GetAuraDuration(m.unit, id))
		end
		f:SetShown(aura ~= nil and aura ~= false)
	end
end

local complained
function draw(m, what)
	if not m.unit or not m.button:IsShown() or not UnitExists(m.unit) then return end
	local ok, err = pcall(DRAW[what], m)
	if not ok and not complained then
		complained = true
		ns.Print("Error (Party." .. what .. "): " .. tostring(err))
	end
end

local ALL = { "health", "colour", "power", "name", "face", "rank", "threat", "sign", "range", "debuffs" }
local function drawAll(m)
	for i = 1, #ALL do draw(m, ALL[i]) end
end

-- What of a member changes with an event about it, and with one about the group.
local ABOUT = {
	UNIT_HEALTH = { "health" }, UNIT_MAXHEALTH = { "health" }, UNIT_HEAL_PREDICTION = { "health" },
	UNIT_POWER_UPDATE = { "power" }, UNIT_MAXPOWER = { "power" }, UNIT_DISPLAYPOWER = { "power" },
	UNIT_NAME_UPDATE = { "name", "colour", "face" }, UNIT_PORTRAIT_UPDATE = { "face" }, UNIT_MODEL_CHANGED = { "face" },
	UNIT_CONNECTION = ALL, UNIT_FLAGS = { "health", "sign" }, UNIT_PHASE = { "sign", "range" }, UNIT_AURA = { "debuffs" },
	UNIT_THREAT_SITUATION_UPDATE = { "threat" }, UNIT_IN_RANGE_UPDATE = { "range" }, UNIT_OTHER_PARTY_CHANGED = { "sign" },
}
local GROUP = {
	GROUP_ROSTER_UPDATE = ALL, PLAYER_ENTERING_WORLD = ALL, PARTY_LEADER_CHANGED = { "rank" }, PLAYER_ROLES_ASSIGNED = { "rank" },
	RAID_TARGET_UPDATE = { "rank" }, INCOMING_SUMMON_CHANGED = { "sign" }, READY_CHECK = { "sign" }, READY_CHECK_CONFIRM = { "sign" },
	READY_CHECK_FINISHED = { "sign" }, PORTRAITS_UPDATED = { "face" }, PARTY_MEMBER_ENABLE = ALL, PARTY_MEMBER_DISABLE = ALL,
}

-- Listens for one unit: the member's own, or you as an example of them.
local function listen(m, unit)
	m.unit, m.kind, m.kept = unit, nil, nil
	m.view:UnregisterAllEvents()
	if not unit then return end
	-- (an event a client does not know is an error there: the others still count)
	for event in pairs(ABOUT) do pcall(m.view.RegisterUnitEvent, m.view, event, unit) end
	for event in pairs(GROUP) do pcall(m.view.RegisterEvent, m.view, event) end
end

-- ---------------------------------------------------------------------------------------------
-- The four together

-- Ours are on unless the player wants the game's: by our own setting, or by its raid-style party frames.
local function wanted()
	if not config().own or type(PartyFrame) ~= "table" then return false end
	local ok, raid = pcall(function() return EditModeManagerFrame:UseRaidStylePartyFrames() end)
	return not (ok and raid)
end

local function forced()
	if not editing then return false end
	local ok, on = pcall(function() return EditModeManagerFrame:ArePartyFramesForcedShown() end)
	return ok and on and true or false
end

-- The game's own four: seen or not. They stay where they are, so Edit Mode's box does; only the mouse goes through them.
-- Their bars take it on their own and lie over ours: one left out would give a click to another member than the one seen.
local mouse = setmetatable({}, { __mode = "k" })  -- a frame of the game's -> what it took: { clicks, movement }
local stood = setmetatable({}, { __mode = "k" })  -- the row of a member's debuffs -> where the game has it

local function touch(part, show)
	if type(part) ~= "table" or type(part.SetMouseClickEnabled) ~= "function" then return end
	local was = mouse[part]
	if not show then
		mouse[part] = was or { part:IsMouseClickEnabled(), part:IsMouseMotionEnabled() }
		part:SetMouseClickEnabled(false)
		part:SetMouseMotionEnabled(false)
	elseif was then
		mouse[part] = nil
		part:SetMouseClickEnabled(was[1])
		part:SetMouseMotionEnabled(was[2])
	end
end

-- The debuffs in it are made as they come, each with a mouse of its own. The row is moved off the screen, not hidden: shown
-- again by us it would lay itself out in our name, and from then on the game could not read what it keeps secret there.
local function away(row, show)
	if type(row) ~= "table" or type(row.SetPoint) ~= "function" then return end
	if not show then
		stood[row] = stood[row] or { row:GetPoint(1) }
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", UIParent, "BOTTOMRIGHT", 2000, -2000)
	elseif stood[row] then
		row:ClearAllPoints()
		row:SetPoint(unpack(stood[row], 1, 5))
		stood[row] = nil
	end
end

local function theirs(show)
	if show and not hidden then return end
	hidden = not show
	PartyFrame:SetAlpha(show and 1 or 0)
	for i = 1, 4 do
		local f = path(PartyFrame, "MemberFrame" .. i)
		local pet, absent = path(f, "PetFrame"), path(f, "NotPresentIcon")
		touch(f, show)
		touch(path(f, "HealthBarContainer", "HealthBar"), show)
		touch(path(f, "ManaBar"), show)
		touch(pet, show)
		touch(path(pet, "HealthBar"), show)
		touch(absent, show)
		if absent then absent:SetIgnoreParentAlpha(show) end -- (summoned, in another phase: it is seen whatever its frame is)
		away(path(f, "AuraFrameContainer"), show)
		away(path(pet, "AuraFrameContainer"), show)
	end
end

local function place()
	local cfg = config()
	box:ClearAllPoints()
	box:SetScale((PartyFrame:GetScale() or 1) * SCALE * cfg.partySize)
	box:SetPoint("TOPLEFT", PartyFrame, "TOPLEFT")
	box:SetSize(WIDE, HIGH * 4 + cfg.partyGap * 3)
	-- The debuffs are on the side where there is more room.
	local x, middle = PartyFrame:GetCenter(), UIParent:GetCenter()
	local right = not (x and middle) or x * (PartyFrame:GetEffectiveScale() / UIParent:GetEffectiveScale()) <= middle
	for i, m in ipairs(members) do
		rooms(m)
		m.button:ClearAllPoints()
		m.button:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -(i - 1) * (HIGH + cfg.partyGap))
		for n, f in ipairs(m.debuffs) do
			f:ClearAllPoints()
			if right then
				f:SetPoint("LEFT", m.view, "RIGHT", 6 + (n - 1) * 30, 5)
			else
				f:SetPoint("RIGHT", m.view, "LEFT", -6 - (n - 1) * 30, 5)
			end
		end
	end
end

-- The stone of the game's windows behind the members who are there, as behind an action bar, where the player has ticked
-- "Show Background" for the party in Edit Mode. (The game's own is as wide as its own small frames.) It is not protected,
-- so it grows and shrinks with the party in a fight too, when the game alone shows and hides the members.
local function stone()
	if not box then return end
	local ground, last = box.ground, nil
	for _, m in ipairs(members) do
		if m.button:IsShown() then last = m.button end
	end
	local ok, on = pcall(function() return EditModeManagerFrame:ShouldShowPartyFrameBackground() end)
	on = ok and on and last and true or false
	ground:SetShown(on)
	if not on then return end
	local _, _, _, down = ns.HealthBar.rooms("party") -- (a taller mana bar reaches below the frame)
	ground:SetAlpha(config().partyStoneAlpha)
	ground:ClearAllPoints()
	ground:SetPoint("TOPLEFT", box, "TOPLEFT", -AROUND, AROUND)
	ground:SetPoint("BOTTOMRIGHT", last, "BOTTOMRIGHT", AROUND, -AROUND - down)
end

-- Outside a fight only: all of this is protected.
local function arrange()
	local on = wanted()
	if not on then
		theirs(true)
		if box then
			UnregisterStateDriver(box, "visibility")
			box:Hide()
			for _, m in ipairs(members) do
				UnregisterUnitWatch(m.button)
				listen(m, nil)
			end
		end
		sample = false
		return
	end
	if not box then
		box = CreateFrame("Frame", "PWuiForeverParty", UIParent, "SecureHandlerBaseTemplate")
		box:SetFrameStrata("LOW")
		box.ground = CreateFrame("Frame", nil, box)
		box.ground:SetFrameStrata("BACKGROUND")
		Skin.ground(box.ground, "unit")
		for i = 1, 4 do
			members[i] = build(i)
			members[i].button:HookScript("OnShow", function()
				drawAll(members[i])
				stone()
			end)
			members[i].button:HookScript("OnHide", stone)
			members[i].view:SetScript("OnEvent", function(_, event)
				if event == "READY_CHECK_FINISHED" then keep(members[i]) end
				local list = ABOUT[event] or GROUP[event]
				for n = 1, #list do draw(members[i], list[n]) end
			end)
		end
	end
	theirs(false)
	place()
	sample = forced()
	if sample then
		UnregisterStateDriver(box, "visibility")
		box:Show()
	else
		RegisterStateDriver(box, "visibility", "[group:raid] hide; [group:party] show; hide")
	end
	for _, m in ipairs(members) do
		local unit = sample and not UnitExists(m.own) and "player" or m.own
		m.button:SetAttribute("unit", unit)
		if sample then
			UnregisterUnitWatch(m.button)
			m.button:Show()
		else
			RegisterUnitWatch(m.button)
		end
		if m.unit ~= unit then listen(m, unit) end
		drawAll(m)
	end
	stone()
end

local Party = { members = members }

function Party.apply()
	if waiting or not ns.db then return end
	waiting = true
	ns.afterCombat(function()
		waiting = false
		arrange()
	end)
end

function Party.setup()
	if type(PartyFrame) ~= "table" or not Skin.atlas(ART) then
		Party.apply = nil
		return
	end
	local again = Party.apply
	-- The group, the style of its frames, Edit Mode's example of them: the game asks for its frames anew at each.
	if type(UpdateRaidAndPartyFrames) == "function" then hooksecurefunc("UpdateRaidAndPartyFrames", again) end
	for _, name in ipairs({ "UpdateSystemSettingFrameSize", "OnSystemPositionChange", "ApplySystemAnchor" }) do
		if type(PartyFrame[name]) == "function" then hooksecurefunc(PartyFrame, name, again) end
	end
	if type(PartyFrame.UpdatePartyMemberBackground) == "function" then hooksecurefunc(PartyFrame, "UpdatePartyMemberBackground", stone) end
	local lem = ns.LibEditMode
	if lem and lem.RegisterCallback then
		lem:RegisterCallback("enter", function()
			editing = true
			again()
		end)
		lem:RegisterCallback("exit", function()
			editing = false
			again()
		end)
	end
	-- A fight starts with Edit Mode open: the last moment to put the real members back into their buttons.
	ns.on("PLAYER_REGEN_DISABLED", function()
		if not sample then return end
		local was = editing
		editing = false
		arrange()
		editing = was
	end)
	ns.on("PLAYER_REGEN_ENABLED", function()
		if editing then again() end
	end)
	ns.on("CVAR_UPDATE", function(name)
		if name ~= "statusTextDisplay" and name ~= "statusText" then return end
		for _, m in ipairs(members) do draw(m, "health") end
	end)
end

ns.Party = ns.module("Party", Party)
