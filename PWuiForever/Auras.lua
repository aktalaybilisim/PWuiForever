local ADDON, ns = ...

-- Your buffs (the game's BuffFrame). Each icon gets the frame of the game's action buttons and their rounded corners, so
-- buffs and buttons read as one set; the frame follows "Dark frames". Debuffs keep the game's coloured border, which says
-- what kind they are. Icon size, how many in a row and where they stand are Edit Mode's own settings.
--
-- The buttons are the game's; ours are one texture and one mask on each, kept in a table of our own.
--
-- Beside a square minimap they make room for the buttons at its edge (see beside).
local Skin = ns.Skin
local path = Skin.path

local FRAME, MASK = "UI-HUD-ActionBar-IconFrame", "UI-HUD-ActionBar-IconFrame-Mask"

local dressed = setmetatable({}, { __mode = "k" }) -- aura button -> { border = texture, mask = mask, on = is the mask on }
local art -- does this client have the atlases

local function dress(button)
	if type(button) ~= "table" or button.isAuraAnchor then return end
	local icon = path(button, "Icon")
	if not icon or type(icon.SetTexCoord) ~= "function" or type(button.CreateTexture) ~= "function" then return end
	local d = dressed[button]
	if not d then
		d = {}
		dressed[button] = d
		d.border = button:CreateTexture(nil, "OVERLAY")
		d.border:SetAtlas(FRAME)
		d.border:SetAllPoints(icon)
		Skin.dark(d.border, "auras")
		if type(button.CreateMaskTexture) == "function" and type(icon.AddMaskTexture) == "function" then
			d.mask = button:CreateMaskTexture()
			d.mask:SetAtlas(MASK)
			-- The mask's picture has a wide empty edge: the game makes it half as large again as the icon it rounds
			-- (45 for a 30 px button), or only the icon's middle would show.
			local size = (icon:GetWidth() or 30) * 1.5
			d.mask:SetPoint("CENTER", icon, "CENTER", 0, 0)
			d.mask:SetSize(size, size)
		end
	end
	-- A weapon enchant has the game's own purple border: it keeps that.
	local on = (ns.db.auraBorders and button.auraType ~= "TempEnchant") and true or false
	d.border:SetShown(on)
	if d.mask and (d.on or false) ~= on then
		if on then icon:AddMaskTexture(d.mask) else icon:RemoveMaskTexture(d.mask) end
		d.on = on
	end
end

local function all()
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
	art = Skin.atlas(FRAME)
	if not art then return end
	-- New buttons are made as buffs come: dress them after the game laid them out.
	if type(BuffFrame) == "table" and type(BuffFrame.UpdateAuraButtons) == "function" then
		hooksecurefunc(BuffFrame, "UpdateAuraButtons", all)
	end
end

ns.Auras = ns.module("Auras", { setup = setup, apply = all, beside = beside })
