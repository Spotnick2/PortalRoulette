# Forever probe results

What `Tools/PortalRouletteProbe` (`/fp pr`, a ForeverProbe module; `/prprobe` before #13) measured
on the WoW: Forever client. The rule is **measured beats reasoned**: code relies on a row here only
once it says MEASURED.

## How to run it

The probe is a module of ForeverProbe, the shared probe host (`..\ForeverProbe`, its
`docs/GUIDE.md`). Its lines go to the `/fp` console and to its saved log, never to chat.

1. Deploy it with `pwsh Tools/deploy.ps1 -ProbeOnly` (or `-Probe`, with the addon). Either one
   deploys ForeverProbe first, then the probe through ForeverProbe's `deploy.ps1 -Module`, which
   checks it and stamps its TOC with the commit. `/reload` loads them, a brand-new folder included.
2. Log in on the mage, then run `/console scriptErrors 1`.
3. Run the commands and procedures below. A procedure (`/fp steps pr <name>`) is a small panel of
   buttons, one step at a time: it saves every outcome, and the owner types what they see in its
   Note box. `/fp` shows the console.
4. `/reload` (or log out), so the client writes the results. A session then reads them from
   `WTF\Account\<ACCOUNT>\SavedVariables\`, so nothing needs sending:
   - `PortalRouletteProbe.lua`: `log` (every line, the `STEP` lines included) and each run's own
     lines, in the format the results below were read from (`core`, `tips`, `traits`, `secure`,
     `combat`, `gfx`, `popup`, `persist`, `reagentbag`, `reagenteconomy`, `macrocount_*`, `scan`, `logins`, ...);
   - `ForeverProbe.lua`: `steps.records` (each procedure's results and notes), the screenshots,
     and the blocked actions in the host's `log`.

| Step | Command | What it does |
|---|---|---|
| 1 | `/fp pr core` | Core run: spell and item IDs, hearth, toys, talents, spellbook, CVars. Instant. |
| 2 | `/fp pr tips` | Spell tooltips for every teleport and portal (about 5 s, async). |
| 3 | `/fp pr scan` | Finds every "Teleport:"/"Portal:" spell ID, including the Dalaran ID. It takes a few minutes; progress is logged, and running it again cancels. `/fp pr find <text>` also matches names containing the text. |
| 4 | `/fp steps pr secure` | Shows the secure test buttons, waits until each was left-clicked once and the "R" one right-clicked too, then waits for a fight (a training dummy or a mob) with the panel shown: the combat tests run once lockdown starts. Then it waits for the end of combat. |
| 5 | `/fp steps pr keyup` | Step 4 with `ActionButtonUseKeyDown` set to 0 (the cast-on-release path), then puts the CVar back. |
| 6 | `/fp steps pr gfx` | Shows the graphics panel, asks whether it looks right and takes a screenshot, then hides it. |
| 7 | `/fp steps pr popup` | Runs the popup test, asks whether an "experimental CVar" confirmation popup appeared, then a `/reload` and a minute of play: checks no action was blocked, and asks about taint errors. |
| 8 | `/fp steps pr persist` | Writes the camera CVar markers, asks for a **full exit** and relaunch, reads them back at login (PASS = they persisted), then restores them. |
| 9 | `/fp steps pr reagentbag` | Asks for one Rune of Teleportation in the **reagent bag**, then reads the count and every bag. PASS = `GetItemCount` includes the reagent bag. |
| 10 | `/fp steps pr talent` | Asks for the talent or perk that removes reagent costs (its name in the Note box) and whether it is learned, then records the talent tree and which Reagent Economy spell ID is known. |
| 11 | `/fp steps pr macrocount` | #52: makes a test character macro "PR Probe Count" (`#show item:17031` above `/pr`, the launcher's icon) and puts it on the cursor for an action bar. Then it reads what the bar shows (`C_ActionBar.GetActionDisplayCount`, texture, usable) for the teleport rune, the portal rune, an item carried none of, and plain `/pr`, with a screenshot and a question for each, and deletes the macro. Results: `macrocount_<variant>`. |
| 12 | `/fp steps pr scroll` | #63: the Scroll of Liminal Passage. Records every scroll cast event, `CONFIRM_SUMMON` (reason, flag, summoner, area), the dialogs shown, invites and arrival to `scroll` (kept across a /reload). Then two one-shot trials, each armed for the alt only: `C_SummonInfo.ConfirmSummon()` after the measured cast, reason and summoner, and `AcceptGroup()` for an ordinary invite from the alt, with a `DeclineGroup` hook, blocked actions and a taint check after a /reload. Ends with auras and `IsResting()` in an inn, a capital and a Cozy Sleeping Bag, and Travel tried from the bag outdoors and in an inn. |

The one-off commands are also there: `/fp pr secure` and `/fp pr gfx` (show or hide the panels),
`/fp pr spell <id>`, `/fp pr item <id>`, `/fp pr traits`, `/fp pr popup`, `/fp pr cvarmark` /
`cvarrestore`, and `/fp pr clear` (empties the saved results and the log). `/fp pr` lists them.
The results below name the old commands (`/prprobe ...`) they were measured with.

## Results

Run 1: build 70205, 2026-10-04. Level-10 High Order Skyborne mage (Alliance), bound at Valanaar.

### Spells
| Item | Status | Result |
|---|---|---|
| Vanilla teleport IDs 3561/3562/3565/3567/3563/3566 exist | MEASURED 70205 | All exist; names are correct; cast time 9.9 s; 120 mana. |
| Vanilla portal IDs 10059/11416/11419/11417/11418/11420 exist | MEASURED 70205 | All exist; 850 mana; 10 yd range; 1 min cooldown. |
| Teleport: Dalaran spell ID(s) | MEASURED 70205 | **1297659, 1297660, 1308652**. It is still OPEN which one a mage learns (needs level 50). The data table lists all three, known one first. |
| Other new travel spells | MEASURED 70205 | **Portal: Karazhan 28148** (the TBC Atiesh spell) and **Portal: Valanaar 1269466** (Skyborne home zone?) exist. Also Portal: Elsewhere 1232033 and Teleport: Elsewhen 465789 (unrelated?). The `tips` run of probe v2 dumps their tooltips. |
| `C_Spell.GetSpellDescription` | MEASURED 70205 | Returns nothing for the Horde-side spells on an Alliance character. Use names and tooltips, not descriptions. |
| Spell cooldown out of combat | MEASURED 70205 | A plain struct `{startTime, duration, isEnabled, isActive, modRate}`. |

### Items and reagents
| Item | Status | Result |
|---|---|---|
| Rune of Teleportation 17031 / Rune of Portals 17032 exist | MEASURED 70205 | Both exist, class 15/1 "Reagent". 17032 was uncached at first (GetItemInfo returned nothing; GetItemInfoInstant and GetItemIconByID work). |
| Counts include the reagent bag (bag 5) | MEASURED 70959 | Moot: **a Rune of Teleportation can't be put in the reagent bag** (the client says so; run 3, `reagentbag`). With a 10-slot reagent bag equipped, the runes sit in the normal bags and `GetItemCount` counts them (4 = 3 + 1 in bag 3). |
| Reagent line format in spell tooltips | MEASURED 70205 | Line text is `"Reagents: \|n\|cffff2020Rune of Teleportation\|r"`, red when missing. The data loaded on the first try. |
| Reagent-free talent: name and spell ID | PARTIAL (70959: not learned) | It is the **Perk "Reagent Economy"** (1 rank, Resourcefulness tab): "Your class abilities no longer require reagents purchasable from vendors". It is not a class talent. Its spell ID comes from `/prprobe scan` (probe v2); detect it with `IsPlayerSpell(id)`. |
| Atiesh 22589 exists | MEASURED 70205 | It exists (2H staff); GetItemSpell was uncached. Portal: Karazhan 28148 exists as a spell. |
| Crumbling Hearthstone 282006 | MEASURED 70205 | It exists (consumable); not carried. |

### Hearth
| Item | Status | Result |
|---|---|---|
| `C_Container.PlayerHasHearthstone()` | MEASURED 70205 | **Returns nil even with Hearthstone 6948 in the backpack.** Fall back to `C_Item.GetItemCount(6948)`. |
| Hearthstone item spell | MEASURED 70205 | `GetItemSpell(6948)` = "Hearthstone", 8690. |
| Toys | MEASURED 70205 | `C_ToyBox.GetNumToys()` = 20, none owned. |
| Secure `type1=item` hearth casts once per click | MEASURED 70959 | Yes: 2 edges, 1 cast, clicked on its own (run 3, second pass). The first pass's 2 casts shared a quick click on the next button. |
| Secure `type1=toy` | OPEN | Runs 3 and 4: 0 casts, no error, with toy 289439, three times (CVar 1 and 0). Its cooldown wasn't read, so "on cooldown" and "type1=toy doesn't cast" can't be told apart. |

### Secure casting (ActionButtonUseKeyDown = 1)
| Item | Status | Result |
|---|---|---|
| `spell1=<numeric ID>` casts | MEASURED 70205 | Yes: 2 edges, 1 cast per click. Rank 1 is cast when given the rank-1 ID: Frost Armor 168. |
| `spell1=<name>` casts | MEASURED 70205 | Yes, 1 cast. |
| `type2/spell2` on right-click | MEASURED 70205 | Yes, 1 cast. Left-click on a type2-only button casts nothing (no fallthrough). |
| `useOnKeyDown` true/false attribute | MEASURED 70205 | Both give 1 cast per click with the CVar at 1. |
| ActionButtonUseKeyDown = 0 | MEASURED 70959 | **1 cast per click on every button**, 2 edges each: `spell1` numeric and by name, the right-click, `useOnKeyDown` true and false, the `type1=item` hearth and the hearth macro (run 4, clicks 2 to 5 s apart). So the wheel's `AnyUp`+`AnyDown` buttons cast once whatever the CVar. Run 3's 2-cast counts came from clicks 0.5 s apart sharing a counting window. The CVar was put back (1) both times. |
| `itemN="16"` main-hand slot | INCONCLUSIVE | 0 casts and no error, because the weapon has no Use effect. |
| In combat: EnableMouse/SetAlpha/SetParent/SetUIVisibility | MEASURED 70959 | Under lockdown, on a secure button and its panel: **blocked** (ADDON_ACTION_BLOCKED, no effect): EnableMouse, SetAttribute, the panel's SetParent, SetUIVisibility(false) and (true). **Allowed**: SetAlpha on the button and the panel, UIParent:SetAlpha. Run 3 has the lines. |

### Graphics
| Item | Status | Result |
|---|---|---|
| Unsliced circle masks at 40, 64 and 320 px (TempPortraitAlphaMask) | PARTIAL 70959 | 70205: no errors, round clipping. 70959 (run 3, `gfx`): no errors. The owner's "no" meant they couldn't tell what the test panel should look like; the addon's own round icons (`Skin.lua`, the same mask) look right in game. In the screenshot the probe's three icons clip to a rounded square with flat sides rather than a circle, with the icon's grey border along the flat edges: not investigated, since the addon looks right. The step now says what to expect. |
| Rotation stays clipped under a static mask | MEASURED 70205 | A round gradient disc, clipped. |
| `SetRadialProgressBarPercent` on a masked texture | MEASURED 70205 | Draws a partial disc. |
| `C_Spell.GetSpellCooldownDuration` + `SetCooldownFromDurationObject` | MEASURED 70205 | Returns a LuaDurationObject and accepts it; no swipe, since the hearth was not on cooldown. |
| `CreateLine` | MEASURED 70205 | Works. |

### Misc
| Item | Status | Result |
|---|---|---|
| `WOW_PROJECT_ID` | MEASURED 70205 | 18. |
| Specialization | MEASURED 70205 | `GetSpecializationInfo(1)` = 1482 "Mage" with pointsSpent 0; specs 2 and 3 are empty. There are **no talent tabs**, so the launcher theme cannot come from points per tab: use C_Traits, or drop it. |
| Spellbook lines | MEASURED 70205 | General / Frost / Fire / Arcane. |
| Camera CVar defaults | MEASURED 70205 | test_cameraOverShoulder 0, CameraKeepCharacterCentered **1**, CameraReduceUnexpectedMovement 0, cameraDistanceMaxZoomFactor 1, cameraViewBlendStyle 1, ActionButtonUseKeyDown 1, ActionButtonUseKeyHeldSpell 0. |
| CVar persistence | MEASURED 70959 | Across a full exit and relaunch (run 3, `persist`): **test_cameraOverShoulder did not persist** (marker 0.37, back to 0.000000), **CameraKeepCharacterCentered did** (marker 0 kept). CameraReduceUnexpectedMovement's marker equals its default (0), so it shows nothing. Same as across a `/reload` on 70205. The originals were put back. |
| `GameEvent.UnregisterInternalEvent` | MEASURED 70959 | Callable; no ADDON_ACTION_BLOCKED (70205 and 70959). On 70959 (run 3, `popup`): no "experimental CVar" popup after writing test_cameraOverShoulder, nothing blocked after the `/reload`, and no taint errors seen in play. |
| `PlayerCanTeleport()` | MEASURED 70205 | true. |
| `GetBindLocation()` | MEASURED 70205 | "Valanaar". |

## Deferred acceptance (needs a higher-level mage)
- Real teleports at levels 20/30, and portals at 40/50 consuming exactly one rune.
- Teleport: Dalaran at 50.
- The reagent-free talent on/off tooltip comparison, which gates the tooltip signal in Auto mode.
- Karazhan through an equipped Atiesh.

## Close the wheel when a cast starts (#17; build 70959, 2026-11-18)

The owner's in-game check of #23, with the option ticked: teleports and portals cast from the wheel
"worked fine", with nothing to report. The wheel now closes on `UNIT_SPELLCAST_START` (the cast bar),
not on the request (`UNIT_SPELLCAST_SENT`). The cinematic camera's restore and a cast on mouse release
were in the check asked for, but weren't reported on separately.

## Launcher pickup investigation (2026-10-05)

- Owner observation: normal left-drag reaches the launcher handler, but after
  `pcall(PickupMacro, index)` returns successfully, `GetCursorInfo()` does not
  report a macro. Repeated three times. Shift-drag moves the launcher correctly.
- The saved launcher macro exists with body `/pr` and the custom launcher TGA
  path. This does not establish that the client resolves that icon for pickup.
- Owner isolated the cause in Blizzard's `/macro` window: **no icon was set**,
  and dragging failed there too. Assigning an icon made the same macro draggable.
  This confirms icon resolution, rather than the launcher's mouse handler, is the
  cause of this report. The launcher now supplies a native numeric icon for macros
  and preserves icons selected manually. Its own custom textures remain separate.
- Unit-test pickup fakes verify addon control flow only, not client acceptance.

## Run 2 (build 70205, 2026-10-04)
- **Reagent Economy** perk spell IDs: 1225503, 1262636, 1262638, 1262643, 1262647, 1262650, 1262654 and 1262662 (one per class?). None is known at level 10. Detection is "free" when `IsPlayerSpell` is true for any of them. Which ID belongs to mages is still OPEN until the perk can be taken.
- Teleport: Dalaran tooltips:
  - **1297659** is the mage spell: 120 mana, 9.9 s cast, Rune of Teleportation.
  - **1308652** has no reagent ("Teleports you to Dalaran"), so it is probably an item or other source.
  - 1297660 is an instant, 100 yd effect spell.
  - The table uses 1297659 first, then 1308652.
- Portal: Karazhan 28148: 10 yd range, 9.9 s cast, 1 min cooldown, no reagent line.
- Portal: Valanaar 1269466: 0.25 s cast, 1 min cooldown. This is not a mage spell (a zone/NPC portal); the addon ignores it.
- Portal: Elsewhere 1232033 and Teleport: Elsewhen 465789 are unrelated (an NPC ability and a Tanaris event).
- `SPELL_DATA_LOAD_RESULT` fires for each requested spell (success = true).
- Secure **`type1=macro`, `macrotext1="/use item:6948"`**: 1 cast per left click; right click does nothing. The `type1=item` hearth button was not recorded (OPEN).
- The experimental-CVar popup did **not** appear after `GameEvent.UnregisterInternalEvent` + writing `test_cameraOverShoulder` (no ADDON_ACTION_BLOCKED). Taint after `/reload`: none reported.
- **`InCombatLockdown()` is false inside `PLAYER_REGEN_DISABLED` handlers**: lockdown starts right after. The combat run therefore measured nothing under lockdown. Probe v3 waits for lockdown; the run is still OPEN. This matters for the addon: anything done in a REGEN_DISABLED handler still runs unlocked, which gives a last out-of-combat moment for restoring the UI.

## Run 3 (build 70959, 2026-11-18)

The first runs on ForeverProbe: `/fp steps pr secure` twice, read from the SavedVariables
(`ForeverProbe.lua` `steps.records`, `PortalRouletteProbe.lua` `secure` and `combat`). Both finished
with the combat check PASS. On the first pass the clicks step was completed by hand (the "R" button
was not right-clicked). On the second it completed itself ("10 clicks recorded"). The combat lines
were the same both times.

**Combat, under lockdown** (`InCombatLockdown() = true`; the panel `IsProtected() = true, false`, i.e.
protected through its secure buttons):

| Call | Result |
|---|---|
| `button:EnableMouse(false)`, then `(true)` | Blocked both times; `IsMouseEnabled()` stays true. |
| `button:SetAlpha(0.5)`, `panel:SetAlpha(0.5)` | Allowed (`GetAlpha()` = 0.502). |
| `button:SetAttribute("probeAttr", 1)` | Blocked; the attribute stays nil. |
| `panel:SetParent(nil)` | Blocked; the parent stays UIParent. |
| `SetUIVisibility(false)`, `SetUIVisibility(true)` | Blocked both times; UIParent stays shown. |
| `UIParent:SetAlpha(1)` | Allowed. |
| `C_Item.GetItemCooldown(6948)` | Plain values: `0, 0, true`, and on the global cooldown `122929.45, 1.5, true`. |
| `C_Spell.GetSpellCooldown(168)` | `startTime`, `duration` and `modRate` secret; `isEnabled` and `isActive` plain. |
| `C_Item.GetItemCount(17031)` | **Plain** (4), not secret, in combat. One reading: keep `ns.API.Readable` on counts. |

Each blocked call raises ADDON_ACTION_BLOCKED, which an error catcher (Bugsy) reports against the probe
as `UNKNOWN()`: expected, since that is what the run measures.

So the guardrails hold: the wheel must hide, reparent and give back the UI before lockdown (inside
`PLAYER_REGEN_DISABLED`, run 2), and only alpha can change in combat.

**Clicks** (ActionButtonUseKeyDown 1). Each line counts the edges and casts from 0.65 s before the
release to 0.6 s after, so quick clicks on neighbouring buttons share them:
- `spell1` numeric, `spell1` by name, `useOnKeyDown` true and false: 2 edges, 1 cast each, as on 70205.
- `type2` button: left-click 0 casts (no fallthrough), right-click 2 edges, 1 cast, as on 70205.
- `hearth item:ID` (`type1=item`): 2 edges, 1 cast on the second pass. The first pass counted 2 casts
  because the "hearth macro" button was clicked right after (its lines show 4 and 3 edges) and its
  cast fell in the same window.
- `hearth macro`: 1 cast per click.
- `toy 289439` (`type1=toy`): 0 casts, no error, on both passes. INCONCLUSIVE: the toy may have been
  on cooldown.
- `item1="16"`: 0 casts, as on 70205 (no Use effect).

**The other six procedures** (the same session, a level-29 mage; all finished):
- `keyup`: the CVar set to 0 (PASS), the clicks recorded by themselves, the combat check PASS, the
  CVar put back to 1 (PASS). Its cast counts were inconclusive (clicks too close together); run 4
  settled them.
- `gfx`: every call returned, with no error. The owner answered **no** to "does it look right?",
  meaning they couldn't tell what the panel should look like (the addon itself looks right in game).
  Screenshot read: the masks clip to rounded squares, not circles (the masks row).
  The gradient disc is round, the radial progress bar draws a partial disc, `CreateLine` draws.
  `SetCooldownFromDurationObject` took the duration object, and no swipe shows (the hearth wasn't on
  cooldown). The panel's own layout overlapped: the 320 px icon covered the radial bar and the
  cooldown. The panel is now 520 px tall, and the step's question describes what each item should
  look like and offers Not sure.
- `popup`: no popup, nothing blocked, no taint seen (the `UnregisterInternalEvent` row).
- `persist`: the full-exit result in the CVar persistence row.
- `reagentbag`: the rune can't go in the reagent bag (the owner's note), so the check's FAIL
  (`reagentBag=0`) is that, not a counting problem.
