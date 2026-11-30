-- City music on hover (#57): a city's music while its bead is hovered, the
-- zone's back on leave, close and combat; the header's note mutes it.

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")

WoW.spells[3561] = { name = "Teleport: Stormwind", known = true }
WoW.spells[3562] = { name = "Teleport: Ironforge", known = true }
WoW.spells[3565] = { name = "Teleport: Darnassus" }
WoW.spells[10059] = { name = "Portal: Stormwind", known = true }
WoW.spells[1297659] = { name = "Teleport: Dalaran" }
WoW.spells[28148] = { name = "Portal: Karazhan" }
WoW.hearthstone = nil

local ns = H.loadAddon()
local R = ns.Roulette
local MUSIC = ns.Destinations.MUSIC
H.slash("PORTALROULETTE", "")
check(R.open, "/pr opens the wheel")

local function nodeFor(id)
    for _, node in ipairs(R.slots) do
        local r = R.assigned[node]
        if r and r.id == id then return node end
    end
end
local function isOneOf(file, list)
    for _, f in ipairs(list) do if f == file then return true end end
    return false
end

-- Every destination has music, as FileDataIDs.
for _, id in ipairs({ "stormwind", "ironforge", "darnassus", "orgrimmar", "undercity", "thunder_bluff",
    "dalaran", "karazhan" }) do
    check(type(MUSIC[id]) == "table" and #MUSIC[id] > 0, id .. " has music")
    for _, f in ipairs(MUSIC[id] or {}) do check(type(f) == "number" and f > 0, id .. ": a file ID") end
end

-- On by default; the note sits between the title and the gear.
eq(ns.db.cityMusic, true, "city music is on by default")
local note = R.header.music
check(note and note:IsShown(), "the header has the music button")
local _, rel = R.header.gear:GetPoint(1)
eq(rel, note, "the gear sits right of the note")
_, rel = note:GetPoint(1)
eq(rel, R.header, "the note sits right of the title")
check(not note.slash:IsShown(), "on: no slash")
eq(note.icon._desaturated, false, "on: the gold note")

-- Hover: the city's music; leave: the zone's back.
local sw, ifg = nodeFor("stormwind"), nodeFor("ironforge")
R:OnNodeEnter(sw)
check(isOneOf(WoW.musicNow, MUSIC.stormwind), "hovering Stormwind plays Stormwind's music")
eq(ns.Music.city, "stormwind", "and it is ours")
R:OnNodeLeave(sw)
eq(WoW.musicNow, nil, "leaving the bead hands the zone's music back")
local stops = WoW.musicStops
R:OnNodeLeave(sw)
eq(WoW.musicStops, stops, "StopMusic only for music we started")
R:OnNodeEnter(ifg)
check(isOneOf(WoW.musicNow, MUSIC.ironforge), "Ironforge plays Ironforge's music")
R:OnNodeLeave(ifg)
R:OnNodeEnter(nodeFor("dalaran"))
check(isOneOf(WoW.musicNow, MUSIC.dalaran), "Dalaran plays Dalaran's music")
R:OnNodeLeave(nodeFor("dalaran"))
R:OnNodeEnter(nodeFor("karazhan"))
check(isOneOf(WoW.musicNow, MUSIC.karazhan), "Karazhan plays the Karazhan Crypts music")
R:OnNodeLeave(nodeFor("karazhan"))

-- One of the city's files at random, on each hover.
local seen = {}
for _ = 1, 60 do
    R:OnNodeEnter(sw)
    seen[WoW.musicNow] = true
    R:OnNodeLeave(sw)
end
local n = 0
for _ in pairs(seen) do n = n + 1 end
check(n > 1, "different Stormwind files over many hovers (" .. n .. ")")

-- A zone event while ours plays: played again (the client may restart the
-- zone's music on a sub-zone change). None while it doesn't.
R:OnNodeEnter(sw)
local playing, before = WoW.musicNow, #WoW.music
WoW.fire("ZONE_CHANGED")
eq(#WoW.music, before + 1, "a zone event replays ours")
eq(WoW.music[#WoW.music], playing, "the same file")
R:OnNodeLeave(sw)
before = #WoW.music
WoW.fire("ZONE_CHANGED_INDOORS")
eq(#WoW.music, before, "nothing replayed when ours isn't playing")

-- The note mutes it: what plays stops, hovers stay silent, the state is saved.
R:OnNodeEnter(sw)
note:GetScript("OnClick")(note)
eq(ns.db.cityMusic, false, "the note mutes the city music")
eq(WoW.musicNow, nil, "and stops what plays")
check(note.slash:IsShown(), "muted: the red slash")
eq(note.icon._desaturated, true, "muted: the note greyed")
R:OnNodeLeave(sw)
before = #WoW.music
R:OnNodeEnter(ifg)
eq(#WoW.music, before, "muted: a hover plays nothing")
R:OnNodeLeave(ifg)
note:GetScript("OnClick")(note)
eq(ns.db.cityMusic, true, "the note turns it back on")
check(not note.slash:IsShown(), "on again: no slash")
R:OnNodeEnter(ifg)
check(isOneOf(WoW.musicNow, MUSIC.ironforge), "on again: a hover plays")
R:OnNodeLeave(ifg)

-- The options page's toggle does the same, and the note follows it.
R:OnNodeEnter(sw)
ns.db.cityMusic = false
ns.Options.OnChanged("cityMusic")
eq(WoW.musicNow, nil, "the option off stops what plays")
check(note.slash:IsShown(), "the note follows the option")
R:OnNodeLeave(sw)
ns.db.cityMusic = true
ns.Options.OnChanged("cityMusic")
check(not note.slash:IsShown(), "and back")

-- Closing the wheel with the pointer on a bead stops it.
R:OnNodeEnter(sw)
check(WoW.musicNow ~= nil, "playing before the close")
R:Close()
WoW.advance(1)
eq(WoW.musicNow, nil, "closing the wheel stops the city music")

-- Combat: the music stops at once, and nothing starts under lockdown.
H.slash("PORTALROULETTE", "")
R:OnNodeEnter(sw)
check(WoW.musicNow ~= nil, "playing before the fight")
WoW.enterCombat()
eq(WoW.musicNow, nil, "combat stops the city music")
before = #WoW.music
ns.Music:Play("stormwind")
eq(#WoW.music, before, "nothing plays in combat")
WoW.leaveCombat()

-- Nothing of it reaches chat.
local chat = { unpack(WoW.chat) } -- a snapshot: a failed check prints to chat
for _, line in ipairs(chat) do
    check(not tostring(line):lower():find("music", 1, true), "the music printed nothing: " .. tostring(line))
end

done("test_music")
