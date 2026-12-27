# Portal Roulette agent instructions

Portal Roulette is a mage-only teleport/portal wheel for **WoW: Forever**: Vanilla content on the
Retail (Mainline) API, client 1.60.1, `## Interface: 16001`. The TBC Anniversary version is frozen
at tag `v0.1.1-tbc` and no longer supported.

Read before changing code:
- `C:\Projects\WoW\References\Docs\PORTING-TBC-TO-FOREVER.md`: what changed from TBC, measured.
- The newest `C:\Projects\WoW\References\Forever\api\forever-api-<version>.<build>.md`: the client's API
  (the highest build there; grep it, it is huge).
- `C:\Projects\WoW\References\Docs\EMBEDDED-LIBRARIES.md`: rules for the embedded libraries.
- `C:\Projects\WoW\LibGlass\docs\GLASS-MATERIAL.md`: the glass material.
- `C:\Projects\WoW\wow-ui-source`: FrameXML, at the clone's current build (its `wow-ui-source` skill
  checks it matches).
- `docs/FOREVER-PROBE.md`: what has been measured in game for this addon.

The rule is **measured beats reasoned**. Anything spell-, item- or combat-dependent is confirmed with
the dev probe (`Tools/PortalRouletteProbe`, `/fp pr`) before code relies on it.
- The probe is a ForeverProbe module (`C:\Projects\WoW\ForeverProbe`, its `docs/GUIDE.md`; read
  `C:\Projects\WoW\References\Docs\PROBES.md` first). Its lines go to the `/fp` console and
  `PortalRouletteProbeDB.log`, never chat. What needs the owner in game is a procedure
  (`Probe:Steps`, `/fp steps pr <name>`), and its results are read from the SavedVariables after
  their `/reload`. Never edit ForeverProbe from here: a need is an issue on Spotnick2/ForeverProbe,
  worked around in the module with the issue number meanwhile (today ForeverProbe#19).

## Build, test, deploy
- Tests: `pwsh tests/run.ps1` (Lua 5.1 at `C:\Program Files (x86)\Lua\5.1\`): `luac -p` over every
  Lua file and the LibGlass/LibShowcase checkouts against their `.pkgmeta` tags, then
  `tests/test_*.lua`. Reading an unstubbed global is an error. Stub a global only after confirming
  it in the API dump.
  - The test scaffolding is WowTestKit (`C:\Projects\WoW\WowTestKit`; its README is the reference)
    at the commit and client build `tests\kit.pin` names. `tests\run.ps1` puts that commit in
    `%LOCALAPPDATA%\WowTestKit\<sha>` and hands off to the kit's runner; CI fetches it with
    `tests\fetch_kit.sh`. `tests\kit.lua`, `kit.ps1` and `fetch_kit.sh` are the kit's bootstrap
    copies: never edit them here. A kit need is an issue on the kit, worked around in
    `tests\wow_stubs.lua` with a `-- WowTestKit #N:` comment meanwhile. `tests\run.ps1 -KitDev`
    runs against the `..\WowTestKit` working copy instead of the pin.
  - The probe's tests (`tests/test_probe.lua`) load ForeverProbe from its checkout
    (`$env:FOREVERPROBE`, else `..\ForeverProbe`); locally a missing checkout is an error. It is
    private, so CI sets `FOREVERPROBE_OPTIONAL=1` and that file skips. Run the tests locally before
    every PR that touches the probe.
  - A kit pin bump: copy the three bootstrap files from the new kit commit, change `tests\kit.pin`,
    then `pwsh tests/kit.ps1 -Compare HEAD -Snapshot <script>` (WowTestKit README, "Comparing two
    pins"). Every differing result line or snapshot line needs a reason the PR names.
- New client builds (root `CLAUDE.md`): **a build with the same Interface is a diff**, checked
  centrally; this repo gets an issue only if it uses a name the diff removed or changed. Nothing
  records or announces the build the addon was checked on. **At an Interface bump**, the full
  re-check: the `## Interface:` line, then re-run `/fp pr` (`docs/FOREVER-PROBE.md`) for the facts
  that depend on client behaviour: the secure click edges, combat lockdown and secret values, mask
  clipping, the macro count on the bar, the summon and invite paths. `tests\kit.pin`'s build moves
  then, or when verifying a diff-flagged name needs that build's kit data.
- Deploy: `pwsh Tools/deploy.ps1` (`-Probe` adds the dev probe, `-ProbeOnly` deploys just the probe).
  - It deploys to `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns`.
  - It copies git-tracked files only, never untracked scratch folders.
  - It deploys the embedded libraries at their `.pkgmeta` pins, what the release ships (#79): clean
    cached copies from `C:\Projects\WoW\References\Tools\Use-LibAt.ps1`. A pin that can't be
    resolved deploys nothing. `-LibGlass`/`-LibShowcase <path>`, then an `$env:LIBGLASS` or
    `$env:LIBSHOWCASE` set on purpose, win over the pin, so `Use-LibAt.ps1 -Repo . -Lib LibGlass
    -PR <n> -Deploy` tries that pull request.
  - `-SiblingLibs` uses the sibling checkouts as they are (`..\LibGlass`, `..\LibShowcase`), to try
    local library work. LibSharedScrollsNetwork (exeDavid's) always deploys its `.pkgmeta` tag's
    files (`git archive`), whichever checkout they come from.
  - `-Probe` and `-ProbeOnly` deploy ForeverProbe, then the probe, through ForeverProbe's
    `Tools\deploy.ps1 -Module` (`$env:FOREVERPROBE`, else `..\ForeverProbe`), which checks and stamps it.
- In game, `/reload` loads everything a deploy brings, a new addon folder, textures and TOC changes
  included (porting guide §5). A full client exit is only for a persistence test (ForeverProbe
  guide, section 7). Enable `/console scriptErrors 1`.
- When the default shell runner is unreliable, use the approved PowerShell executable:
  `C:\Users\nicol\AppData\Local\Microsoft\WindowsApps\pwsh.exe -Command '...'`. Prefer single-quoted
  payloads when the command uses PowerShell variables.

## Releasing
- The guide is `C:\Projects\WoW\References\Docs\RELEASING.md`. A `vX.Y.Z` tag (or `-alphaN`/`-betaN`) publishes
  three times:
  - **CurseForge** (project 1540067, https://www.curseforge.com/wow/addons/portal-roulette) builds
    its own file from the tag through its webhook. No CurseForge key lives in the repo.
  - **GitHub:** `.github/workflows/package-check.yml`'s `release` job publishes the zip `check`
    built and checked, with `release.json` (WowUp) and the tag's `CHANGELOG.md` section as notes.
  - **Wago Addons** (project `nKWwbZKE`, https://addons.wago.io/addons/nKWwbZKE): the `wago` job
    uploads the same zip (`WAGO_API_TOKEN` secret).
- `check` runs on every PR and push: syntax, unit tests, a `-d` package, the zip allowlist, and
  `tests/release_files.sh` (a copy of the guide's template: never edit it here).
- To publish a tag again where a target failed: Actions > Package check > Run workflow from `main`,
  with the tag and `github`/`wago`/`both`.

## Product
- Mage-only. Non-mages get no UI at all.
- The launcher button opens the wheel. On any destination node, **left-click casts the teleport** and
  **right-click casts the portal**. There are no mode tabs. The `swapClicks` option (off by default,
  #49) turns the two clicks round: `Node.ClickIndex`, `ClickLabel` and `ModeOf` are the one mapping
  that the casts, the tooltips, the grouped confirmation and the strip's hint all read.
- The main UI is one **frosted-glass disc** (LibGlass) floating over the world, with no rectangular
  window. Visual targets: `docs/mockups/forever-layout.png` (layout, the approved one) and
  `docs/mockups/forever-glass-wheel.png` (glass material).
  - **Layout per faction** (`LAYOUTS`, `UI/Wheel/Roulette.lua`; #53). Teleport: Dalaran is Alliance
    only (its SkillLineAbility race masks are the Alliance teleports'), so the Alliance keeps the
    diamond below and the Horde has a **tripod**: capitals at 12/4/8. The slots are placed again
    when the faction changes, out of combat only.
  - **Capitals**, Alliance: a diamond inside the disc at 12/3/6 o'clock, Stormwind/Ironforge/
    Darnassus. Horde: the tripod, Orgrimmar/Undercity/Thunder Bluff. Labels sit under the beads.
  - **Dalaran** (Teleport: Dalaran, new in Forever, Alliance only, teleport only) sits inside the
    disc at 9 o'clock. It shows dimmed with "Learn at 50" until learned, and its tooltip says it may
    not be in the game yet (no trainer known, #53).
  - **Karazhan** (Atiesh only) is a satellite outside the disc at about 4 o'clock, linked to the
    rim, as in TBC. Its link reads as the extension of a capital's spoke: for the Horde it is on
    Undercity's ray. A hidden bonus leaves its place empty.
  - **Scroll of Liminal Passage** (#59, `Data/Scroll.lua`): a satellite at 8 o'clock outside the
    rim (mirroring Karazhan; on Thunder Bluff's ray for the Horde), item 213548's icon, a quiet teal
    link (level 0, no comets), "Join party member" and the count or why it can't be used (no
    scrolls: dimmed; not in a party; not resting; cooldown). A click toggles a glass party picker
    (rows of party1-4 by GUID, class icon and colour, offline greyed); picking uses nothing. Only the
    secure **Travel** button (on the root, laid over the picker's look, written out of combat) uses
    it: `/target partyN` + `/use [@partyN] item:213548`. Spell 434752 is a Dummy aimed at the caster,
    so the server picks the member (the owner expects the current target): the macro covers both
    readings and never switches the target back. No API tells another player's resting state: the
    picker states the requirement and the game checks. Members are named in full
    (`GetUnitName(unit, false)`).
    - **The summon** (#63, measured in `docs/FOREVER-PROBE.md`): Travel raises
      `CONFIRM_SUMMON(0, false)` and Blizzard's popup, and nothing teleports until it's accepted. One
      Travel click authorizes one `C_SummonInfo.ConfirmSummon()` (`Scroll:Authorize`): from that
      member's full name, after the scroll's cast succeeded, within 60 s, out of combat, with
      `PlayerCanTeleport`. Any `CONFIRM_SUMMON` consumes it, and a failed cast, combat, a new Travel
      or the member leaving drops it. Anything else is left to the popup. After accepting, the
      leftover popup is closed (`StaticPopup_Hide`) only when it is the only dialog shown and the
      gamepad UI is off (GlassPearls#171's taint gates).
    - **A Cozy Sleeping Bag** rests the player, but the scroll refuses it. Its aura 1331671 makes the
      node "Sleeping bags don't count" and leaves Travel inert. The picker's hint wraps to three lines.
    - **Find a host** (#64, `Core/ScrollNetwork.lua`, `docs/SCROLL-NETWORK.md`): the picker's second
      view lists hosts from LibSharedScrollsNetwork-3.0. Traveller only: never `SetOpen`,
      `SetInviteCheck` or `SetAudience`. It browses only while the view is open (`Refresh`/`Release`
      with an owner). One Ask at a time. The asked host's own ordinary invite is accepted within our
      60 s window, then the Party view and Travel finish the trip. `Arrived` is sent once, on a summon
      from the host and standing near them. Leave group is the player's click. Travel's secure
      button is cleared and hidden in that view, and its own action button is a plain one.
  - **Center:** a smart hearth orb (Hearthstone, then Crumbling Hearthstone, then owned hearth toys)
    with a cooldown arc and the bind location.
  - **Reagent strip** under the disc: Rune of Teleportation and Rune of Portals counts (reagent bag
    included) and the click hint. It hides its counts when the legacy reagent-free talent applies
    (states: required / free / unknown; unknown keeps the counts).
  - **Header pill:** title, then the lock, music note, gear (options), close. The lock (#67,
    `lockWheel`, locked by default) lets the title drag the wheel's root, out of combat
    (`Roulette:StartMove`/`StopMove`). The root is the movable frame, never the stage (#68).
  - **City music** (#57, `Core/Music.lua`, on by default as `cityMusic`): hovering a destination's
    bead plays its signature theme, the intro the game plays on entering the city
    (`Destinations.MUSIC`: one FileDataID each, from the 71139 IntroSound / ZoneIntroMusicTable
    tables); leaving the bead, closing the wheel or combat hands the zone's music back. Gnomesweeper's
    recipe: `PlayMusic(fileID)`, `StopMusic()` only for music we started, replayed on zone events.
    Karazhan plays Deadwind Pass's (its own candidates are silent on Forever). The note by the gear mutes it (greyed
    under a red slash), as does the options page. With the
    game's music off, `cityMusicAlways` (off by default) plays it as a sound instead
    (`PlaySoundFile` on the addon's channel, faded out by its handle).
- Cinematic camera (default ON since schema 5) through LibShowcase-1.0: the character faces the
  camera and the game UI is hidden, all restored on exit, combat, logout and after a crash.
- Floating launcher (hides once its `/pr` macro is on a bar, or with the `showLauncher` option),
  minimap button (LibDBIcon) and Addon Compartment entry, all hideable.
- The `actionBarCount` option (off by default, #52) puts a rune count on the `/pr` macro's action
  button: `#show item:<rune>` above `/pr`, the icon kept (`docs/FOREVER-PROBE.md`, run 5). Plain
  `/pr` while reagents are free. At 0 the button greys out but still opens the wheel (as chosen).
  Only the three bodies the addon writes are ever rewritten.
- `/pr preview` renders the whole wheel on a low-level character with no castable actions.
- **Glass suite integration, only when Glass UI is loaded** (`Core/GlassUI.lua`, `UI/UtilityButton.lua`).
  Without Glass UI nothing is asked, reported or registered, and the addon looks and behaves as on its own.
  - Glass UI's suite (`GlassUI/docs/SUITE.md`, dynamic roster member GlassUI#107): one `Theme` answer
    at `PLAYER_LOGIN`, every class, before any glass is built. Following means LibGlass's Pearl preset
    (r11+), with our own disc tuning, rim art and panel tuning suspended (`Skin:OwnLook()`). Not live:
    a change applies after `/reload`.
  - Glass Action Bars' Utility bar (GAB#52, its `docs/PUBLIC-API.md` version 2): with Glass UI and GAB,
    a mage registers the launcher as a provider button (off until ticked in GAB's options). While it is
    shown there (`OnHosted(true)`), the floating launcher and its macro prompt stay hidden.

## Technical guardrails
- Secure casting (see the plan and `Core/SecureAction.lua`):
  - `SecureActionButtonTemplate` with `RegisterForClicks("AnyUp", "AnyDown")`.
  - Numbered attribute families only (`typeN` + `spellN`/`itemN`/`toyN`). Never unnumbered `type`, and
    **never `typerelease`**, which consumes two reagents.
  - Secure buttons are stationary and are the only mouse-enabled frames in their footprint. Visuals
    and animations live on mouse-disabled children.
  - Attribute writes happen out of combat, via a coalesced rebuild at `PLAYER_REGEN_ENABLED`.
  - No `SecureHandler*`, state drivers or `WrapScript`: they are broken on this client.
- Combat:
  - The parent of secure buttons is protected: no Hide, move, scale or reparent in combat.
  - Secret values (cooldowns, counts in combat): never compare, truth-test or do arithmetic on an
    API return without `ns.API.Readable`. Pass them to widgets untouched.
- SavedVariables load after the addon's files: read them at `PLAYER_LOGIN`, never at file scope.
- Register events through `ns.API.RegisterEvents` (pcall; a false return is a failure).
- Options use the Settings canvas API, with the page hidden right after creation. There is no
  UIDropDownMenu: use radio groups.
- Animations are AnimationGroups on visual frames. Keep them tasteful and light (fade, slight scale,
  slow rotation, sheen).
- Embedded libraries live in `Libs\` (gitignored, pinned in `.pkgmeta`): LibGlass-1.0,
  LibShowcase-1.0, LibSharedScrollsNetwork-3.0 (third party, MIT, r9, #64), LibStub, CallbackHandler,
  LibDataBroker, LibDBIcon.

## Media
- Addon TGAs live in `Media\`. Generated art comes from scripts in `Tools\`: never hand-edit a
  generated TGA.
- Prefer the addon's own iconography. Built-in icons are a fallback.
