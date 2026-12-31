local ADDON, ns = ...

-- Your buffs (the game's BuffFrame). Each icon gets the frame of the game's action buttons and their rounded corners, so
-- buffs and buttons read as one set; the frame follows "Dark frames". Debuffs keep the game's coloured border, which says
-- what kind they are. Icon size, how many in a row and where they stand are Edit Mode's own settings.
-- The buffs under your target and your focus are the same: one size, and that frame (see theirs).
--
-- The buttons are the game's; ours are one texture and one mask on each, kept in a table of our own.
--
-- Beside a square minimap they make room for the buttons at its edge (see beside).
local Skin = ns.Skin
local path = Skin.path

local FRAME, MASK = "UI-HUD-ActionBar-IconFrame", "UI-HUD-ActionBar-IconFrame-Mask"

local dressed = setmetatable({}, { __mode = "k" }) -- aura button -> { border = texture, mask = mask, on = is the mask on }
local art -- does this client have the atlases

-- The frame and the round corners of an icon that is `size` wide. on: what they are made in; over: what the frame is drawn in,
-- where that has to be above more than the icon.
local function frameOf(on, icon, size, over)
	local d = {}
	d.border = (over or on):CreateTexture(nil, "OVERLAY")
	d.border:SetAtlas(FRAME)
	d.border:SetAllPoints(icon)
	Skin.dark(d.border, "auras", over ~= nil)
	if type(on.CreateMaskTexture) == "function" and type(icon.AddMaskTexture) == "function" then
		d.mask = on:CreateMaskTexture()
		d.mask:SetAtlas(MASK)
		-- The mask's picture has a wide empty edge: the game makes it half as large again as the icon it rounds
		-- (45 for a 30 px button), or only the icon's middle would show.
		d.mask:SetPoint("CENTER", icon, "CENTER", 0, 0)
		d.mask:SetSize(size * 1.5, size * 1.5)
	end
	return d
end

local function dress(button)
	if type(button) ~= "table" or button.isAuraAnchor then return end
	local icon = path(button, "Icon")
	if not icon or type(icon.SetTexCoord) ~= "function" or type(button.CreateTexture) ~= "function" then return end
	local d = dressed[button]
	if not d then
		d = frameOf(button, icon, icon:GetWidth() or 30)
		dressed[button] = d
	end
	-- A weapon enchant has the game's own purple border: it keeps that.
	local on = (ns.db.auraBorders and button.auraType ~= "TempEnchant") and true or false
	d.border:SetShown(on)
	if d.mask and (d.on or false) ~= on then
		if on then icon:AddMaskTexture(d.mask) else icon:RemoveMaskTexture(d.mask) end
		d.on = on
	end
end

-- Under your target and your focus. The game's buttons there are closed to addons, but it has a box of buffs for them
-- (CustomAuraContainerTemplate): what is in it stays the game's business and its secret, how it looks is ours. So the game's own
-- box is empty and that one hangs in its place, with the same buffs and debuffs in the same order. All are of one size (the game
-- draws what you cast yourself larger than the rest). A debuff keeps the game's border in the colour of its kind, as yours do.
-- Whatever is refused here leaves the game's own box as it was.
local EVEN, GAP = 21, 3 -- the larger of the game's two sizes, and what is between two of them
local SMALL, LARGE, ROW, BUFFS, DEBUFFS = 17, 21, 122, 32, 16 -- (TargetFrameAuraShared.lua)
local HELPFUL, HARMFUL = "HELPFUL", "HARMFUL|INCLUDE_NAME_PLATE_ONLY"
local SWIPE = 1.5 -- so far inside the icon ends the shadow of the time that is over: its corners are not round

local function box(f) return path(f, "TargetFrameContent", "TargetFrameContentContextual", "Auras") end

-- One button, as the game's template for it draws one, but for the frame.
local function draw(button, helpful)
	button:SetSize(EVEN, EVEN)
	local icon = button:CreateTexture(nil, "BACKGROUND")
	icon:SetAllPoints(button)
	button:SetIcon(icon)
	local swipe = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	swipe:ClearAllPoints()
	swipe:SetPoint("TOPLEFT", button, "TOPLEFT", SWIPE, -SWIPE)
	swipe:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -SWIPE, SWIPE)
	swipe:SetHideCountdownNumbers(true)
	swipe:SetReverse(true)
	swipe:SetDrawEdge(true)
	button:SetDurationCooldown(swipe)
	local top = CreateFrame("Frame", nil, button)
	top:SetAllPoints(button)
	top:SetFrameLevel(swipe:GetFrameLevel() + 1)
	local styles, glow = Enum.CustomAuraButtonDispelTypeTextureStyle, nil
	if helpful then
		local d = frameOf(button, icon, EVEN, top)
		if d.mask then icon:AddMaskTexture(d.mask) end
		glow = top:CreateTexture(nil, "OVERLAY", nil, 1) -- one that you can steal
		glow:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Stealable")
		glow:SetBlendMode("ADD")
		glow:SetSize(EVEN + 3, EVEN + 3)
		glow:SetPoint("CENTER", button, "CENTER", 0, 0)
		button:AddDispelTypeTexture(glow, { style = styles.PreserveAsset, showWhenHelpful = true, showWithoutDispelType = true,
			stealableFilter = Enum.CustomAuraButtonDispelTypeStealableFilter.Stealable })
	else
		glow = top:CreateTexture(nil, "OVERLAY")
		glow:SetTexture("Interface\\Buttons\\UI-Debuff-Overlays")
		glow:SetTexCoord(0.296875, 0.5703125, 0, 0.515625)
		glow:SetPoint("TOPLEFT", button, "TOPLEFT", -1, 1)
		glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 1, -1)
		button:AddDispelTypeTexture(glow, { style = styles.PreserveAsset, showWhenHarmful = true, showWithoutDispelType = true })
	end
	local count = top:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall", 2)
	count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 1, 0)
	count:SetJustifyH("RIGHT")
	button:SetApplicationCount(count, {})