- `talent`: the owner named **Reagent Economy**, not learned. None of the eight Reagent Economy
  IDs is known; the Mage trait tree (53 nodes) has no reagent talent. Which ID is the mage's stays
  OPEN until the perk is taken.

## Run 4 (build 70959, 2026-11-18)

`/fp steps pr keyup` again, each button clicked alone, 2 to 5 s apart. All six steps done, three
checks PASS (CVar to 0, combat tests, CVar back to 1). The seven casting cases gave 2 edges and 1
cast each (the ActionButtonUseKeyDown = 0 row); the `type2` button's left-click, the toy and
`item1="16"` gave 0 casts.

## Run 5: a rune count on the launcher macro (#52; build 71139, 2026-11-30)

`/fp steps pr macrocount`, level-44 Horde mage, 9 Runes of Teleportation and 5 Runes of Portals.
All 17 steps done, both checks PASS. A character macro with the launcher's icon (5929586) and
`#show item:<id>` above `/pr`, on a Blizzard action bar:

| Body | Texture | `GetActionDisplayCount` | `IsUsableAction` | Seen in game |
|---|---|---|---|---|
| `#show item:17031` + `/pr` | 5929586 | "9" | true, false | **our icon with "9"**; the wheel opens |
| `#show item:17032` + `/pr` | 5929586 | "5" | true, false | our icon with "5" |
| `#show item:5140` + `/pr` (none carried) | 5929586 | "0" | **false**, false | **greyed out**, "0"; a click **still opens the wheel** |
| `/pr` | 5929586 | "" | true, false | as today |

