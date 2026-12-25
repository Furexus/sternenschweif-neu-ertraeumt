# Changelog

*[Deutsche Fassung](CHANGELOG.md)*

All notable changes per version, newest first. The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Ready-made packages are available under [Releases](https://github.com/Furexus/sternenschweif-neu-ertraeumt/releases).

## [0.9.1.11] – 2026-12-25

Another thorough comparison with the original. Some fights and traps are a little harder as a result, many tests a little easier.

### Fixed

- **Who goes first:** In ambushes while travelling, in wilderness camps and in some fixed fights the enemies have the first round, as in
  the original.
- **Line-up:** In about 20 fights archers, spellcasters and leaders start further back instead of right in front of the heroes.
- **Obstacles:** You can no longer walk through bushes, trees, chests and statues, over the edges of bridges or the railing of the gallery
  in the dwarven pit. Chests are opened from the square in front of them, as before.
- **Narrow misses:** At about 35 more places (pits, secret doors, swimming, sneaking …) a test missed by one point counts as a success, as
  in the original. The switch for this is still in the options.
- Dwarven pit: 13 traps and accidents deal their full damage; searching a grave without an axe wakes an undead dwarf; the events at the
  altar, the cistern and the water wheel run as they should.
- Temple of the Nameless One: The portcullis can be lifted while a second party holds the hooks. Without a second party it can be lifted
  anyway, so nobody gets trapped. Garden tools and jugs behave as in the original.
- Blood Peaks: Wells, dirt and stench take effect again after 24 hours instead of only once in the whole game.
- Travel: After a night at the inn the boat in Svellmia and Norhus is still on offer, the ferry in Hilvalla always is. The second spear can
  also be used for hunting. At the castle ruin the diary entry is written on arrival.
- Kvirasim: After the introduction the party is already seated at a table and is not asked again where to sit.

## [0.9.1.10] – 2026-12-25

### Fixed

- **Blood Peaks:** Guard posts only attack on their own squares, no longer on every step anywhere on the level.
- **Game menu opened from the town options:** Questions ("Really start a new game?") are on top of the menu again and can be closed with
  Esc or a right click.
- Dwarven pit: Entering the pool is checked every time you approach it, not only the first time.
- Temple of Phex: A fight also starts on the squares in front of the statue, not only when looking at the chest.
- Lowangen: Two lodgings have a free room on some days; until now they were always full.
- Lowangen: An honest report to Master Eolan is possible again.
- Boat trip on the Svellt: The leak and the ambush only happen on the first trip.
- Tjolmar: In the street event about "Bengram", the heroes with the worst rolls are hit.
- An arrow key that ends the pause no longer moves the party.

## [0.9.1.9] – 2026-12-25

### Added

- **Updates inside the game:** “Check for updates” in the main menu looks for a new version, shows what has changed and downloads
  only the parts that differ instead of the whole package. If you like, the game checks by itself when it starts.
- **Extended battlefields (experimental, off by default):** landscape, town and rooms continue around the battlefield and fill
  the whole picture. The edge is shown by darkening, a red line or both (options, “Rules” page, combat).
- All changes are now collected in `CHANGELOG.en.md`.

### Changed

- If you pick a fight in a tavern and get thrown out, you cannot enter it again for a day.
- Name and class in the inventory sit slightly lower.

### Fixed

- Buttons and slots below or next to an open window no longer react to the mouse.
- With the pack donkey unfolded in the inventory, items no longer end up in the body slots behind it by accident.

## [0.9.1.8] – 2026-12-24

### Fixed

- Setup now detects the Steam edition (Realms of Arkania 2 – Star Trail Classic, German version). Previously it aborted with
  “DSA2_CD1.cue and DSA2_CD2.cue are missing”.
- Other disc images (.bin/.cue) of the same CDs are more likely to be detected as well.

## [0.9.1.7] – 2026-12-24

### Changed

- The setup is about 30 % faster.

## [0.9.1.6] – 2026-12-24

### Fixed

- The setup no longer needs Git to be installed (it stopped at 68 % with “WinError 2”).

## [0.9.1.5] – 2026-12-23

First public version.
