# Changelog

## v1.6.1

- Fixed: the game could freeze and then close with error #109 some time after the wheel had been
  opened, even with the wheel closed. Portal Roulette asked the game for a spell's data over and
  over. It now asks once, and a closed wheel no longer refreshes. Thanks to Putzaroo for the
  report.
- Fixed: with Atiesh equipped, Karazhan could stay unavailable on the open wheel until you
  reopened it, if the game was still loading the staff's data.

## v1.6.0

- New: **Travel takes you there in one click.** The Scroll of Liminal Passage works as a summon
  from the member you picked, and Portal Roulette now accepts that summon for you, once. Any
  other summon still asks you. When it's safe to do so, the leftover summon window is closed
  too.
- New: a **sleeping bag's rest** doesn't count for the scroll, so the node says "Sleeping bags
  don't count" instead of letting the game refuse it.
- Fixed: the game's refusal is no longer cut off in the party picker. It wraps onto up to three
  lines.
- Fixed: party members show their full name, so two with the same first name can be told apart.
- New: **Find a host.** The scroll's picker can list players resting in an inn or a city who
  welcome a mage, wherever they are, from a network several addons share. Ask one, and once they
  say yes and invite you, Travel takes you there. Their ordinary invite is accepted for you; one
  that would take you out of a queue, or comes while you're in a group or in combat, is left to
  you. The list fills by itself: "Looking for hosts…" shows while the first answers come in.
  - While the view is open, you're on the network's hidden chat channel. Ask whispers your zone,
    level and class to the host you picked.
  - Portal Roulette never lists you as a host.
  - Hosts in your own zone come last, marked "Here". A new option (Wheel, off by default),
    **Find a host: hide hosts in my zone**, leaves them out.

## v1.5.0

- New: **move the wheel.** A padlock in the wheel's header unlocks it, and then dragging the title
  moves the wheel. Click the padlock again to lock it, or use Wheel > *Lock the wheel*. It stays
  where you leave it. While it's unlocked, *Reset position* next to that option puts it back in
  the middle, and so does `/pr reset`, which resets the launcher too. The wheel is locked by
  default.
- Fixed: Alt-dragging the title raised a Lua error ("Frame is not movable") and never moved the
  wheel (#68). The padlock replaces that hidden gesture.

## v1.4.0

- New: **Scroll of Liminal Passage** on the wheel, a node at its lower left that takes you to a
  party member. Click it to pick a member from your party, then **Travel** uses one scroll.
  Picking someone uses nothing. The node shows how many scrolls you have, or why you can't use
  one now: no scrolls, not in a party, not resting, or the scroll's cooldown. Both of you must be
  resting at an inn or a city. The game checks that for the other player, since addons can't see
  it.
- New: **city music** (on by default). Hovering a destination plays its city's theme, the music
  the game plays as you enter the city. Karazhan plays Deadwind Pass's. Leaving the destination,
  closing the wheel or entering combat brings the zone's music back. The note next to the gear
  mutes it, and so does Sound > *City music on hover*. *Even with the game's music off* (off by
  default) plays it as a sound when your game music is turned off.
- New option (Launcher, off by default): **Rune count on the action bar**. The `/pr` macro's
  button shows your Rune of Teleportation or Rune of Portals count. At 0 the button greys out,
  but a click still opens the wheel. While your reagents are free, there's no count.
- Teleport: Dalaran is for the Alliance only, so it no longer shows on the Horde wheel. Horde
  capitals now sit in a triangle: Orgrimmar, Undercity and Thunder Bluff. Until you learn it,
  Dalaran's tooltip says it may not be in the game yet, since no trainer is known to teach it.
- The grouped-teleport question is easier to read: a dark card over a dimmed wheel, which also
  helps with Glass UI's Pearl look.
- The info line shown while you hover a destination widens to fit its text. The portal line's
  rune count used to be cut off.

## v1.3.0

- New option (Wheel, off by default): **Swap clicks**. Left-click opens the portal and
  right-click teleports. The tooltips, the click hint under the wheel and the grouped-teleport
  confirmation follow it, and so does Karazhan's portal.

## v1.2.3