- **The macro keeps its own icon.** The `#show` item gives the count, not the texture.
- `IsItemAction` and `IsStackableAction` are true with `#show`, `IsConsumableAction` false;
  `GetMacroItem` names the item.
- **The count follows the bags at once:** a Rune of Teleportation bought with the button on the
  bar changed its number straight away.
- **The tooltip is the macro's name** ("PR Probe Count"), not the item's.
- **At 0 the button greys out**, as a spell lacking its reagent does, but the macro still runs.

## City music (#57; build 71139, 2026-11-30)

The addon itself on the owner's Horde mage, with `/pr debug trace on`, no probe:
- **`PlayMusic(fileID)` plays each city's intro theme** (`Destinations.MUSIC`, from AreaTable /
  WMOAreaTable IntroSound → ZoneIntroMusicTable → SoundKitEntry). The owner heard every one play,
  and the zone's music came back when the pointer left the bead.
- **With the game's music off** (`Sound_EnableMusic` 0) and `cityMusicAlways` on,
  `PlaySoundFile(fileID, "SFX")` returned `willPlay true` for Orgrimmar 8181039, Thunder Bluff
  8180995, Undercity 8181009 and Karazhan 6653571 (the first Karazhan Crypts file). The owner heard
  them, and `StopSound(handle, 600)` faded each one out on leave.
