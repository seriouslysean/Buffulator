"""Generate Data/Seed.lua from Blizzard's data tables for one game build.

Inputs: a folder of CSV exports from wago.tools for the build, not committed:
  for t in SpellName SpellLevels SkillLineAbility SpellMisc SpellDuration SpellEffect; do
    curl -fsS "https://wago.tools/db2/$t/csv?build=<build>" -o "<folder>/$t.csv"; done

Usage: python3 -I tools/seed.py <folder> <build> [--allow-changes]
Refuses to drop or change an entry already in Data/Seed.lua unless --allow-changes is given, so an
export cut short cannot ship.
"""
import csv
import os
import re
import sys

# Rank 1 of each buff, in the order the buff key offers them, and rank 1 of the group buff that covers it
# (the game refuses the single buff on someone who has the group one). The other ranks are the spells a
# class trainer teaches on the same skill line under the same name, ordered by the level they are learned at.
ROOTS = (
    ("MARK_OF_THE_WILD", 1126, 21849),
    ("THORNS", 467, None),
    ("ARCANE_INTELLECT", 1459, 23028),
    ("POWER_WORD_FORTITUDE", 1243, 21562),
    ("DIVINE_SPIRIT", 14752, 27681),
    ("SHADOW_PROTECTION", 976, 27683),
    ("BLESSING_OF_KINGS", 20217, 25898),
    ("BLESSING_OF_MIGHT", 19740, 25782),
    ("BLESSING_OF_WISDOM", 19742, 25894),
)

# SpellEffect: Effect 6 applies an aura; EffectAura 15 is a damage shield, which hurts a melee attacker.
APPLY_AURA, DAMAGE_SHIELD = "6", "15"

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Data", "Seed.lua")


def rows(folder, table):
    with open(os.path.join(folder, table + ".csv"), newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def build(folder):
    names = {r["ID"]: r["Name_lang"] for r in rows(folder, "SpellName")}
    levels = {r["SpellID"]: int(r["BaseLevel"]) for r in rows(folder, "SpellLevels") if r["DifficultyID"] == "0"}
    taught = rows(folder, "SkillLineAbility")
    skill_of = {r["Spell"]: r["SkillLine"] for r in taught}
    def ranks(key, root):
        root = str(root)
        if root not in skill_of:
            sys.exit("seed: %s (%s) is not taught by any skill line" % (key, root))
        found = [r["Spell"] for r in taught
                 if r["SkillLine"] == skill_of[root] and names.get(r["Spell"]) == names[root]]
        return [int(s) for s in sorted(found, key=lambda s: (levels.get(s, 0), int(s)))]

    buffs, covers = {}, {}
    for key, root, group in ROOTS:
        buffs[key] = ranks(key, root)
        covers[key] = ranks(key, group) if group else []

    durations = {r["ID"]: r for r in rows(folder, "SpellDuration")}
    index_of = {r["SpellID"]: r["DurationIndex"] for r in rows(folder, "SpellMisc") if r["DifficultyID"] == "0"}
    effects = {}
    for r in rows(folder, "SpellEffect"):
        if r["DifficultyID"] == "0":
            effects.setdefault(r["SpellID"], set()).add((r["Effect"], r["EffectAura"]))

    def lasts(key):
        found = set()
        for spell in buffs[key]:
            duration = durations.get(index_of.get(str(spell)))
            if duration is None or duration["DurationPerLevel"] != "0":
                sys.exit("seed: %s (%s) has no fixed duration" % (key, spell))
            found.add(int(duration["Duration"]))
        if len(found) != 1:
            sys.exit("seed: %s ranks last different times %s" % (key, sorted(found)))
        return found.pop()

    length = {key: lasts(key) for key, _, _ in ROOTS}
    longest = max(length.values())
    short = {key: buffs[key] for key, _, _ in ROOTS if length[key] < longest}
    def shield(key):
        for spell in buffs[key]:
            if str(spell) not in effects:
                sys.exit("seed: %s (%s) has no effects" % (key, spell))
        return all(effects[str(s)] == {(APPLY_AURA, DAMAGE_SHIELD)} for s in buffs[key])

    shields = {key: buffs[key] for key, _, _ in ROOTS if shield(key)}
    return buffs, covers, short, shields


def existing():
    if not os.path.exists(OUT):
        return {}
    entries = {}
    table = None
    for line in open(OUT, encoding="utf-8"):
        start = re.match(r"ns\.(\w+) = \{$", line)
        entry = re.match(r"\t(\w+) = \{ ?([\d, ]*) ?\},$", line)
        if start:
            table = start.group(1)
        elif entry:
            entries[(table, entry.group(1))] = [int(n) for n in entry.group(2).split(",") if n.strip()]
    return entries


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    folder, build_id = sys.argv[1], sys.argv[2]
    buffs, covers, short, shields = build(folder)
    new = {("RANKS", key): ids for key, ids in buffs.items()}
    new.update({("GROUP_RANKS", key): ids for key, ids in covers.items()})
    new.update({("SHORT", key): ids for key, ids in short.items()})
    new.update({("SHIELDS", key): ids for key, ids in shields.items()})
    old = existing()
    if "--allow-changes" not in sys.argv:
        for key, ranks in old.items():
            if new.get(key) != ranks:
                sys.exit("seed: %s would change from %s to %s; rerun with --allow-changes"
                         % (key, ranks, new.get(key)))
        # A new short or shield entry changes who is offered what.
        for key in new:
            if key[0] in ("SHORT", "SHIELDS") and key not in old:
                sys.exit("seed: %s would be added; rerun with --allow-changes" % (key,))
    def ids(spells):
        return "{ %s }" % ", ".join(str(s) for s in spells) if spells else "{}"

    lines = [
        "-- Generated by tools/seed.py from Blizzard's data tables, build %s. Do not edit by hand." % build_id,
        "local _, ns = ...",
        "",
        "-- Buff -> its ranks' spell IDs, lowest rank first.",
        "ns.RANKS = {",
    ]
    for key, _, _ in ROOTS:
        lines.append("\t%s = %s," % (key, ids(buffs[key])))
    lines.append("}")
    lines.append("")
    lines.append("-- Buff -> the group buff ranks that cover it.")
    lines.append("ns.GROUP_RANKS = {")
    for key, _, _ in ROOTS:
        lines.append("\t%s = %s," % (key, ids(covers[key])))
    lines.append("}")
    lines.append("")
    lines.append("-- Buff -> its ranks, for a buff that lasts less than the longest one here.")
    lines.append("ns.SHORT = {")
    for key, _, _ in ROOTS:
        if key in short:
            lines.append("\t%s = %s," % (key, ids(short[key])))
    lines.append("}")
    lines.append("")
    lines.append("-- Buff -> its ranks, for a buff whose every effect is a damage shield.")
    lines.append("ns.SHIELDS = {")
    for key, _, _ in ROOTS:
        if key in shields:
            lines.append("\t%s = %s," % (key, ids(shields[key])))
    lines.append("}")
    with open(OUT, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
