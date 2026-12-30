local ADDON, ns = ...

ns.VERSION = "0.1.3"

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
ns.FRAME_OPTIONS = {
	{ name = "size", kind = "slider", min = 0.5, max = 2.5, step = 0.05, percent = true, default = 1, on = MAIN,
		text = { "Boyut", "Size" },
		tip = { "Çerçevenin tamamının boyutu, Düzenleme Modu'ndaki boyutunun üstüne. Pet çerçevesinin ve büyü barının kendi boyutu değişmez.",
			"The size of the whole frame, on top of its size in Edit Mode. The pet frame and the cast bar keep their own." } },
	{ name = "together", kind = "check", default = true, on = PAIR,
		text = { "Oyuncu ve hedef birlikte", "You and your target together" },
		tip = { "Açıkken birinin boyutunu, portresini, mana barının yüksekliğini ya da ortaya uzaklığını değiştirince öbürününki de aynı olur.",
			"While this is on a new size, portrait, mana bar or distance from the middle for one of the two is the other's too." } },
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
		tip = { "Çerçevenin ne kadar görünür olduğu.", "How solid the frame is." } },
	{ name = "bigHealth", bars = true, kind = "check", default = true, all = true, on = MAIN,
		text = { "İsim can barının içinde", "Name inside the health bar" },
		tip = { "Can barı ismin üstüne kadar uzar: iki kat yüksek olur, isim de içinde yazar. Kapalıyken isim oyunun kendi şeridinde durur.",
			"The health bar reaches up over the name: it is twice as tall and the name stands in it. Off: the name is in the game's own strip." } },
	{ name = "manaTall", bars = true, kind = "slider", min = 1, max = 2, step = 0.1, percent = true, default = 1,
		on = { player = true, target = true, focus = true, party = true },
		needs = function(cfg) return cfg.bigHealth ~= false and cfg.own ~= false end,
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
		needs = function(cfg) return cfg.bigHealth ~= false and cfg.own ~= false end,
		text = { "Az canda kırmızı uyarı", "Red when health is low" },
		tip = { "Can yarının altına inince barın boş kısmı kızarmaya başlar, çeyrekte iyice kırmızıdır. Hedefte ve odakta yalnızca dostlar için. İsim can barının içindeyken çalışır.",
			"Below half of the health what is empty of the bar turns red, at a quarter it is all red. Of a target and a focus only for friends. Works while the name is inside the health bar." } },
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
		needs = function(cfg) return not (cfg.classHealth and (cfg.bigHealth or cfg.own)) end,
		text = { "İsim sınıf renginde", "Name in the class colour" },
		tip = { "Bir oyuncunun ismi sınıfının rengini alır. Sınıf rengindeki can barının içinde isim hep beyazdır, yoksa okunmaz.",
			"A player's name takes the colour of their class. Inside a health bar in the class colour the name is always white, or it could not be read." } },
	{ name = "between", bars = true, kind = "choice", default = "none", on = { player = true, target = true, focus = true, party = true },
		needs = function(cfg) return cfg.bigHealth ~= false and cfg.own ~= false end,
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
		text = { "Portre teması", "Portrait theme" },
		tip = { "Portrenin çerçevesi ve barlarla nasıl birleştiği. Hepsi oyunun kendi görselleridir. Ejderhalı bir çerçevede (senin elit çerçeven, elit ve nadir hedefler) portre hep yuvarlaktır.",
			"The frame of the portrait and how it is joined to the bars, all in the game's own art. Where there is a dragon (your elite frame, elite and rare targets) the portrait is always round." },
		values = {
			{ "joined", { "Bütünleşik", "Joined" }, tip = { "Oyunun yuvarlak portresi, barların ucuna oturur ve biraz yukarıdadır.", "The game's round portrait, set on the end of the bars and a little higher." } },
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
		tip = { "Portrenin barlara göre yüksekliği: artı yukarı, eksi aşağı. 0 temanın kendi yeridir.", "How high the portrait stands next to the bars: plus is up, minus is down. 0 is the theme's own place." } },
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
	{ name = "castIcon", kind = "check", default = true, all = true, cast = true, on = MAIN,
		text = { "Yapılan büyünün simgesi", "Icon of the spell being cast" },
		tip = { "Büyü barının solunda, aksiyon düğmelerinin çerçevesinde yapılan büyünün simgesi.",
			"The icon of the spell left of the cast bar, in the frame of the action buttons." } },
	{ name = "castSize", kind = "slider", min = 0.5, max = 2.5, step = 0.05, percent = true, default = 1, cast = true, on = MAIN,
		needs = function(cfg) return cfg.castIcon end, text = { "Simgenin boyutu", "Size of the icon" } },
	{ name = "castTime", kind = "check", default = true, all = true, cast = true, on = MAIN,
		text = { "Büyünün kalan süresi", "Time left of the cast" },
		tip = { "Büyü barının sağında, bitmesine kaç saniye kaldığı.", "Right of the cast bar: how many seconds are left." } },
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
		text = { "İsim şeridini gizle", "Hide the strip behind the name" },
		tip = { "İsmin arkasındaki, tutuma göre renklenen şerit.", "The strip behind the name that is coloured by reaction." } },
	{ name = "hideCorner", kind = "check", default = false, on = { player = true },
		text = { "Portre köşe süsünü gizle", "Hide the portrait's corner ornament" } },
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
	{ "cast", { "Büyü barı", "Cast bar" }, tip = { "Yapılan büyünün simgesi, kalan süresi ve barın yeri.", "The icon of the spell being cast, the time left and where the bar is." } },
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
	{ name = "gap", kind = "slider", min = 0, max = 30, step = 1, default = 6,
		needs = function(bar) return bar.ownGap end, text = { "Kutuların arası", "Gap between the boxes" } },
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
	auraBorders = true,     -- your buffs in the frame of the game's action buttons, with its rounded corners
	-- windows
	moveWindows = true,     -- every window can be dragged
	windows = {},           -- where they were left: name = { x, y } of the top left corner, in the screen's units
	-- experience and reputation
	plainStatus = true,     -- the experience / reputation bar without ticks: a smooth fill, a light at its end, numbers that read well
	statusText = true,      -- the numbers on it always, not only under the mouse
	hideXpPvp = true,       -- no experience bar in a battleground
	-- the minimap
	mapShape = "round",     -- "round" as the game has it, or "square"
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
	} },
	{ head = { "Kare haritanın çerçevesi", "Frame of the square map" } },
	{ key = "mapFrame", kind = "choice", picture = "map", on = function() return ns.db.mapShape == "square" end, values = {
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
