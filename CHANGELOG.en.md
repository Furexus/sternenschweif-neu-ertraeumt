# Changelog

*[Deutsche Fassung](CHANGELOG.md)*

All notable changes per version, newest first. The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Ready-made packages are available under [Releases](https://github.com/Furexus/sternenschweif-neu-ertraeumt/releases).

## [0.9.3.6] – 2026-12-28

### Fixed

- **Dungeons:** Levers, rat holes, fungal growth and one exit could disappear behind their wall. They are now always visible.
- **3D view:** Houses, doors and furnishings were mirrored, so the writing on signs ran backwards, for example. A new setup gets this right by itself. If
  you have already set up the game, you need to do it once more: quit the game, delete the file `nlt.pck` in the folder `%APPDATA%\Sternenschweif`, start
  the game and select your original data again. This is optional; saved games and settings are kept.

## [0.9.3.5] – 2026-12-26

### Fixed

- **Camping in towns and dungeons:** The game asks again how many hours the party should sleep (at least three, at most until 8 o'clock), and the heroes
  recover accordingly. Until now, a quiet night there restored only a few LE. If a thief shows up, nobody recovers, as in the original.
- **Praiodan:** With him in the party, a quiet night in camp now has the same consequences as in the original.
- **Game menu:** Double-clicking “Options” or pressing Esc during the page transition no longer displaces the pages. Esc now closes the menu even if an event
  window is waiting below it. Dice windows no longer appear on top of the menu; the game holds the check until the menu is closed.
- **Key bindings:** Esc cancels the input instead of being assigned itself.
- **Quick load:** Opening the automap at the very same moment could leave the game unresponsive.
- **Character creation:** Buttons behind the context menu no longer light up.
- **Chests:** After many attempts, the text showed “%s” instead of the name.

## [0.9.3.4] – 2026-12-26

### Changed

- **Class selection shows all classes:** Behind the available ones, all others appear darkened, the best match first, each with the values that are still
  missing. Click one to see what to redistribute and whether swapping values is enough.
- **Attributes:** Life energy, astral energy, endurance and magic resistance are right below the attributes instead of at the bottom edge, the rows have more
  space, and all numbers line up.

## [0.9.3.3] – 2026-12-26

### Added

- **A whole ship:** The fight on board now takes place on a proper ship with bow, hull, mast and sail, dinghy, cargo hatch, ballistas, cabin and
  quarterdeck. Mast and sail stand behind the battlefield and never cover a figure.
- **Terrain around the battlefield:** Rock ledges, slopes and meadows run through the landscape in free shapes.
- **Large scenery:** rock massifs, groves, lakes, ruins, a stone circle and the skeleton of a giant beast. Some of the smaller ones also stand on the
  battlefields themselves.

### Changed

- **Calmer surroundings:** A few large things and plenty of open ground instead of many small objects; only now and then is there more. If the battlefield
  has many trees, the forest continues all around.
- **Character creation:** Undo and redo for every step, right back to the beginning (arrows at the top, Ctrl+Z and Ctrl+Y). Repeating the same roll gives the
  same result.
- **Classic step by step:** If you like, creation starts with a single button, asks for every roll which attribute it is for, and then leads you with “Continue”
  through class, combat values, skills, spells, portrait and name. You are asked after the “New game” screen (first choice: modern);
  you can switch right below the die or in the options.
- **Why does it not work?** If something cannot be raised or shifted, its plus stays visible in grey; click it or hover over it to see the reason.
- If no class is available, the game shows which one is closest and what is missing, and which ones you could reach just by swapping values.
- The combat figure selection shows the figures at their original size instead of enlarged.
- The die in character creation glows until you have rolled.
- **Market square:** The buildings at the edge are closed and furnished, wall ends show stone instead of grey areas, and bushes and rocks cut in half at the
  edge of the picture are whole again.

## [0.9.3.2] – 2026-12-25

### New

- **Twenty more combat figures for the heroes:** Every hero class now has three figures to choose from, for men and for women. New ones include a knight in a
  great helm, a hunter in a wolf pelt, a mage with a turban and a druid with a ram's skull. Choose them during character creation.
- **New figures in existing fights:** Many enemies used to share one figure. They now have fitting ones of their own: the witch in the swamp is an old woman,
  black mages wear dark robes, druids no longer look like priests, and robbers, elves, hunters and pursuers come in a varied mix. Under Options → Rules →
  Combat → Enemies you can switch back to the original DSA2 look.

### Changed

- **Fights start with almost no loading pause:** The game loads figures and battlefields in the background after launch, and our own figures are now stored in
  one sheet each instead of hundreds of single images.

## [0.9.3.1] – 2026-12-25

### New

- **Setting the speed:** Under Options → Game you can type in how many times faster time passes while sleeping and travelling.

### Changed

- **Sleeping and travelling are faster:** sleeping three times, travelling twice as fast as before.
- **Inventory:** wooden buttons instead of the yellow arrows, also on the loot tray and for the pack donkey. Both trays have a new scroll on a wooden rail; the sword no longer shows through. Without illness, poison and the like, the height follows directly after the patron deity.
- **Ambient sounds** (weather, towns, dungeons, buildings) are 3 dB louder. Everything else stays as it was.
- **Battlefield:** trees and walls no longer stick out past the left and right edges of the picture.
- **New game:** more space between the questions.
- **Portraits** of Melina and Arva von Harben touched up.

## [0.9.3.0] – 2026-12-25

### New

- **Twenty new combat figures for the heroes:** Every hero class has a second, newly built figure for men and for women, with the same animations as the
  original one.
- **Choosing the combat figure:** Character creation shows the combat figure next to the gender. Click it to open the selection: first the figures of the
  class, or all of them if you like.

## [0.9.2.3] – 2026-12-25

### Fixed

- **Camping on the road:** At blocked paths, at the ferry landing and in Dragan's lodgings the party now sleeps until 8 in the morning instead of a flat
  eight hours.
- **Ferry:** The ferryman gives the right waiting time instead of "0 hours". If the boat won't fill up before 6 p.m., asking no longer costs any time.
- **Blood Peaks:** A disarmed door trap no longer hurts anyone.
- **Starting money:** Loading the heroes of the starting party one by one now gives each of them only their share. All six together have 131 ducats
  instead of 786.
- **Spells against skeletons, animals and magical beings** that are immune to them now cost only half the AE, and none at all for animals.
- **Spells in combat:** Ending a transformation costs what it should and fails without enough AE. Attributes can no longer be raised several times over.
  The Evil Eye gives its victim two attacks per round. A third Duplicatus and a second fire ward cost nothing.
- **Balsam and Armatrutz** also work with only a few AE. Failed summonings and Radau without a witch's broom cost AE as in the original.
- **Enemy spells:** A ring and a fire ward together protect better against Ignifaxius. Balsam, Eisenrost and ending a transformation cost enemies as
  much as in the original.
- **Esc** closes the inventory even if the game menu is on another key.

## [0.9.2.2] – 2026-12-25

### Added

- **Level-up:** The message offers "Yes, let the computer raise them". It then tells you what went up, without opening the inventory.
- **"Computer distributes"** asks with toggles what the computer should take care of: attributes, skills, spells. Whatever you have already distributed
  yourself stays and counts as spent.
- **Moving AT and PA:** A minus next to AT and PA takes points from the current level-up back off, as long as it is not finished. Older points stay
  where they are.
- **W, A, S and D** move in the 3D view like the arrow keys. If you have changed your keys, they stay as they are.
- **Pack donkey in the inventory:** The arrow to the saddlebags shows its picture.

### Changed

- **Reminder about open raises:** It now only appears for the hero shown when you close the inventory.
- **Computer fight:** The sounds are quieter, more so the faster it runs, and only a few play at once.

### Fixed

- **Extended fight boards:** Rain and snow now fall everywhere in the picture and equally dense. On some boards a strip on the right and at the bottom
  stayed dry and too bright.
- **Arrows on the loot and pack donkey panels** pointed the wrong way.
- **Window before the computer fight:** The text ran into the frame at the bottom.

## [0.9.2.1] – 2026-12-25

### Fixed

- **Check for updates:** The button is now always in the main menu. It used to be missing when the file `dateien.json` was not in the game folder,
  for example after copying by hand. In that case the update downloads all files in full.

## [0.9.2.0] – 2026-12-25

Enemies and the computer fight behave more believably, the pack donkey comes to life, and missing pictures from the original are in place.

### Added

- **Enemy morale:** When the leader or half of the group falls, humanoid enemies sometimes lose heart and flee. Can be turned off under
  Rules → Combat → Enemies.
- **Healing items in a computer fight:** Badly wounded heroes take healing potions and healing herbs from their packs. A window with toggles asks
  before the fight whether spells and healing items are allowed.
- **Panic when badly wounded:** A hero with hardly any life points left must pass a Self Control test. If it fails, the hero flees and cannot be
  controlled until someone heals them. Can be turned off under Rules → Combat → Heroes.
- **Caring for the pack donkey:** Treating wounds, Balm of Roond and Witch Spit work on it too. To give it a healing potion, right-click the potion:
  “Give to the donkey”.
- **The pack donkey's life points** are shown as a bar next to its icon, and below the portrait in combat.
- **Computer fight:** A hero close to death who knows Transversalis uses it to escape, if casting spells is allowed.
- **Temple of Phex:** The scene in front of the statue shows the three priests of Phex full screen, with texts and answers below.
- **Blood Peaks:** The queen of the cave spiders can be seen.
- **Lowangen dungeon cell:** When the party ends up in the cell, its picture appears.
- **Destructibo:** Destroying an item plays the animation with the pentagram and candles.
- **Calculated fights:** A closing picture shows victory or defeat.

### Changed

- **Computer fight:** Heroes who find no free place next to an enemy move up instead of standing far away.
- **Enemy targets:** Enemies tend to attack whoever is close or has just hurt them, instead of all aiming at the same mage. Animals, the undead,
  simple fighters and leaders behave differently. Enemy casters no longer waste damage spells on a Gardianum.
- **Spells in a computer fight:** Your heroes choose by usefulness instead of at random, know more spells (such as Armatrutz, Gardianum, Witch Spit
  and Hailstorm) and save astral energy for healing.
- **Heroes in a computer fight** guard when they cannot attack, fall back when badly wounded, pick up thrown weapons and help the pack donkey.
- **Doors, ice and powder kegs:** All figures controlled by the AI steer around ice and powder kegs. They open doors when the way round would be
  much longer (animals, the undead and large creatures do not). Heroes with fire spells ignite kegs that only enemies are standing near.
- **Water in combat:** Enemies, and heroes in a computer fight, walk around water unless the detour is too long. Animals never enter it.
  Anyone standing in water is submerged up to the belly.
- **Loot and saddlebags in the inventory:** The scroll is a little wider and no longer has dark remnants around its edge.
- **The pack donkey in combat:** It is slower when heavily loaded. It ambles about when there is no danger and often bolts when it is hurt.
  The spells Meekness and Master/Animals calm it.
- **A bolted pack donkey:** You look for it after the fight. Usually you find it again; now and then it stays missing, load and all. Over a hundred
  short texts tell what happens, depending on landscape and weather.
- Enemies hardly notice the pack donkey any more unless they stand right next to it. Once a hero hurts them, they leave it alone.
- If the pack donkey dies, you can share out its load even after fleeing.
- **Honours in Lowangen:** As in the original, the magistrate speaks both lines during the film, with the text below the picture.

## [0.9.1.12] – 2026-12-25

Another round of comparison with the original. **Defeats and escapes are more dangerous now.**

### Changed

- **Defeat and escape:** Anyone still lying on the battlefield unconscious, asleep or petrified at the end dies. If nobody else is alive, the
  game is over.
- **Fleeing from a dungeon fight:** The heroes lose sight of one another. Each stands alone as a separate party up to eight steps away and
  has to find the others again.

### Fixed

- **The game froze** when a fight started and no hero was able to act.
- **Talking to innkeepers:** The conversation continues after taking a room, a meal or wine. The same goes for the music at the shepherd's,
  Roglima's legend and the town map in the temple of Hesinde.
- Lowangen: The innkeepers give the right hints about Ailian and Ansvell; they were swapped. Dragan and two landlords do not want to talk
  any more for a while after making their offer.
- If the party learns a new topic just as the other person runs out of patience, it may ask one more question.
- Saving indoors and loading: Gavron's pursuit and the aftermath in the show house still begin as soon as the party is outside.
- The dancing spell (Zwingtanz) also lowers the enemy's parry. Summoned and bewitched enemies do not hurt creatures that are immune to
  ordinary weapons.
- Ecliptifactus also doubles ranged damage and weapon poison, but not the bonus of a critical hit. Plus small corrections to fumbles, broken
  weapons and rabies.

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
