-- Unit tests of the pure parts (no game calls): the settings table. check.js runs this after the syntax check; %DIR% is
-- the addon folder.
local dir = "%DIR%"
local ns = {}
assert(loadfile(dir .. "/Data.lua"))("PWuiForever", ns)

local bad = 0
local function case(got, want, what)
	local ok = got == want
	if not ok then bad = bad + 1 end
	print(string.format("%s %-58s -> %s%s", ok and "ok  " or "FAIL", what, tostring(got),
		ok and "" or ("   (expected " .. tostring(want) .. ")")))
end

case(ns.DEFAULTS.lang, nil, "no default language: it follows the game client")
case(ns.L("Koyu", "Dark"), "Dark", "English until the settings are read")
case(ns.T("\197\159\196\159\196\177 \195\167"), "sgi \195\167", "ş ğ ı are written s g i, ç stays")

local function default(key)
	local t = ns.DEFAULTS
	for part in key:gmatch("[^.]+") do
		if type(t) ~= "table" then return nil end
		t = t[part]
	end
	return t
end

-- where windows were dragged to: a button puts them back, there is no line for it; bars and frames have a list of their own
-- (the page of the minimap has ns.MAP_OPTIONS; what is dragged there has no line either)
local seen = { windows = true, bars = true, frames = true, mapBoxOpen = true, mapBoxAngle = true, mapBoxPlaces = true, rollPlaces = true, mapOrder = true }
for _, o in ipairs(ns.MAP_OPTIONS) do
	case(seen[o.name], nil, "one setting of the name " .. o.name)
	seen[o.name] = true
	case(ns.DEFAULTS[o.name], o.default, "its default is saved: " .. o.name)
	case(type(o.text[1]) == "string" and type(o.text[2]) == "string", true, "both languages for " .. o.name)
	if o.kind == "slider" then case(o.default >= o.min and o.default <= o.max, true, "its default is on the slider: " .. o.name) end
	if o.needs then case(type(o.needs(ns.DEFAULTS)), "boolean", o.name .. " says when it is usable") end
end
local pages, first = {}, {}
for _, page in ipairs(ns.PAGES) do
	pages[page[1]] = true
	case(type(page[2][1]) == "string" and type(page[2][2]) == "string", true, "both languages for the page " .. page[1])
end
case(ns.SETTINGS[1].page ~= nil, true, "the first line says which page it is on")
for _, row in ipairs(ns.SETTINGS) do
	if row.page then
		case(pages[row.page] == true and row.head ~= nil and not first[row.page], true, "its lines are together, under a heading: " .. row.page)
		first[row.page] = true
	end
	if row.values then
		for _, v in ipairs(row.values) do
			case(type(v[2][1]) == "string" and type(v[2][2]) == "string", true, "both languages for the choice " .. tostring(v[1]))
			if v.tip then case(type(v.tip[1]) == "string" and type(v.tip[2]) == "string", true, "its tip in both too: " .. tostring(v[1])) end
		end
	end
	if row.get then
		case(type(row.set), "function", "a line that is worked out can be set too")
	elseif row.head then
		case(type(row.head[1]) == "string" and type(row.head[2]) == "string", true, "a heading in both languages: " .. tostring(row.head[2]))
	else
		seen[row.key:match("^[^.]+")] = true
		case(default(row.key) ~= nil, true, "a default for " .. tostring(row.key))
		if row.kind == "slider" then
			case(type(default(row.key)) == "number" and default(row.key) >= row.min and default(row.key) <= row.max, true,
				"its default is on the slider: " .. row.key)
		elseif row.kind == "choice" then
			local found = false
			for _, v in ipairs(row.values) do
				found = found or v[1] == default(row.key)
			end
			case(found, true, "its default is one of the choices: " .. row.key)
		elseif row.kind == "color" then
			case(type(default(row.key)), "table", "a default colour: " .. row.key)
		else
			case(type(default(row.key)), "boolean", "a box for a yes / no setting: " .. row.key)
			case(type(row.text[1]) == "string" and type(row.text[2]) == "string", true, "both languages for " .. row.key)
		end
		if row.needs then case(type(row.needs(ns.DEFAULTS)), "boolean", row.key .. " says when it is usable") end
	end
end
for key in pairs(ns.DEFAULTS) do
	if key ~= "minimap" and key ~= "minimapAngle" then case(seen[key] == true, true, "the window has a line for " .. key) end
end
for _, area in ipairs(ns.AREAS) do
	case(ns.DEFAULTS.areas[area], area ~= "elite", "the theme starts on everywhere but on the elite dragons: " .. area)
end

-- The ready looks
local lookIds, lookKeys = {}, {}
for key in pairs(ns.LOOKS[1].set) do lookKeys[key] = true end
for _, look in ipairs(ns.LOOKS) do
	case(lookIds[look[1]], nil, "one look of the name " .. look[1])
	lookIds[look[1]] = true
	for key in pairs(lookKeys) do case(look.set[key] ~= nil, true, look[1] .. " says what " .. key .. " is") end
	for key, value in pairs(look.set) do
		case(type(value), type(ns.DEFAULTS[key]), look[1] .. " sets a setting that exists: " .. key)
		for _, row in ipairs(ns.SETTINGS) do
			if row.key == key and row.values then
				local found = false
				for _, v in ipairs(row.values) do found = found or v[1] == value end
				case(found, true, look[1] .. ": " .. key .. " can be " .. tostring(value))
			elseif row.key == key and row.kind == "slider" then
				case(value >= row.min and value <= row.max, true, look[1] .. ": on the slider: " .. key)
			end
		end
	end
