-- Core port: DB migration, destinations, hearth, reagents.

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")

-- A TBC-era save (schema 3).
local saved = {
    version = 3, utilityMode = "dark_portal", cinematicCamera = true,
    showMinimapButton = false, minimap = { angle = 137 }, debugAtiesh = "on",
    uiScale = 1.2,
}
WoW.spells[3561] = { name = "Teleport: Stormwind", known = true }
WoW.spells[3562] = { name = "Teleport: Ironforge", known = true }
WoW.spells[3565] = { name = "Teleport: Darnassus" }
WoW.spells[10059] = { name = "Portal: Stormwind" }
WoW.spells[11416] = { name = "Portal: Ironforge" }
WoW.spells[11419] = { name = "Portal: Darnassus" }
WoW.spells[3567] = { name = "Teleport: Orgrimmar" }
WoW.spells[1297659] = { name = "Teleport: Dalaran" }
WoW.spells[28148] = { name = "Portal: Karazhan" }

local ns = H.loadAddon({ savedDB = saved })
local db = PortalRouletteDB

-- Migration v3 -> v4.
eq(db.version, 6, "schema is 6")
eq(db.minimap.minimapPos, 137, "the minimap angle survives")
eq(db.minimap.hide, true, "a hidden minimap button stays hidden")
eq(db.utilityMode, nil, "the removed utility mode is dropped")
eq(db.launcherTheme, nil, "the removed launcher theme is dropped")
eq(db.cinematicCamera, true, "the camera is on by default")
eq(db.debugAtiesh, nil, "removed keys are dropped")
eq(db.uiScale, 1.2, "player settings survive")
eq(db.loadCount, 1, "the load sentinel counts")

