<div align="center">

<img src="godot/assets/eigen/title/dsa2_title.png" alt="Title picture: Sternenschweif – Neu erträumt" width="640">

# Star Trail – Reimagined

***Sternenschweif – Neu erträumt:* a Godot port of *Realms of Arkania: Star Trail* (Attic, 1994)**

[**⬇ Download**](https://github.com/Furexus/sternenschweif-neu-ertraeumt/releases/download/v0.9.3.4/Sternenschweif-0.9.3.4.zip) · [Installation](ANLEITUNG.md#installation--step-by-step) · [Guide for veterans](VETERANEN.en.md) · [Report a bug](https://github.com/Furexus/sternenschweif-neu-ertraeumt/issues) · [🇩🇪 Deutsch](README.md)

Version 0.9.3.4 (beta) · Windows · English and German

</div>

The second part of the Northland Trilogy, rebuilt for modern computers: 16:9, a freely scalable window, a new interface
and many bugs of the original fixed – or, switch by switch, just the way it was in 1994.

<div align="center">
<img src="bilder/spiel_3d_ansicht.gif" alt="The party walks through a town in the rain" width="640">
</div>

> [!IMPORTANT]
> **You need the original game data. Nothing works without it.** The port contains no graphics, music or sounds of the
> original. You need your own, legally acquired copy, **version 1.02**, for example the
> [GOG release](https://www.gog.com/en/game/realms_of_arkania_star_trail_digital_deluxe_edition) (*Realms of Arkania: Star Trail – Digital Deluxe Edition*). Star Trail is commercial software,
> neither freeware nor abandonware.
>
> The port contains no program code of the original either. It is a functional re-implementation that reads the files of
> your installation on first start and builds its game data from them.

## Getting started

1. Install the original game (version 1.02).
2. Download `Sternenschweif-….zip` from [**Releases**](https://github.com/Furexus/sternenschweif-neu-ertraeumt/releases) and extract it.
3. Start `Sternenschweif.exe`, choose the folder of the original game and start the setup. This takes about 10 to 20
   minutes, once.

**Step by step: [installation guide](ANLEITUNG.md#installation--step-by-step)**

The language of the original texts depends on your game data: English data gives you English texts, German data German ones.
If you add both, you can switch.

## What's new?

Far too much to list everything, so here are the highlights. *(optional)* means you can turn it off in the options.

**You already know the original?** The [Guide for Star Trail Veterans](VETERANEN.en.md) explains in more detail what is new and how to trigger it:
weather, combat, magic, skills, travel and more (spoilers are collapsed).

### Interface and heroes

- **New 16:9 interface**, freely scalable in windowed mode, with tooltips for values and rules.
- **Redesigned hero creation:** choose any portrait or import your own, save and load heroes, and **import heroes from
  *Blade of Destiny***.
- **Redesigned inventory:** talents and spells at a glance; level-up points no longer have to be spent right away.
- **135 new portraits** at 64 × 64 pixels, each in a normal and a wounded version *(optional)*.
- **Three difficulty levels** plus custom values *(optional; the middle one matches the original)*.

### Combat

- **New combat interface** with a combat log, better enemy AI and many improvements, such as using items and picking them
  up during a fight.
- **18 new creatures with their own sprites** *(optional)*, from wild boar to mammoth. Including the pack donkey, that is
  19 figures and 2,231 frames.
- **New battlefields** *(optional)*: 173 motifs, from fir trees to powder kegs, and 17 wall styles – more than 1,200
  graphics in total.
- **New visuals for 55 combat spells** *(optional)*, plus new effects, so that hardly any spell is useless.
- **3D dice** for checks and combat rolls *(optional)*.

<div align="center">
<img src="bilder/mammut_animationen.gif" alt="Mammoth animations from four directions" width="420">
<br><em>One of the new creatures: the mammoth</em>
<br><br>
<img src="bilder/kampffelder.png" alt="Six battlefields with trees, rocks, streams and houses">
<br><em>Battlefields with new decorations</em>
</div>

### World and adventure

- **41 new events** and **224 reworked original events** *(optional)*: talents and spells that used to be useless now have
  a purpose, and there are new items, more adventure points and better rewards.
- **New game mechanics** *(optional)*, such as tavern brawls and a pack donkey.
- **Shader-based weather:** rain, thunderstorms and snow in the 3D view and in combat.
- **71 new sounds and ambient sounds** *(optional)* on top of the 92 sound effects of the original, each with its own
  volume.

### Rules

- **Many bugs and exploits fixed**, classes rebalanced (e.g. druid and witch).
- **Modern or original – your choice:** 128 rule switches change individual game mechanics. If you want Star Trail as close
  to 1994 as possible, set them all to “DSA2”.

## Status: version 0.9.3.4 (beta)

A bot plays through the main story from start to finish; no human has done so completely yet. Expect bugs, and
**please report them under [Issues](https://github.com/Furexus/sternenschweif-neu-ertraeumt/issues)** – but never attach original game files or `nlt.pck`.

Not included yet:

- a 4:3 retro mode with the old interface, and the classic combat interface in 16:9,
- an intro telling the story so far (*Blade of Destiny*),
- exporting saved games to *Shadows over Riva*,
- final polish of the portraits, the talent and spell additions and, above all, the balancing,
- evenly matched volumes for the new sounds (until then, use the advanced sound menu),
- fewer, better grouped switches.

## For modders and tinkerers

With the full repository and the engine [Godot 4.4](https://godotengine.org/download/archive/4.4-rc1/) (developed with 4.4 rc1), you can edit almost everything. You need
the original data for this, too.

- **Fights, enemies, items and buildings** as Godot resources and scenes; maps as tile maps with triggers.
- **Event editor:** a graphical editor for all events and conversations that runs locally in your browser, without
  internet access. Start it with `python tools/ereignis_editor/server.py`. Where an event is triggered is set in Godot.
- **Graphics and animations**, including the animations inside buildings.
- **Pipeline:** the Python tools in `tools/` turn the original data into everything Godot needs
  (`python tools/godot_export.py`). For development, put the original files into `gamedata/` and `CD/`.

Code comments and tool messages are in German.

## Licence and rights

- **Program code:** MIT licence, see [LICENSE](LICENSE).
- **Not MIT:** all events and conversations, including the new ones and all translations, because they use names and terms
  from the world of *The Dark Eye* (*Das Schwarze Auge*). The same applies to all other names, terms and texts from that
  world.
- **Screenshots** in `bilder/` show the running game and therefore also graphics of the original (© Attic). They are for
  illustration only and not covered by the MIT licence.
- **Third-party content** (fonts, sounds): see [CREDITS.md](CREDITS.md) (German) and the port credits in the game.
- “Das Schwarze Auge” is a registered trademark of Ulisses Spiele GmbH, Waldems. *Star Trail* © Attic Entertainment
  Software, 1994. This is an unofficial fan project and is not affiliated with the rights holders.