end
for _, key in ipairs(ns.FRAMES) do case(type(ns.DEFAULTS.frames[key]), "table", "settings of its own for the frame " .. key) end
case(ns.DEFAULTS.frames.player ~= ns.DEFAULTS.frames.target, true, "no two frames share one table of settings")

-- What a unit frame can be told
local names, known = {}, {}
for _, key in ipairs(ns.FRAMES) do
	known[key] = true
	case(type(ns.FRAME_NAMES[key][1]) == "string" and type(ns.FRAME_NAMES[key][2]) == "string", true, "a name in both languages for " .. key)
end
for _, o in ipairs(ns.FRAME_OPTIONS) do
	case(names[o.name], nil, "one option of the name " .. o.name)
	names[o.name] = true
	case(type(o.text[1]) == "string" and type(o.text[2]) == "string", true, "both languages for the option " .. o.name)
	if o.tip then case(type(o.tip[1]) == "string" and type(o.tip[2]) == "string", true, "its tip in both too: " .. o.name) end
	if o.kind == "slider" then
		case(type(o.default) == "number" and o.default >= o.min and o.default <= o.max and o.step > 0, true, "its default is on the slider: " .. o.name)
	elseif o.kind == "choice" then
		local found = false
		for _, v in ipairs(o.values) do
			found = found or v[1] == o.default
			case(type(v[2][1]) == "string" and type(v[2][2]) == "string", true, "both languages for " .. o.name .. " = " .. tostring(v[1]))
		end
		case(found, true, "its default is one of the choices: " .. o.name)
	else
		case(o.kind == "check" and type(o.default) == "boolean", true, "a box for a yes / no option: " .. o.name)
	end
	if o.all then case(o.kind, "check", "for all frames at once only yes / no: " .. o.name) end
	local count = 0
	for key in pairs(o.on) do
		count = count + 1
		case(known[key], true, o.name .. " names a frame that exists: " .. tostring(key))
	end
	case(count > 0, true, "some frame has " .. o.name)
	for _, key in ipairs(ns.FRAMES) do
		case(ns.DEFAULTS.frames[key][o.name] ~= nil, o.on[key] == true, key .. (o.on[key] and " has " or " has no ") .. o.name)
		case(ns.frameHas(key, o.name), o.on[key] == true, "frameHas agrees: " .. key .. " " .. o.name)
	end
end
case(ns.frameHas("player", "nothing"), false, "an option that does not exist belongs to no frame")
case(ns.DEFAULTS.frames.targettarget.scale, 1, "a target's target starts at the game's size")
case(ns.DEFAULTS.frames.targettarget.x == 0 and ns.DEFAULTS.frames.focustarget.y == 0, true, "and where the game puts it")
case(ns.DEFAULTS.frames.player.size == 1 and ns.DEFAULTS.frames.target.together == true, true, "you and your target start at the game's size, as a pair")

-- What an action bar can be told
local barKeys, barFrames, barNames = {}, {}, {}
for _, bar in ipairs(ns.BARS) do
	case(barKeys[bar.key] == nil and barFrames[bar.frame] == nil, true, "one bar of the name " .. bar.key .. ", one line for " .. bar.frame)
	barKeys[bar.key], barFrames[bar.frame] = true, true
	case(type(bar.text[1]) == "string" and type(bar.text[2]) == "string" and type(bar.system) == "string", true, "both languages for the bar " .. bar.key)
	case(type(ns.DEFAULTS.bars[bar.key]), "table", "settings of its own for the bar " .. bar.key)
end
case(ns.DEFAULTS.bars.main ~= ns.DEFAULTS.bars.bar2, true, "no two bars share one table of settings")
for _, o in ipairs(ns.BAR_OPTIONS) do
	case(barNames[o.name], nil, "one bar option of the name " .. o.name)
	barNames[o.name] = true
	case(type(o.text[1]) == "string" and type(o.text[2]) == "string", true, "both languages for the bar option " .. o.name)
	if o.tip then case(type(o.tip[1]) == "string" and type(o.tip[2]) == "string", true, "its tip in both too: " .. o.name) end
	case(ns.DEFAULTS.bars.main[o.name], o.default, "its default is saved for a bar: " .. o.name)
	if o.kind == "slider" then
		case(o.default >= o.min and o.default <= o.max and o.step > 0, true, "its default is on the slider: " .. o.name)
	else
		case(o.kind == "check" and type(o.default) == "boolean", true, "a box for a yes / no option: " .. o.name)
	end
	if o.needs then case(type(o.needs(ns.DEFAULTS.bars.main)), "boolean", o.name .. " says when it is usable") end
end
case(ns.DEFAULTS.bars.main.slots == true and ns.DEFAULTS.bars.main.stone == false and ns.DEFAULTS.bars.main.ownGap == false, true,
	"a bar starts with a background in its boxes, none behind it and the game's gap")
for _, look in ipairs(ns.LOOKS) do case(look.set.bars, nil, "a ready look leaves what is behind the bars alone: " .. look[1]) end

print(bad == 0 and "ALL UNIT CASES PASS" or (bad .. " UNIT CASE(S) FAILED"))
if bad > 0 then error("unit cases failed") end
