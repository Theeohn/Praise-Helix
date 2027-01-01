# Praise Helix

**Twitch Plays Pokémon, on top of your own buttons.** While you play, a
virtual Twitch chat plays along: a crowd that mostly tries to do what *you*
are doing, a little late, with noise, herders and the odd troll mixed in.
It presses UP, DOWN, LEFT, RIGHT, A, B, START and SELECT, and it works on
**Gen 1, Gen 2, Gen 3, HeartGold and SoulSilver, and Black and White**.

It goes nearly everywhere you can, the way the stream did: the bag, the
party, the PC, shops, the POKéMON CENTER, the Day-Care, NPCs' questions,
berry trees. It stays out of the few places that could actually hurt your
game or your setup, it never presses A on **RELEASE**, it never saves your
game, and holding **START+SELECT** turns it off. It's always OFF when the
game starts, and while it's on, the recomp's TILT and COLORS shortcuts are
switched off. With Recomp Achievements installed, it adds 40 TPP lore
achievements too.

## Install

**Easiest:** in the game's launcher, use **Import mod .zip** (or just drag
`praise_helix-2.0.0.zip` onto the game window). Works the same on Windows, Mac and
Linux.

**Manually:** unzip `praise_helix-2.0.0.zip` into a `praise_helix` folder inside the
game's `mods` folder:

| OS | Mods folder |
| --- | --- |
| Windows | `%APPDATA%\LOVE\pokemon-love2d\mods\praise_helix` |
| macOS | `~/Library/Application Support/LOVE/pokemon-love2d/mods/praise_helix` |
| Linux | `~/.local/share/love/pokemon-love2d/mods/praise_helix` |

