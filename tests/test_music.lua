-- City music on hover (#57): a city's signature theme while its bead is
-- hovered, the zone's back on leave, close and combat; the header's note
-- mutes it; with the game's music off, an option plays it as a sound.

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
local function isOneOf(file, want) return file == want end

-- Every destination has its theme, one FileDataID each, all different.
local seenFiles = {}
for _, id in ipairs({ "stormwind", "ironforge", "darnassus", "orgrimmar", "undercity", "thunder_bluff",
    "dalaran" }) do
    check(type(MUSIC[id]) == "number" and MUSIC[id] > 0, id .. " has its theme")
    check(not seenFiles[MUSIC[id]], id .. ": its own file")
    seenFiles[MUSIC[id]] = true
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
-- Karazhan has no music on Forever (its candidates are accepted but silent):
-- hovering it plays nothing and leaves the zone's music alone, and it stops
-- a city's music the pointer came from.
eq(MUSIC.karazhan, nil, "Karazhan has no music")
local calls, stopsBefore = #WoW.music, WoW.musicStops
R:OnNodeEnter(nodeFor("karazhan"))
eq(#WoW.music, calls, "hovering Karazhan plays nothing")
eq(WoW.musicStops, stopsBefore, "and touches nothing it didn't start")
R:OnNodeLeave(nodeFor("karazhan"))

-- The same theme on every hover: the city's signature, not a random file.
for _ = 1, 5 do
    R:OnNodeEnter(sw)
    eq(WoW.musicNow, MUSIC.stormwind, "Stormwind's theme every time")
    R:OnNodeLeave(sw)
end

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

-- The game's music off: PlayMusic would be silent. By default the city music
-- stays the game's (PlayMusic, silent); the option plays it as a sound on the
-- addon's channel, faded out on leave.
H.slash("PORTALROULETTE", "")
eq(ns.db.cityMusicAlways, false, "playing with the game's music off is an option, off by default")
WoW.cvars.Sound_EnableMusic = "0"
local sounds = #WoW.sounds
R:OnNodeEnter(sw)
eq(WoW.musicNow, MUSIC.stormwind, "option off: PlayMusic, the game's setting decides")
eq(#WoW.sounds, sounds, "option off: no sound")
R:OnNodeLeave(sw)
ns.db.cityMusicAlways = true
local musicCalls = #WoW.music
R:OnNodeEnter(sw)
eq(#WoW.music, musicCalls, "option on, game music off: not PlayMusic")
eq(WoW.sounds[#WoW.sounds], MUSIC.stormwind, "the theme plays as a sound")
local handle = ns.Music.handle
check(handle ~= nil, "with its handle")
local zoneCalls = #WoW.music
WoW.fire("ZONE_CHANGED")
eq(#WoW.music, zoneCalls, "a zone event doesn't replay a sound as music")
stops = WoW.musicStops
R:OnNodeLeave(sw)
local last = WoW.stoppedSounds[#WoW.stoppedSounds]
check(last and last[1] == handle and last[2] == ns.Music.FADE_MS, "leaving fades the sound out by its handle")
eq(WoW.musicStops, stops, "and never calls StopMusic for it")
-- The game's music on: the option changes nothing, PlayMusic as before.
WoW.cvars.Sound_EnableMusic = "1"
sounds = #WoW.sounds
R:OnNodeEnter(ifg)
eq(WoW.musicNow, MUSIC.ironforge, "game music on: PlayMusic, option or not")
eq(#WoW.sounds, sounds, "and no sound")
R:OnNodeLeave(ifg)
ns.db.cityMusicAlways = false
R:Close()
WoW.advance(1)

-- The options page: both toggles, with labels that fit the left column
-- (it is about 300 px: the right one starts at 330; the owner saw the first
-- wording run into it).
PortalRouletteOptions:Show()
local labels = {}
for _, f in ipairs(WoW.frames) do
    if f._type == "CheckButton" and f.label then labels[f.label:GetText()] = f.label end
end
for _, text in ipairs({ "City music on hover", "Even with the game's music off" }) do
    check(labels[text], "the options page has \"" .. text .. "\"")
    check(labels[text] and labels[text]:GetStringWidth() + 28 <= 300, "\"" .. text .. "\" fits its column")
end
PortalRouletteOptions:Hide()

-- A refused track is not ours: leaving never calls StopMusic, and a zone
-- event never replays it (Codex, #58).
H.slash("PORTALROULETTE", "")
WoW.musicRefused = true
R:OnNodeEnter(sw)
eq(ns.Music.playing, nil, "a refused track is not recorded as ours")
stops = WoW.musicStops
local calls = #WoW.music
WoW.fire("ZONE_CHANGED")
eq(#WoW.music, calls, "a refused track is never replayed")
R:OnNodeLeave(sw)
eq(WoW.musicStops, stops, "leaving after a refusal never calls StopMusic")
WoW.musicRefused = false

-- The game's Music setting changes mid-hover (the Toggle Music binding):
-- with the fallback on, the track moves between music and sound at once.
ns.db.cityMusicAlways = true
WoW.cvars.Sound_EnableMusic = "1"
R:OnNodeEnter(sw)
eq(WoW.musicNow, MUSIC.stormwind, "music on: PlayMusic")
eq(ns.Music.handle, nil, "no sound handle")
stops = WoW.musicStops
WoW.cvars.Sound_EnableMusic = "0"
WoW.fire("CVAR_UPDATE", "Sound_EnableMusic", "0")
check(ns.Music.handle ~= nil, "music turned off mid-hover: the theme carries on as a sound")
eq(WoW.sounds[#WoW.sounds], MUSIC.stormwind, "the same theme")
eq(WoW.musicStops, stops + 1, "the music path is stopped (it was ours)")
local soundHandle = ns.Music.handle
WoW.cvars.Sound_EnableMusic = "1"
WoW.fire("CVAR_UPDATE", "Sound_EnableMusic", "1")
eq(ns.Music.handle, nil, "music back on mid-hover: off the effects channel")
eq(WoW.musicNow, MUSIC.stormwind, "and back on the music path")
local lastStop = WoW.stoppedSounds[#WoW.stoppedSounds]
check(lastStop and lastStop[1] == soundHandle, "the sound was faded out")
local before2 = #WoW.music
WoW.fire("CVAR_UPDATE", "Sound_MusicVolume", "0.5")
eq(#WoW.music, before2, "another CVar changes nothing")
R:OnNodeLeave(sw)
WoW.fire("CVAR_UPDATE", "Sound_EnableMusic", "1")
eq(ns.Music.playing, nil, "nothing hovered: a change starts nothing")
-- A refused first start still remembers the hovered city (Codex, #58): the
-- setting changing tries it the other way.
WoW.musicRefused = true
R:OnNodeEnter(sw)
eq(ns.Music.playing, nil, "PlayMusic refused: nothing playing")
eq(ns.Music.hovered, "stormwind", "but the hovered city is kept")
WoW.cvars.Sound_EnableMusic = "0"
WoW.fire("CVAR_UPDATE", "Sound_EnableMusic", "0")
check(ns.Music.handle ~= nil, "music off after a refusal: the fallback plays the theme")
WoW.musicRefused = false
R:OnNodeLeave(sw)
eq(ns.Music.hovered, nil, "leaving forgets the hovered city")
-- And the reverse: the fallback refused, then the music comes back on.
WoW.soundRefused = true
R:OnNodeEnter(sw)
eq(ns.Music.playing, nil, "PlaySoundFile refused: nothing playing")
WoW.cvars.Sound_EnableMusic = "1"
WoW.fire("CVAR_UPDATE", "Sound_EnableMusic", "1")
eq(WoW.musicNow, MUSIC.stormwind, "music on after a refused sound: PlayMusic plays the theme")
WoW.soundRefused = false
R:OnNodeLeave(sw)
-- Closing and combat forget the hovered city too.
WoW.musicRefused = true
R:OnNodeEnter(sw)
R:Close()
WoW.advance(1)
eq(ns.Music.hovered, nil, "closing forgets the hovered city")
WoW.musicRefused = false
H.slash("PORTALROULETTE", "")
WoW.musicRefused = true
R:OnNodeEnter(sw)
WoW.enterCombat()
eq(ns.Music.hovered, nil, "combat forgets the hovered city")
WoW.leaveCombat()
WoW.musicRefused = false
WoW.advance(1)
H.slash("PORTALROULETTE", "")
ns.db.cityMusicAlways = false
R:Close()
WoW.advance(1)

-- Nothing of it reaches chat.
local chat = { unpack(WoW.chat) } -- a snapshot: a failed check prints to chat
for _, line in ipairs(chat) do
    check(not tostring(line):lower():find("music", 1, true), "the music printed nothing: " .. tostring(line))
end

done("test_music")