end

-- The box: the buffs; the debuffs; and on a hostile creature, where the game leaves out what other players did to it unless that
-- is for all to see, two more kinds before those: yours, and its own.
local function make(f, unit)
	local own = CreateFrame("AuraContainer", nil, path(f, "TargetFrameContent", "TargetFrameContentContextual"), "CustomAuraContainerTemplate")
	local wrong
	local function group(key, filter, many, only)
		own:AddAuraGroup(key, filter, {
			maxFrameCount = many, candidateFilters = only, layout = { elementSpacing = GAP, lineSpacing = GAP },
			initializeFrame = function(button)
				local ok, err = pcall(draw, button, filter == HELPFUL)
				if not ok then wrong = err end
			end,
		})
	end
	own:Hide()
	group("buffs", HELPFUL, BUFFS)
	group("yours", HARMFUL .. "|PLAYER", DEBUFFS)
	group("its", HARMFUL .. "|!PLAYER", DEBUFFS, { isFromPlayerOrPlayerPet = false })
	group("debuffs", HARMFUL, DEBUFFS)
	if wrong then error(wrong, 0) end
	own:SetUnit(unit)
	return own
end

local function is(fn, ...)
	if type(fn) ~= "function" then return false end
	local ok, v = pcall(fn, ...)
	return ok and not ns.secret(v) and v == true
end

-- What is in it and in which order: as in the game's (TargetFrameAuraContainer.lua).
local function arrange(f, h, unit)
	local friend = is(UnitIsFriend, "player", unit)
	local every = friend or is(UnitIsPlayer, unit) or is(UnitIsOtherPlayersPet, unit)
		or is(C_CVar and C_CVar.GetCVarBool, "noBuffDebuffFilterOnTarget")
	local top = f.buffsOnTop == true
	local row = is(f.IsTargetOfTargetShown, f) and f.TOT_AURA_ROW_WIDTH or ROW
	local as = table.concat({ tostring(friend), tostring(every), tostring(top), row }, " ")
	local own = h.own
	if h.as ~= as then
		h.as = as
		own:SetAuraGroupEnabled("yours", not every)
		own:SetAuraGroupEnabled("its", not every)
		own:SetAuraGroupFilterString("debuffs", every and HARMFUL or HARMFUL .. "|!PLAYER")
		own:SetAuraGroupCandidateFilters("debuffs", not every and { isFromPlayerOrPlayerPet = true, nameplateShowAll = true } or nil)
		local function lay(key, index, anew)
			own:SetAuraGroupLayout(key, { elementSpacing = GAP, lineSpacing = GAP, groupLineSpacing = GAP, layoutIndex = index, forceNewLine = anew })
		end
		lay("buffs", friend and 1 or 5, not friend)
		lay("yours", 2, false)
		lay("its", 3, false)
		lay("debuffs", 4, friend)
		own:SetFlowLayoutMaximumLineSize(row)
		local corner = top and "BOTTOMLEFT" or "TOPLEFT"
		local way = AnchorUtil.FlowDirection
		own:SetFlowLayoutAnchorPoint(corner)
		own:SetFlowLayoutGrowthDirection(way.Right, top and way.Up or way.Down)
		own:ClearAllPoints()
		own:SetPoint(corner, box(f), corner, 0, 0) -- (that is where the frame's foot and the cast bar leave it: HealthBar.lua)
	end
	own:UpdateAllAuras() -- (another target)
end

local boxes = {} -- the game's frame -> { own = our box, or nil: refused; as = how it is arranged; empty = is the game's }

