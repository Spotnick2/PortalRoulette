-- The dev-only probe, a ForeverProbe module (/fp pr): every command runs
-- against the stubbed client without touching an unstubbed global, secrets
-- are never formatted, and its lines go to the /fp console and its saved log,
-- never to chat. The host is loaded first, from its checkout (harness.lua's
-- loadForeverProbe: $FOREVERPROBE, else ..\ForeverProbe).

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")

WoW.spells[3561] = { name = "Teleport: Stormwind", known = false }
WoW.spells[10059] = { name = "Portal: Stormwind", known = false }
WoW.spells[168] = { name = "Frost Armor", known = true, usable = true }
WoW.spells[8690] = { name = "Hearthstone", known = true }
WoW.items[17031] = "Rune of Teleportation"
WoW.items[6948] = "Hearthstone"
WoW.counts[17031] = 7
WoW.toys[54452] = true

WoW.hearthstone = nil  -- measured on 70205: nil even with a Hearthstone carried
WoW.counts[6948] = 1

-- The scroll procedure (#63): summon, invite and rest APIs, all in the 71139
-- dump. Defined before the probe loads, so its DeclineGroup hook attaches.
local summon = { summoner = "Karuzo Sumner", confirmed = 0, reason = 0, canTeleport = true }
C_SummonInfo = {
    GetSummonConfirmSummoner = function() return summon.summoner end,
    GetSummonConfirmAreaName = function() return "Orgrimmar" end,
    GetSummonConfirmTimeLeft = function() return 120 end,
    GetSummonReason = function() return summon.reason end,
    ConfirmSummon = function() summon.confirmed = summon.confirmed + 1 end,
}
function PlayerCanTeleport() return summon.canTeleport end
local invite = { accepted = 0, declined = 0, removesQueues = false }
function AcceptGroup() invite.accepted = invite.accepted + 1 end
function DeclineGroup() invite.declined = invite.declined + 1 end
function WillAcceptInviteRemoveQueues() return invite.removesQueues end
local fighting = false
function UnitAffectingCombat() return fighting end
function GetUnitName(unit)
    local i = type(unit) == "string" and tonumber(unit:match("^party(%d)$"))
    if i then return WoW.party[i] and WoW.party[i].name end
    return unit == "player" and "Tester Example" or nil
end
function UnitPosition() return 100, 200, 0, 1 end
function GetSubZoneText() return "Valley of Strength" end
function GetRealZoneText() return "Orgrimmar" end
local auras = rawget(_G, "C_UnitAuras") or {}
C_UnitAuras = auras
auras.GetAuraDataByIndex = function(_, i)
    if i == 1 then return { spellId = 1331671, name = "Resting" } end
end

local FP = H.loadForeverProbe()
local S = FP.Steps
local ns = H.loadProbe()
local db = PortalRouletteProbeDB
check(type(db) == "table", "the probe creates its SavedVariable")
eq(db.loginCount, 1, "each login is counted")
check(db.logins and db.logins[1] and db.logins[1].test_cameraOverShoulder, "login records the camera CVars")

-- A ForeverProbe module: /fp pr, its log bound at ADDON_LOADED by reference.
local mod = FP.modules.PortalRouletteProbe
check(mod and FP.byCmd.pr == mod, "the probe registers as /fp pr")
check(type(db.log) == "table" and mod.log == db.log, "its saved log is bound to the host by reference")
eq(ns._test and ns._test.Probe, mod, "the test seam is the module")
local function logHas(text)
    for _, line in ipairs(db.log) do if line:find(text, 1, true) then return true end end
    return false
end
local function consoleHas(text)
    for _, l in ipairs(FP.lines) do if l.m == mod.name and l.text:find(text, 1, true) then return true end end
    return false
end

-- Core run.
H.fp("pr core")
local core = table.concat(db.core or {}, "\n")
check(core:find("teleport.Stormwind.GetSpellInfo = RETURNED"), "teleport spell info is recorded")
check(core:find("item.Rune of Teleportation.GetItemCount = RETURNED 7"), "reagent count is recorded")
check(core:find("PlayerHasHearthstone = RETURNED nil"), "the hearthstone result is recorded")
check(core:find("toys.owned = 1"), "owned toys are counted")
check(logHas("item.Rune of Teleportation.GetItemCount = RETURNED 7"), "the same line reaches the module's log")
check(consoleHas("toys.owned = 1"), "and the /fp console")

-- Secrets are saved as <secret>, never compared.
WoW.combatSecret = true
H.fp("pr item 17031")
local item = table.concat(db.item17031 or {}, "\n")
check(item:find("GetItemCount = RETURNED <secret>"), "a secret count is saved as <secret>")
WoW.combatSecret = false

-- Tooltips run asynchronously and finish.
WoW.advance(0)
H.fp("pr tips")
for _ = 1, 15 do WoW.advance(0.5) end
check(db.tips ~= nil, "the tooltip run finishes and saves")

-- Secure panel: numbered attributes, both click edges, never typerelease.
H.fp("pr secure")
local buttons = H.framesWithTemplate("SecureActionButtonTemplate")
check(#buttons >= 6, "the secure panel has its test buttons")
-- Above other addons' windows, and dragged by its title strip, never over a
-- button (measured in game: at the default strata it was hidden, unmovable).
local panel = buttons[1]:GetParent()
eq(panel:GetFrameStrata(), "DIALOG", "the secure panel sits above other addons' windows")
check(panel:IsMovable(), "the secure panel can be moved")
local handle = panel.dragHandle
check(handle and handle:IsMouseEnabled() and handle:GetScript("OnDragStart"), "its title strip drags it")
check(not panel:IsMouseEnabled(), "the panel itself takes no mouse behind its buttons")
for _, b in ipairs(buttons) do check(b:GetParent() ~= handle, "no secure button sits on the drag strip") end
-- A drag combat interrupts: the client refuses to stop a drag on this
-- protected panel under lockdown, so the drag ends at combat entry (still
-- unlocked), and the release in combat calls nothing protected. The panel is
-- hidden here so that the combat tests (they run while it is shown) stay out.
panel:Hide()
local function drag(script) handle:GetScript(script)(handle, "LeftButton") end
WoW.blocked = {}
drag("OnDragStart")
check(panel._moving, "drag: it starts out of combat")
WoW.enterCombat()
check(not panel._moving, "drag: combat entry ends it, before lockdown")
drag("OnDragStop")
drag("OnDragStart")
check(not panel._moving, "drag: none starts in combat")
drag("OnDragStop")
WoW.leaveCombat()
eq(#WoW.blocked, 0, "drag: nothing blocked: " .. table.concat(WoW.blocked, ", "))
drag("OnDragStart")
drag("OnDragStop")
check(not panel._moving, "drag: out of combat, the release ends it")
panel:Show()
for _, b in ipairs(buttons) do
    check(b._clicks and b._clicks[1] == "AnyUp" and b._clicks[2] == "AnyDown", "both click edges are registered")
    for k in pairs(b._attrs or {}) do
        check(not k:find("^typerelease"), "typerelease is never set")
        check(k ~= "type", "unnumbered type is never set")
    end
end
eq(buttons[1]:GetAttribute("spell1"), 168, "the numeric spell ID test")
eq(buttons[2]:GetAttribute("spell1"), "Frost Armor", "the spell name test")

-- Combat tests run on combat entry and save.
WoW.enterCombat()
check(db.combat == nil, "combat tests wait for lockdown")
WoW.advance(0.1)
check(db.combat ~= nil, "combat tests run once lockdown is on")
check(table.concat(db.combat, "\n"):find("InCombatLockdown = true"), "they run under lockdown")
WoW.leaveCombat()
eq(buttons[1]:GetAlpha(), 1, "the test button is restored after combat")

-- Hearth falls back to item 6948 when PlayerHasHearthstone is nil (70205).
local labels = {}
for _, b in ipairs(buttons) do labels[#labels + 1] = b:GetAttribute("item1") or b:GetAttribute("macrotext1") or "" end
check(table.concat(labels, ","):find("item:6948"), "the hearth button uses the fallback item")

-- Talent tree via C_Traits flags the reagent-free talent.
WoW.traits[5] = { spellID = 77001, rank = 1 }
WoW.spells[77001] = { name = "Arcane Mastery" }
WoW.spellDescriptions[77001] = "Your Teleport and Portal spells no longer require reagents."
H.fp("pr traits")
local traits = table.concat(db.traits or {}, "\n")
check(traits:find("FLAG node5.entry50 = \"Arcane Mastery\""), "the reagent talent is flagged")

-- Graphics panel builds.
H.fp("pr gfx")
check(db.gfx ~= nil, "the graphics run saves")

-- Scan finds names by prefix and can be cancelled.
WoW.spells[99001] = { name = "Teleport: Dalaran" }
H.fp("pr scan 100000")
for _ = 1, 400 do WoW.advance(0) if db.scan then break end end
check(db.scan and table.concat(db.scan.hits, "\n"):find("99001 Teleport: Dalaran"), "the scan finds Teleport: Dalaran")

-- CVar marker round trip.
WoW.cvars.test_cameraOverShoulder = "0"
H.fp("pr cvarmark")
eq(WoW.cvars.test_cameraOverShoulder, "0.37", "cvarmark writes the marker")
H.fp("pr cvarrestore")
eq(WoW.cvars.test_cameraOverShoulder, "0", "cvarrestore puts the original back")

-- Blocked actions: the host's baseline is the only watcher (the probe
-- registers none), and the popup test still records the ones its calls
-- caused (ForeverProbe#19 workaround).
local watchers = {}
for _, f in ipairs(WoW.frames) do
    if f._events.ADDON_ACTION_BLOCKED or f._events.ADDON_ACTION_FORBIDDEN then watchers[#watchers + 1] = f end
end
check(#watchers == 1 and watchers[1] == FP.Baseline.taintFrame, "the only blocked-action watcher is the host's")
H.fp("pr popup")
WoW.fire("ADDON_ACTION_BLOCKED", "PortalRouletteProbe", "SetCVar")
WoW.advance(1)
local popup = table.concat(db.popup or {}, "\n")
check(popup:find("  blocked = ADDON_ACTION_BLOCKED(PortalRouletteProbe, SetCVar)", 1, true),
    "a blocked action during the popup test is recorded in its run")
check(popup:find("GameEvent.UnregisterInternalEvent = RETURNED", 1, true), "the popup test runs")

-- Procedures: the secure one walked as the owner would. Show the panel, the
-- clicks complete their step by themselves, the fight runs the combat tests.
db.combat = nil
H.fp("steps pr secure")
local rec = ForeverProbeDB.steps.records["PortalRouletteProbe/secure"]
check(rec and rec.status == "active", "/fp steps pr secure starts the procedure")
S.Run()
eq(rec.at, 2, "1: Show panel")
for _, b in ipairs(buttons) do WoW.click(b, "LeftButton", true) WoW.click(b, "LeftButton", false) end
WoW.advance(1)
S.Poll()
eq(rec.at, 2, "2: waits while the right-click is missing")
local R
for _, b in ipairs(buttons) do if b:GetAttribute("type2") then R = b end end
WoW.click(R, "RightButton", true) WoW.click(R, "RightButton", false)
WoW.advance(1)
S.Poll()
eq(rec.at, 3, "2: every click recorded")
check(db.secure and #db.secure >= #buttons + 1, "each click's result is saved")
WoW.enterCombat()
WoW.advance(0.1)
S.Poll()
eq(rec.at, 4, "3: the combat tests ran")
eq(rec.results[3].check, "PASS", "3: under lockdown")
WoW.leaveCombat()
S.Poll()
eq(rec.status, "done", "4: out of combat, the panel back: done")
check(logHas("STEP secure FINISHED"), "the procedure's lines reach the module's log")

-- The others are defined, one per in-game row of docs/FOREVER-PROBE.md.
for _, name in ipairs({ "secure", "keyup", "gfx", "popup", "persist", "reagentbag", "talent", "macrocount" }) do
    check(FP.procedures["PortalRouletteProbe/" .. name], "procedure " .. name .. " is defined")
end

-- persist: marked, the exit and relaunch (a new run number), read back.
WoW.cvars.test_cameraOverShoulder = "0"
WoW.cvars.CameraKeepCharacterCentered = "1"
H.fp("steps pr persist")
rec = ForeverProbeDB.steps.records["PortalRouletteProbe/persist"]
S.Run()
eq(rec.results[1].check, "PASS", "persist 1: the markers are written")
FP.run = FP.run + 1
S.Resume()
eq(rec.results[2].status, "done", "persist 2: back after the exit")
eq(rec.results[3].check, "PASS", "persist 3: read back on arrival (the stub keeps them)")
check(db.persist and table.concat(db.persist, "\n"):find("persisted = true", 1, true), "persist 3: saved as its run")
S.Run()
eq(rec.results[4].check, "PASS", "persist 4: the originals are back")
eq(WoW.cvars.test_cameraOverShoulder, "0", "persist 4: test_cameraOverShoulder restored")
eq(WoW.cvars.CameraKeepCharacterCentered, "1", "persist 4: CameraKeepCharacterCentered restored")

-- reagentbag: one rune in the reagent bag (5), six in the backpack.
WoW.bags[0] = { [1] = { itemID = 17031, stackCount = 6 } }
WoW.bags[5] = { [1] = { itemID = 17031, stackCount = 1 } }
WoW.counts[17031] = 7
H.fp("steps pr reagentbag")
rec = ForeverProbeDB.steps.records["PortalRouletteProbe/reagentbag"]
S.Next()
S.Run()
eq(rec.results[2].check, "PASS", "reagentbag: the count includes the reagent bag")
check(table.concat(db.reagentbag or {}, "\n"):find("bag5.slot1 = Rune of Teleportation 17031", 1, true),
    "reagentbag: the rune is found in bag 5")

-- talent: the Reagent Economy IDs are read.
WoW.spells[1262636] = { name = "Reagent Economy", known = true }
H.fp("steps pr talent")
rec = ForeverProbeDB.steps.records["PortalRouletteProbe/talent"]
S.Next()
S.Answer(true)
S.Run()
eq(rec.status, "done", "talent: done")
check(table.concat(db.reagenteconomy or {}, "\n"):find("reagentEconomy.known = 1262636", 1, true),
    "talent: the known Reagent Economy ID is recorded")

-- macrocount (#52): a test macro of its own, read on the bar for each body,
-- then deleted. The addon's "Portal Roulette" macro is never touched.
local macros, onCursor, barSlot = {}, nil, nil
-- A step's screenshot: queued, taken on a later frame, then the client's event.
local function shot()
    for _ = 1, 6 do WoW.step(0.6) end
    WoW.fire("SCREENSHOT_SUCCEEDED")
end
local function macroIndex(name)
    for i, m in pairs(macros) do if m.name == name then return i end end
    return 0
end
function GetMacroIndexByName(name) return macroIndex(name) end
function GetMacroInfo(i) local m = macros[i] if m then return m.name, m.icon, m.body end end
function CreateMacro(name, icon, body, perCharacter)
    assert(perCharacter == true, "a character macro")
    assert(macroIndex(name) == 0, "never a second macro with a name already taken: " .. name)
    local i = 121
    while macros[i] do i = i + 1 end
    macros[i] = { name = name, icon = icon, body = body }
    return i
end
function EditMacro(i, name, icon, body, ...)
    assert(select("#", ...) == 0, "the four-argument EditMacro contract")
    local m = assert(macros[i])
    m.name, m.icon, m.body = name or m.name, icon or m.icon, body or m.body
    return i
end
function DeleteMacro(i) macros[i] = nil end
function PickupMacro(i) onCursor = i end
function GetCursorInfo() if onCursor then return "macro", onCursor end end
function GetMacroItem(i)
    local id = macros[i] and tonumber(macros[i].body:match("#show item:(%d+)"))
    if id then return "item" .. id, "|Hitem:" .. id .. "|h" end
end
function GetActionInfo(slot) if slot == barSlot and macros[121] then return "macro", 121 end end
C_ActionBar = {
    GetActionTexture = function() return 5929586 end,
    GetActionDisplayCount = function() return "7" end,
    GetActionUseCount = function() return 7 end,
    IsConsumableAction = function() return true end,
    IsStackableAction = function() return true end,
    IsItemAction = function() return false end,
    IsUsableAction = function() return true, false end,
}
WoW.counts[17032], WoW.counts[5140] = 3, 0
-- Ownership (Codex, #54): only the macro this session's run created, under a
-- name unique to the run, kept in memory only.
local CM = ns._test.countMacro
local RUN_NAME = "^PR Probe %d%d%d%d$"
-- A player's macros are never taken, whatever their body (a plain /pr too).
macros[130] = { name = "PR Probe Count", icon = 5929586, body = "/pr" }
local name = CM.create()
check(type(name) == "string" and name:find(RUN_NAME), "a run takes a name of its own: " .. tostring(name))
eq(CM.name(), name, "and keeps it")
eq(macros[130].body, "/pr", "the player's macro is left alone")
eq(db.countMacros, nil, "nothing is saved: no record can outlive a /reload or reach another character")
eq(db.countMacroMade, nil, "not even a flag")
-- Codex's case: the run is abandoned, its macro deleted by hand, and a macro
-- with the same name and a plain /pr made in its place before a retry.
local idx = macroIndex(name)
macros[idx] = nil
macros[140] = { name = name, icon = 5929586, body = "/pr" }
local again = CM.create()
check(again ~= name and again:find(RUN_NAME), "the retry takes a new name: " .. tostring(again))
eq(macros[140].body, "/pr", "the replacement is never overwritten")
check(CM.delete(), "the run deletes its own macro")
check(macros[140] ~= nil and macros[130] ~= nil, "and never the replacement or the player's")
eq(macroIndex(again), 0, "the run's macro is gone")
eq(CM.name(), nil, "and so is the record")
-- Replaced in place before the probe next looks: not ours any more.
name = CM.create()
macros[macroIndex(name)].body = "/pr"
macros[macroIndex(name)].icon = 134400
check(CM.delete(), "a replaced run macro: nothing of ours to delete")
check(macroIndex(name) > 0, "the replacement survives the cleanup")
eq(CM.name(), nil, "and the record is dropped")
macros = {}

H.fp("steps pr macrocount")
rec = ForeverProbeDB.steps.records["PortalRouletteProbe/macrocount"]
S.Run()
check((CM.name() or ""):find(RUN_NAME), "macrocount 1: the run's macro has a name of its own")
eq(macros[121] and macros[121].body, "#show item:17031\n/pr", "macrocount 1: the test macro shows the teleport rune")
eq(macros[121].icon, 5929586, "macrocount 1: with the launcher's icon")
eq(onCursor, 121, "macrocount 1: on the cursor")
check(macroIndex("Portal Roulette") == 0, "macrocount: the addon's own macro is never made or touched")
WoW.advance(1)
S.Poll()
eq(rec.at, 2, "macrocount 2: waits until it is on a bar")
barSlot = 37
WoW.advance(1)
S.Poll()
eq(rec.at, 4, "macrocount 3: found on the bar, then read on arrival")
eq(rec.results[3].check, "PASS", "macrocount 3: the teleport read is saved")
local teleport = table.concat(db.macrocount_teleport or {}, "\n")
check(teleport:find("slot = 37", 1, true), "macrocount 3: the slot is recorded")
check(teleport:find("C_ActionBar.GetActionDisplayCount = RETURNED \"7\"", 1, true), "macrocount 3: the bar's count")
check(teleport:find("body #show item:17031 | /pr", 1, true), "macrocount 3: the body, on one line")
S.Answer(true) -- 4: the icon and count
shot()
S.Next()       -- 5: the tooltip, in the Note box
S.Answer(true) -- 6: the wheel opens
S.Skip()       -- 7: no vendor near
S.Run()        -- 8: switch to the portal rune
eq(macros[121].body, "#show item:17032\n/pr", "macrocount 8: the body switches to the portal rune")
eq(macros[121].icon, 5929586, "macrocount 8: the icon stays")
WoW.advance(1.1)
S.Poll()
eq(rec.at, 10, "macrocount 9: read a second after the edit")
check(table.concat(db.macrocount_portals or {}, "\n"):find("C_Item.GetItemCount = RETURNED 3", 1, true),
    "macrocount 9: the portal rune count is read")
S.Answer(true)
shot()
S.Run()        -- 11: switch to an item carried none of
WoW.advance(1.1)
S.Poll()
check(table.concat(db.macrocount_zero or {}, "\n"):find("C_Item.GetItemCount = RETURNED 0", 1, true),
    "macrocount 12: the zero case is read")
S.Answer(false)
shot()
S.Answer(true) -- 14: the wheel still opens
S.Run()        -- 15: back to plain /pr
eq(macros[121].body, "/pr", "macrocount 15: plain /pr for comparison")
WoW.advance(1.1)
S.Poll()
check(db.macrocount_plain ~= nil, "macrocount 16: the plain read is saved")
S.Run()        -- 17: delete
check(macros[121] == nil, "macrocount 17: the test macro is deleted")
eq(CM.name(), nil, "macrocount 17: and the record of it goes")
eq(rec.status, "done", "macrocount: done")

-- scroll (#63): the recorder measures the first summon, then two trials act,
-- each armed once, for the alt only, under every measured condition.
local SC = ns._test.scroll
local ALT = { guid = "Player-1-0000000K", name = "Karuzo Sumner", class = "PRIEST" }
WoW.inGroup, WoW.party = true, { ALT }
H.fp("steps pr scroll")
rec = ForeverProbeDB.steps.records["PortalRouletteProbe/scroll"]
S.Run()
eq(db.scrollOn, true, "scroll 1: recording")
eq(db.scrollAlt and db.scrollAlt.full, "Karuzo Sumner", "scroll 1: the alt's full name (GetUnitName)")
eq(db.scrollAlt and db.scrollAlt.guid, ALT.guid, "scroll 1: and GUID")
-- Step 2: the first summon, accepted by hand, is measured; the probe does nothing itself.
WoW.fire("UNIT_SPELLCAST_SENT", "player", "Karuzo", "c1", 434752)
WoW.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 434752)
WoW.fire("CONFIRM_SUMMON", 0, false)
eq(db.scrollReason, 0, "scroll 2: the summon's reason is measured")
eq(db.scrollSummoner, "Karuzo Sumner", "scroll 2: and its summoner, as the API gives it")
eq(db.scrollCastBefore, "UNIT_SPELLCAST_SUCCEEDED", "scroll 2: and the cast event before it")
eq(summon.confirmed, 0, "scroll 2: the probe confirms nothing on its own")
shot()
eq(rec.at, 3, "scroll 2: done on CONFIRM_SUMMON")
check(table.concat(db.scroll, "\n"):find("CONFIRM_SUMMON reason 0", 1, true), "scroll 2: recorded")

-- The confirm trial's guards: each leaves the dialog to the game.
local function confirmTrial(reason, skipping, setup)
    SC.arm("confirm")
    SC.trials.confirm.castSeen.UNIT_SPELLCAST_SUCCEEDED = true
    if setup then setup() end
    SC.tryConfirm(reason, skipping)
    return SC.trials.confirm.result or ""
end
SC.arm("confirm")
SC.tryConfirm(0, false)
check(SC.trials.confirm.result:find("not seen", 1, true), "confirm: refused without the scroll's cast")
check(confirmTrial(2, false):find("reason", 1, true), "confirm: refused for another reason")
check(confirmTrial(0, true):find("skippingStartExperience", 1, true), "confirm: refused for the starting-area flag")
summon.summoner = "Someone Else"
check(confirmTrial(0, false):find("summoner", 1, true), "confirm: refused for another summoner")
summon.summoner = "Karuzo"
check(confirmTrial(0, false):find("summoner", 1, true), "confirm: refused for a first name only")
summon.summoner = "Karuzo Sumner"
fighting = true
check(confirmTrial(0, false):find("combat", 1, true), "confirm: refused in combat")
fighting = false
summon.canTeleport = false
check(confirmTrial(0, false):find("PlayerCanTeleport", 1, true), "confirm: refused when the game can't teleport")
summon.canTeleport = true
eq(summon.confirmed, 0, "confirm: nothing confirmed by any refusal")
SC.arm("confirm")
WoW.advance(61)
SC.trials.confirm.castSeen.UNIT_SPELLCAST_SUCCEEDED = true
SC.tryConfirm(0, false)
eq(SC.trials.confirm.result, "expired", "confirm: an expired trial does nothing")
eq(summon.confirmed, 0, "confirm: still nothing")
check(confirmTrial(0, false):find("ConfirmSummon called", 1, true), "confirm: everything matches: called")
eq(summon.confirmed, 1, "confirm: once")
SC.tryConfirm(0, false)
eq(summon.confirmed, 1, "confirm: consumed once")

-- The accept trial's guards.
local function acceptTrial(guid, tank, quest)
    SC.arm("accept")
    SC.tryAccept("Karuzo", tank or false, false, false, true, false, false, guid, quest or false)
    return SC.trials.accept.result or ""
end
WoW.inGroup = false
check(acceptTrial("Player-1-0000000X"):find("isn't the alt", 1, true), "accept: refused from anyone else")
check(acceptTrial(ALT.guid, true):find("role", 1, true), "accept: refused for a role invite")
check(acceptTrial(ALT.guid, false, true):find("quest", 1, true), "accept: refused for a quest session")
invite.removesQueues = true
check(acceptTrial(ALT.guid):find("WillAcceptInviteRemoveQueues", 1, true), "accept: refused when it removes queues")
invite.removesQueues = false
WoW.inGroup = true
check(acceptTrial(ALT.guid):find("group", 1, true), "accept: refused when already grouped")
WoW.inGroup = false
eq(invite.accepted, 0, "accept: nothing accepted by any refusal")
check(acceptTrial(ALT.guid):find("AcceptGroup called", 1, true), "accept: the alt's ordinary invite: called")
eq(invite.accepted, 1, "accept: once")
SC.tryAccept("Karuzo", false, false, false, true, false, false, ALT.guid, false)
eq(invite.accepted, 1, "accept: consumed once")
-- A DeclineGroup by anyone is recorded (PARTY_INVITE's OnHide would call it).
DeclineGroup()
check(table.concat(db.scroll, "\n"):find("DeclineGroup called", 1, true), "the DeclineGroup hook records it")

-- The walk goes on: arrival, then the armed confirm trial on a real summon.
WoW.inGroup = true
S.Run() -- 3: Arrived
check(table.concat(db.scroll, "\n"):find("== arrived 1", 1, true), "scroll 3: arrival recorded")
S.Run() -- 4: Arm
eq(rec.at, 5, "scroll 4: armed")
local before = summon.confirmed
WoW.fire("UNIT_SPELLCAST_SENT", "player", "Karuzo", "c2", 434752)
WoW.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c2", 434752)
WoW.fire("CONFIRM_SUMMON", 0, false)
eq(summon.confirmed, before + 1, "scroll 5: the armed trial confirms the alt's summon")
WoW.advance(1)
S.Poll()
eq(rec.at, 6, "scroll 5: done when the trial is")
H.fp("steps stop")
db.scrollOn = nil
WoW.inGroup, WoW.party = false, {}

-- Clearing: the saved results go, the log is emptied IN PLACE (the host
-- still holds it), and a new line lands in both the log and the console.
local boundLog = db.log
H.fp("pr clear")
check(PortalRouletteProbeDB == db and db.log == boundLog and mod.log == boundLog, "clear keeps the saved tables")
check(db.core == nil and db.secure == nil, "clear wipes the saved results")
check(not consoleHas("toys.owned"), "clear empties the module's console lines")
H.fp("pr spell 168")
check(logHas("spell.168.DoesSpellExist = RETURNED true"), "after clear, a line lands in the saved log")
check(consoleHas("spell.168.DoesSpellExist = RETURNED true"), "and in ForeverProbe.lines")

-- The dependency is the probe's alone: the host is never packaged (guide,
-- section 1), so neither the addon's TOC nor .pkgmeta names it.
local function read(path) local f = assert(io.open(path, "rb")) local s = f:read("*a") f:close() return s end
check(read("Tools/PortalRouletteProbe/PortalRouletteProbe.toc"):find("## Dependencies: ForeverProbe", 1, true),
    "the probe's TOC depends on ForeverProbe")
check(not read("PortalRoulette.toc"):find("ForeverProbe", 1, true), "the addon's TOC never names ForeverProbe")
check(not read(".pkgmeta"):find("ForeverProbe", 1, true), ".pkgmeta never names ForeverProbe")

-- Nothing diagnostic reaches chat: the probe has no chat stimuli.
eq(#WoW.chat, 0, "the probe printed nothing to chat")

done("test_probe")
