# Changelog

## Unreleased

- **No addon counter under the calendar:** the game's number there opens a list of the same addons as the bag at the
  minimap's edge, so it is hidden while the bag is there. To have it back, untick *Hide the game's addon counter* on the
  Minimap page.

## 0.1.3

- **Themes for the portrait,** for you, your target, your focus and your party: *Joined* (new, and on by default), *Square*,
  *Medallion*, *Jewel* and *Vine*, all in the game's own art. In each the portrait stands on the end of the bars, a little
  higher or level with them, so the frame is one piece. *Game's own* is the frame as it was. Where there is a dragon (your
  elite frame, elite and rare targets) the portrait is always round.
- **A size and a height for the portrait alone:** 50% to 200%, and up or down by 30, while the bars stay as they are. The
  level, the faction icon, the combo points, the dragon and the glow of a fight go with it. While *You and your target
  together* is on, your target's portrait follows yours.
- **The faction icon is in front of the level** on every frame, and higher. On a target it was hidden behind it.
- **Your party in the same themes,** picked on its own: no empty piece between the portrait and the bars any more, the members
  stand closer together, and the medallion shows each one's level.
- **Your target's cast bar is part of the frame,** so you see in time what to interrupt: right under the mana bar and as wide,
  with the seconds left in it, in front of everything. The buffs move down while it is there. The game puts it under the
  buffs, where the action bars could hide it. Your focus's too. Both have a box of their own in Edit Mode, to drag them
  anywhere.
- **The background has the corners of its metal frame:** behind an action bar and the minimap box the stone stuck out of the
  cut corners.
- **Four backgrounds for your party, each rounded or square:** the game's own (the one you begin with), *Metal edge*,
  the stone and metal of the action bars, *Carved*, the frame of Forever's windows, and *Shadow*, a dark shade that fades away
  at its sides. The round corners are beside the portraits, as in the game, or at the end of the bars. A setting says how far
  it reaches past the members.
- **A click on a member targets them with *Show Background* on, too:** the game's own background, out of sight behind ours,
  could take the clicks.
- **The box of the minimap's icons closes by itself:** a click anywhere outside it, or Esc. To have it stay open until you
  click the bag, untick *A click elsewhere closes it* on the Minimap page.
- **No experience bar in a battleground:** it comes back when you leave. The honor bar the game puts in its place is not shown
  either while there is nothing in it. A box on the General page shows them there again.
- **Edit Mode in a battleground:** no Lua error when it opens. The game hides the place of some of a target's pieces there, and
  the boxes hung from them. A box whose place is hidden is not shown for as long, and the others no longer stay away with it.
- **A frame's settings have a part for the portrait:** the class icon and the elite frame moved there from *Look*.

## 0.1.2

- **Crossed swords beside a frame while its player is in combat:** yours, your target's and your focus's, with the game's own
  picture. In PvP you see at a glance whether the one you look at is in combat. A creature has none. Each frame has a box
  for it (*Combat icon*) and a size, 50% to 250%.
- **A frame's settings have a part for combat:** the glow round the frame moved there from *Look*, next to the new icon.

## 0.1.1

- **Your health bar stays tall in a fight.** Where the game drew your frame anew during a fight (entering or leaving a
  vehicle, a third bar that comes or goes, a `/reload`) the health bar was the game's short one until the fight ended,
  without the red that warns you of low health. The game lets no addon move that bar in a fight, so one of ours now stands
  over it, in the same colour and with the red, until the fight ends. A taller mana bar comes back after the fight.

## 0.1.0

The first version, for WoW Forever 1.60.1.

- **Themes.** Dark, Forever bronze, your class colour or a colour of your own, with a brightness slider. The theme colours
  the art of the game's frames: the unit frames, the action buttons' edges, the main bar's art, dividers and end caps, the
  buff frames, the experience bar's frame and the minimap's edge. Each of these areas can be left out.
- **All of the game's bars in the theme:** the bag bar, the micro menu, a vehicle's bar and the cast bars too. The gold and
  silver dragons of elites and rare creatures keep their colours unless their box is ticked.
