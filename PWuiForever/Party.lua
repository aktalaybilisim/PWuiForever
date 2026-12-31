local ADDON, ns = ...

-- Your party in the shape of your own frame: the same art of the game's, the name in a tall health bar, debuffs beside it.
-- The game's own party frames are half as big, cut every longer name, and are laid anew at each change of the group, in a
-- fight too, so they cannot be made into this: these are four buttons of ours (settings: the `party` ones of
-- ns.FRAME_OPTIONS, in db.frames.party; the portrait in one of its themes: Portrait.lua). Switched off, or with the raid-style
-- party frames of Edit Mode, the game's are back, in the theme (UnitFrames.lua).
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

local EDGE = 3              -- and a frame past what is seen of it, as the game's picture does

local box                   -- what holds the four; box.ground: what is behind them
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
	-- As big as the game's picture, wherever that begins in the button: see whole().
	local view = CreateFrame("Frame", nil, button)
	view:SetSize(WIDE, HIGH)
	Skin.whole(view, true) -- (far away it fades: DRAW.range)
	local m = { button = button, view = view, own = "party" .. i, debuffs = {} }

	m.face = picture(view, "BACKGROUND", 1, nil, 24, 19, 60, 60)
	-- (your own portrait has a square corner at the bottom right, for the ornament that lies there: these have none)
	local round = view:CreateMaskTexture()
	round:SetAtlas("CircleMask")
	at(round, view, 24, 19, 60, 60)
	m.face:AddMaskTexture(round)
	local function metal(tex) ns.UnitFrames.plate(tex, "party", true) end
	m.art = picture(view, "BACKGROUND", 2, ART, LEFT, TOP, WIDE, HIGH)
	metal(m.art)
	m.ground = ns.HealthBar.empty(picture(view, "BACKGROUND", 3, "UI-CastingBar-Background", 89, 28.5, 119, 31))
	m.under = ns.HealthBar.empty(picture(view, "BACKGROUND", 3, "UI-CastingBar-Background", 89, 61, 119, 10))
	m.red = ns.HealthBar.red(picture(view, "BACKGROUND", 4, nil, 89, 28.5, 119, 31))
	m.foot = ns.HealthBar.foot(view, "player", LEFT, TOP)
	for _, tex in ipairs(m.foot.list) do metal(tex) end

	m.health = bar(view, 87, 20.15, 124, 47.7, ns.HealthBar.SHAPE, 88, 27.5, 122, 33) -- (rooms() gives them their size)
	m.health.fill:SetAtlas(ART .. "-Bar-Health")
	m.power = bar(view, 87, 61, 124, 10, ns.HealthBar.SHAPE, 88, 60, 122, 11)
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
	m.over = over
	m.rim = ns.HealthBar.rim(over, metal, LEFT, TOP)
	m.shade = ns.HealthBar.shade(over, LEFT, TOP)
	-- the box of the themes that have one of their own, and what cuts its corners or its end
	local HB = ns.HealthBar
	m.put = HB.putter(view, LEFT, TOP)
	m.case = HB.box(view, over, m.put, metal)
	m.edges = { HB.edge(view, "health", m.put, { m.ground, m.red }), HB.edge(view, "mana", m.put, { m.under }),
		HB.edge(m.health, "health", m.put, { m.health.fill, m.heal.fill }), HB.edge(m.power, "mana", m.put, { m.power.fill }) }
	m.name = over:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	m.name:SetPoint("CENTER", view, "TOPLEFT", 149 - LEFT, TOP - 37)
	m.name:SetSize(114, 14)
	m.name:SetWordWrap(false)
	local function number(point, x)
		local t = over:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		t:SetPoint(point, view, "TOPLEFT", x - LEFT, TOP - 52)
		return t
	end
	m.percent, m.value, m.state = number("LEFT", 92), number("RIGHT", 206), number("CENTER", 149)
	m.level = over:CreateFontString(nil, "OVERLAY", "GameFontHighlightOutline") -- (in a portrait that has a place for it)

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
	local laid = ns.HealthBar.measure(config())
	local function put(region, where) at(region, m.view, unpack(where, 1, 4)) end
	put(m.ground, laid.ground)
	put(m.red, laid.ground)
	put(m.under, laid.under)
	ns.HealthBar.light(m.health, true, laid.ground[4] + 4)
	m.shade.lay(laid)
	local shape, tail = ns.HealthBar.trail(m.health, m.view, config().trail)
	if shape then
		put(shape, laid.ground)
		m.tail = m.tail or ns.HealthBar.edge(tail, "health", m.put, { tail.tex })
		m.tail(laid)
	end
	m.foot.lay(ART, laid.look and 0 or laid.down)
	local bare = laid.look and not laid.box.hollow -- the box has a ground of its own
	m.ground:SetShown(not bare)
	m.under:SetShown(not bare)
	m.case.lay(laid)
	if laid.look then ns.HealthBar.bare(m.health, laid, m.put) end -- (before the edges: three masks on one picture are too many)
	for _, edge in ipairs(m.edges) do edge(laid) end
	if not laid.look then ns.HealthBar.bare(m.health, laid, m.put) end
	ns.HealthBar.bare(m.heal, laid, m.put, nil, m.health)
	if m.threat.Lower then m.threat:Lower(laid.down) end
	put(m.health, laid.health)
	put(m.health.mask, laid.healthCut)
	m.heal:SetSize(laid.health[3], laid.health[4])
	put(m.power, laid.mana)
	put(m.power.mask, laid.manaCut)
	return laid