- No Lua error (Bugsy).

## Scroll of Liminal Passage (#59; build 71139, 2026-11-30)

The addon itself on the owner's Horde mage, partied with their alt Karuzo, with `/pr debug trace on`:
- **Travel teleported the mage to the chosen member.** The owner did the full teleport with
  scrolls. The trace shows two Travels to Karuzo through `party1` (13:49:57 and 13:50:19). The
  second ended in a loading screen (`forced exit: loading`).
- So the Travel macro (`/target party1` + `/use [@party1] item:213548`) gives the server what it
  needs. Which part it reads (the new target or the use's explicit unit) is not separated: the
  macro sends both.
- No Lua error from the scroll's node, picker or Travel (Bugsy: nothing after 12:40).
- Not measured yet: the game's error texts when the other player isn't resting or is out of
  reach, and any cooldown after a use.

### Karazhan's music (#57, #60; build 71139, 2026-11-30)

- Season of Discovery's Karazhan Crypts file 6653571 played as a sound (`willPlay true`, trace), but
  the owner heard nothing over 4 s of hovering. It's ambient ("General - Walk"), probably with a
  quiet opening.
- TBC's Karazhan opera music, **FileDataID 53569** ("Zone-KarazhanOperaWalk"), has no SoundKitEntry
  and no ZoneMusic set on Forever, but the client carries the file: `/run print(PlayMusic(53569))`
  printed `true`, and `PlaySoundFile(53569, "Master")` printed `true` with a handle (owner,
  14:12). It's now Karazhan's music.
- **Update, same day:** in game, 53569 printed `true` but played nothing, and so did the Crypts
  file. Both are accepted and silent. The files that do play are all Forever's own encodes (the city
  intros, 818xxxx and 828xxxx). Karazhan has no music now: hovering it leaves the zone's music alone.
