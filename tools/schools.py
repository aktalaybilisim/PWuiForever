"""Which school the spells of the players are of, for the cast bar's background: writes ns.SCHOOLS in Data.lua, out of the
tables of the installed game (SkillLineAbility, SpellMisc). The game tells addons no school, only which spell it is.

    python tools/schools.py          after a patch with new spells

In it: every spell of a skill that is cast or channelled and not physical. One of two schools counts as the first of ORDER.
"""
import io
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "gallery"))
import game_art

DATA = os.path.join(HERE, "..", "PWuiForever", "Data.lua")
ORDER = (("fire", 4), ("frost", 16), ("shadow", 32), ("arcane", 64), ("nature", 8), ("holy", 2))
CHANNELLED = 0x44  # of the second attributes


def main():
    game = game_art.Casc("wowf")
    misc = {r[-1]: r for r in game_art.table(game.get(1003144)).values()}
    lists = {name: [] for name, _ in ORDER}
    for spell in sorted({r[4] for r in game_art.table(game.get(1266278)).values()}):
        r = misc.get(spell)
        if not r or r[2] == 1 and not r[0] >> 32 & CHANNELLED:  # (1: no time to cast)
            continue
        name = next((n for n, bit in ORDER if r[6] & bit), None)
        if name:
            lists[name].append(spell)
    out = ["ns.SCHOOLS = {"]
    for name, _ in ORDER:
        lines, line = [], ""
        for spell in lists[name]:
            if len(line) > 110:
                lines, line = lines + [line], ""
            line += "%d " % spell
        lines.append(line.rstrip())
        out.append('\t%s = "%s",' % (name, '" ..\n\t\t"'.join(lines)))
    text = io.open(DATA, encoding="utf-8", newline="").read()
    new, n = re.subn(r"ns\.SCHOOLS = \{\n(?:.*?\n)?\}", lambda _: "\n".join(out + ["}"]), text, flags=re.S)
    assert n == 1, "no ns.SCHOOLS in Data.lua"
    io.open(DATA, "w", encoding="utf-8", newline="").write(new)
    print({name: len(v) for name, v in lists.items()})


main()