end

-- The name in the middle of what the portrait and the icon of the role leave of the bar. m.line: how high, from where to where.
local function title(m)
	local y, from, to = unpack(m.line, 1, 3)
	if m.role:IsShown() then to = to - 13 end
	m.name:SetWidth(to - from)
	m.name:SetPoint("CENTER", m.view, "TOPLEFT", (from + to) / 2 - LEFT, TOP - y)
end

-- The portrait: one with the bars, in the theme picked for the party, or the game's. What is over it and beside it goes along.
-- Gives where the whole frame begins, at the left and at the top, where it ends below, how much further down a taller mana bar
-- goes, and where it ends at the right.
-- laid: where its bars are (rooms).
local function whole(m, laid)
	local cfg, P = config(), ns.Portrait
	local down = laid.down
	local name = P and P.shape(cfg.shape)
	if laid.look then name = laid.look end
	local now = name and P.measure("player", name, cfg.faceSize, cfg.faceHigh, down) or nil
	m.now = now
	m.face:SetShown(not now)
	m.art:SetShown(not now)
	if now then
		if not m.pieces then
			m.pieces = P.new(m.view, m.over, "BACKGROUND", 2, { x = LEFT, y = TOP, corner = "TOPLEFT" })
			for _, tex in ipairs(m.pieces.metal) do ns.UnitFrames.plate(tex, "party", true) end
			m.pieces.forge = function() ns.UnitFrames.forge("party") end
		end
		m.pieces.lay(now, ART, ART)
	elseif m.pieces then
		m.pieces.hide()
	end
	m.rim.lay(ART, not laid.look and laid or nil, now ~= nil)
	if m.threat.Fit then m.threat:Fit(now) end

	-- the signs on it, as big as it is; the leader's over the bars, or at the corner of a square one that is as high as they are
	local x, y, r = 54, 49, 32
	if now then x, y, r = now.x, now.y, now.r end
	local k = math.max(0.7, r / 32)
	at(m.sign, m.view, x - 16 * k, y - 16 * k, 32 * k, 32 * k)
	at(m.mark, m.view, x - 11 * k, y - r + 2 - 11 * k, 22 * k, 22 * k)
	local bars = laid.look and laid.box.first or 27 -- (where they begin)
	if now and now.shape.square then
		at(m.leader, m.view, x - r - 3, y - r - 6)
	else
		at(m.leader, m.view, now and 86 + P.reach(now, 26) or 84, bars - 17)
	end
	local disc = now and now.shape.disc
	m.level:SetShown(disc ~= nil and disc ~= false)
	if disc then m.level:SetPoint("CENTER", m.view, "TOPLEFT", x + disc[1] * r - LEFT, TOP - y - disc[2] * r) end

	-- the texts in the bar keep clear of it
	local function line(high)
		local from, to = 88, 210
		if laid.look then from, to = ns.HealthBar.across(laid, high) end
		return { high, from + 4 + (now and P.reach(now, high, laid.look and from or nil) or 0), to - 4 }
	end
	m.line = line(laid.look and laid.box.name or 37)
	at(m.role, m.view, m.line[3] - 12, m.line[1] - 8)
	title(m)
	local high, from, to = unpack(line(laid.look and laid.box.number or 52), 1, 3)
	m.percent:SetPoint("LEFT", m.view, "TOPLEFT", from - LEFT, TOP - high)
	m.value:SetPoint("RIGHT", m.view, "TOPLEFT", to - LEFT, TOP - high)
	m.state:SetPoint("CENTER", m.view, "TOPLEFT", (from + to) / 2 - LEFT, TOP - high)

	if not now then return LEFT, TOP, TOP + HIGH, down, LEFT + WIDE end
	local left, top, foot, right = P.ends(now)
	return left - EDGE, top - EDGE, foot + EDGE, 0, math.max(LEFT + WIDE, right)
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