- Fixed: the cinematic camera saved its framing into the game's camera views 4 and 5. A view
  saved that way no longer follows your character, so switching to view 4 or 5 yourself (a Set
  View key or a macro) gave a camera that stays put. On a following camera style, no camera view
  is written any more. A teleport or portal cast while the wheel is open now gives a short camera
  swing instead of holding the framing. (LibShowcase-1.0 updated to r15.) A view the
  game already saved this way stays saved: the game offers addons no way to clear it.

## v1.2.2

- Fixed: closing the wheel with the cinematic camera on left the game camera on saved view 5,
  where it no longer follows your character, and the game kept that view at every login. The
  wheel now closes onto your own view at your zoom (onto the normal view if yours is view 4, which
  "Frame the character while casting" uses). If you were left on view 5, you're moved back to the
  normal view once, at your first login with this version. (LibShowcase-1.0 updated to r14.)

## v1.2.1

- In a group, the teleport confirmation's **Yes** now casts the teleport itself, instead of asking
  you to click the destination again within 8 seconds.
- The confirmation's background is near opaque, so it reads over busy scenery.

## v1.2.0

- New option (Launcher, on by default): show the launcher button. Turned off, the launcher and its
  "drag onto an action bar" prompt stay hidden; the minimap button, the Addon Compartment, the key
  binding and `/pr` still open the wheel.
- LibShowcase-1.0 updated to r10: a pull countdown or a battleground/arena start timer brings the
  game UI back like a ready check; the camera orbit keeps the same speed whatever your camera turn
  speed; female characters get their own shoulder framing; with a gamepad, the presentation no
  longer changes the camera-centring settings.

## v1.1.0

- New option (Wheel, off by default): close the wheel as soon as a teleport or portal starts
  casting, instead of when it ends.
- Releases are now also on GitHub (with WowUp support) and Wago Addons.
- Fixed: the `/pr` help and debug lines printed a bare `|`, which chat reads as the start of a
  colour or link code.
- LibGlass-1.0 updated to r13.

## v1.0.1

- Fixed: the glass sheen on the wheel, its title bar and the launcher's placement prompt was drawn
  at full strength instead of the intended softer one.
- **Glass suite**, only when the Glass UI addon is installed (without it, nothing changes):
  - the wheel joins Glass UI's suite and follows its Pearl look when Glass UI says so (after a
    `/reload`); its own look comes back when it stops following;
  - with Glass Action Bars as well, the launcher can be a button on its Utility bar (off until you
    tick it there). While it's on the bar, the floating launcher and its placement prompt hide.
- LibGlass-1.0 updated to r11.

## v1.0.0

Portal Roulette moves to **WoW: Forever**. The TBC Anniversary version is no longer supported (last
release: v0.1.1, tag `v0.1.1-tbc`).

- Rebuilt for Forever (Interface 16001) on the modern client API, with secure, combat-safe casting.
  Each click casts once, whichever key-down setting you use.
- New frosted-glass wheel:
  - capitals in a diamond, Dalaran inside the wheel, Karazhan as a linked satellite;
  - new painted city art, and destinations you haven't learned yet shown dimmed;
  - circulating arcane energy, orbiting lights, glowing links with light pulses, a glass shimmer.
- Teleport: Dalaran (new in Forever) and Portal: Karazhan through Atiesh.
- Your hearthstone sits in the centre with its cooldown and bind location. Crumbling Hearthstone is
  used only without a Hearthstone.
- Reagent counts include the reagent bag and hide with the Reagent Economy perk.
- The cinematic presentation is on by default and restored after a crash. The game UI comes back for
  ready checks, invites, dungeon proposals, loot rolls and chat, with the wheel still open.
- New launcher: drag it onto an action bar. It glows until placed, with a glow style option and a
  clearer lock.
- Minimap button (LibDBIcon), Addon Compartment entry, and an options page with sound sets and volume
  channel.
- `/pr preview` shows every destination without casting.
- Removed: the TBC destinations (Shattrath, Silvermoon, Exodar, Stonard, Theramore), the Dark Portal
  and Naaru's Embrace utilities, and the center-orb and launcher-theme options.

## v0.1.1

- Fixed the minimap button icon by removing the extra Blizzard tracking border overlay.
- Switched the minimap button to the stable Portal Roulette 64px icon.
- Removed the unused minimap-specific icon asset and media constant.

## v0.1

- Initial release.