- **Each action bar on its own:** the game's picture in the empty boxes on or off, the stone of the game's windows behind
  the whole bar on or off, how solid each of the two is, and the gap between the boxes (0 to 30). For one bar or for all of
  them at once, in the window and in Edit Mode under the bar you click. A ready look or another theme leaves them as they are.
- **The quest list keeps off the bars:** where a long quest name makes Questie's list so wide that it would lie on an action
  bar, the list moves aside, and back when it is narrow again.
- **Skins:** ready looks in one click, four button frames, a gryphon or a wyvern at the ends of the main bar.
- **A whole elite frame for yourself:** the game's dragon round your portrait (gold or silver, with or without wings) and all
  the metal of the frame in the same gold or silver, or both in the theme's colour.
- **The name inside the health bar** of you, your target and your focus: a bar twice as tall with the name in it. The bar of
  mana, rage or energy can be taller too, up to 200%, downwards and with the foot of the frame, also on the party frames.
  Between the two bars there is nothing, a thin line or the frame's own border.
- **Health at a glance:** a bright bar with a light at its end over a nearly black ground, which turns red when little is left.
- **A fight glows round the whole frame** in place of the game's line through the bar; a rest and a threat do too.
- **Party frames in the shape of your own frame**, with debuffs beside them, incoming healing, threat, role, ready check and a
  fade out of range. They stand where Edit Mode has the party; turned off, the game's own are back. With *Show Background* of
  the party ticked in Edit Mode the stone of the game's windows is behind them, as long as the party is and as solid as you set it.
- **The spell on the cast bar:** its icon and the seconds left, for you, your target and your focus.
- **You and your target as a pair:** one size for both (50% to 250%), and a place typed as numbers that keeps them level.
- **The windows of a loot roll can be moved** in Edit Mode, where the game has no box for them.
- The box for the icons of addons lies over the quest list, also Questie's, not under its lines.
- **A plain experience bar:** no ticks, a smooth fill with a light at its end, grouped numbers and the percentage.
- **A square minimap**, if you like, in a frame that goes with your buttons or one of six others, and **a box for the icons of addons** that a bag at the minimap's edge opens.
- **The game's windows can be dragged** by their title and stay where they are left, also where a page of the window lies
  over the title (character, sending mail, the group finder). A button puts them all back.
- **The windows of other addons follow the theme** where they are built from the game's window frame.
- **Windows in the theme.** All of the game's windows and their pages: borders, title bars, tabs, dividers, input boxes,
  menus and scroll bars follow the theme. Nothing is drawn again; icons, parchment, red buttons and the map stay as they are.
- **The modules on the screen too:** the chat (tabs, buttons, scroll bar, the box to write in), the damage meter, the quest
  list's headers, timers, the raid manager. The chat's background keeps the colour you gave it in the game.
- **Unit frames, each on its own.** You, your target, your focus, the target of each, your pet and your party have their
  own settings: health bar in the class colour, creatures by their reaction (red, yellow, green; grey when tapped by
  someone else), name in the class colour, the class icon as the portrait, opacity, and pieces that can be hidden (name,
  level, glow, resting icon, numbers on the portrait, PvP icon, the strip behind a target's name, the corner ornament).
- **Set in Edit Mode**, in windows that follow the theme. A unit frame's settings are under the game's own when you click the frame in Edit Mode, in
  parts of which one is open at a time, and never below the edge of the screen. The target
  of your target and of your focus get a box of their own there, with magnets, and a size (50% to 250%) and place. A button
  in PWui's window opens Edit Mode.
- **Out of range, the whole action button is red.** Macro names and key names can be hidden.
- **Your buffs in the action buttons' frame**, with their rounded corners.
- **The numbers on the experience / reputation bar stay shown.**
- **A settings window** (`/pwui`, the minimap button, the addon list) with six pages: Theme, Skins, Bars, Frames, Minimap,
  General. Its numbers can be typed.
- **For other addons:** `PWui.Dark(texture, area)`, `PWui.Color(area, r, g, b)`, `PWui.Window(frame)`, `PWui.Tint(area)`,
  `PWui.OnChange(fn)`, `PWui.ClassColor(unit)`, `PWui.IsDark()`.