local function faceOf(m) return m.now and m.pieces.face or m.face end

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
	local light = ns.HealthBar.pale(r, g, b)
	if m.light ~= light then
		m.light = light
		m.name:SetFontObject(light and GameFontHighlightOutline or GameFontHighlight)
	end
	faceOf(m):SetDesaturated(not online)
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
	local tex = faceOf(m)
	if atlas then
		tex:SetAtlas(atlas)
	else
		tex:SetTexCoord(0, 1, 0, 1)
		SetPortraitTexture(tex, m.unit, true)
	end
end

function DRAW.level(m)
	local level = known(UnitLevel(m.unit)) -- (0 or less: the game does not know it)
	m.level:SetText(level and level > 0 and level or "")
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
	title(m)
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

-- Too far away to be healed: half gone, as much as in the game's raid frames. The game tells it only as values to hand on: are they near, and could it tell at all.
local FAR_OFF = 0.55

function DRAW.range(m)
	if sample or not UnitIsConnected(m.unit) then
		m.view:SetAlpha(1)
		return
	end
	local near, checked = UnitInRange(m.unit)
	if m.view.SetAlphaFromBoolean and C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean then
		m.view:SetAlphaFromBoolean(near, 1, C_CurveUtil.EvaluateColorValueFromBoolean(checked, FAR_OFF, 1))
	elseif not (ns.secret(near) or ns.secret(checked)) then
		m.view:SetAlpha(checked and not near and FAR_OFF or 1)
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

local ALL = { "health", "colour", "power", "name", "face", "level", "rank", "threat", "sign", "range", "debuffs" }
local function drawAll(m)
	for i = 1, #ALL do draw(m, ALL[i]) end
end

-- What of a member changes with an event about it, and with one about the group.
local ABOUT = {
	UNIT_HEALTH = { "health" }, UNIT_MAXHEALTH = { "health" }, UNIT_HEAL_PREDICTION = { "health" },
	UNIT_POWER_UPDATE = { "power" }, UNIT_MAXPOWER = { "power" }, UNIT_DISPLAYPOWER = { "power" },
	UNIT_NAME_UPDATE = { "name", "colour", "face" }, UNIT_PORTRAIT_UPDATE = { "face" }, UNIT_MODEL_CHANGED = { "face" }, UNIT_LEVEL = { "level" },
	UNIT_CONNECTION = ALL, UNIT_FLAGS = { "health", "sign" }, UNIT_PHASE = { "sign", "range" }, UNIT_AURA = { "debuffs" },
	UNIT_THREAT_SITUATION_UPDATE = { "threat" }, UNIT_IN_RANGE_UPDATE = { "range" }, UNIT_OTHER_PARTY_CHANGED = { "sign" },
}
local GROUP = {
	GROUP_ROSTER_UPDATE = ALL, PLAYER_ENTERING_WORLD = ALL, PARTY_LEADER_CHANGED = { "rank" }, PLAYER_ROLES_ASSIGNED = { "rank" },
	RAID_TARGET_UPDATE = { "rank" }, INCOMING_SUMMON_CHANGED = { "sign" }, READY_CHECK = { "sign" }, READY_CHECK_CONFIRM = { "sign" },
	READY_CHECK_FINISHED = { "sign" }, PORTRAITS_UPDATED = { "face" }, PARTY_MEMBER_ENABLE = ALL, PARTY_MEMBER_DISABLE = ALL,
}

-- Somebody else may be in this place now: they lost no health, and the answer to the ready check was not theirs.
local function another(m)
	m.kept = nil
	ns.HealthBar.fresh(m.health)
end