- **Resolved:** from a silent start (`/console Sound_EnableAllSound 0` then `1`),
  `PlaySoundFile(53569, "Master")` plays nothing. The music heard while testing ids was a leftover
  sound from an earlier test. **Deadwind Pass's music, 8180772** (AreaTable 41 → ZoneMusic 2
  "Zone-EvilForest", kit 2524, a Forever encode) plays, and so does Orgrimmar's 8181039. Karazhan
  plays 8180772, the zone around the tower where Atiesh's portal lands.
- Testing tip: `PlayMusic` is silent with the game's Music off, and a `PlaySoundFile` handle that
  is never stopped keeps playing under the next test. Restart all sound between tests.
- **The scroll's node** plays file 53237 on hover (the owner's pick). Like 53569, no sound kit on
  Forever references it, but this one is heard in game (owner, 71139). So the older files vary:
  53189 (Gnomeregan) and 53237 play, 53569 doesn't. Check each one by ear.

## The scroll's summon, invite and rest (#63; `/fp steps pr scroll`, build 71139, 2026-12-02)

The owner's Horde mage and their alt Kaleidria (account SPOTNICK3, run #790-791), with the
procedure recording every event (`PortalRouletteProbeDB.scroll`). Scrolls: 4 at the start, then 3,
2 and 1 after each completed trip. **One scroll per Travel.** Cancelling the leftover dialog (below)
cost nothing.

