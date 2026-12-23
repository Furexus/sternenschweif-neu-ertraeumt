# Guide for Star Trail Veterans

You know *Star Trail* from 1994 inside out? Then this page only tells you what is **new** and **how to trigger it**.
Installation: [installation guide](ANLEITUNG.md#installation--step-by-step) · Overview: [README.en.md](README.en.md) · [🇩🇪 Deutsch](VETERANEN.md)

**Spoilers:** The new enemies and the regions with new events are hidden in collapsible sections. Everything else is spoiler-free.

**Conventions:** "Climb +3" means the check is 3 points harder, "−3" means easier. D = ducats, LP = life points, AE = astral energy,
MP = movement points, AT = attack, PA = parry. Attributes: CR courage, WD wisdom, CH charisma, DX dexterity, AG agility, IN intuition, ST strength.

## Contents

1. [Before you start: Original or Modern?](#1-before-you-start-original-or-modern)
2. [Controls](#2-controls)
3. [Weather](#3-weather)
4. [Combat](#4-combat)
5. [Magic](#5-magic)
6. [Skills](#6-skills)
7. [Items and the pack donkey](#7-items-and-the-pack-donkey)
8. [Town, tavern, temple](#8-town-tavern-temple)
9. [Travel and camp](#9-travel-and-camp)
10. [Overview: skill and spell checks](#10-overview-skill-and-spell-checks)
11. [New enemies and events](#11-new-enemies-and-events)

## 1. Before you start: Original or Modern?

Almost every rule change has a switch: "Org." on the left (as in 1994), "Modern" on the right. You find the switches when you start a new
game, and at any time under **Options → Rules**. The search box at the top finds any switch by keyword.

| Preset | Meaning |
|---|---|
| **Original** | everything as in 1994 |
| **Recommended** | the default: bugs fixed, new content on, the game balance of the original stays |
| **Rulebook** | everything set to "Modern" |

**Still off with "Recommended".** If you want these, set them to "Modern" yourself:

| Switch | Effect when set to "Modern" |
|---|---|
| Heroes' melee attack bonus | the bonus of +4 on every melee attack is gone |
| Base attack value | (CR + AG + ST) / 5 instead of the parry formula |
| A one, two ones | always succeed |
| Carrying capacity | ST × 50 instead of ST × 100 ounces |
| Dice when increasing skills and spells | real 2D6 or 3D6 instead of evenly spread numbers |
| Income from pickpocketing, cheating and performances | only an adjustable share (default 25 %) |
| Throwing dagger damage | normal damage instead of +9 |
| Druids' dagger and sickle | allowed |
| Crescent moon amulet | when worn: magic resistance +1, for witches and druids also AE +5 |
| Money when importing from *Blade of Destiny* | the whole purse instead of at most 10 D per hero |
| Rolls outside combat | dice log in the diary, see [Controls](#2-controls) |

**Difficulty** (Options → Difficulty, can be changed at any time; "Medium" is the original):

| | Easier | Harder |
|---|---|---|
| Enemy LP | 75 % | 120 % |
| Enemy AT and PA | −2 | +1 |
| Enemy damage | −1 | – |
| Additional enemies | – | 1 to 2, not in boss fights and special fights |
| Diseases | half as often | 1.5 times as often |
| Hunger and thirst | 75 % | 125 % |
| Recovery per rest | +1 LP and AE | – |
| Trap damage | half | 1.5 times |
| Shop prices | −10 % | +10 % |

**Your party:** create new heroes, use the ready-made ones or import a saved game from *Blade of Destiny* ("DSA 1 import"). If you start with a
new party, you will find the six ready-made heroes in the Peraine temple in Kvirasim. During hero creation you can swap the rolls freely,
choose any portrait and import your own.

## 2. Controls

| What | How |
|---|---|
| Quick save, quick load | F5, F9 |
| Diary | F1 (formerly F5) |
| Character screen | double-click the portrait or press Ctrl+E (formerly F1) |
| Automap | M or F6. Right-click the map to dock a small version in the interface; it then follows you |
| Rebind all keys | Options → Keys |
| Turn back while travelling | click the opposite direction on the compass rose, or click the map |
| Search the diary, write your own entries | buttons in the diary |
| **Dice log** | dice button in the diary: every roll outside combat with its purpose and result. Needs its switch; it also reveals what the game otherwise keeps quiet |
| **Enemy lore** | skull button ("Enemies") in the diary, see [Magic](#5-magic) |
| See the dice | Options → Tests, hidden checks too if you like |
| Trading as a list | Options → Game → "Merchant, smith, depot" |
| Save level-ups for later | You don't have to spend your points right away; continue later in the inventory |

**Display** (Options → Display), each with its own switch: sky and light, light in dungeons, animated fire, spells in combat, large 3D
textures, large portraits, colours of the DSA palette.
**Sound:** Under "Advanced" you can adjust every single sound; "DSA2 sounds only" turns off everything new. Footsteps are off by default.

## 3. Weather

Even in 1994 the game calculated weather, but it barely showed it. Now you can see it, hear it and feel it.

### The five levels

The weather changes once a day, at midnight. Each new day builds on the last: it shifts faster in winter and more slowly in summer. In
the long run, all levels are equally frequent in every season. Winter is Firun, Tsa and Phex.

| Level | Frequency | Sky | In winter | Travel speed |
|---|---|---|---|---|
| 0 | 20 % | clear | clear | normal |
| 1 | 10 % | a few clouds | a few clouds | +20 % |
| 2 | 40 % | cloudy | cloudy | +10 % |
| 3 | 20 % | overcast, rain | snowfall | −10 % |
| 4 | 10 % | thunderstorm, heavy rain, lightning and thunder | heavy snowfall | −30 % |

The travel speed comes from the original. So it is true: you travel fastest under light cloud.

### Effects while travelling (as in the original)

Checked once a day at the midday stop, separately for each hero.

| Danger | When | Chance | Protection |
|---|---|---|---|
| Numbskull | level 3 | 3 %, with one of the two garments 1 % | headgear **and** cloak: 0 % |
| Numbskull | level 4 | 6 %, with one of the two garments 3 % | headgear **and** cloak: 1 % |
| Frostbite | from level 1 in winter, in the mountains also in spring and autumn | 3 %, with coat or shoes 1 %. Barefoot and without a coat in the mountains 1 % even in summer | winter coat **and** shoes: 0 % |
| Heat | summer at levels 0–2, spring and autumn at level 0 | up to 1 LP | take off the winter coat |

One advantage: if you look for supplies in camp at level 3 or 4, you are certain to fill all waterskins. The searcher has an 8 % chance of
catching numbskull, though.

### New in this port

| New | Trigger and effect | Turn off |
|---|---|---|
| **Camping in a storm** | When you wake up in the wilderness at level 3 or 4, everyone recovers 1 point less | "Additional skill and spell checks" |
| **Calm Storm** | 3 AE, outside combat: for one day the party feels no weather at all, so no diseases and no lost speed. You also miss out on the rain for your waterskins. | same switch |
| **Sky, light, rain and snow** | 3D view under the open sky: position of the sun, moon, clouds, rain, snow, thunderstorms | Options → Display → "Sky and light" |
| **Weather in combat** | outdoors, see below | "Weather effects in combat" |
| **Sounds** | rain, snowy wind, thunder, birds in clear weather, crickets and wolves at night | Options → Sound → "Ambience" |

**In combat** the weather of the day applies: cloud shadows from level 1, rain from 3, heavy rain from 4. In winter there is snow on the ground
outdoors; it always snows from level 3 and occasionally below that. Rain and snowfall are purely visual and change no values. **Ice, however, is
dangerous**, see [Combat](#terrain).

## 4. Combat

### New commands and options

| What | How to trigger it | Effect |
|---|---|---|
| **Guard** | combat menu, needs at least 1 MP | now really works: PA +3 until the next round |
| **Retrieve a thrown weapon** | Items → "Pick up an item"; stand on the square or right next to it | 3 MP |
| **Search the dead** | same command, on a fallen enemy | 5 MP. You get the loot at once, money only after the victory |
| **Open a door** | click a closed door while moving | 2 MP, there is often an escape route behind it |
| **Tactics** | automatic whenever you see the fight coming: patrols, your own ambushes, camps with a guard | enemies AT −1 in round 1, and you may reposition your heroes (the higher the skill, the further). With 7 or more points left over, you act first. |
| **Computer Fight** | combat menu | the computer plays the whole fight in fast motion |
| **Let fleeing enemies go** | win the fight | three quarters of their adventure points |

### Terrain

New decorations give cover and stand in the way, but never block the passage completely.

| Terrain | Rule |
|---|---|
| **Deep water, bog hole** | Swim check when entering; enemies succeed 60 % of the time. On failure: 1D6 damage and the round is over. Fords are harmless. |
| **Ice** (winter) | Every step has a 5 % chance of breaking through: Swim +3, otherwise 2D6 damage and the round is over. |
| **After an icy bath** | Risk of frostbite: 60 % if you travel on, 35 % in camp, 6 % in camp with a fire (tinderbox, burning torch or lantern). |
| **Powder keg** (red bands) | 2D20 damage to everyone within 3 squares, armour does not help, with chain reactions. Fire's Bane halves it. |
| **Ordinary barrel** | burns for three rounds |

**Setting a barrel on fire:** Burn! (10 AE, always hits) or Ignifaxius (misses 40 % of the time). Enemy mages and archers can do it, too.
Water has its own switch ("Water on Battlefields"); "New Decorations" turns off everything at once.

### What to unlearn

- Arax does not just paralyse, it also deals 1D6 damage per poisoned hit.
- Amulets and rings only work when worn, no longer from the backpack.
- If you attack a summoned or enchanted creature, it turns against everyone.

## 5. Magic

### Changed in combat

| Spell | New |
|---|---|
| **Guardian** | A dome with a radius of 6 squares that moves with the caster and absorbs magical damage. It protects everyone inside, enemies included. Had no effect in the original. |
| **Darkness' Power** | Your shadow fights alongside you with your own values, for 5 AE plus 2 AE per round. If it falls early, you lose all AE, and your shadow for seven weeks. |
| **Heptagon** | If it fails with a 6, a **hostile Arch Demon** appears that only magical weapons can hurt. |
| **Witch curse Hailstorm** | replaces the useless Mutabili: 3 × 3 squares, 1D6+4, hits your own heroes as well |
| **Transversalis** | 10 AE: the caster jumps to a free square or out of the fight altogether |
| **Banish Spirits** | drives away one of the new enemies |
| **Confusion** | AT and PA −4 instead of −2 |
| **Skeletarius** | 7 instead of 15 AE |
| **Magic Armor** | a new one replaces the old one, nothing stacks |
| **Lightning** | needs a spell check like any other spell |
| **Domination spells** | only the most recent one counts on any target |

### Outside combat

| Spell | Use |
|---|---|
| **Exposami** | 4 AE for one day. Ambushes are exposed, every fight begins with a round just for ranged attacks and spells, the display counts approaching waves of enemies, and in dungeons you sense prisoners. |
| **Attributes** | in combat on a new kind of enemy: 5 adventure points and an entry in the **enemy lore** |
| **Claudibus** | in a dungeon camp under "Use magic": a quiet night without a guard |
| **Motoricus** | throw levers from a distance (4 AE), disarm known bolt traps (8 AE) |
| **Without Trace** | no fights with pursuers for three days |
| **Odem Arcanum** | 10 adventure points for each magical item recognised for the first time |
| **Chameleony** | Stealth and Hide +5 for 10 minutes |
| **Darkness** | in the Blood Peaks and in Finsterkoppen: Stealth +3 for everyone, 5 minutes |
| **Camouflage; Eagle, Wolf; Visibili** | get past checks and guards in the towns |
| **Calm Storm** | now has an effect in events |

In many events a suitable spell appears as an answer of its own as soon as one of your heroes knows it.
**So it pays to improve "useless" spells, too.** The [overview](#10-overview-skill-and-spell-checks) shows how often they come up.

### Druid and witch

- **Druid:** D3+1 more AE per night in the open. In a druid's hand the obsidian dagger is a magical ritual dagger (damage, AT and PA +1).
- **Witch:** With an intact witch's broom in her luggage she flies over pits, fords, ice and climbing spots without a check.

## 6. Skills

Almost every skill now has a purpose. In events the check usually comes up by itself or as an answer. These apply everywhere:

| Skill | Trigger | Effect |
|---|---|---|
| **Treat Wounds** | as usual | heals skill value + D6 LP |
| **Instrument** | in camp with harp, flute or lute | +1 LP for everyone; with 7 or more points left over, fewer disturbances |
| **Self Control** | night watch | keeps the guard awake (this used to depend on ST). +2 after a day's march, +4 after a forced march |
| **Ritual** | before the offering in a temple | chance of a miracle +5 % for one day |
| **Evaluate** | gems and jewellery | the shop pays 20 % more for that piece |
| **Seduce** | tavern: talk someone into buying a round, once a day | free beer and CH +1; on failure CH −1 |
| **Dance** | tavern | really uses Dance, not Instrument |
| **Ride** | events | is now actually checked, see the [overview](#10-overview-skill-and-spell-checks) |
| **Tactics** | see [Combat](#new-commands-and-options) | |
| **Track, Hide** | when pursuers are after you | set an ambush or stay unseen |
| **Climb, Swim** | climbing spots and fords | climb without a rope, swim instead of an AG check |
| **Orientation** | snowdrifts, swamp | find the way, be warned of bog holes |

## 7. Items and the pack donkey

| Item | Use |
|---|---|
| **Grappling hook** with rope | climbing 3 points easier, saves you from falling into pits |
| **Brass mirror** | use it: Seduce +1 for six hours, CH +1 for one hour |
| **Drinking horn** | in the luggage: Carouse +2 |
| **Girdle of Might** | put it on and **use** it: ST +5 until the end of the next fight, five times per girdle |
| **Fire amulet** | halves Ignifaxius |
| **Red amulet** | Fire's Bane |
| **Dwarf gold key** | opens any locked door |
| **Finds** | looking at them gives a hint about their purpose. After the Analyze spell, the effect is stated in plain words. |

You no longer lose important items when your luggage is full: they stay where they are, and the game asks about them when you come back.

### Pack donkey

- **Buying:** from the grocer at the **market stall** (not in the shop), 30 D. The grocer takes it back unloaded for 15 D. You can only have one.
- **Loading:** in the inventory via the slot next to the backpack, or by clicking the donkey in the grey bar. 32 slots, 4,000 ounces.
- **Keep in mind:** checks, events, eating and drinking only look at the heroes' own luggage. So carry rope, food and water yourself.
- **In combat:** it stands on the battlefield, dodges and does not fight back. If it dies, you only save the load by winning.
- **And also:** ask people about the topic "Donkey".

## 8. Town, tavern, temple

| What | Trigger |
|---|---|
| **Brawl** | in taverns with at least two guests: "Pick a fight" with the fist icon (60 %), after being caught cheating (45 %), after a botched performance (15 %), rarely for no reason |
| **Attack on a camp in town** | sleeping outdoors in town: about every third incident is a fight instead of a thief |
| **Favour of the gods** | ask the priest in a temple about the god's favour |
| **Hesinde's miracles** | offering in her temple: up to 20 adventure points per hero (once a week) or, once only, more AE |
| **Blessed weapons** | miracle of Rondra or Ingerimm: permanently better damage, AT and PA, unbreakable |
| **Lasting damage** from Blue Cough and frostbite | healer → "Cure disease" on the healthy hero, 100 D |

**How a brawl works:** fists only, no combat spells, no deaths. Once most of your opponents have had enough, you get 1 D per opponent, 1D6 D and
adventure points. "Surrender" costs 1D20 to 3D20 D depending on the tavern, more at higher levels. Afterwards the party is banned there for a day.

## 9. Travel and camp

- **New events** are tied to certain routes and occur as soon as you travel along them. Most of them happen only once.
- **Random encounters:** a quarter of them bring new enemies. They now happen in the swamps, too.
- **Camp guards** wake everyone in an attack, as long as the guard has not fallen asleep.
- **Pursuers after the Salamander Stone** no longer give up after five fights. Every further fight only gives a quarter of the adventure points.
- **Nightmare:** occasionally haunts a wilderness camp. Keep a magical weapon or Banish Spirits ready.
- **Places you have visited** show their names on the world map.

## 10. Overview: skill and spell checks

The number tells you in how many different events and conversations a skill is checked or a spell achieves something.
**Original** = as in 1994, **Modern** = with the "Recommended" preset. "–" means: nowhere.

### Skill checks

"Also" shows where a skill counts independently of events. Pure melee skills are missing, they only matter in combat.

| Skill | Original | Modern | Also |
|---|---|---|---|
| Missile Weapons | 10 | 10 | combat |
| Thrown Weapons | 10 | 10 | combat |
| Acrobatics | – | 7 | performances |
| Climb | 2 | 11 |  |
| Physical Control | 2 | 4 |  |
| Ride | – | 3 |  |
| Stealth | 49 | 53 |  |
| Swim | 2 | 6 |  |
| Self Control | – | 19 | **new:** night watch |
| Dance | – | 1 | performances |
| Hide | – | 5 |  |
| Carouse | – | 2 | tavern |
| Convert | – | 4 |  |
| Seduce | – | 1 | **new:** tavern |
| Haggle | – | – | every trade |
| Streetwise | 2 | 4 |  |
| Lie | – | 4 |  |
| Human Nature | – | 11 |  |
| Evaluate | – | – | **new:** jewellery and gems |
| Track | – | 4 | hunting in camp |
| Bind | 1 | 4 |  |
| Orientation | 1 | 7 |  |
| Herb Lore | 13 | 13 | looking for herbs in camp |
| Animal Lore | 1 | 4 |  |
| Survival | 3 | 4 | looking for water in camp |
| Alchemy | – | – | brewing potions |
| Ancient Tongues | 1 | 8 |  |
| Geography | – | 3 |  |
| History | – | 2 |  |
| Ritual | 2 | 15 | **new:** offering in a temple |
| Tactics | – | – | **new:** before combat |
| Read/Write | 1 | 2 | **new:** one document |
| Arcane Lore | – | 12 |  |
| Tongues | – | 3 | documents |
| Train Animals | – | 4 |  |
| Drive | 1 | 7 |  |
| Cheat | – | 2 | tavern |
| Treat Poison | – | 2 | healing |
| Treat Disease | – | 1 | healing |
| Treat Wounds | – | 7 | healing |
| Instrument | – | 2 | performances, **new:** camp |
| Locks | 8 | 8 | doors and chests |
| Pickpocket | – | 2 | tavern and shop |
| Danger Sense | 2 | 6 |  |
| Perception | 37 | 41 | traps |

### Spells in events

Only spells that an event asks for are listed. Combat spells and everything you cast from the magic menu (healing, doors, light …) are not
counted. What has changed there is described under [Magic](#5-magic).

| Spell | Original | Modern |
|---|---|---|
| Abvenenum | – | 1 |
| Aeolitus | – | 14 |
| Astral Theft | – | 1 |
| Burn! | – | 1 |
| Calm Storm | – | 3 |
| Camouflage | 1 | 2 |
| Chameleony | – | 11 |
| Claudibus | – | 1 |
| Confusion | – | 17 |
| Conjure Spirits | – | 3 |
| Darkness | – | 1 |
| Destruction | – | 1 |
| Eagle, Wolf | 1 | 2 |
| Freeze Soft | – | 5 |
| Heal Animal | – | 4 |
| Illusion | – | 7 |
| Increase CR | – | 2 |
| Increase DX | – | 2 |
| Increase ST | – | 2 |
| Increase WD | – | 1 |
| Meekness | 1 | 1 |
| Melt Solid | 1 | 1 |
| Motoricus | – | 10 |
| Necropathia | – | 4 |
| Nihilatio | – | 5 |
| Ocean's Floor | 1 | 4 |
| Odem Arcanum | – | 2 |
| Respondami | – | 6 |
| Sensible | – | 7 |
| Skeletarius | – | 6 |
| Solidirid | – | 3 |
| Visibili | 1 | 2 |
| Walk on Ice | – | 8 |
| Witch's Eye | – | 4 |

## 11. New enemies and events

- **New events** are tied to fixed places and routes and come up by themselves when you pass by. Most of them happen only once, some only at
  certain times. Many events of the original have new ways out, too.
- **New enemies** live where they belong: in steppe, forest, mountains, swamp and some dungeons. You can avoid some of them.
- **What helps:** a mixed party with a broad range of skills and spells.
- **Dead ends:** some places where a single mistake made the game unwinnable have been defused.

| Switch | Effect |
|---|---|
| "Additional skill and spell checks (more content)" (Magic → More content) | new events and ways out |
| "New enemies" | new creatures |
| "Defuse dead ends" | all places together or one by one |

The last two are marked "caution, spoilers!" or "warning, spoilers!": there, even the descriptions of single switches give away parts of the story.

<details>
<summary><b>Spoiler: New enemies and where they live</b></summary>

| Enemy | Where | Good to know |
|---|---|---|
| **Mammoth** | steppe around Rorkvell and Norhus, between Hillhouse and Rorkvell | 150 LP, never flees |
| **Wild boars** | forest: Reichsend–Hiltorp, Hilvalla–Tiefhusen, Arsingen–Sibra, Rorkvell–Norhus | good game |
| **Hooded vipers** | steppe: Norhus–Hilvalla, Tjolmar–Norhus, Aumond–Gashok | venomous |
| **Gargoyle** | mountain valleys: Hiltorp–Lowangen, swamps–Rorkvell, Yrramis–Arsingen | drains LP |
| **Tatzelwurm** | mountain valleys: Yrramis–Finsterkoppen, Finsterkoppen–Hiltorp, Yrramis–Arsingen | stench: AT and PA −2 next to it |
| **Mountain troll** | Finsterkoppen–Hiltorp, near Rorkvell, Sibra–Arsingen | open to talking |
| **Wart rhino** | steppe between Hillhouse and Rorkvell | 2D6 extra damage when charging |
| **She-bear** | between Hillhouse and Aumond | usually flees when badly wounded |
| **Bark bear** | forest between Arsingen and Sibra | flees when badly wounded |
| **Nightmare** | wilderness camp at night | drains LP, only magical weapons hurt it |
| **Morfus** | Swamps of Oblivion | shoot horn splinters |
| **Achaz warriors** | swamps | not always hostile |
| **Rats** | rat holes in the dwarven mine | come in packs |
| **Giant amoebas** | cistern, level 7 of the mine | slow, tough |
| **Crypt lice** | skeletons in the Temple of Phex | heavily armoured |
| **Spider demon** | Temple of the Nameless One, level 2 | only magical weapons hurt it |
| **Vampire** | dungeon of the Blood Peaks | hides well |

"A–B" means: on the way between A and B. The bears have a switch of their own: "Fights against bears".

</details>

<details>
<summary><b>Spoiler: Where to find new events</b></summary>

| Region | Especially |
|---|---|
| **Mountains and mountain valleys** | around Yrramis, Arsingen, Finsterkoppen and Nordhag; some only in winter |
| **Forests and roads** | around Lowangen, Gashok, Tiefhusen, Hillhouse and Aumond |
| **Along the Svellt** | ferries and river banks |
| **Towns** | mainly Lowangen and Gashok, also Tiefhusen and Finsterkoppen |
| **Dungeons** | in all large dungeons and in the swamps |
| **Camp** | the occasional visitor |

</details>

---

Something missing or wrong? Please report it under [Issues](https://github.com/Furexus/sternenschweif-neu-ertraeumt/issues).