-- Listens for one unit: the member's own, or you as an example of them.
local function listen(m, unit)
	m.unit, m.kind = unit, nil
	another(m)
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
-- Their bars take it on their own and lie over ours: one left out would give a click to another member than the one seen. So does
-- what the game puts behind them ("Show Background"): as big as all four, and in front of ours once a click has raised the
-- party, it would swallow every click on a member.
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
	touch(path(PartyFrame, "Background"), show)
	for i = 1, 4 do
		local f = path(PartyFrame, "MemberFrame" .. i)
		local pet, absent = path(f, "PetFrame"), path(f, "NotPresentIcon")
		touch(f, show)
		touch(path(f, "HealthBarContainer", "HealthBar"), show)
		touch(path(f, "ManaBar"), show)
		touch(path(f, "PowerBarAlt"), show)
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
	-- All four have the same settings: they are as big as each other. below: how far a taller mana bar reaches past that.
	local left, top, foot, last
	for _, m in ipairs(members) do
		left, top, foot, box.below, last = whole(m, rooms(m))
	end
	local wide, high = last - left, foot - top
	box:SetSize(wide, high * 4 + cfg.partyGap * 3)
	-- The debuffs are on the side where there is more room.
	local x, middle = PartyFrame:GetCenter(), UIParent:GetCenter()
	local right = not (x and middle) or x * (PartyFrame:GetEffectiveScale() / UIParent:GetEffectiveScale()) <= middle
	box.right = right
	for i, m in ipairs(members) do
		m.button:SetSize(wide, high)
		m.button:ClearAllPoints()
		m.button:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -(i - 1) * (high + cfg.partyGap))
		m.view:SetPoint("TOPLEFT", m.button, "TOPLEFT", LEFT - left, top - TOP)
		for n, f in ipairs(m.debuffs) do
			f:ClearAllPoints()
			if right then
				f:SetPoint("LEFT", m.view, "RIGHT", last - LEFT - WIDE + 6 + (n - 1) * 30, 5)
			else
				f:SetPoint("RIGHT", m.view, "LEFT", left - LEFT - 6 - (n - 1) * 30, 5)
			end
		end
	end
end

-- What is behind the members who are there, where the player has ticked "Show Background" for the party in Edit Mode: one of
-- four looks (`partyStone`), all of the game's art, each with round corners on one side or square ones (`partyStoneShape`):
-- round where the portraits are, as the game has it, or away from the edge of the screen. (The game's own is as wide as its own
-- small frames.) It is not protected, so it grows and shrinks with the party in a fight too, when the game alone shows and
-- hides the members.
-- A maker below takes the frame to fill, and is it round; it gives a function(right) that turns it: right: its round side is on
-- the right. The other side is the one meant for the edge of the screen.

-- The windows' stone with round corners on one side: two square pieces of it, each cut by a circle, and what is between them
-- and beside them. Gives a function(right).
local CIRCLE = "CircleMask"