### The summon
- **Travel is a summon.** The scroll's cast runs `UNIT_SPELLCAST_SENT`, `START`, then `SUCCEEDED`
  about 0.9 s later. Then `CONFIRM_SUMMON(0, false)` fires on the mage: reason 0, the starting-area
  flag false, all readable. Only Blizzard's ordinary `CONFIRM_SUMMON` popup shows: "Kaleidria
  Kashmere wants to summon you to Orgrimmar. The spell will be canceled in 2 Minutes."
- `C_SummonInfo.GetSummonConfirmSummoner()` gives the alt's **full name, "Kaleidria Kashmere"**,
  exactly what `GetUnitName("party1", false)` gives. `GetSummonConfirmAreaName()` gives the alt's
  zone ("Orgrimmar"), `GetSummonConfirmTimeLeft()` 120, and `GetSummonReason()` 0.
  `PlayerCanTeleport()` was true and the player out of combat, all readable.
- **Nothing teleports until the summon is accepted.** In trips 1 and 3 the owner's GlassPearls
  accepted it after its 2 s delay. The chat says "Summon to Orgrimmar: accepting in 2 s", and the
  loading screen started 2.2-2.4 s after `CONFIRM_SUMMON`.
- **`C_SummonInfo.ConfirmSummon()` from addon code works** (trip 2, the probe's one-shot trial,
  after the measured cast event, reason, flag and summoner matched). The loading screen started
  0.1 s after the call, and nothing was blocked.