local function theirs(f)
	local list, unit = box(f), f == TargetFrame and "target" or "focus"
	if not list or not ns.db or type(list.SetMaxBuffs) ~= "function" then return end
	local on = ns.db.auraBorders == true
	local h = boxes[f]
	if on and art and not h then
		h = {}
		boxes[f] = h
		local ok, own = pcall(make, f, unit)
		if ok then h.own = own else h.err = own end
	end
	local own = h and h.own
	if own and on then
		local ok, err = pcall(arrange, f, h, unit)
		if not ok then
			own:Hide()
			h.own, h.err, own = nil, err, nil
		end
	end
	local ours = on and own ~= nil
	pcall(function()
		if ours then
			list:SetMaxBuffs(0)
			list:SetMaxDebuffs(0)
			list:SetFlowLayoutPadding(0, 1, 0, 1) -- (with nothing in it, it would have no size, and nothing can hang from that)
			h.empty = true
		elseif h and h.empty then
			list:SetMaxBuffs(f.maxBuffs or BUFFS)
			list:SetMaxDebuffs(f.maxDebuffs or DEBUFFS)
			list:SetFlowLayoutPadding(0, 0, 0, 0)
			h.empty = nil
		end
		list:SetSmallAuraSize(on and EVEN or SMALL)
		list:SetLargeAuraSize(on and EVEN or LARGE)
	end)
	if own then own:SetShown(ours) end
end

local function targets() return { path(TargetFrame), path(FocusFrame) } end

local function all()
	for _, f in pairs(targets()) do theirs(f) end
	if not art then return end
	local list = path(BuffFrame, "auraFrames") or {}
	for i = 1, #list do dress(list[i]) end
	-- With the game's option to gather the long ones: the icon they are behind, and those in its window.
	local one = path(BuffFrame, "ConsolidatedBuffs")
	if not one then return end
	dress(one)
	list = path(one, "Tooltip", "Auras", "auraFrames") or {}
	for i = 1, #list do dress(list[i]) end
end

-- The game's layouts put the buffs and debuffs right beside the minimap: a button at the edge of a square one, such as the bag,
-- would lie on the first icon, and a large one on it itself. They go aside in their frame, just as far as that needs. The frame
-- stays where Edit Mode has it. The room is kept whether a button is there now or not, so they do not jump when one is dragged.
local moved = {} -- the frame -> how far its icons are aside

-- The arrow that folds the buffs has its room at the edge they begin at, also when the game's options leave it out.
local function folds()
	local get = C_CVar and C_CVar.GetCVarBool or GetCVarBool
	return type(get) == "function" and get("collapseExpandBuffs") and not get("consolidateBuffs")
end

local function aside(f, again) -- again: the game has just put them back
	local icons, arrow = path(f, "AuraContainer"), path(f, "CollapseAndExpandButton")
	if not icons then return end
	if InCombatLockdown() and f:IsProtected() then return ns.afterCombat(function() aside(f, true) end) end
	local way = icons.addIconsToRight and 1 or -1 -- where they go to, from the edge they begin at
	local by = 0
	local left, right, top, bottom = ns.Minimap.taken()
	local x, y, w, h = f:GetRect()
	if left and type(x) == "number" and not ns.secret(x) then
		local k = f:GetEffectiveScale()
		local spare = arrow and icons.isHorizontal and not folds() and arrow:GetWidth() * arrow:GetScale() or 0
		local from = (way < 0 and x + w - spare or x + spare) * k
		-- (Not those above or under the map, nor those that begin on its other half: they are not beside it.)
		if (y + h) * k > bottom and y * k < top and (from - (left + right) / 2) * way > 0 then
			by = math.max(0, way < 0 and from - left or right - from) / k
		end
	end
	if math.abs(by - (moved[f] or 0)) < 0.1 and not (again and by > 0) then return end
	moved[f] = by
	local corner = (icons.addIconsToTop and "BOTTOM" or "TOP") .. (way < 0 and "RIGHT" or "LEFT")
	local first = arrow or icons -- (the icons hang from the arrow)
	first:SetPoint(corner, f, corner, way * by / first:GetScale(), 0)
end

local function auraFrames() return { path(BuffFrame), path(DebuffFrame) } end

local function beside()
	for _, f in pairs(auraFrames()) do aside(f) end
end

local function setup()
	for _, f in pairs(auraFrames()) do
		if type(f.UpdateAuraContainerAnchor) == "function" then
			hooksecurefunc(f, "UpdateAuraContainerAnchor", function(self) aside(self, true) end)
		end
		-- (Edit Mode ends with this one too: the frame may stand somewhere else then.)
		if type(f.UpdateAuraButtons) == "function" then hooksecurefunc(f, "UpdateAuraButtons", function(self) aside(self) end) end
	end
	for _, f in pairs(targets()) do
		-- (With every other target, and when something about this one changes.)
		if type(f.ConfigureAuraContainer) == "function" then hooksecurefunc(f, "ConfigureAuraContainer", theirs) end
	end
	art = Skin.atlas(FRAME)
	if not art then return end
	-- New buttons are made as buffs come: dress them after the game laid them out.
	if type(BuffFrame) == "table" and type(BuffFrame.UpdateAuraButtons) == "function" then
		hooksecurefunc(BuffFrame, "UpdateAuraButtons", all)
	end
end

ns.Auras = ns.module("Auras", { setup = setup, apply = all, beside = beside })
