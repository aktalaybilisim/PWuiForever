local ADDON, ns = ...

ns.VERSION = "0.1.6"

-- The game's fonts have no ş, ğ, ı, Ş, Ğ, İ: they show as boxes. Every text the addon shows goes through ns.T, which
-- writes them as s, g, i (ç, ö, ü are in the fonts and stay). ns.realLetters = true (/pwui harf) keeps them.
local LETTERS = {
	["\196\177"] = "i", ["\196\176"] = "I", -- ı İ
	["\196\159"] = "g", ["\196\158"] = "G", -- ğ Ğ
	["\197\159"] = "s", ["\197\158"] = "S", -- ş Ş
}
function ns.T(s)
	if type(s) ~= "string" or ns.realLetters then return s end
	return (s:gsub("[\196\197][\128-\191]", LETTERS))
end

-- Interface language, "tr" or "en" (/pwui lang tr|en). Texts are written in both where they are used:
-- ns.L("Türkçe", "English"). The window is built once, so a change needs a /reload.
ns.lang = "en"
function ns.L(tr, en)
	if ns.lang == "tr" or en == nil then return tr end
	return en
end

-- A value the game hides from addons ("secret": health, auras and cooldowns in combat on WoW Forever). It cannot be
-- compared, added or used as a table key; check this before touching such a value.
function ns.secret(v)
	return issecretvalue ~= nil and issecretvalue(v) == true
end

ns.LOGO = "Interface\\AddOns\\PWuiForever\\Media\\Logo"

-- The themes: how the art of the game's frames is coloured. The art itself is never replaced.
--   off     as the game draws it
--   dark    the colour taken out, then darkened: neutral dark frames
--   bronze  the game's own colours, only darker: Forever's gold and bronze stay
--   class   the colour taken out, then tinted with your class colour
--   custom  the same with a colour you pick
ns.THEMES = { "off", "dark", "bronze", "class", "custom" }