local function rounded(frame, radius)
	local function piece()
		local t = Skin.dark(frame:CreateTexture(nil, "BACKGROUND"), "unit", true)
		t:SetTexture(Skin.ROCK, "REPEAT", "REPEAT")
		t:SetHorizTile(true)
		t:SetVertTile(true)
		t:SetTexelSnappingBias(0)
		t:SetSnapToPixelGrid(false)
		return t
	end
	local body, strip, corners = piece(), piece(), {}
	for _, height in ipairs({ "TOP", "BOTTOM" }) do
		local c = { at = height, rock = piece(), mask = frame:CreateMaskTexture() }
		c.mask:SetAtlas(CIRCLE, false, nil, nil, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		c.mask:SetSize(2 * radius, 2 * radius)
		c.rock:SetSize(radius, radius)
		c.rock:AddMaskTexture(c.mask)
		corners[#corners + 1] = c
	end
	return function(right)
		local far, near, way = right and "RIGHT" or "LEFT", right and "LEFT" or "RIGHT", right and -1 or 1
		body:ClearAllPoints()
		body:SetPoint("TOP" .. near)
		body:SetPoint("BOTTOM" .. far, radius * way, 0)
		strip:ClearAllPoints()
		strip:SetPoint("TOP" .. far, 0, -radius)
		strip:SetPoint("BOTTOM" .. far, 0, radius)
		strip:SetWidth(radius)
		for _, c in ipairs(corners) do
			c.rock:ClearAllPoints()
			c.rock:SetPoint(c.at .. far)
			c.mask:ClearAllPoints()
			c.mask:SetPoint(c.at .. far)
		end
	end
end

-- A picture of the game's round a frame of any size: its four corners as they are, and the sides between them as long as they
-- have to be. share: how much of the picture a corner is; size: how big that is here; out: how far it reaches past the frame.
-- Gives the eight pieces. (SetTextureSliceMargins does the same, but it takes no notice of the scale of the texture: a big
-- picture made small does not fit then, and all of it is squeezed.)
local function edges(frame, atlas, share, size, out, sub)
	local pieces, corner = {}, {}
	local function add(x1, x2, y1, y2)
		local t = frame:CreateTexture(nil, "BORDER", nil, sub)
		t:SetTexelSnappingBias(0)
		t:SetSnapToPixelGrid(false)
		Skin.slice(t, atlas, x1, x2, y1, y2)
		pieces[#pieces + 1] = t
		return t
	end
	for _, y in ipairs({ "TOP", "BOTTOM" }) do
		for _, x in ipairs({ "LEFT", "RIGHT" }) do
			local left, top = x == "LEFT", y == "TOP"
			local t = add(left and 0 or 1 - share, left and share or 1, top and 0 or 1 - share, top and share or 1)
			t:SetSize(size, size)
			t:SetPoint(y .. x, left and -out or out, top and out or -out)
			corner[y .. x] = t
		end
	end
	local function side(from, at, to, opposite, ...)
		local t = add(...)
		t:SetPoint("TOPLEFT", corner[from], at)
		t:SetPoint("BOTTOMRIGHT", corner[to], opposite)
	end
	local a, b = math.min(share, 0.498), math.max(1 - share, 0.502) -- (nothing left between the corners: a hair of the middle)
	side("TOPLEFT", "TOPRIGHT", "TOPRIGHT", "BOTTOMLEFT", a, b, 0, share)
	side("BOTTOMLEFT", "TOPRIGHT", "BOTTOMRIGHT", "BOTTOMLEFT", a, b, 1 - share, 1)
	side("TOPLEFT", "BOTTOMLEFT", "BOTTOMLEFT", "TOPRIGHT", 0, share, a, b)
	side("TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT", "TOPRIGHT", 1 - share, 1, a, b)
	return pieces
end

-- The thin ring round the minimap as a frame with round corners: its four quarters. Its metal is that of the action bars.
-- scale: how big it is next to the minimap's. (The picture is 253 wide, and the metal begins 22.5 inside it.)
local RING = "UI-HUD-Minimap-Frame-Circle"

local function ring(frame, scale, out) return edges(frame, RING, 0.5, 126.5 * scale, out) end

-- A shade without a line, that fades away on all sides: columns of the windows' stone, almost black, each with a piece above
-- and below that fades out. Each hangs on the next, so that no line is seen between them. Round: the columns away from the edge
-- of the screen are the shorter the further out they stand.
local SHADE, SOFT = 0.95, 8                -- how dark, and how high the fade above and below is
local NEAR, FAR = { 4, 2.5 }, { 12, 2.5 }  -- the columns on either side: how many, and how wide each is
local FADES = 4                            -- how many of them, the outer ones, fade out

local function shadow(frame, round)
	local function piece()
		local t = frame:CreateTexture(nil, "BACKGROUND")
		t:SetTexture(Skin.ROCK, "REPEAT", "REPEAT")
		t:SetTexelSnappingBias(0)
		t:SetSnapToPixelGrid(false)
		return t
	end
	local function black(a) return CreateColor(0.05, 0.05, 0.06, a * SHADE) end
	local function column()
		local c = { middle = piece(), top = piece(), foot = piece() }
		c.top:SetHeight(SOFT)
		c.top:SetPoint("BOTTOMLEFT", c.middle, "TOPLEFT")
		c.top:SetPoint("BOTTOMRIGHT", c.middle, "TOPRIGHT")
		c.foot:SetHeight(SOFT)
		c.foot:SetPoint("TOPLEFT", c.middle, "BOTTOMLEFT")
		c.foot:SetPoint("TOPRIGHT", c.middle, "BOTTOMRIGHT")
		return c
	end
	local function paint(c, left, right) -- how dark it is at its two sides
		c.middle:SetGradient("HORIZONTAL", black(left), black(right))
		c.top:SetGradient("VERTICAL", black((left + right) / 2), black(0))
		c.foot:SetGradient("VERTICAL", black(0), black((left + right) / 2))
	end
	local whole, sides = column(), { LEFT = {}, RIGHT = {} }
	paint(whole, 1, 1)
	for _, side in pairs(sides) do
		for i = 1, math.max(NEAR[1], FAR[1]) do side[i] = column() end
	end
	return function(right)
		for name, side in pairs(sides) do
			local away = round and (name == "RIGHT") == right
			local fade, other = away and FAR or NEAR, name == "RIGHT" and "LEFT" or "RIGHT"
			local last, radius, before = whole.middle, fade[1] * fade[2], 0
			whole.middle:SetPoint("TOP" .. name, (name == "RIGHT" and -1 or 1) * fade[1] * fade[2], -SOFT)
			whole.middle:SetPoint("BOTTOM" .. name, (name == "RIGHT" and -1 or 1) * fade[1] * fade[2], SOFT)
			for i, c in ipairs(side) do
				local on = i <= fade[1]
				for _, t in pairs(c) do t:SetShown(on) end
				if on then
					c.middle:ClearAllPoints()
					c.middle:SetWidth(fade[2])
					-- how much shorter than the full height it is: along a circle, by the middle of the column
					local out = (i - 0.5) * fade[2]
					local short = away and radius - math.sqrt(radius * radius - out * out) or 0
					c.middle:SetPoint("TOP" .. other, last, "TOP" .. name, 0, before - short)
					c.middle:SetPoint("BOTTOM" .. other, last, "BOTTOM" .. name, 0, short - before)
					before = short
					local from, to = math.min(1, (fade[1] - i + 1) / FADES), math.min(1, (fade[1] - i) / FADES)
					if name == "RIGHT" then paint(c, from, to) else paint(c, to, from) end
					last = c.middle
				end
			end
		end
	end
end

-- The stone and the metal of the action bars (Skin.ground), with its cut corners only away from the edge of the screen: on the
-- other side it goes on behind the edge of a frame that clips it, and a straight piece of the metal closes it there. Round: the same
-- stone in the ring.
local METAL = "UI-HUD-ActionBar-Frame"

local function metal(frame, round)
	local small = CreateFrame("Frame", nil, frame)
	small:SetScale(0.77)
	small:SetAllPoints(frame)
	local clip = CreateFrame("Frame", nil, small)
	clip:SetClipsChildren(true)
	local inner, turn = CreateFrame("Frame", nil, clip), nil
	local over = inner -- what the straight piece is drawn on
	if round then
		local rock = CreateFrame("Frame", nil, inner)
		rock:SetPoint("TOPLEFT", 1.6, -1.6)
		rock:SetPoint("BOTTOMRIGHT", -1.6, 1.6)
		turn = rounded(rock, 35)
		local front = CreateFrame("Frame", nil, inner)
		front:SetAllPoints(inner)
		front:SetFrameLevel(rock:GetFrameLevel() + 1)
		for _, t in ipairs(ring(front, 0.35, 7.9)) do Skin.dark(t, "unit", true) end
		over = front
	else
		Skin.ground(inner, "unit")
	end
	local line = Skin.dark(over:CreateTexture(nil, "ARTWORK"), "unit", true)
	line:SetWidth(2)
	return function(right)
		local straight, cut, way = right and "LEFT" or "RIGHT", right and "RIGHT" or "LEFT", right and 1 or -1
		clip:ClearAllPoints()
		clip:SetPoint("TOP" .. straight, small, "TOP" .. straight, 0, 8)
		clip:SetPoint("BOTTOM" .. cut, small, "BOTTOM" .. cut, 8 * way, -8)
		inner:ClearAllPoints()
		if round then
			inner:SetPoint("TOP" .. straight, small, "TOP" .. straight, -40 * way, 0)
			inner:SetPoint("BOTTOM" .. cut, small, "BOTTOM" .. cut)
			turn(right)
		else -- (the metal is seen 3 above, half a unit beside and 1.5 below what it stands round)
			inner:SetPoint("TOP" .. straight, small, "TOP" .. straight, -40 * way, -3)
			inner:SetPoint("BOTTOM" .. cut, small, "BOTTOM" .. cut, (right and -0.5 or 3), 1.5)
		end
		line:ClearAllPoints()
		line:SetPoint("TOP" .. straight, small, "TOP" .. straight)
		line:SetPoint("BOTTOM" .. straight, small, "BOTTOM" .. straight)
		Skin.slice(line, METAL, right and 6 / 110 or 10 / 110, right and 10 / 110 or 6 / 110, 0.4, 0.6)
	end
end

-- The carved frame inside Forever's windows, round the same stone. It is made for light paper and very dark, so it is there
-- twice, the second one adding its light to the first; it keeps its own colour in every theme. Round: that frame with its
-- carved corners towards the edge of the screen, and the ring on the other side, as dark as it is.
local CARVED = "common-insideframe"
local BEND = 28.6 -- how much of the width the round corners have

local carved
function carved(frame, round)
	if round then
		local rock, near, far = CreateFrame("Frame", nil, frame), CreateFrame("Frame", nil, frame), CreateFrame("Frame", nil, frame)
		rock:SetPoint("TOPLEFT", 2.6, -2.6)
		rock:SetPoint("BOTTOMRIGHT", -2.6, 2.6)
		local turn, whole = rounded(rock, 25.6), CreateFrame("Frame", nil, near)
		for _, f in ipairs({ near, far }) do
			f:SetFrameLevel(rock:GetFrameLevel() + 1)
			f:SetClipsChildren(true)
		end
		whole:SetAllPoints(frame)
		carved(whole)
		whole.rock:Hide()
		local bend = CreateFrame("Frame", nil, far)
		bend:SetAllPoints(frame)
		for _, t in ipairs(ring(bend, 0.25, 3)) do t:SetVertexColor(0.62, 0.55, 0.48) end -- (so its line goes on where the other's ends)
		return function(right)
			local cut, straight, way = right and "RIGHT" or "LEFT", right and "LEFT" or "RIGHT", right and 1 or -1
			near:ClearAllPoints()
			near:SetPoint("TOP" .. straight)
			near:SetPoint("BOTTOM" .. cut, -BEND * way, 0)
			far:ClearAllPoints()
			far:SetPoint("TOP" .. cut, 6 * way, 6)
			far:SetPoint("BOTTOM" .. cut, 6 * way, -6)
			far:SetWidth(BEND + 6)
			turn(right)
		end
	end
	local rock = Skin.dark(frame:CreateTexture(nil, "BACKGROUND"), "unit", true)
	frame.rock = rock
	rock:SetTexture(Skin.ROCK, "REPEAT", "REPEAT")
	rock:SetHorizTile(true)
	rock:SetVertTile(true)
	rock:SetPoint("TOPLEFT", 2.3, -2.3)
	rock:SetPoint("BOTTOMRIGHT", -2.3, 2.3)
	for i = 1, 2 do
		for _, t in ipairs(edges(frame, CARVED, 31 / 107, 20.5, 0, i)) do
			if i == 2 then t:SetBlendMode("ADD") end
		end
	end
	return function() end -- the same on both sides
end

-- The game's own background of a party. It is drawn with two round corners on the left and two small ones on the right; turned:
-- the other way round; square: the small ones on both sides. It keeps the game's colour in
-- every theme: darker, the light line round it is gone, and what is left is a stain.
local TILE = 36 -- (32 in the game, whose frames are not made smaller as ours are)
-- The eight pieces beside each other in the picture of its border, each upright: from u1 to u2, and from v1 to v2. The two
-- edges at the top and at the foot lie on their side. All four edges go on for as long as they have to.
local LINE, FILL = "Interface\\CharacterFrame\\UI-Party-Border", "Interface\\CharacterFrame\\UI-Party-Background"
local V1, V2 = 0.0625, 0.9375
local ORDER = { "LEFT", "RIGHT", "TOP", "BOTTOM", "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }

local function background(frame, round)
	local pieces, mirrored = {}, false
	local function add(name, file)
		local t = frame:CreateTexture(nil, "BACKGROUND")
		t:SetTexture(file, "REPEAT", "REPEAT")
		pieces[name] = t
		return t
	end
	for _, name in ipairs(ORDER) do
		local t = add(name, LINE)
		if name:find("^TOP.") or name:find("^BOTTOM.") then
			t:SetSize(TILE, TILE)
			t:SetPoint(name)
		elseif name == "LEFT" or name == "RIGHT" then
			t:SetWidth(TILE)
			t:SetPoint("TOP" .. name, 0, -TILE)
			t:SetPoint("BOTTOM" .. name, 0, TILE)
		else
			t:SetHeight(TILE)
			t:SetPoint(name .. "LEFT", TILE, 0)
			t:SetPoint(name .. "RIGHT", -TILE, 0)
		end
	end
	local fill = add("CENTER", FILL)
	fill:SetPoint("TOPLEFT", TILE, -TILE)
	fill:SetPoint("BOTTOMRIGHT", -TILE, TILE)

	local function lay()
		local wide, high = frame:GetWidth() / TILE - 2, frame:GetHeight() / TILE - 2
		fill:SetTexCoord(0, wide, 0, high)
		for i, name in ipairs(ORDER) do
			-- the piece that is there: its own, or the other side's, turned round
			local from, left, right = i, name:find("LEFT"), name:find("RIGHT")
			if left and (mirrored or not round) then from = i + 1 elseif right and mirrored and round then from = i - 1 end
			local u1, u2 = (from - 1) / 8 + 1 / 128, (from - 1) / 8 + 15 / 128
			if from ~= i then u1, u2 = u2, u1 end
			if name == "TOP" or name == "BOTTOM" then
				pieces[name]:SetTexCoord(u1, V1 + wide, u2, V1 + wide, u1, V1, u2, V1)
			else
				local v2 = (name == "LEFT" or name == "RIGHT") and V1 + high or V2
				pieces[name]:SetTexCoord(u1, u2, V1, v2)
			end
		end
	end
	frame:SetScript("OnSizeChanged", lay)
	return function(right)
		mirrored = right
		lay()
	end
end

-- out: how far each reaches past the frames at the setting 0: on the side of the edge of the screen, above, on the other side
-- and below. What is seen of the frames ends a little inside of that; above there is the leader's crown, and the corner of the
-- bars has to stay inside a round one. ring: its round one needs the ring.
local GROUNDS = {
	game = { make = background, out = { -3, 3, 3, -1 } },
	metal = { make = metal, art = METAL, ring = true, out = { -4, 4, 2, 0 } },
	carved = { make = carved, art = CARVED, ring = true, out = { -2, 6.5, 2, 0.5 } },
	shadow = { make = shadow, out = { 7, 5, 9, 0 } },
}

-- The look that was picked, made when it is first seen; the others are hidden. right: its round side is on the right.
local function look(ground, name, round, right)
	local g = GROUNDS[name]
	if not g or g.art and not Skin.atlas(g.art) or round and g.ring and not Skin.atlas(RING) then name = "game" end
	local key = name .. (round and " round" or "")
	local now = ground.looks[key]
	if not now then
		now = CreateFrame("Frame", nil, ground)
		now:SetAllPoints(ground)
		now.turn = GROUNDS[name].make(now, round)
		ground.looks[key] = now
	end
	for _, other in pairs(ground.looks) do other:SetShown(other == now) end
	if now.right ~= right then
		now.right = right
		now.turn(right)
	end
	return GROUNDS[name].out
end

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
	local cfg = config()
	local shape, room = cfg.partyStoneShape, cfg.partyStoneRoom
	local portraits = shape == "game" -- (they are on the left in every frame, wherever the party stands)
	local out = look(ground, cfg.partyStone, shape ~= "square", not portraits and box.right)
	local near, far = portraits and out[3] or out[1], out[3]
	local left, right = box.right and near or far, box.right and far or near
	ground:SetAlpha(cfg.partyStoneAlpha)
	ground:ClearAllPoints()
	ground:SetPoint("TOPLEFT", box, "TOPLEFT", -left - room, out[2] + room)
	ground:SetPoint("BOTTOMRIGHT", last, "BOTTOMRIGHT", right + room, -out[4] - room - box.below)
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
		box.ground.looks = {}
		for i = 1, 4 do
			members[i] = build(i)
			members[i].button:HookScript("OnShow", function()
				another(members[i])
				drawAll(members[i])
				stone()
			end)
			members[i].button:HookScript("OnHide", stone)
			members[i].view:SetScript("OnEvent", function(_, event)
				if event == "READY_CHECK_FINISHED" then keep(members[i]) end
				local list = ABOUT[event] or GROUP[event]
				if event == "GROUP_ROSTER_UPDATE" then another(members[i]) end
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