-- Destinations (Alliance, preview off).
local list = ns.Destinations:Resolve(false)
local byId = {}
for _, r in ipairs(list) do byId[r.id] = r end
check(byId.stormwind and byId.ironforge and byId.darnassus, "the three Alliance capitals")
check(not byId.orgrimmar, "no Horde city on an Alliance character")
local order = {}
for _, r in ipairs(list) do if r.kind == "capital" then order[#order + 1] = r.id end end
eq(table.concat(order, ","), "stormwind,ironforge,darnassus", "capitals in wheel order")
eq(byId.stormwind.teleportKnown, true, "a known teleport")
eq(byId.darnassus.teleportKnown, false, "an existing but unlearned teleport")
eq(byId.stormwind.name, "Stormwind", "names come from the spell")
check(byId.dalaran and not byId.dalaran.teleportKnown, "Dalaran shows, not learned yet")
check(byId.karazhan and byId.karazhan.state == "hidden", "Karazhan shows as unavailable (option on)")

-- A known candidate wins over one that merely exists.
WoW.spells[1308652] = { name = "Teleport: Dalaran", known = true }
local id, known = ns.Destinations.ResolveCandidates({ 1297659, 1308652 })
eq(id, 1308652, "the known candidate is picked")
eq(known, true, "and is known")
WoW.spells[1308652] = nil
byId = {}
for _, r in ipairs(ns.Destinations:Resolve(true)) do byId[r.id] = r end
check(byId.dalaran and byId.dalaran.teleportKnown, "preview shows Dalaran")
eq(byId.karazhan.state, "ready", "preview shows Karazhan ready")
-- Dalaran is Alliance only (#53): a Horde character never gets it.
db.debugFaction = "Horde"
byId = {}
for _, r in ipairs(ns.Destinations:Resolve(true)) do byId[r.id] = r end
check(byId.orgrimmar and not byId.stormwind, "Horde: the Horde capitals")
check(not byId.dalaran, "Horde: no Dalaran, even in preview")
check(byId.karazhan, "Horde: Karazhan stays")
-- A wheel first built on a Horde character never places the Dalaran slot,
-- and opening and closing still animate every slot (Bugsy, 2026-11-30:
-- Roulette.lua:358, 'disappear' a nil value).
local R = ns.Roulette
check(pcall(R.Open, R), "Horde: the first opening doesn't error")
check(R.open, "Horde: the wheel opens")
check(not R.bonusSlots.dalaran.placed, "Horde: the Dalaran slot is never placed")
for _, node in ipairs(R.slots) do
    check(node.appear and node.disappear, "every slot has its animations")
end
-- /pr debug dumps every slot, the unplaced one too, and gets to its end
-- (Codex, #56: the Dalaran slot's nil clock aborted it).
local debugOk, debugErr = pcall(H.slash, "PORTALROULETTE", "debug")
check(debugOk, "Horde: /pr debug doesn't error: " .. tostring(debugErr))
check(H.messagesMatching("%(not placed%)") > 0, "Horde: the unplaced slot is labelled")
check(H.messagesMatching("Hearth orb") > 0, "Horde: the dump reaches the hearth orb")
check(H.messagesMatching("effects: updater") > 0, "Horde: and its end")
check(pcall(R.Close, R), "Horde: closing doesn't error")
WoW.advance(1)
check(pcall(R.Open, R), "Horde: reopening doesn't error")
R:Close()
WoW.advance(1)
db.debugFaction = "auto"

-- Karazhan states.
WoW.items[22589] = "Atiesh, Greatstaff of the Guardian"
WoW.counts[22589] = 1
eq(ns.Destinations:GetKarazhanState({ item = 22589 }), "owned", "carried Atiesh is owned")
WoW.equipped = { [16] = 22589 }
eq(ns.Destinations:GetKarazhanState({ item = 22589 }), "ready", "equipped Atiesh with its spell is ready")
WoW.equipped = nil
WoW.counts[22589] = 0
eq(ns.Destinations:GetKarazhanState({ item = 22589 }), "hidden", "no Atiesh is hidden")

-- Hearth: PlayerHasHearthstone is nil on 70205; item 6948 is counted.
WoW.hearthstone = nil
WoW.counts[6948] = 1
WoW.items[6948] = "Hearthstone"
local source = ns.Hearth:Current()
eq(source and source.id, 6948, "the hearthstone is found by count")
eq(source.action.type, "macro", "used through the measured macro path")
eq(source.action.macrotext, "/use item:6948", "the macro uses the item")
WoW.counts[6948] = 0
eq(ns.Hearth:Current(), nil, "no hearth at all")
WoW.counts[282006] = 1
WoW.items[282006] = "Crumbling Hearthstone"
eq(ns.Hearth:Current().id, 282006, "Crumbling Hearthstone is the fallback")
WoW.counts[6948] = 1
eq(ns.Hearth:Current().id, 6948, "with both, the Hearthstone is used, never the single-use one")

-- Reagents: required / free / unknown.
WoW.items[17031] = "Rune of Teleportation"
WoW.items[17032] = "Rune of Portals"
eq(ns.Reagents:State({ 3561 }), "unknown", "no tooltip yet: unknown")
WoW.spellTips[3561] = { "Teleport: Stormwind", "120 Mana", "Reagents: |n|cffff2020Rune of Teleportation|r" }
eq(ns.Reagents:State({ 3561 }), "required", "a reagent line: required")
WoW.spellTips[3561] = { "Teleport: Stormwind", "120 Mana", "Teleports the caster to Stormwind." }
eq(ns.Reagents:State({ 3561 }), "unknown", "no reagent line is not proof of free")
WoW.spells[1262650] = { name = "Reagent Economy", known = true }
eq(ns.Reagents:State({ 3561 }), "free", "the Reagent Economy perk: free")
WoW.spells[1262650] = nil
db.reagentDisplay = "hide"
eq(ns.Reagents:State({}), "free", "option hide")
db.reagentDisplay = "show"
eq(ns.Reagents:State({}), "required", "option show")
db.reagentDisplay = "auto"
WoW.counts[17032] = 0
eq(ns.Reagents:IsMissing("portal"), true, "no portal runes")
WoW.combatSecret = true
eq(ns.Reagents:IsMissing("portal"), false, "a secret count never warns")
WoW.combatSecret = false

-- Events the client refuses are reported, not fatal.
WoW.refusedEvents.SOME_EVENT = true
eq(ns.Events:Register("SOME_EVENT", function() end), false, "a refused event is reported")
check(table.concat(ns.API.eventFailures, ","):find("SOME_EVENT"), "and listed for /pr debug")

done("test_core")