- **The leftover dialog.** After an addon's `ConfirmSummon` (the probe's or GlassPearls'), the
  popup stays up once the mage has arrived. Its text is then blank ("wants to summon you to . The
  spell will be canceled in 2 Minutes", screenshots), since the summon is gone. It isn't the
  game: Blizzard closes the popup only from its own button (`StaticPopup_OnClick`) or on
  `CANCEL_SUMMON` (`HideSummonConfirmationDialogs`), and an addon's call goes through neither.
  Clicking its Cancel calls `CancelSummon` with nothing pending: `CANCEL_SUMMON` fired, and the
  count didn't move. The fix for an addon that confirms the summon is Blizzard's own close:
  `StaticPopup_Hide("CONFIRM_SUMMON")`. It only hides the dialog: `StaticPopup_Hide` doesn't run
  `OnCancel`, and `CONFIRM_SUMMON` has no `OnHide` (wow-ui-source, `StaticPopup.lua`,
  `GameDialogDefs.lua`; not measured yet).

### Arrival
- A loading screen comes every time, even within one city (trip 2, Valley of Spirits to the Cleft
  of Shadow, both Orgrimmar: 0.1 s long).
- After arrival, the mage's `UnitPosition` equals the alt's exactly (1768.9, -4318.5, map 1454).
  The alt's position is readable from another zone too: from the Crossroads, `UnitPosition("party1")`
  gave its Orgrimmar position. So "near the host" can corroborate an arrival.

### The invite
- `PARTY_INVITE_REQUEST` from the alt: `"Kaleidria Kashmere"` (full name), tank, healer and damage
  all false, `isNativeRealm` false, `isCrossShard` false, `allowMultipleRoles` false, the inviter
  GUID readable (`Player-6796-00EE0013`, the alt's), quest session false.
  `WillAcceptInviteRemoveQueues()` was false.
- **`AcceptGroup()` from addon code works** (the one-shot trial): `IsInGroup()` true 1.5 s later,
  the popup closed, `DeclineGroup` was not called, and nothing was blocked. Caveat: the alt runs an
  auto-invite addon, and GlassPearls also answers invites, so the owner marked this step unsure.
- After a `/reload` and a minute of play: nothing blocked, no Lua error (owner).

### Resting and the Cozy Sleeping Bag
- In an inn and in a capital (Orgrimmar), `IsResting()` is true and there is no bag aura.
- **In a Cozy Sleeping Bag outdoors** (Durotar), `IsResting()` is true too, and the player has
  **aura 1331671 "Resting"**, with 1283391 "Campfire Nearby". No snapshot outside the bag had
  1331671. Travel was refused at once: `UNIT_SPELLCAST_SENT`, then `UNIT_SPELLCAST_FAILED` with
  "You can't use that here." (UI error 57), and no scroll was used.
- Getting up drops 1331671 (`PLAYER_UPDATE_RESTING`), so an inn can't be reached with it up (the
  owner: "it's impossible to have the bag aura"). 1229741 "Camp Benefits" stays, and it doesn't
  block: Travel from Razor Hill's inn with it up teleported normally.
- So **aura 1331671 marks resting the scroll refuses.** Not measured: a bag unrolled inside an inn
  or a city.