-- Where a theme can apply. Each module names its area when it hands a texture to Skin.dark. "elite": the gold and silver
-- dragons round a target's portrait. They say what a creature is, so they keep their colours until the player wants
-- otherwise. (Your own elite frame has its own switch: the option eliteDark of the player's frame.)
ns.AREAS = { "unit", "elite", "bars", "auras", "hud", "windows" }

-- The unit frames, each with settings of its own (ns.DEFAULTS.frames[key]).
ns.FRAMES = { "player", "target", "focus", "targettarget", "focustarget", "pet", "party" }
ns.FRAME_NAMES = {
	player = { "Oyuncu", "Player" }, target = { "Hedef", "Target" }, focus = { "Odak", "Focus" },
	targettarget = { "Hedefin hedefi", "Target of target" }, focustarget = { "Odağın hedefi", "Focus target" },
	pet = { "Pet", "Pet" }, party = { "Grup", "Party" },
}

-- What a unit frame can be told, in the order shown. `on`: the frames that have it. Each frame keeps its own value, and
-- shows them in Edit Mode (click the frame) and on the window's "Frames" page.
--   kind "check", "slider" (min, max, step; percent: shown as 85%) or "choice" (one of `values`, as in ns.SETTINGS)
--   needs: a function(the frame's settings): is this line usable now
--   all: it is offered for all frames at once too
-- Where you, your target, focus, pet and party stand is not here: that is the game's own, in Edit Mode. So is a size of
-- each, from 100 to 200%; ours comes on top of it, goes further both ways, and you and your target can grow as a pair.
-- A target's target has no box there, so its size and place are ours alone.
local MAIN = { player = true, target = true, focus = true }
local PAIR = { player = true, target = true }
local THEIRS = { targettarget = true, focustarget = true }
local PARTY = { party = true }
local FACES = { player = true, target = true, focus = true, party = true }
local OTHERS = { target = true, focus = true }
local FIVE = { player = true, target = true, focus = true, targettarget = true, focustarget = true }
local PLAYERS = { player = true, target = true, focus = true, targettarget = true, focustarget = true, party = true }
local CREATURES = { target = true, focus = true, targettarget = true, focustarget = true, pet = true }
local EVERY = { player = true, target = true, focus = true, targettarget = true, focustarget = true, pet = true, party = true }
-- The themes (`shape`) whose bars have a box of their own: the name is always in the health there (HealthBar.lua, LOOKS).
ns.BOXED = { shadow = true, cut = true, step = true, blade = true }
-- Is the name in the health bar? What is made for that bar works then. (The party's always is, where the frames are ours.)
local function inHealth(cfg) return (cfg.bigHealth ~= false or ns.BOXED[cfg.shape] == true) and cfg.own ~= false end
ns.FRAME_OPTIONS = {
	{ name = "size", kind = "slider", min = 0.5, max = 2.5, step = 0.05, percent = true, default = 1, on = MAIN,
		text = { "Boyut", "Size" },
		tip = { "Çerçevenin tamamının boyutu, Düzenleme Modu'ndaki boyutunun üstüne. Pet çerçevesinin ve senin büyü barının kendi boyutu değişmez; hedefin ve odağın büyü barı çerçeveleriyle büyür.",
			"The size of the whole frame, on top of its size in Edit Mode. The pet frame and your own cast bar keep theirs; those of your target and focus grow with the frame." } },
	{ name = "together", kind = "check", default = true, on = PAIR,
		text = { "Oyuncu ve hedef birlikte", "You and your target together" },
		tip = { "Açıkken birinin boyutunu, portresini, mana barının yüksekliğini, can ile mananın arasını ya da ortaya uzaklığını değiştirince öbürününki de aynı olur.",
			"While this is on a new size, portrait, mana bar, line between the bars or distance from the middle for one of the two is the other's too." } },
	-- Where the two stand, as numbers in the screen's units. The height is always one for both: they stand on one line.
	{ name = "byNumber", kind = "check", default = false, on = PAIR,
		text = { "Yerini sayıyla ver", "Place by numbers" },
		tip = { "Oyuncu ve hedefin yeri aşağıdaki iki sayıyla belirlenir, ikisi hep aynı hizada durur. Düzenleme Modu'nda birini sürüklersen öbürü de onunla gelir. Kapalıyken yerleri Düzenleme Modu'ndaki gibidir.",
			"The two numbers below say where you and your target stand, always on one line. Drag one of them in Edit Mode and the other comes with it. Off: they are where Edit Mode has them." } },
	{ name = "away", kind = "slider", min = -1500, max = 1500, step = 1, default = 300, on = PAIR,
		needs = function(cfg) return cfg.byNumber end, text = { "Ortaya uzaklık", "Distance from the middle" },
		tip = { "Ekranın ortasından ne kadar uzakta: oyuncu solda, hedef sağda.", "How far from the middle of the screen: you on the left, your target on the right." } },
	{ name = "high", kind = "slider", min = 0, max = 1500, step = 1, default = 250, on = PAIR,
		needs = function(cfg) return cfg.byNumber end, text = { "Alttan yükseklik", "Height from the bottom" },
		tip = { "Ekranın altından ne kadar yukarıda. İkisi için tek sayıdır, bu yüzden hep aynı hizadadırlar.",
			"How far up from the bottom of the screen. One number for the two, so they are always level." } },
	{ name = "scale", kind = "slider", min = 0.5, max = 2.5, step = 0.05, percent = true, default = 1, on = THEIRS,
		text = { "Boyut", "Size" },
		tip = { "Bu küçük çerçevenin boyutu, bağlı olduğu çerçeveye göre.", "The size of this small frame, next to the frame it hangs from." } },
	{ name = "x", kind = "slider", min = -300, max = 300, step = 1, default = 0, on = THEIRS,
		text = { "Sağa / sola kaydır", "Move right / left" },
		tip = { "Oyunun koyduğu yerden ne kadar sağa (+) ya da sola (-). Düzenleme Modu'nda kutusunu sürükleyerek de taşınır.",
			"How far right (+) or left (-) of where the game puts it. Its box can be dragged in Edit Mode too." } },
	{ name = "y", kind = "slider", min = -300, max = 300, step = 1, default = 0, on = THEIRS,
		text = { "Yukarı / aşağı kaydır", "Move up / down" },
		tip = { "Oyunun koyduğu yerden ne kadar yukarı (+) ya da aşağı (-).", "How far up (+) or down (-) of where the game puts it." } },
	-- The party: frames of ours in the shape of your own (Party.lua), where Edit Mode has the game's.
	{ name = "own", kind = "check", default = true, on = PARTY,
		text = { "PWui'nin grup çerçevesi", "PWui's party frames" },
		tip = { "Grup üyeleri kendi çerçevenle aynı biçimde: büyük portre, içinde isim olan yüksek can barı, yanında debuff'lar. Kapalıyken oyunun kendi küçük grup çerçevesi görünür. Yeri Düzenleme Modu'ndadır.",
			"Your party in the shape of your own frame: a big portrait, a tall health bar with the name in it, debuffs beside it. Off: the game's own small party frames. Their place is Edit Mode's." } },
	{ name = "partySize", kind = "slider", min = 0.5, max = 2.5, step = 0.05, percent = true, default = 1, on = PARTY,
		needs = function(cfg) return cfg.own end, text = { "Boyut", "Size" },
		tip = { "Grup çerçevelerinin boyutu, Düzenleme Modu'ndaki boyutunun üstüne.", "The size of the party frames, on top of their size in Edit Mode." } },
	{ name = "partyGap", kind = "slider", min = 0, max = 80, step = 1, default = 8, on = PARTY,
		needs = function(cfg) return cfg.own end, text = { "Üyelerin arası", "Gap between the members" } },
	{ name = "partyDebuffs", kind = "check", default = true, on = PARTY,
		needs = function(cfg) return cfg.own end, text = { "Debuff'lar yanında", "Debuffs beside them" },
		tip = { "Bir üyenin üstündeki en fazla dört debuff, çerçevesinin yanında.", "Up to four debuffs of a member, next to their frame." } },
	-- (on or off is the game's own box for it, "Show Background" of the party in Edit Mode)
	{ name = "partyStone", kind = "choice", default = "game", on = PARTY,
		needs = function(cfg) return cfg.own end, text = { "Zemin teması", "Background theme" },
		tip = { "Grubun arkasındaki zeminin görünüşü, hepsi oyunun kendi görselleridir. Zemini Düzenleme Modu açar ve kapatır: gruba tıkla, 'Show Background'.",
			"The look of what is behind the party, all in the game's own art. Edit Mode turns it on and off: click the party there, 'Show Background'." },
		values = {
			{ "game", { "Oyunun kendisi", "Game's own" }, tip = { "Oyunun kendi grup zemini, ince açık bir çizgiyle.", "The game's own party background, with a thin light line." } },
			{ "metal", { "Metal kenar", "Metal edge" }, art = "UI-HUD-ActionBar-Frame", tip = { "Aksiyon barlarının taşı ve metali.", "The stone and the metal of the action bars." } },
			{ "carved", { "Oymalı", "Carved" }, art = "common-insideframe", tip = { "Forever pencerelerinin işlemeli çerçevesi.", "The carved frame of Forever's windows." } },
			{ "shadow", { "Gölge", "Shadow" }, tip = { "Çizgisi olmayan koyu bir gölge, kenarlara doğru kaybolur.", "A dark shade without a line, which fades away at its sides." } },
		} },
	{ name = "partyStoneShape", kind = "choice", default = "game", on = PARTY,
		needs = function(cfg) return cfg.own end, text = { "Zemin köşeleri", "Background corners" },
		tip = { "Zeminin köşeleri. Her temada üçü de vardır.", "The corners of the background. Every theme has all three." },
		values = {
			{ "game", { "Portre yanı", "By the portraits" }, tip = { "Oyundaki gibi: portrelerin olduğu yanda yuvarlak, barların ucunda düz.",
				"As the game has it: rounded where the portraits are, straight at the end of the bars." } },
			{ "round", { "Bar ucu", "Bar end" }, tip = { "Ekranın kenarından uzak yanda yuvarlak, kenara bakan yanda düz.",
				"Rounded away from the edge of the screen, straight towards it." } },
			{ "square", { "Köşeli", "Square" }, tip = { "Hiçbir yanda yuvarlak değil.", "Rounded on neither side." } },
		} },
	{ name = "partyStoneAlpha", kind = "slider", min = 0.10, max = 1, step = 0.05, percent = true, default = 1, on = PARTY,
		needs = function(cfg) return cfg.own end, text = { "Zeminin opaklığı", "Background opacity" },
		tip = { "Grubun arkasındaki zemin ne kadar koyu. Zemini Düzenleme Modu açar ve kapatır: gruba tıkla, 'Show Background'.",
			"How solid the background behind the party is. Edit Mode turns it on and off: click the party there, 'Show Background'." } },
	{ name = "partyStoneRoom", kind = "slider", min = 0, max = 30, step = 1, default = 2, on = PARTY,
		needs = function(cfg) return cfg.own end, text = { "Zeminin payı", "Background margin" },
		tip = { "Zeminin üyelerin çevresinden ne kadar taştığı. 0 en darı.", "How far the background reaches past the members. 0 is the narrowest." } },
	{ name = "alpha", kind = "slider", min = 0.2, max = 1, step = 0.05, percent = true, default = 1, on = FIVE,
		text = { "Opaklık", "Opacity" },
		tip = { "Çerçevenin ne kadar görünür olduğu. Ona bağlı olanlar da onunla solar: hedefin hedefi ve çerçevenin altındaki pet.",
			"How solid the frame is. What hangs on it fades with it: the target's target, and the pet under your frame." } },
	{ name = "black", kind = "check", default = false, all = true, on = EVERY,
		text = { "Siyah çerçeve", "Black frame" },
		tip = { "Bu çerçevenin bütün metali tamamen siyah olur, seçtiğin tema ne olursa olsun. Öbür çerçeveler temada kalır.",
			"All the metal of this frame is black, whatever theme you picked. The other frames stay in the theme." } },
	{ name = "bigHealth", bars = true, kind = "check", default = true, all = true, on = MAIN,
		needs = function(cfg) return not ns.BOXED[cfg.shape] end,
		text = { "İsim can barının içinde", "Name inside the health bar" },
		tip = { "Can barı ismin üstüne kadar uzar: iki kat yüksek olur, isim de içinde yazar. Kapalıyken isim oyunun kendi şeridinde durur. Gölge, Kesik köşe, Basamak ve Kılıç temalarında isim hep barın içindedir.",
			"The health bar reaches up over the name: it is twice as tall and the name stands in it. Off: the name is in the game's own strip. In the themes Shadow, Cut corners, Step and Blade it is always in the bar." } },
	{ name = "manaTall", bars = true, kind = "slider", min = 1, max = 2, step = 0.1, percent = true, default = 1,
		on = { player = true, target = true, focus = true, party = true },
		needs = inHealth,
		text = { "Mana barının yüksekliği", "Height of the mana bar" },
		tip = { "Mana, öfke ya da enerji barı ne kadar yüksek. Aşağı doğru büyür, çerçevenin altı da onunla iner; can barı yerinde kalır. İsim can barının içindeyken çalışır.",
			"How tall the bar of mana, rage or energy is. It grows downwards and the foot of the frame goes with it; the health bar stays as it is. Works while the name is inside the health bar." } },
	{ name = "classHealth", bars = true, kind = "check", default = true, all = true, on = PLAYERS,
		text = { "Can barı sınıf renginde", "Health bar in the class colour" },
		tip = { "Bir oyuncunun can barı sınıfının rengini alır.", "A player's health bar takes the colour of their class." } },
	{ name = "reactionHealth", bars = true, kind = "check", default = true, all = true, on = CREATURES,
		text = { "Yaratıklar tutumuna göre", "Creatures by their reaction" },
		tip = { "Bir yaratığın can barı: düşman kırmızı, tarafsız sarı, dost yeşil, başkasının vurduğu gri.",
			"A creature's health bar: hostile red, neutral yellow, friendly green, grey when someone else tapped it." } },
	{ name = "lowHealth", bars = true, kind = "check", default = true, all = true, on = { player = true, target = true, focus = true, party = true },
		needs = inHealth,
		text = { "Az canda kırmızı uyarı", "Red when health is low" },
		tip = { "Can yarının altına inince barın boş kısmı kızarmaya başlar, çeyrekte iyice kırmızıdır. Hedefte ve odakta yalnızca dostlar için. İsim can barının içindeyken çalışır.",
			"Below half of the health what is empty of the bar turns red, at a quarter it is all red. Of a target and a focus only for friends. Works while the name is inside the health bar." } },
	{ name = "outwards", bars = true, kind = "check", default = true, on = OTHERS,
		text = { "Barlar portreden dışarı dolar", "Bars fill from the portrait outwards" },
		tip = { "Can ve mana senin çerçevenin aynadaki hâli gibi dolar: portreden sola doğru, azalınca boşluk sol uçta açılır. Kapalıyken oyundaki gibi soldan sağa dolar.",
			"Health and mana fill as the mirror image of your own frame: from the portrait to the left, and what is lost goes at the left end. Off: from left to right, as in the game." } },
	{ name = "regen", bars = true, kind = "check", default = true, on = { player = true },
		text = { "Mana yenilenme göstergesi", "Mana regeneration" },
		tip = { "Mana harcayan bir büyüden sonra mananın yenilenmesi beş saniye durur: altın bir ışık o sürede mana barını baştan sona geçer. Sonra mavi ışık, mananın her gelişinde bir tur atar.",
			"After a spell that costs mana its regeneration rests for five seconds: a golden light crosses the mana bar in that time. Then a blue one crosses it once for every time mana comes in." } },
	{ name = "trail", bars = true, kind = "check", default = true, all = true, on = { player = true, target = true, focus = true, party = true },
		needs = inHealth,
		text = { "Can değişince ışık ve iz", "Light and trail when health changes" },
		tip = { "Can azalınca kaybolan kısım bir an açık renkte kalır, sonra akıp gider; azalırken de dolarken de barın ucundaki ışık parlar. İsim can barının içindeyken çalışır.",
			"What was lost stays pale for a moment, then runs out; the light at the end of the bar flares up with every loss and every heal. Works while the name is inside the health bar." } },
	{ name = "outerGlow", combat = true, kind = "check", default = true, all = true, on = MAIN,
		needs = function(cfg) return not cfg.hideGlow and cfg.shape == "game" end,
		text = { "Savaşta çevresi parlar", "Glow around it in a fight" },
		tip = { "Savaşta kırmızı, dinlenirken altın rengi, tehdit varken tehdidin renginde: çerçevenin tamamının çevresinde. Kapalıyken oyunun kendi parlaması: portrenin içinde ve can barının ortasından geçen çizgide. O, oyunun kendi portresine göre çizilmiştir: başka bir portre temasında parıltı hep çerçevenin çevresindedir.",
			"Red in a fight, gold while resting, in the colour of the threat when there is one: round the whole frame. Off: the game's own glow, in the portrait and along a line through the health bar. That one is drawn for the game's own portrait: with another portrait theme the glow is always round the frame." } },
	{ name = "fight", combat = true, kind = "check", default = true, all = true, on = MAIN,
		text = { "Savaş simgesi", "Combat icon" },
		tip = { "Savaştayken çerçevenin yanında oyunun çapraz kılıçları çıkar. Hedefte ve odakta yalnızca oyuncular için: PvP'de karşındakinin savaşta olup olmadığı bir bakışta görülür.",
			"The game's crossed swords beside the frame in a fight. Of a target and a focus only for players: in PvP you see at a glance whether they are in combat." } },
	{ name = "fightSize", combat = true, kind = "slider", min = 0.5, max = 2.5, step = 0.05, percent = true, default = 1, on = MAIN,
		needs = function(cfg) return cfg.fight end, text = { "Savaş simgesinin boyutu", "Size of the combat icon" } },
	{ name = "classNames", bars = true, kind = "check", default = false, all = true, on = PLAYERS,
		needs = function(cfg) return not (cfg.classHealth and (cfg.bigHealth or cfg.own or ns.BOXED[cfg.shape])) end,
		text = { "İsim sınıf renginde", "Name in the class colour" },
		tip = { "Bir oyuncunun ismi sınıfının rengini alır. Sınıf rengindeki can barının içinde isim hep beyazdır, yoksa okunmaz.",
			"A player's name takes the colour of their class. Inside a health bar in the class colour the name is always white, or it could not be read." } },
	{ name = "between", bars = true, kind = "choice", default = "none", on = { player = true, target = true, focus = true, party = true },
		needs = function(cfg) return inHealth(cfg) and cfg.shape ~= "step" end, -- (there each has a box of its own)
		text = { "Can ile mana arası", "Between health and mana" },
		tip = { "Can barı ile mana barının arasında ne olduğu. İsim can barının içindeyken çalışır.",
			"What is between the health bar and the mana bar. Works while the name is inside the health bar." },
		values = {
			{ "none", { "Bitişik", "Nothing" }, tip = { "İki bar birbirine değer.", "The two bars touch." } },
			{ "line", { "İnce çizgi", "Thin line" }, tip = { "Arada ince, koyu bir çizgi.", "A thin dark line." } },
			{ "metal", { "Kenarlık", "Border" }, tip = { "Çerçevenin kendi metal kenarlığı.", "The frame's own metal edge." } },
		} },
	-- The portrait (Portrait.lua).
	{ name = "shape", face = true, kind = "choice", picture = "shape", default = "joined", on = FACES,
		needs = function(cfg) return cfg.own ~= false end,
		text = { "Çerçeve ve portre teması", "Frame and portrait theme" },
		tip = { "Portrenin ve barların çerçevesi. Gölge, Kesik köşe, Basamak ve Kılıç barlara da yeni bir biçim verir, öbürleri barların kutusunu olduğu gibi bırakır. Hepsi oyunun kendi görselleridir. Ejderhalı bir çerçevede (senin elit çerçeven, elit ve nadir hedefler) portre hep yuvarlaktır.",
			"The frame of the portrait and the bars. Shadow, Cut corners, Step and Blade give the bars a new shape too, the others leave their box as it is. All in the game's own art. Where there is a dragon (your elite frame, elite and rare targets) the portrait is always round." },
		values = {
			{ "joined", { "Bütünleşik", "Joined" }, tip = { "Oyunun yuvarlak portresi, barların ucuna oturur ve biraz yukarıdadır.", "The game's round portrait, set on the end of the bars and a little higher." } },
			{ "shadow", { "Gölge", "Shadow" }, art = "mainpet-healthbarframe", tip = { "Metal kenar yok: barlar yumuşak bir gölgenin içinde durur, portrenin halkası ince ve koyudur.", "No metal edge: the bars lie in a soft shadow, with a thin dark ring round the portrait." } },
			{ "cut", { "Kesik köşe", "Cut corners" }, art = "common-stat-bar-BG", tip = { "İnce çizgili tek kutu, köşeleri eğik kesilmiş.", "One box with a thin line, its corners cut." } },
			{ "step", { "Basamak", "Step" }, art = "common-stat-bar-BG", tip = { "Can barı kendi kutusunda, mana altında daha dar bir kutuda bir basamak gibi durur.", "The health has a box of its own, the mana a narrower one under it, like a step." } },
			{ "blade", { "Kılıç", "Blade" }, art = "common-stat-bar-BG", tip = { "Barların dış ucu kılıç gibi eğik biter.", "The outer end of the bars is slanted like a blade." } },
			{ "square", { "Kare", "Square" }, art = "Legacy-Tree-Frame-icon-frame", tip = { "Barlarla aynı yükseklikte kare bir portre: çerçeve tek parça bir kutu olur.", "A square portrait as high as the bars: the frame is one long box." } },
			{ "medal", { "Madalyon", "Medallion" }, art = "delves-companion-portrait-frame", tip = { "Kalın halkalı bir madalyon, seviye altındaki yuvada yazar.", "A medallion with a broad rim, the level in the socket below." } },
			{ "jewel", { "Mücevher", "Jewel" }, art = "pvptalents-warmode-ring", tip = { "Altında yeşil taş olan bir halka.", "A ring with a green stone at its foot." } },
			{ "vine", { "Sarmaşık", "Vine" }, art = "spellbook-item-iconframe", tip = { "Yaprak ve dallarla süslü kare bir çerçeve.", "A square frame with leaves and tendrils." } },
			{ "game", { "Oyunun kendisi", "Game's own" }, tip = { "Portre oyunun koyduğu yerde ve boyutta.", "The portrait where the game has it, and as big." } },
		} },
	{ name = "faceSize", face = true, kind = "slider", min = 0.5, max = 2, step = 0.05, percent = true, default = 1, on = FACES,
		needs = function(cfg) return cfg.shape ~= "game" and cfg.own ~= false end, text = { "Portrenin boyutu", "Size of the portrait" },
		tip = { "Yalnızca portre büyür ya da küçülür, barlar aynı kalır. 'Oyunun kendisi' temasında portre ile barlar tek bir resimdir, orada değişmez.",
			"Only the portrait grows or shrinks, the bars stay as they are. In the theme 'Game's own' the two are one picture: there it cannot change." } },
	{ name = "faceHigh", face = true, kind = "slider", min = -30, max = 30, step = 1, default = 0, on = FACES,
		needs = function(cfg) return cfg.shape ~= "game" and cfg.own ~= false end, text = { "Portre yukarı / aşağı", "Portrait up / down" },
		tip = { "Portrenin barlara göre yüksekliği: artı yukarı, eksi aşağı. 0 temanın kendi yeridir. Her tema kendi yüksekliğini hatırlar.",
			"How high the portrait stands next to the bars: plus is up, minus is down. 0 is the theme's own place. Each theme keeps its own height." } },
	{ name = "classPortrait", face = true, kind = "check", default = false, all = true, on = PLAYERS,
		text = { "Portre yerine sınıf simgesi", "Class icon as the portrait" },
		tip = { "Oyuncuların yüzü yerine sınıflarının simgesi görünür.", "Players show the icon of their class in place of their face." } },
	{ name = "ornament", face = true, kind = "choice", picture = "elite", default = "none", on = { player = true },
		text = { "Elit çerçeve", "Elite frame" },
		tip = { "Çerçevenin tamamı elit olur: portrede oyunun ejderhası, çerçevenin bütün metali de onun altınında ya da gümüşünde.",
			"The whole frame of an elite: the game's dragon round your portrait, and all the metal of the frame in its gold or silver." },
		values = {
			{ "none", { "Yok", "None" } },
			{ "elite", { "Altın", "Gold" }, art = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold",
				tip = { "Oyunun elitlere koyduğu ejderha.", "The dragon the game puts on an elite." } },
			{ "winged", { "Kanatlı altın", "Winged gold" }, art = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold-Winged",
				tip = { "Oyunun bosslara koyduğu ejderha.", "The dragon the game puts on a boss." } },
			{ "silver", { "Gümüş", "Silver" }, art = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver",
				tip = { "Altın ejderhanın gümüşü.", "The gold dragon in silver." } },
			{ "rare", { "Kanatlı gümüş", "Winged silver" }, art = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver-Winged",
				tip = { "Oyunun nadir yaratıklara koyduğu ejderha.", "The dragon the game puts on a rare creature." } },
		} },
	{ name = "eliteDark", face = true, kind = "check", default = true, on = { player = true },
		needs = function(cfg) return cfg.ornament ~= "none" end,
		text = { "Elit çerçeve koyu", "Dark elite frame" },
		tip = { "Açıkken ejderha ve çerçeve seçtiğin temanın rengini alır. Kapalıyken altın ya da gümüş kalır, tema koyu olsa da.",
			"On: the dragon and the frame take the theme you picked. Off: they stay gold or silver, in a dark theme too." } },
	-- The cast bar under a frame, or yours wherever it stands (cast: Edit Mode shows yours at the cast bar's own box).
	{ name = "castLook", kind = "choice", default = "match", cast = true, on = MAIN,
		text = { "Büyü barı teması", "Cast bar theme" },
		tip = { "Büyü barının nasıl çizildiği. Simge, isim ve kalan süre ilk üçünde barın içindedir.",
			"How the cast bar is drawn. In the first three the icon, the name and the time left are inside the bar." },
		values = {
			{ "match", { "Uyumlu", "Matching" }, tip = { "Durduğu yere uyar ve onu değiştirince bu da değişir. Senin barın, Skinler sayfasında seçtiğin düğme çerçevesini alır. Hedefin ve odağın barı kendi çerçevesinin bir parçasıdır: onun temasının kenarlığıyla, altında üçüncü bar gibi durur.",
				"Goes with what it stands at, and changes with it. Your bar has the button frame you picked on the Skins page. Your target's and your focus's are a part of their frame: a third bar under the two, in the edge of its theme." } },
			{ "box", { "Metal kutu", "Metal box" }, art = "UI-CastingBar-Frame", tip = { "Çerçevelerin metalinde tek bir kutu: solda simge, içinde isim ve kalan süre.", "One box in the metal of the frames: the icon at the left, the name and the time left in it." } },
			{ "plain", { "Sade", "Plain" }, art = "widgetstatusbar-fill-white", tip = { "Aynı kutu, metal kenarlığı olmadan.", "The same box without the metal." } },
			{ "game", { "Oyunun kendisi", "Game's own" }, tip = { "Oyunun kendi barı: isim altındaki şeritte, simge yanında.", "The game's own bar: the name in the strip under it, the icon beside it." } },
		} },
	{ name = "castArt", kind = "choice", default = "colour", cast = true, on = MAIN,
		needs = function(cfg) return cfg.castLook ~= "game" end, text = { "Büyü barı arka planı", "Cast bar background" },
		tip = { "Barın içinde büyünün türünü ne gösterir: ateş, buz, kutsal, gölge, doğa, arkan. Oyun bir hedefin hangi büyüyü yaptığını addonlara söylemez: orada renk, büyünün kesilip kesilemeyeceğini söyler.",
			"What shows the school of the spell in the bar: fire, frost, holy, shadow, nature, arcane. The game does not tell addons what a target casts: there the colour says whether it can be interrupted." },
		values = {
			{ "colour", { "Renk", "Colour" }, tip = { "Bar ve arkası büyünün türünün renginde: ateş turuncu, buz mavi, kutsal altın, gölge mor, doğa yeşil, arkan eflatun. Hedefin barı altın renginde, kanallanan büyüde yeşil, kesilemeyen büyüde gridir.", "The bar and what is behind it have the colour of the spell's school: fire orange, frost blue, holy gold, shadow purple, nature green, arcane violet. A target's is gold, green while it is channelled, and grey when it cannot be interrupted." } },
			{ "picture", { "Resim", "Picture" }, tip = { "Aynı renkler, ismin arkasında da büyünün türünün oyundaki resmi. Hedefin barında büyünün simgesi arkaya yayılır.", "The same colours, and behind the name the game's own painting of the school. In a target's bar the icon of the spell is spread behind it." } },
			{ "none", { "Tek renk", "One colour" }, tip = { "Büyünün türü gösterilmez: her büyü altın renginde, arkası koyu.", "The school is not shown: every spell is gold, and dark behind it." } },
		} },
	{ name = "castIcon", kind = "check", default = true, all = true, cast = true, on = MAIN,
		text = { "Yapılan büyünün simgesi", "Icon of the spell being cast" },
		tip = { "Büyü barının solunda yapılan büyünün simgesi. Oyunun kendi barında aksiyon düğmelerinin çerçevesiyle yanında durur.",
			"The icon of the spell at the left of the cast bar. At the game's own bar it stands beside it, in the frame of the action buttons." } },
	{ name = "castSize", kind = "slider", min = 0.5, max = 2.5, step = 0.05, percent = true, default = 1, cast = true, on = MAIN,
		needs = function(cfg) return cfg.castIcon and cfg.castLook == "game" end, text = { "Simgenin boyutu", "Size of the icon" },
		tip = { "Oyunun kendi barının yanındaki simge. Öteki temalarda simge barın içindedir ve onun yüksekliğindedir.",
			"The icon beside the game's own bar. In the other themes it is inside the bar and as high as that." } },
	{ name = "castTime", kind = "check", default = true, all = true, cast = true, on = MAIN,
		text = { "Büyünün kalan süresi", "Time left of the cast" },
		tip = { "Büyü barının sağ ucunda, bitmesine kaç saniye kaldığı.", "At the right end of the cast bar: how many seconds are left." } },
	-- A target's bar has no box of the game's in Edit Mode: it gets one of ours.
	{ name = "castX", kind = "slider", min = -300, max = 300, step = 1, default = 0, cast = true, on = OTHERS,
		text = { "Sağa / sola kaydır", "Move right / left" },
		tip = { "Büyü barı yerinden ne kadar sağa (+) ya da sola (-). Düzenleme Modu'nda kutusunu sürükleyerek de taşınır.",
			"How far right (+) or left (-) of its place the cast bar is. Its box can be dragged in Edit Mode too." } },
	{ name = "castY", kind = "slider", min = -300, max = 300, step = 1, default = 0, cast = true, on = OTHERS,
		text = { "Yukarı / aşağı kaydır", "Move up / down" },
		tip = { "Büyü barı yerinden ne kadar yukarı (+) ya da aşağı (-).", "How far up (+) or down (-) of its place the cast bar is." } },
	{ name = "hideName", kind = "check", default = false, all = true, on = EVERY, text = { "İsmi gizle", "Hide the name" } },
	{ name = "hideLevel", kind = "check", default = false, on = MAIN, text = { "Seviyeyi gizle", "Hide the level" } },
	{ name = "hideGlow", kind = "check", default = false, on = MAIN, text = { "Parlamayı gizle", "Hide the glow" },
		tip = { "Savaşta ve dinlenirken çerçevenin çevresinde yanan parlama.", "The glow around the frame in a fight and while resting." } },
	{ name = "hideRest", kind = "check", default = false, on = { player = true },
		text = { "Dinlenme simgesini gizle", "Hide the resting icon" },
		tip = { "Handa ve şehirde portrenin üstünde dönen 'Zzz'.", "The 'Zzz' over the portrait in an inn or a city." } },
	{ name = "hideHits", kind = "check", default = false, on = { player = true },
		text = { "Portredeki sayıları gizle", "Hide the numbers on the portrait" },
		tip = { "Aldığın hasarın ve iyileşmenin portrenin üstünde çıkan sayıları.", "The damage and healing you take, shown over the portrait." } },
	{ name = "hidePvp", kind = "check", default = false, on = MAIN, text = { "PvP simgesini gizle", "Hide the PvP icon" } },
	{ name = "hideRep", kind = "check", default = false, on = OTHERS,
		needs = function(cfg) return cfg.bigHealth == false and not ns.BOXED[cfg.shape] end,
		text = { "İsim şeridini gizle", "Hide the strip behind the name" },
		tip = { "İsmin arkasındaki, tutuma göre renklenen şerit. İsim can barının içindeyken zaten yoktur.",
			"The strip behind the name that is coloured by reaction. With the name inside the health bar it is not there anyway." } },
	{ name = "hideCorner", kind = "check", default = false, on = { player = true },
		text = { "Portre köşe süsünü gizle", "Hide the portrait's corner ornament" },
		tip = { "Savaşta aynı yerde çıkan küçük kılıçları da gizler.", "Hides the small crossed swords that show there in a fight, too." } },
}

function ns.frameHas(key, name)
	for _, o in ipairs(ns.FRAME_OPTIONS) do
		if o.name == name then return o.on[key] == true end
	end
	return false
end

-- The window and Edit Mode show them in parts, one at a time.
ns.FRAME_PARTS = {
	{ "look", { "Görünüm", "Look" }, tip = { "Boyut, yer ve opaklık.", "Size, place and opacity." } },
	{ "face", { "Portre", "Portrait" }, tip = { "Portrenin teması, boyutu, yüksekliği ve elit çerçeve.", "The theme of the portrait, its size, its height and the elite frame." } },
	{ "bars", { "Can ve mana", "Health, mana" }, tip = { "İki barın yüksekliği, arası, renkleri ve içindeki isim.", "How tall the two bars are, what is between them, their colours and the name in them." } },
	{ "combat", { "Savaş", "Combat" }, tip = { "Çerçevenin çevresindeki parıltı ve yanındaki savaş simgesi.", "The glow around the frame and the combat icon beside it." } },
	{ "cast", { "Büyü barı", "Cast bar" }, tip = { "Barın teması ve arka planı, yapılan büyünün simgesi, kalan süresi ve barın yeri.", "The theme of the bar and what is behind it, the icon of the spell being cast, the time left and where the bar is." } },
	{ "hide", { "Gizlenecekler", "Pieces to hide" }, tip = { "Çerçevede görmek istemediğin parçalar.", "What of the frame you do not want to see." } },
}
function ns.partOf(o)
	return o.cast and "cast" or o.face and "face" or o.bars and "bars" or o.combat and "combat" or o.name:find("^hide") and "hide" or "look"
end

local function frame(key)
	local t = {}
	for _, o in ipairs(ns.FRAME_OPTIONS) do
		if o.on[key] then t[o.name] = o.default end
	end
	return t
end

-- The game's action bars, each with settings of its own (ns.DEFAULTS.bars[key]): its frame, its name, its name in Edit
-- Mode's list (Enum.EditModeActionBarSystemIndices). small: its buttons are the small ones.
ns.BARS = {
	{ key = "main", frame = "MainActionBar", system = "MainBar", text = { "Ana bar (1)", "Main bar (1)" } },
	{ key = "bar2", frame = "MultiBarBottomLeft", system = "Bar2", text = { "Bar 2", "Bar 2" } },
	{ key = "bar3", frame = "MultiBarBottomRight", system = "Bar3", text = { "Bar 3", "Bar 3" } },
	{ key = "bar4", frame = "MultiBarRight", system = "RightBar1", text = { "Bar 4", "Bar 4" } },
	{ key = "bar5", frame = "MultiBarLeft", system = "RightBar2", text = { "Bar 5", "Bar 5" } },
	{ key = "bar6", frame = "MultiBar5", system = "ExtraBar1", text = { "Bar 6", "Bar 6" } },
	{ key = "bar7", frame = "MultiBar6", system = "ExtraBar2", text = { "Bar 7", "Bar 7" } },
	{ key = "bar8", frame = "MultiBar7", system = "ExtraBar3", text = { "Bar 8", "Bar 8" } },
	{ key = "stance", frame = "StanceBar", system = "StanceBar", small = true, text = { "Duruş barı", "Stance bar" } },
	{ key = "pet", frame = "PetActionBar", system = "PetActionBar", small = true, text = { "Pet barı", "Pet bar" } },
}

-- What a bar can be told, like ns.FRAME_OPTIONS: on the window's "Bars" page (one bar, or all at once) and in Edit Mode
-- under the bar's own settings. needs: a function(the bar's settings): is this line usable now.
ns.BAR_OPTIONS = {
	{ name = "slots", kind = "check", default = true, text = { "Kutularda arka plan", "Background in the boxes" },
		tip = { "Boş kutuların içindeki resim, oyunun kendi resmi, temanın renginde. Kapalıysa yalnızca kutunun çerçevesi kalır.",
			"The picture in the empty boxes: the game's own, in the colour of the theme. Off: only the frame of the box is left." } },
	{ name = "slotsAlpha", kind = "slider", min = 0.10, max = 1, step = 0.05, percent = true, default = 1,
		needs = function(bar) return bar.slots end, text = { "Kutuların opaklığı", "Opacity of the boxes" } },
	{ name = "stone", kind = "check", default = false, text = { "Barın arkasında zemin", "Background behind the bar" },
		tip = { "Barın tamamının arkasında, oyun pencerelerinin taş zemini.", "The stone of the game's windows behind the whole bar." } },
	{ name = "stoneAlpha", kind = "slider", min = 0.10, max = 1, step = 0.05, percent = true, default = 1,
		needs = function(bar) return bar.stone end, text = { "Zeminin opaklığı", "Background opacity" } },
	{ name = "ownGap", kind = "check", default = false, text = { "Kutu aralığını ben ayarlayayım", "Set the gap between the boxes" },
		tip = { "Kapalıysa aralık Düzenleme Modu'ndaki gibi kalır (orada en az 2, en çok 10). Açıkken aşağıdaki değer geçerli olur.",
			"Off: the gap is the one of Edit Mode (2 to 10 there). On: the value below is used instead." } },
	{ name = "gap", kind = "slider", min = 0, max = 30, step = 1, default = 4,
		needs = function(bar) return bar.ownGap end, text = { "Kutuların arası", "Gap between the boxes" },
		tip = { "2. ve 3. bar oyunun koyduğu yerde yan yana durur ve aralık 5 ya da daha büyük olunca üst üste biner. O zaman birini Düzenleme Modu'nda başka yere sürükle.",
			"Where the game has them bars 2 and 3 stand side by side, and with a gap of 5 or more they overlap. Then drag one of them elsewhere in Edit Mode." } },
}

local function bars()
	local all = {}
	for _, bar in ipairs(ns.BARS) do
		local t = {}
		for _, o in ipairs(ns.BAR_OPTIONS) do t[o.name] = o.default end
		all[bar.key] = t
	end
	return all
end

-- The box of the minimap's icons, like ns.BAR_OPTIONS: on the window's "Minimap" page and in Edit Mode under the box. They are
-- settings of their own (ns.db.mapBoxRow), so the names say whose they are.
ns.MAP_OPTIONS = {
	{ name = "mapBoxRow", kind = "slider", min = 1, max = 12, step = 1, default = 5, text = { "Bir sıradaki simge", "Icons in a row" } },
	{ name = "mapBoxScale", kind = "slider", min = 0.5, max = 2, step = 0.05, percent = true, default = 1, text = { "Boyut", "Size" } },
	{ name = "mapBoxGap", kind = "slider", min = 0, max = 20, step = 1, default = 3, text = { "Simge aralığı", "Gap between the icons" } },
	{ name = "mapBoxStone", kind = "check", default = true, text = { "Simgelerin arkasında zemin", "Background behind the icons" },
		tip = { "Oyunun pencerelerindeki taş zemin, ana barın çerçevesiyle.", "The stone of the game's windows, in the frame of the main bar." } },
	{ name = "mapBoxAlpha", kind = "slider", min = 0.10, max = 1, step = 0.05, percent = true, default = 1,
		needs = function(db) return db.mapBoxStone end, text = { "Zemin opaklığı", "Background opacity" } },
}

-- No lang here: a new install follows the game client (Core.lua, PLAYER_LOGIN). Only the player's own choice is saved.
ns.DEFAULTS = {
	theme = "dark",
	brightness = 0.30,     -- how bright the themed art stays: 0.10 (almost black) .. 1
	color = { r = 0.20, g = 0.45, b = 0.90 }, -- the "custom" theme's colour
	areas = { unit = true, elite = false, bars = true, auras = true, hud = true, windows = true },
	frames = {
		player = frame("player"), target = frame("target"), focus = frame("focus"), targettarget = frame("targettarget"),
		focustarget = frame("focustarget"), pet = frame("pet"), party = frame("party"),
	},
	-- action bars
	bars = bars(),          -- of each of them: bars.main.slots, .stone, how solid they are, and the gap between its boxes
	buttonFrame = "game",   -- the buttons' frame: "game", "classic", "plunder" or "none"
	endCaps = "game",       -- the main bar's ends: "game" (by your faction), "gryphon" or "wyvern"
	rangeTint = true,       -- the whole icon goes red while the target is out of range
	hideMacroNames = false, -- no macro names on the buttons
	hideHotkeys = false,    -- no key names on the buttons
	questListClear = true,  -- Questie's quest list steps aside where it would lie on a bar
	-- buffs
	auraBorders = true,     -- your buffs and your target's in the frame of the game's action buttons, with its rounded corners
	-- windows
	moveWindows = true,     -- every window can be dragged
	windows = {},           -- where they were left: name = { x, y } of the top left corner, in the screen's units
	-- experience and reputation
	plainStatus = true,     -- the experience / reputation bar without ticks: a smooth fill, a light at its end, numbers that read well
	statusText = true,      -- the numbers on it always, not only under the mouse
	hideXpPvp = true,       -- no experience bar in a battleground
	-- the minimap
	mapShape = "round",     -- "round" as the game has it, "square", or "large": a bigger square one with the header inside
	mapFrame = "match",     -- the frame of a square one: "match" (goes with buttonFrame), "ring", "diamond", "bar", "classic", "plunder" or "none"
	mapBox = true,          -- the buttons of addons at its edge are in one box (how it looks: ns.MAP_OPTIONS)
	mapBoxOpen = false,     -- is that box open
	mapBoxAway = true,      -- a click anywhere else, or Esc, closes it
	mapHideList = true,     -- the game's own list of addons (the number under the calendar) is not shown beside the box
	mapBoxAngle = 215,      -- where on the edge its button is
	mapBoxPlaces = {},      -- where it was dragged to, for each layout of Edit Mode: name = { point, x, y }
	rollPlaces = {},        -- the same of the windows of a loot roll
	mapOrder = {},          -- the names of the buttons, in the order they came in
	-- our own minimap button
	minimap = true,
	minimapAngle = 275,
}

for _, o in ipairs(ns.MAP_OPTIONS) do ns.DEFAULTS[o.name] = o.default end

-- Ready looks: { id, { tr, en }, set = the settings it stands for }. Each names all of these, so that one look leaves
-- nothing of another behind; the colour only where the theme is one of its own, else the player's stays as it was.
-- What is behind the bars is not part of a look: the player picks it for each bar, and it goes with every colour.
local function look(theme, brightness, buttonFrame, endCaps, color)
	return { theme = theme, brightness = brightness, buttonFrame = buttonFrame, endCaps = endCaps, color = color }
end
ns.LOOKS = {
	{ "dark", { "Forever koyu", "Forever dark" }, set = look("dark", 0.30, "game", "game") },
	{ "bronze", { "Forever bronzu", "Forever bronze" }, set = look("bronze", 0.55, "game", "game") },
	{ "classic", { "Klasik", "Classic" }, set = look("bronze", 0.70, "classic", "gryphon") },
	{ "plunder", { "Korsan", "Pirate" }, art = "plunderstorm-actionbar-slot-border", set = look("bronze", 0.80, "plunder", "game") },
	{ "night", { "Gece mavisi", "Night blue" }, set = look("custom", 0.35, "game", "game", { r = 0.25, g = 0.45, b = 0.95 }) },
	{ "blood", { "Kan kırmızısı", "Blood red" }, set = look("custom", 0.35, "game", "wyvern", { r = 0.90, g = 0.15, b = 0.15 }) },
	{ "fel", { "Fel yeşili", "Fel green" }, set = look("custom", 0.35, "game", "game", { r = 0.35, g = 0.85, b = 0.20 }) },
	{ "plain", { "Çerçevesiz", "Frameless" }, set = look("dark", 0.20, "none", "game") },
	{ "game", { "Oyunun kendisi", "The game's own" }, set = look("off", 0.30, "game", "game") },
}

local function themed(db) return db.theme ~= "off" end

-- The pages of the window, one tab each.
ns.PAGES = { { "theme", { "Tema", "Theme" } }, { "skins", { "Skinler", "Skins" } }, { "bars", { "Barlar", "Bars" } },
	{ "frames", { "Çerçeveler", "Frames" } }, { "minimap", { "Minimap", "Minimap" } }, { "general", { "Genel", "General" } } }

-- One line per setting for the window, in the order shown. (What one bar and one unit frame can be told is above.)
--   kind "check"   a box                       kind "slider"  a number with "-" and "+" (min, max, step)
--   kind "choice"  one of `values` ({ value, { tr, en }, tip = { tr, en }, art = an atlas: the value is offered only where
--                  the game has it }); picture: tiles with this picture of each (PICTURES in Window.lua), else buttons
--   kind "color"   the colour of a theme of your own
--   head           a heading; page: the window's page for it and all that follows, up to the next `page`
--   key            where it is saved; "areas.unit" is db.areas.unit
--   needs          a function(db): is this line usable now
ns.SETTINGS = {
	{ page = "theme", head = { "Tema", "Theme" } },
	{ key = "theme", kind = "choice", values = {
		{ "off", { "Oyunun kendisi", "The game's own" },
			tip = { "Tema yok: her şey oyunun çizdiği gibi.", "No theme: everything as the game draws it." } },
		{ "dark", { "Koyu", "Dark" },
			tip = { "Çerçevelerin rengi alınır ve koyulaştırılır: nötr, koyu çerçeveler.", "The frames lose their colour and go dark: neutral, dark frames." } },
		{ "bronze", { "Forever bronzu", "Forever bronze" },
			tip = { "Oyunun kendi altın ve bronz renkleri kalır, yalnızca koyulaşır.", "The game's own gold and bronze stay, only darker." } },
		{ "class", { "Sınıf rengin", "Class colour" },
			tip = { "Çerçeveler sınıfının rengini alır.", "The frames take the colour of your class." } },
		{ "custom", { "Kendi rengin", "Your colour" },
			tip = { "Çerçeveler seçtiğin rengi alır. Rengi aşağıdaki kutudan seç.", "The frames take a colour you pick, with the box below." } },
	} },
	{ key = "brightness", kind = "slider", min = 0.10, max = 1, step = 0.05, percent = true, needs = themed, text = { "Parlaklık", "Brightness" },
		tip = { "Temalı çerçevelerin ne kadar parlak kalacağı.", "How bright the themed art stays." } },
	{ key = "color", kind = "color", needs = function(db) return db.theme == "custom" end, text = { "Kendi rengini seç", "Pick your colour" },
		tip = { "'Kendi rengin' temasının rengi.", "The colour of the theme 'Your colour'." } },
	{ head = { "Temanın uygulandığı yerler", "Where the theme applies" } },
	{ key = "areas.unit", kind = "check", needs = themed, text = { "Birim çerçeveleri", "Unit frames" } },
	{ key = "areas.elite", kind = "check", needs = themed, text = { "Hedefin elit ejderhası", "A target's elite dragon" },
		tip = { "Kapalıyken hedefin ve odağın portresindeki altın ve gümüş ejderha kendi renginde kalır. Senin elit çerçevenin ayarı: 'Çerçeveler', 'Oyuncu'.",
			"While this is off the gold and silver dragons on your target's and focus's portrait keep their colours. Your own elite frame: 'Frames', 'Player'." } },
	{ key = "areas.bars", kind = "check", needs = themed, text = { "Bütün barlar", "All bars" },
		tip = { "Aksiyon barları, çanta barı, mikro menü ve araç barı.", "The action bars, the bag bar, the micro menu and the bar of a vehicle." } },
	{ key = "areas.auras", kind = "check", needs = themed, text = { "Buff çerçeveleri", "Buff frames" } },
	{ key = "areas.hud", kind = "check", needs = themed, text = { "Ekrandaki modüller", "Modules on the screen" },
		tip = { "Sohbet, hasar sayacı, görev listesi, minimap, deneyim ve büyü barları, süre barları, grup yöneticisi.",
			"Chat, damage meter, quest list, minimap, experience and cast bars, timers, the raid manager." } },
	{ key = "areas.windows", kind = "check", needs = themed, text = { "Pencereler", "Windows" },
		tip = { "Oyunun bütün pencereleri ve sayfaları: karakter, çanta, büyü kitabı, görev, satıcı, müzayede, ayarlar...",
			"All of the game's windows and pages: character, bags, spellbook, quests, merchants, auctions, options..." } },

	{ page = "skins", head = { "Hazır görünümler", "Ready looks" } },
	{ get = function() return ns.getLook() end, set = function(v) ns.setLook(v) end, kind = "choice", picture = "look", values = ns.LOOKS },
	{ head = { "Düğme çerçevesi", "Button frame" } },
	{ key = "buttonFrame", kind = "choice", picture = "button", values = {
		{ "game", { "Forever", "Forever" } },
		{ "classic", { "Klasik kare", "Classic square" } },
		{ "plunder", { "Korsan", "Pirate" }, art = "plunderstorm-actionbar-slot-border" },
		{ "none", { "Çerçevesiz", "No frame" } },
	} },
	{ head = { "Ana barın uçları", "Ends of the main bar" } },
	{ key = "endCaps", kind = "choice", picture = "cap", values = {
		{ "game", { "Tarafına göre", "By your faction" } },
		{ "gryphon", { "Grifon", "Gryphon" }, art = "ui-hud-actionbar-gryphon-left" },
		{ "wyvern", { "Wyvern", "Wyvern" }, art = "ui-hud-actionbar-wyvern-left" },
	} },

	{ page = "bars", head = { "Bütün barlarda", "On every bar" } },
	{ key = "rangeTint", kind = "check", text = { "Menzil dışında kırmızı", "Red when out of range" },
		tip = { "Hedef menzil dışındayken düğmenin tamamı kırmızı olur, yalnızca tuş adı değil.",
			"The whole button goes red while the target is out of range, not only the key's name." } },
	{ key = "questListClear", kind = "check", text = { "Görev listesi üstlerine gelmesin", "Keep the quest list off them" },
		tip = { "Questie'nin görev listesi uzun görev adlarında genişleyip bir barın üstüne gelecekse yana kayar, daralınca yerine döner.",
			"Where a long quest name makes Questie's list so wide that it would lie on a bar, the list moves aside, and back when it is narrow again." } },
	{ key = "hideMacroNames", kind = "check", text = { "Makro adlarını gizle", "Hide macro names" } },
	{ key = "hideHotkeys", kind = "check", text = { "Tuş adlarını gizle", "Hide key names" } },

	{ page = "minimap", head = { "Şekil", "Shape" } },
	{ key = "mapShape", kind = "choice", values = {
		{ "round", { "Yuvarlak", "Round" }, tip = { "Oyunun kendi minimap'i.", "The game's own minimap." } },
		{ "square", { "Kare", "Square" }, art = "UI-HUD-ActionBar-Frame",
			tip = { "Köşeleri de gösterir. Çerçevesini aşağıdan seçersin.", "Shows the corners too. You pick its frame below." } },
		{ "large", { "Büyük kare", "Large square" }, art = "UI-HUD-ActionBar-Frame",
			tip = { "Daha büyük bir kare: bölge adı, saat ve takvim haritanın içinde, üst kenarında durur. Boyutu Düzenleme Modu'ndaki minimap boyutuyla değişir.",
				"A bigger square: the zone's name, the clock and the calendar are inside the map, at its upper edge. Its size goes with the minimap's in Edit Mode." } },
	} },
	{ head = { "Kare haritanın çerçevesi", "Frame of the square map" } },
	{ key = "mapFrame", kind = "choice", picture = "map", on = function() return ns.db.mapShape ~= "round" end, values = {
		{ "match", { "Düğmeler gibi", "Like the buttons" },
			tip = { "Skinler sayfasında seçtiğin düğme çerçevesine uyar, onu değiştirince bu da değişir. Forever düğmelerle halkanın metalidir.",
				"Goes with the button frame you picked on the Skins page, and changes with it. With the Forever buttons it is the ring's metal." } },
		{ "ring", { "Halka metali", "The ring's metal" }, art = "heavybronze-frame-basic",
			tip = { "Yuvarlak haritanın halkasıyla aynı metal, aynı kalınlık.", "The same metal as the round map's ring, and as thick." } },
		{ "diamond", { "Perçinli", "Studded" }, art = "UI-DiamondDialogBox-Border" },
		{ "bar", { "İnce", "Thin" }, tip = { "Oyunun aksiyon barlarının çerçevesi.", "The frame of the game's action bars." } },
		{ "classic", { "Klasik kare", "Classic square" } },
		{ "plunder", { "Korsan", "Pirate" }, art = "plunderstorm-actionbar-slot-border" },
		{ "none", { "Çerçevesiz", "No frame" } },
	} },
	{ head = { "Simge kutusu", "Icon box" } },
	{ key = "mapBox", kind = "check", text = { "Simgeleri kutuda topla", "Gather the icons in a box" },
		tip = { "Addonların minimap'in çevresine koyduğu düğmeler tek kutuda durur. Minimap'in kenarındaki çanta kutuyu açar ve kapatır.",
			"The buttons addons put round the minimap are in one box. The bag at the minimap's edge opens and closes it." } },
	{ key = "mapBoxAway", kind = "check", needs = function(db) return db.mapBox end, text = { "Dışına tıklayınca kapansın", "A click elsewhere closes it" },
		tip = { "Kutunun dışında bir yere tıklayınca ya da Esc'e basınca kutu kapanır. Kapalıyken yalnızca çanta kapatır.",
			"The box closes when you click anywhere outside it, or press Esc. Off, only the bag closes it." } },
	{ key = "mapHideList", kind = "check", needs = function(db) return db.mapBox end, text = { "Oyunun addon sayacını gizle", "Hide the game's addon counter" },
		tip = { "Takvimin altındaki sayı: tıklayınca addon listesi açılır. Kutu varken gerekmez. Minimap düğmesi olmayan bir addon yalnızca o listede olabilir.",
			"The number under the calendar, which opens a list of addons. With the box you do not need it. An addon without a minimap button may be in that list only." } },

	{ page = "general", head = { "Buff'lar ve deneyim", "Buffs and experience" } },
	{ key = "auraBorders", kind = "check", text = { "Buff'lara düğme çerçevesi", "Buffs in a button's frame" },
		tip = { "Buff simgelerin aksiyon düğmelerinin çerçevesini ve yuvarlak köşelerini alır.",
			"Your buff icons get the frame and the rounded corners of the action buttons." } },
	{ key = "plainStatus", kind = "check", text = { "Sade deneyim barı", "Plain experience bar" },
		tip = { "Deneyim ve itibar barı çentiksiz, yumuşak dolgulu, ucunda ışıkla. Sayılar ayrılmış ve yüzdeyle yazar. Kapalıyken oyunun kendi barıdır.",
			"The experience and reputation bar without ticks, with a smooth fill and a light at its end. Its numbers are grouped, with the percentage. Off: the game's own bar." } },
	{ key = "statusText", kind = "check", text = { "Deneyim sayıları hep görünsün", "Always show the experience numbers" },
		tip = { "Deneyim ve itibar barındaki sayılar fare üzerinde değilken de görünür.",
			"The numbers on the experience and reputation bar show without the mouse on it too." } },
	{ key = "hideXpPvp", kind = "check", text = { "Savaş alanında deneyim barı gizlensin", "No experience bar in battlegrounds" },
		tip = { "Savaş alanındayken deneyim barı ve onun yerine gelen boş onur barı görünmez, çıkınca geri gelir. Düzenleme Modu'nda ikisi de görünür.",
			"The experience bar, and the empty honor bar the game puts in its place, are not seen in a battleground. They come back when you leave. Edit Mode shows both." } },
	{ head = { "Pencereler", "Windows" } },
	{ key = "moveWindows", kind = "check", text = { "Pencereler sürüklenebilsin", "Windows can be dragged" },
		tip = { "Oyunun pencerelerini başlığından tutup sürükle: bıraktığın yerde kalır, sonraki açılışta da orada çıkar.",
			"Drag the game's windows by their title: they stay where you leave them, also the next time they open." } },
}

-- The school of the players' spells, for the cast bar (CastBar.lua): the IDs of all that are cast or channelled and not
-- physical. Written by tools/schools.py.
ns.SCHOOLS = {
	fire = "133 143 145 348 707 1094 1949 2120 2121 2941 2948 3110 3140 5676 5740 6219 6353 6366 7799 7800 7801 7802 8400 8401 " ..
		"8402 8422 8423 8444 8445 8446 10148 10149 10150 10151 10205 10206 10207 10215 10216 11366 11665 11667 11668 11677 " ..
		"11678 11683 11684 11762 11763 12505 12522 12523 12524 12525 12526 17919 17920 17921 17922 17923 17924 17951 17952 " ..
		"17953 18809 25306 25309 66842 66843 66844 401502 403629 412758 426320 428878 1237312 1237313 1293812 1293813",
	frost = "10 116 205 837 6141 7322 8406 8407 8408 8427 10179 10180 10181 10185 10186 10187 25304 412532 431655",
	shadow = "126 172 605 686 688 689 691 693 695 697 698 699 705 709 710 712 713 755 1088 1098 1106 1120 1122 2096 2362 3698 " ..
		"3699 3700 5138 5484 5699 5782 5784 6201 6202 6213 6215 6222 6223 6226 6358 7641 7648 7651 8092 8102 8103 8104 8105 " ..
		"8106 8129 8131 8288 8289 10874 10875 10876 10909 10911 10912 10945 10946 10947 11659 11660 11661 11671 11672 11675 " ..
		"11693 11694 11695 11699 11700 11703 11704 11725 11726 11729 11730 15407 17311 17312 17313 17314 17727 17728 17767 " ..
		"17850 17851 17852 17853 17854 17928 18540 18647 18807 20752 20755 20756 20757 23161 25307 25311 402668 413259 437169 " ..
		"1316697",
	arcane = "118 587 597 759 990 1510 2912 3044 3552 3561 3562 3563 3565 3566 3567 5116 5143 5144 5145 5504 5505 5506 6127 6129 " ..
		"6197 8416 8417 8949 8950 8951 9875 9876 10053 10054 10059 10138 10139 10140 10144 10145 10211 10212 10797 11416 " ..
		"11417 11418 11419 11420 12051 12824 12825 12826 14274 14281 14282 14283 14284 14285 14286 14287 14294 14295 15629 " ..
		"15630 15631 15632 18960 19296 19299 19302 19303 19304 19305 20736 25298 25345 28270 28271 28272 28612 400574 401417 " ..
		"412510 468766 1239696 1239697 1239699 1239700 1259705 1297659 1326079 1326080 1326081 1326082",
	nature = "136 331 332 339 403 421 529 547 548 556 740 913 915 930 939 943 959 982 1002 1062 1064 1513 1515 1978 2008 2637 " ..
		"2645 2860 2878 2908 3034 3043 3111 3661 3662 5176 5177 5178 5179 5180 5185 5186 5187 5188 5189 5195 5196 5627 6041 " ..
		"6196 6778 6780 8004 8005 8008 8010 8903 8905 8918 8936 8938 8939 8940 8941 8955 9750 9758 9852 9853 9856 9857 9858 " ..
		"9862 9863 9888 9889 9901 9912 10326 10391 10392 10395 10396 10466 10467 10468 10605 10622 10623 13542 13543 13544 " ..
		"13549 13550 13551 13552 13553 13554 13555 14279 14280 14326 14327 15207 15208 16914 17401 17402 18657 18658 19801 " ..
		"20484 20609 20610 20739 20742 20747 20748 20776 20777 25295 25297 25357 408120 408247 408474 409433 409493 409494 " ..
		"409495 415236 425728 425729 425730 425732 425733 425734 425735 425736 425737 1238214 1238215 1259686",
	holy = "585 591 596 598 635 639 647 724 984 996 1004 1026 1042 2006 2010 2050 2052 2053 2054 2055 2060 2061 2812 3472 6060 " ..
		"6063 6064 7328 9472 9473 9474 9484 9485 10318 10322 10324 10328 10329 10880 10881 10915 10916 10917 10933 10934 " ..
		"10955 10960 10961 10963 10964 10965 13819 14914 15261 15262 15263 15264 15265 15266 15267 19750 19939 19940 19941 " ..
		"19942 19943 19968 19980 19981 19982 20770 20772 20773 23214 24239 24274 24275 25292 25314 25316 27870 27871 402174 " ..
		"458856 1240720 1240721 1277455 1279399 1296534 1310911 1311590 1311595 1313348 1313349 1313350 1313351 1313352 " ..
		"1316995",
}