(Portable installs keep `mods` in the game's own folder instead.)

Either way, finish by enabling **Praise Helix** in the Mod Manager (`F10`) or a
profile.

Supports Red/Blue/Yellow, Gold/Silver/Crystal,
Ruby/Sapphire/Emerald/FireRed/LeafGreen, HeartGold/SoulSilver and
Black/White. Needs
gen1recomp 0.4.35 or newer.

## Options

In the Mod Manager (`F10`) → **Praise Helix** → **OPTIONS**:

| Option | Values | What it does |
| --- | --- | --- |
| `STRTSLCT` | (just text) | A reminder of the off switch: hold START+SELECT. |
| `PRAISE HELIX` | OFF / BRDJESUS / HELIX | How big and wild the crowd is. BRDJESUS: a press about every 0.5 seconds, and your own buttons go straight through as always. HELIX: a wilder crowd, a press about every 0.22 seconds, **and** your own buttons go into the queue like a TPP viewer's (see below). OFF: no crowd. |
| `EVENTS` | ON / OFF | Now and then, something happens in chat: a START riot, a lull, or a streak of one direction (see below). ON by default. |
| `BATTLES` | OFF / TRAINERS / ALL | Which battles the crowd plays in. TRAINERS (the default) leaves wild battles to you, so a random FIGHT can't knock out a legendary or a shiny you wanted to catch. |

**It's always OFF when the game starts.** Even if you left it on last
time, PRAISE HELIX is set back to OFF at boot. It only ever runs after you
turn it on here, in its OPTIONS.

**It starts in the overworld.** After you turn it on (or change the speed),
nothing happens until you've left the Mod Manager and the START menu and
are back walking around. From then on the crowd keeps going until you hold
START+SELECT. If you change your mind on the way out, there's nothing to
fix.

**Who's in the crowd.** Every press comes from one of four kinds of viewer:

| | BRDJESUS | HELIX |
| --- | --- | --- |
| **Followers** copy one of your own inputs, a little late | 45% | 40% |
| **Noise** presses anything the screen allows | 35% | 40% |
| **Herders** repeat the crowd's last press | 13% | 11% |
| **Trolls** press START, or the griefer's favourite direction | 7% | 9% |

When there's nothing of yours left to copy, the followers' turn goes to the
rest of the crowd. The noise's mix of directions to everything else swings
every 10 seconds between 8:2, 7:3 and 6:4 (8:2 a little less often).

**SELECT is pressed a little less.** Among A, B, START and SELECT, the
noise picks SELECT about 15% less often than each of the others. With the
trolls and riots adding STARTs on top, the crowd's SELECT ends up below A
and B, and well below START.

**What the followers remember.** Your presses, in order, the last 8 of them.
Mashing one button only counts twice in a row, so frustration doesn't snowball.
Each remembered input is copied once, and it carries over from screen to
screen, so a press you made in one place can turn up in the next. They're
forgotten when you open a settings screen or turn the mod off. Your
START+SELECT off switch is never remembered.

**The crowd's size moves.** Every 10 seconds it re-rolls: busier, normal or
quieter (±50% on BRDJESUS, ±60% on HELIX). None of the gaps are exact; they
average out to the speed.

**Events** (with EVENTS on). On BRDJESUS there's a 1 in 4 chance one starts
every 15 seconds (about one a minute); on HELIX, 1 in 3 every 10 seconds
(about one every 30 seconds):

- **Riot:** 3 to 6 STARTs in a row, like the start9 protests.
- **Lull:** 4 seconds at a third of the rate.
- **Streak:** one direction, 3 to 5 times over.

**HELIX, the true TPP experience.** Your presses don't go straight to the
game. Every 0.6 seconds, one of your inputs is fed in among the chaos: the
oldest one still waiting, or the button you're holding. Holding RIGHT walks
one step every 0.6 seconds; tapping UP, LEFT and B sends all three, one by
one. The followers draw from the same queue, so your inputs can get through
sooner than 0.6 seconds, but each one only ever goes in once.

**Hold START+SELECT to stop, at every speed, HELIX included.** Press START
and SELECT together and hold them for a quarter of a second. That works on a
keyboard, a pad, or two fingers on the touch screen's START and SELECT.
They're read straight from your controller, ahead of HELIX's queue. PRAISE
HELIX goes back to OFF and stays off (it's saved) until you turn it on again
here. A quick brush of both buttons doesn't count, and neither do the mod's
own presses: the crowd presses START and SELECT too, riots included, and
that never stops it. While you're holding them, the crowd starts no new
presses.

## TPP achievements

With **[Recomp Achievements](https://github.com/ElvieBlooms/recomp_achievements)**
installed too, Praise Helix adds 40 Twitch Plays Pokemon lore achievements
to it, under their own **PRAISE HELIX** tab in the TROPHIES menu. Without
it, nothing changes: Praise Helix runs exactly as before.

(The DS games have none yet: Recomp Achievements does not run
there.) Each of the 11 Gen 1 to 3 games gets its own run's set, plus 18 universal ones
that every game has (24 on each Kanto and Hoenn game, 23 on Johto's):

| Set | Games | Achievements |
| --- | --- | --- |
| TPP Red | Red, Blue, Yellow | Consult the Helix, The False Prophet, Goodbye Jay Leno, Bird Jesus, All-Terrain Venomoth |
| TPP Crystal | Gold, Silver, Crystal | Lazorgator's Wrath, Prince Omelette, Burrito's Friendship, Meet Your Maker, Wooper Goldberg |
| TPP Emerald | Ruby, Sapphire, Emerald | M4 the Tank, M4 Reaches 100, Zexinja's Departure, 5555 (Five-Seven), Floor Tile Madness, 103 Attempts |
| TPP FireRed | FireRed, LeafGreen | Chairman Meow, S Tank Rollout, Slash's Rampage, Fossil Resurrected, Sevii Chaos |
| Kanto | Red, Blue, Yellow, FireRed, LeafGreen | Mr. Giovanni's Wild Ride (50 Rocket Hideout spinners) |
| Universal | every game | Praise Helix!, Lord Helix Ascends, Temptation of the Dome, Balance of Amber, Seek Guidance, Who Needs Money?, Feathered Messiah, The False Prophet Lives, No Gods No Kings, All-Terrain Spirit, Top Percentage, Bloody Sunday, The PC Demands Blood, Anarchy Aim, Start9, Conscientious Objector, Voices Are Distracted, Democracy Wasn't Needed |

They count whether PRAISE HELIX is on or not, and the crowd's presses count
as chat's: if the crowd picks the Helix Fossil in your bag, the Helix was
consulted. The one exception is **Conscientious Objector**: with PRAISE
HELIX on, watch the crowd play for 10 minutes without pressing anything
yourself. Only time the crowd is really pressing buttons counts. A press of
yours, or turning PRAISE HELIX OFF, starts it over; anywhere the crowd
pauses, the clock pauses too. (With BATTLES on TRAINERS, that includes wild
battles, so ALL is the easiest way to leave it running.) The records are
Recomp Achievements' own, kept in your save.

## Where the chaos goes

**Everywhere in the game, every button**, including screens a mod has
rebuilt (a new Pokédex, bag or party menu). That covers:

- the overworld, signs, NPCs and their YES/NO questions, berry trees and
  items on the ground, your registered key item (SELECT)
- the START menu: POKéDEX, POKéMON, BAG / ITEM / PACK, POKéGEAR, POKéNAV
  and your trainer card, and everything inside them
- the PC, shops, the POKéMON CENTER, the Day-Care, naming screens,
  evolutions, learning and forgetting moves, the Game Corner
- battles, all of the menu (picked with BATTLES)

**Never A on RELEASE.** In any PC, a random A is never pressed while RELEASE
is highlighted, or anywhere in a release (picking the POKéMON, "are you
sure?", the goodbye). A POKéMON can only ever be released by you.

**Never A or START on SAVE.** The chaos can move the cursor over the START
menu's SAVE row, but never presses A or START on it. If you open the save
screen yourself, it never presses A or START while YES is highlighted (on
"save?" or on "overwrite the old file?"). It can still move to NO and pick
it, or back out with B. Your game is only ever saved by you.

**Never at all.** The chaos pauses here, and stays paused until you're back
in the overworld:

- the **Mod Manager**, every **OPTIONS / settings** screen (the game's, the
  recomp's: controls, touch layout, palettes, shaders, and any mod's), and
  anything opened from them
- **START menu rows that aren't the game's own:** OPTION, MODS, QUIT and any
  row a mod adds, plus whatever that row opens. The chaos can move the
  cursor over them but never presses A on them.
- link battles and trades, the Union Room and wireless, the battle arena
- the title screen, intro and main menu
- the old man's catching demo

## HeartGold and SoulSilver

Everything above holds there too. What is different:

- **The crowd's SELECT is Y** on the field: it uses the item you registered,
  as SELECT does in the other games. The recomp's own SELECT there asks to
  save and go back to the launcher, and the crowd never presses that.
- **Never A on EXIT** in the START menu, nor on OPTIONS. If you press one
  yourself, the crowd pauses until you're back in the overworld.
- **Never YES to a question about saving or leaving**, whoever asks it. The
  crowd can only answer NO or back out.
- It stays out of the Union Room, the Wi-Fi rooms, the Global Terminal, the
  GTS, the Pal Pad and Mystery Gift, and of a few full-screen pages it can't
  read, like the Battle Frontier's desks and the photo album.
- L, R, X and Y stay yours with HELIX: they don't go through the queue.
- The touch screen is yours alone. The crowd only has buttons.

## Black and White

The same again, with what Unova does its own way:

- **The crowd's SELECT is Y** on the field once you have registered something: it
  opens the Ready menu. Before that, SELECT does nothing, as for you.
- **Never A on EXIT or OPTIONS** in the START menu, and never A or START on YES to a
  question about saving or leaving (START answers questions there, like A).
- **Never A on RELEASE** in the PC's boxes, nor on YES to what the box asks next.
- It stays out of the Global Terminal, the GTS, the Wi-Fi Club, the Union Room,
  battles and trades with other people, and Mystery Gift. Professor Juniper's
  catching lesson is yours too.

## Things to know

- Every crowd press, followers' included, goes through the rules above. A
  follower copying your A still never presses it on RELEASE or the save
  screen's YES.
- The crowd's presses come from Praise Helix's own input source. They can't
  release or override a button you're holding, and a random press is never
  the button that completes the soft-reset chord (A+B+START+SELECT).
- **TILT and COLORS are off while it runs.** With PRAISE HELIX on
  (BRDJESUS or HELIX), the recomp's display shortcuts are switched off:
  the **2** (COLORS) and **3** (TILT) keys do nothing, and on a gamepad
  **SELECT+A** and **SELECT+B** are just A and B, whoever is holding
  SELECT. (Gen 3 and the DS games have no COLORS key, so there
  it's TILT only.) A screen
  that takes typed keys, or a key you're rebinding, still gets 2 and 3.
  The OPTIONS menu's own TILT and COLORS rows still work, and the
  shortcuts come back the moment it's OFF again.
- A direction is held for 12 frames, so it takes a real step in the
  overworld. A, B, START and SELECT are held too, just for 2 frames instead
  -- long enough to register, short of the fastest interval.
- The mod never has two of its own presses going at once: the crowd and
  your own queued HELIX command always wait for each other, so only one
  button is ever down from the mod at a time. Your own START+SELECT is
  read apart from all of this and always works.
- Outside HELIX the game sees your START+SELECT as normal presses, so
  stopping it may also open (or close) the START menu.
- Opening OPTIONS or the Mod Manager pauses the chaos, and lifts HELIX's
  queue, so your settings menus always get your buttons directly.
- HELIX only ever changes what the game sees, and only while Praise Helix is
  running. If the mod is turned off, unloaded or stops for any reason, the
  engine's own input is put back within two frames.
- Your own HELIX commands are yours. They aren't limited like the crowd's
  presses, so they go wherever you steer them.
- An old DIGRAT setting from an earlier version reads as OFF; pick
  BRDJESUS or HELIX again.
- **Built light.** When OFF it costs nothing but a counter. When ON it only
  looks at the screen when a press is due or the screen changes: about
  0.4 µs per frame on BRDJESUS and 0.5 µs on HELIX (roughly double that
  without the JIT), against the 16,667 µs a frame has at 60 fps.

## Credits

**Contributors**

- **Theeohn**: author.
- **Claude** (Anthropic): co-developer.

**With thanks**

- **Twitch Plays Pokémon**: the 2014 stream this recreates.
- **ElvieBlooms**: [Recomp Achievements](https://github.com/ElvieBlooms/recomp_achievements),
  whose provider API the TPP achievements plug into.
- **ZyranCZ**: [autofire](https://github.com/ZyranCZ/autofire). Its use of
  the engine's tool-input API was the reference for how Praise Helix presses
  buttons.
- Built for the Pokémon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC
  (https://github.com/bryanthaboi/gen1recomp).

## License

MIT (see `LICENSE`).
