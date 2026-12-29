local ADDON, ns = ...

-- Your buffs (the game's BuffFrame). Each icon gets the frame of the game's action buttons and their rounded corners, so
-- buffs and buttons read as one set; the frame follows "Dark frames". Debuffs keep the game's coloured border, which says
-- what kind they are. Icon size, how many in a row and where they stand are Edit Mode's own settings.
--
-- The buttons are the game's; ours are one texture and one mask on each, kept in a table of our own.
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
	local list = path(BuffFrame, "auraFrames")
	if not list then return end
	for i = 1, #list do dress(list[i]) end
end

local function setup()
	art = Skin.atlas(FRAME)
	if not art then return end
	-- New buttons are made as buffs come: dress them after the game laid them out.
	if type(BuffFrame) == "table" and type(BuffFrame.UpdateAuraButtons) == "function" then
		hooksecurefunc(BuffFrame, "UpdateAuraButtons", all)
	end
end

ns.Auras = ns.module("Auras", { setup = setup, apply = all })
