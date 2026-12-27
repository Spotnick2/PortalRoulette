# Portal Roulette

![Portal Roulette: mage travel for WoW Forever](https://raw.githubusercontent.com/Spotnick2/PortalRoulette/main/docs/screenshots/banner.jpg)

**Portal Roulette** puts every mage teleport and portal on one frosted-glass wheel, for **World of
Warcraft: Forever**.

Open the wheel, then left-click a destination to teleport or right-click it to open a portal. That's
the default: *Swap clicks* in the options turns it round. Your hearthstone sits in the middle.

![Portal Roulette in game, on a Horde mage](https://raw.githubusercontent.com/Spotnick2/PortalRoulette/main/docs/screenshots/hero.jpg)

## Features

- **One wheel per faction.**
  - Alliance: Stormwind, Ironforge, Darnassus, and Dalaran (Forever's new Teleport: Dalaran).
  - Horde: Orgrimmar, Undercity, Thunder Bluff.
  - Karazhan, as a satellite linked to the wheel, for Atiesh owners.
- **Scroll of Liminal Passage.** A second satellite takes you to a party member: pick who from
  your party, then **Travel** uses one scroll, and the summon it raises is accepted for you. It
  shows how many scrolls you have, or why you can't travel right now.
- **Find a host.** No one to join? The scroll's picker lists players resting anywhere who welcome
  a mage. Ask one, and once they invite you, Travel takes you there.
- **City music.** Hovering a destination plays its city's theme, the music the game plays as you
  enter it. The note next to the gear mutes it.
- **Left-click teleports, right-click opens a portal**, from secure, combat-safe buttons. Prefer
  it the other way round? Tick *Swap clicks* in the options. Destinations you haven't learned yet
  stay on the wheel, dimmed, and their tooltip shows the level you learn them at.
- **Your hearthstone in the centre**, with its cooldown and your bind location. A Crumbling
  Hearthstone is used only when you have no Hearthstone.
- **Reagent counts** for Rune of Teleportation and Rune of Portals, with a
  warning on a destination you can't afford. They hide themselves once you have the Reagent Economy
  perk. The launcher's action-bar button can show one of them too.
- **Arcane glass look.** Slowly circulating energy, small lights orbiting the rim, glowing links with
  pulses of light running out to each destination, and an occasional shimmer across the glass.
- **Cinematic presentation** (on by default). The game UI steps aside and your character turns to face
  the camera. Everything is restored when you close the wheel, enter combat or log out, and even after
  a crash.
- **Never in your way.**
  - A ready check, group or guild invite, dungeon proposal, loot roll, pull countdown or
    battleground/arena start timer brings the game UI back, with the wheel still open. The UI hides
    again once the prompt or timer has cleared.
  - Pressing Enter to chat brings the game UI back too.
  - Combat closes the wheel instantly.
- **Group friendly.** It can announce your portals, and asks before you teleport away from your
  group.
- **Launcher button** you can drag onto an action bar. It glows until you place it, and hides itself
  once it's on a bar, or you can turn it off in the options. Also: a minimap button, an Addon
  Compartment entry and a key binding.
- **Glass suite** (only when the Glass UI addon is installed): the wheel can follow Glass UI's Pearl
  look, set on Glass UI's page. With Glass Action Bars too, the launcher can be a button on its
  Utility bar (tick Portal Roulette in its Utility options), and the floating launcher steps aside.

## Screenshots

**Opening the wheel:** the game UI steps aside and your character turns to face the camera.
When a teleport starts casting, the camera swings back behind you. Below, the top of the
wheel at full size:

![Opening the wheel, hovering destinations, then starting a teleport](https://raw.githubusercontent.com/Spotnick2/PortalRoulette/main/docs/screenshots/opening.gif)

**One wheel per faction**, Horde and Alliance:

![The Horde and Alliance wheels](https://raw.githubusercontent.com/Spotnick2/PortalRoulette/main/docs/screenshots/wheels.jpg)

**Join a party member** with a Scroll of Liminal Passage: pick who, then **Travel**:

![The party picker next to the wheel](https://raw.githubusercontent.com/Spotnick2/PortalRoulette/main/docs/screenshots/scroll.jpg)

No one to join? **Find a host** lists players resting in a city or an inn who welcome a mage.
Choose one and **Ask**: once they invite you, **Travel** takes you there.

![Find a host: players listed as hosts, with where they rest](https://raw.githubusercontent.com/Spotnick2/PortalRoulette/main/docs/screenshots/find-host.jpg)

**Hovering a destination** shows both spells, which click casts each, and the runes the
portal needs:

![The info line shown on hover](https://raw.githubusercontent.com/Spotnick2/PortalRoulette/main/docs/screenshots/hover.jpg)

**The launcher** glows until you drag it onto an action bar:

![The launcher with its placement prompt](https://raw.githubusercontent.com/Spotnick2/PortalRoulette/main/docs/screenshots/launcher.jpg)

## Launcher

| Action | What it does |
|---|---|
| Click | Open or close the wheel |
| Drag | Place the Portal Roulette macro on an action bar |
| Shift-drag | Move the launcher (unless locked in the options) |
| Shift-right-click | Open the options |

## Options

Options → AddOns → Portal Roulette:

- **Wheel:** reagent counts (auto, always, hidden), Karazhan without Atiesh, grouped-teleport
  confirmation, closing the wheel as soon as a cast starts, swapping the clicks (left-click for
  the portal, right-click for the teleport), hiding Find a host's hosts in your own zone, locking
  the wheel (while it's unlocked, a reset puts it back in the middle), wheel scale.
- **Animation:** all animations, idle motion, hover effects.
- **Sound:** sounds, hover sounds, city music on hover (and whether it plays with the game's
  music off), sound set (Portal Roulette or game UI sounds), volume channel.
- **Presentation:** hide the game UI, cinematic camera, camera orbit, cast framing (when a
  teleport or portal starts, the camera swings briefly back to frame your character).
- **Launcher:** show or hide it, lock, minimap button, glow (blue pulse, spell alert or off), rune
  count on the action bar (off, Rune of Teleportation or Rune of Portals), scale.
- **Group broadcast:** announce portals or teleports.

## Commands

| Command | What it does |
|---|---|
| `/pr` | Open or close the wheel |
| `/pr options` | Open the options |
| `/pr preview` | Show every destination without casting (handy on a low-level mage) |
| `/pr reset` | Reset the wheel and launcher positions |
| `/pr debug` | Print the wheel's state (for bug reports) |
| `/pr debug trace on\|off` | Record why the wheel closes, to SavedVariables (for bug reports) |

## Good to know

- The wheel can't open in combat, and entering combat closes it: the game doesn't let addons change
  secure buttons during a fight.
- To move the wheel, click the padlock in its header, then drag the title. Click the padlock again
  to lock it. While it's unlocked, *Reset position* next to *Lock the wheel* in the options puts it
  back in the middle. `/pr reset` does too, and resets the launcher and minimap button as well.
- In a group, a teleport asks for confirmation first (unless you turn that off): **Yes** casts it.
  Portals cast straight away.
- With *close the wheel as soon as a cast starts*, the wheel closes when the cast bar appears. A cast
  that fails before that (no runes left, for instance) leaves it open.
- Runes of Teleportation and Portals can't go in the reagent bag; keep them in your bags.
- With the rune count on the action bar, the button greys out at 0 runes, like a spell missing its
  reagent. A click still opens the wheel.
- The Scroll of Liminal Passage needs both of you resting at an inn or a city. A sleeping bag's
  rest doesn't count. Addons can't see another player's resting state, so the game checks it when
  you travel. **Travel** targets the member you picked, and leaves them targeted.
- The scroll works as a summon from the member you picked. Portal Roulette accepts that summon for
  you, once, so you travel without a second click. Any other summon still asks you.
- **Find a host**, in the scroll's picker, lists players resting in an inn or a city who welcome a
  mage. They come from a network that several addons share (LibSharedScrollsNetwork). Pick one
  and **Ask**: if they say yes, their invite is accepted for you, and **Travel** takes you there.
  - While the view is open, Portal Roulette is on the network's hidden chat channel, where the
    "who's listed" query is public and shows your name.
  - **Ask** whispers your zone, level and class to that one host.
  - Portal Roulette never lists you as a host.
  - Hosts anywhere are listed, on your faction. Those in your own zone come last, marked *Here*.
    *Find a host: hide hosts in my zone* in the options leaves them out.
  - Only an ordinary invite from the host you asked is accepted for you, within a minute. One
    that would take you out of a queue, or comes while you're in a group or in combat, is left
    to you.
  - Leaving the group is your own click.
- City music takes the place of the zone's music while you hover a destination, and the zone's
  music comes back when you leave it. With the game's music off, it plays only if you tick *Even
  with the game's music off*.
- Teleport: Dalaran (Alliance) is in the game's data, but no trainer is known to teach it yet. It
  stays dimmed until you learn it.

## Bug reports

Open an issue on [GitHub](https://github.com/Spotnick2/PortalRoulette/issues). The output of
`/pr debug` helps, and for a wheel that closes when it shouldn't, `/pr debug trace on` records why.

## Requirements

- WoW: Forever (Interface 16001). The TBC Anniversary version is frozen at tag `v0.1.1-tbc`.
- Mage characters only. Other classes get no UI at all.

Embedded libraries (installed automatically with the release): LibGlass-1.0, LibShowcase-1.0,
LibSharedScrollsNetwork-3.0, LibStub, CallbackHandler-1.0, LibDataBroker-1.1, LibDBIcon-1.0.

## Development

- Tests: `pwsh tests/run.ps1` (Lua 5.1). It also checks that the sibling LibGlass and LibShowcase
  checkouts match the tags pinned in `.pkgmeta`.
- Deploy to the game: `pwsh Tools/deploy.ps1 -SiblingLibs` (`-Probe` also installs the measurement
  probe). The libraries come from sibling checkouts (`..\LibGlass`, `..\LibShowcase`,
  `..\LibSharedScrollsNetwork`), and so does ForeverProbe (`..\ForeverProbe`), the probe's host.
  Without `-SiblingLibs`, the libraries are taken at the tags `.pkgmeta` pins, by a script that is
  only on the owner's machine.
- Generated art: `python Tools/make_art.py` (effects), `Tools/make_city_art.py`,
  `Tools/make_launcher_art.py` and `Tools/make_music_art.py` (the music note).
- What has been measured in game is in `docs/FOREVER-PROBE.md`. Agent instructions are in
  `AGENTS.md`.

## Licence

MIT ([LICENSE](https://github.com/Spotnick2/PortalRoulette/blob/main/LICENSE)). The embedded libraries keep their own
terms, listed in the same file.
