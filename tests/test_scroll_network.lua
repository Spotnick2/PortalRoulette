-- "Find a host" (#64): the scroll picker's Find view over
-- LibSharedScrollsNetwork-3.0 (a fake with r9's API, through LibStub).

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")

local SCROLL, SPELL = 213548, 434752
WoW.spells[3561] = { name = "Teleport: Stormwind", known = true }
WoW.spells[SPELL] = { name = "Liminal Passage" }
WoW.items[SCROLL] = "Scroll of Liminal Passage"
WoW.hearthstone = nil
WoW.counts[SCROLL] = 3
WoW.resting = true

-- The fake library: hosts, the calls made, callbacks fired by the test.
local lib
local function fakeLib()
    lib = LibStub:NewLibrary("LibSharedScrollsNetwork-3.0", 9)
    lib.hosts, lib.calls, lib.cbs, lib.connected = {}, {}, {}, true
    local function log(...) lib.calls[#lib.calls + 1] = table.concat({ ... }, " ") end
    function lib:Refresh(force, owner) log("Refresh", tostring(force), owner and "owner" or "none") return true end
    function lib:Release(owner) log("Release", owner and "owner" or "none") end
    function lib:GetHosts() local out = {} for i, h in ipairs(lib.hosts) do out[i] = h end return out end
    function lib:IsConnected() if lib.connected then return true end return false, "joining" end
    function lib:Ask(name) log("Ask", name) return true end
    function lib:Cancel(name) log("Cancel", name) return true end
    function lib:Arrived(name) log("Arrived", name) return true end
    function lib:SetOpen() log("SetOpen") end
    function lib:SetInviteCheck() log("SetInviteCheck") end
    function lib:SetAudience() log("SetAudience") end
    function lib.RegisterCallback(owner, event, fn) lib.cbs[event] = fn end
end
local function fire(event, ...) if lib.cbs[event] then lib.cbs[event](event, ...) end end
local function called(prefix)
    local n = 0
    for _, c in ipairs(lib.calls) do if c:sub(1, #prefix) == prefix then n = n + 1 end end
    return n
end

local ns = H.loadAddon({ libs = { fakeLib } })
local R, Net = ns.Roulette, ns.ScrollNetwork
WoW.inGroup, WoW.party = false, {}
H.slash("PORTALROULETTE", "")
local node = R.bonusSlots.scroll
local picker, travel = R.scrollPicker, R.scrollTravel
local function openPicker()
    if not R.open then H.slash("PORTALROULETTE", "") end
    if not picker:IsShown() then node.button:GetScript("PostClick")(node.button, "LeftButton", false) end
end
local function click(b) b:GetScript("OnClick")(b) end

local HOST = { name = "Kaleidria Kashmere", full = "Kaleidria Kashmere", zone = "Orgrimmar",
    subzone = "Valley of Strength", class = "HUNTER", level = 21, since = 0, server = 6796 }
local HOST_GUID = "Player-6796-00EE0013"

-- Not in a party: the picker offers "Find a host".
WoW.inGroup, WoW.party = false, {}
openPicker()
check(picker:IsShown(), "the picker opens without a party")
eq(picker.view, "party", "it opens on the Party view")
check(picker.switch:IsShown(), "with the Find a host switch (the library is there)")
eq(picker.switch.label:GetText(), "Find a host", "named so")
eq(#lib.calls, 0, "nothing on the network until the view opens")
local partyH, partyNoteH = picker:GetHeight(), picker.note:GetHeight()

-- The Find view: browsing starts, Travel's secure button goes.
click(picker.switch)
-- The privacy note wraps (up to three lines) and the panel sizes to it,
-- with no room left for the empty caption: the owner saw it cut
-- ("Ask w...") over an empty gap under Ask (#64). (The kit's text is wider
-- than the game's: the Party view's note wraps here too.)
check(picker.note:GetWordWrap(), "the privacy note wraps")
eq(picker.note:GetHeight(), 42, "to three lines at most")
eq(picker:GetHeight(), partyH - partyNoteH + 42 - 15, "the panel sizes to the note, without the empty caption's room")
-- A note on one line: the panel shrinks to it.
local findH = picker:GetHeight()
picker.note.GetStringHeight = function() return 14 end
R:UpdatePicker()
eq(picker.note:GetHeight(), 14, "a one-line note")
eq(picker:GetHeight(), findH - 28, "the panel shrinks by the unused lines")
picker.note.GetStringHeight = nil
R:UpdatePicker()
eq(picker:GetHeight(), findH, "(back to three lines)")
eq(picker.view, "find", "the Find view")
eq(picker.title:GetText(), "Find a host", "its title")
eq(called("Refresh false owner"), 1, "Refresh(false, owner) when it opens")
check(not travel:IsShown(), "Travel's secure button is hidden in the Find view")
eq(travel:GetAttribute("type1"), nil, "and cleared")
check(picker.note:GetText():find("^Lists hosts anywhere%."), "the note says hosts anywhere are listed")
check(picker.note:GetText():find("Ask tells that host where you are, your level and class", 1, true), "and what Ask tells")
-- Not "no one" before the hosts had time to reply to the query (#64).
eq(picker.hint:GetText(), "Looking for hosts…", "the query just went out: looking")
WoW.advance(Net.LOOK_FOR - 1)
eq(picker.hint:GetText(), "Looking for hosts…", "still looking just before LOOK_FOR")
WoW.advance(1.1)
eq(picker.hint:GetText(), "No one is listed right now", "no reply in LOOK_FOR: no host yet")
-- (These reopenings add Refresh/Release calls the counts below don't expect.)
local mark = #lib.calls
-- Opened before the channel is joined: the query waits for it, and the wait
-- for replies starts once connected.
click(picker.switch)
lib.connected = false
click(picker.switch)
eq(picker.hint:GetText(), "Joining the network…", "not connected yet: joining")
WoW.advance(Net.LOOK_FOR + 1)
eq(picker.hint:GetText(), "Joining the network…", "still joining")
lib.connected = true
fire("ConnectionChanged", true)
eq(picker.hint:GetText(), "Looking for hosts…", "connected: the query is out, looking")
WoW.advance(Net.LOOK_FOR + 0.1)
eq(picker.hint:GetText(), "No one is listed right now", "then no host")
-- A quick close and reopen, throttled (Refresh false), keeps our query and
-- its deadline (Codex, #76): while waiting for replies...
local refresh = lib.Refresh
click(picker.switch) -- Party
click(picker.switch) -- Find: a new query, connected
WoW.advance(2)
click(picker.switch)
lib.Refresh = function() return false end
click(picker.switch)
eq(picker.hint:GetText(), "Looking for hosts…", "reopened while replies may come: still looking")
WoW.advance(Net.LOOK_FOR - 2 + 0.1)
eq(picker.hint:GetText(), "No one is listed right now", "until the original deadline")
-- ...and before the channel is joined: the join while closed starts the wait.
click(picker.switch)
lib.Refresh = refresh
lib.connected = false
click(picker.switch) -- Find: a new query, waiting for the channel
eq(picker.hint:GetText(), "Joining the network…", "the query waits for the channel")
click(picker.switch) -- closed
lib.connected = true
fire("ConnectionChanged", true)
WoW.advance(2)
lib.Refresh = function() return false end
click(picker.switch)
eq(picker.hint:GetText(), "Looking for hosts…", "joined while closed: the reopened view still looks")
WoW.advance(Net.LOOK_FOR - 2 + 0.1)
eq(picker.hint:GetText(), "No one is listed right now", "until LOOK_FOR from the join")
-- No query out (throttled long after ours, or past the library's first
-- 90 s): the list is what's known already.
click(picker.switch)
click(picker.switch)
eq(picker.hint:GetText(), "No one is listed right now", "no query out: no looking")
lib.Refresh = refresh
for i = #lib.calls, mark + 1, -1 do table.remove(lib.calls, i) end
eq(called("SetOpen") + called("SetInviteCheck") + called("SetAudience"), 0, "never lists the player as a host")

-- Hosts appear.
lib.hosts = { HOST }
fire("HostsChanged")
eq(picker.hint:GetText(), "Choose a host (1 listed)", "a host listed")
eq(picker.rows[1].name:GetText(), "Kaleidria Kashmere", "their row")
check(picker.rows[1].class:GetText():find("Orgrimmar · Valley of Strength", 1, true), "where they are")
eq(picker.travelLook.label:GetText(), "Ask", "Ask, nobody chosen")
-- More than four hosts: the wheel pages through them.
for i = 1, 5 do
    lib.hosts[#lib.hosts + 1] = { name = "Host" .. i, full = "Host" .. i .. " Example", zone = "Undercity", class = "MAGE", since = 0 }
end
fire("HostsChanged")
check(picker.hint:GetText():find("6 listed, scroll for more", 1, true), "six listed: scroll for more")
picker:GetScript("OnMouseWheel")(picker, -1)
eq(picker.offset, 1, "the wheel scrolls")
picker:GetScript("OnMouseWheel")(picker, -5)
eq(picker.offset, 2, "not past the last host")
picker:GetScript("OnMouseWheel")(picker, 5)
eq(picker.offset, 0, "nor before the first")

-- Hosts in the player's own zone (the owner, #64): listed last as "Here",
-- or left out with the hideHostsHere option.
local AWAY = { name = "Gorza Far", full = "Gorza Far", zone = "Thunder Bluff", subzone = "Lower Rise", class = "SHAMAN", since = 0 }
eq(ns.db.hideHostsHere, false, "hosts in my zone are listed by default")
WoW.zone = "Orgrimmar"
lib.hosts = { HOST, AWAY } -- the library's order: by zone, Orgrimmar first
fire("HostsChanged")
eq(picker.rows[1].name:GetText(), "Gorza Far", "a host elsewhere comes first")
eq(picker.rows[2].name:GetText(), "Kaleidria Kashmere", "the one in my zone last")
check(picker.rows[2].class:GetText():find("^Here · Valley of Strength"), "shown as Here: " .. picker.rows[2].class:GetText())
check(picker.rows[1].class:GetText():find("^Thunder Bluff · Lower Rise"), "the other keeps its zone")
eq(HOST.here, nil, "(the library's record isn't marked)")
ns.db.hideHostsHere = true
ns.Options.OnChanged("hideHostsHere")
eq(picker.hint:GetText(), "Choose a host (1 listed)", "the option hides hosts in my zone")
eq(picker.rows[1].name:GetText(), "Gorza Far", "only the one elsewhere")
check(not picker.rows[2]:IsShown(), "no second row")
lib.hosts = { HOST }
fire("HostsChanged")
eq(picker.hint:GetText(), "Only hosts in Orgrimmar (hidden in options)", "all hidden: the hint says why, not 'no one'")
-- A new zone with the view open redraws it, no HostsChanged needed (Codex, #76).
lib.hosts = { HOST, AWAY }
fire("HostsChanged")
eq(picker.hint:GetText(), "Choose a host (1 listed)", "(Orgrimmar's host hidden)")
WoW.zone = "Durotar"
WoW.fire("ZONE_CHANGED_NEW_AREA")
eq(picker.hint:GetText(), "Choose a host (2 listed)", "left Orgrimmar: its host is listed again")
check(not picker.rows[2].class:GetText():find("^Here"), "and not as Here")
WoW.zone = "Thunder Bluff"
WoW.fire("ZONE_CHANGED")
eq(picker.hint:GetText(), "Choose a host (1 listed)", "into Thunder Bluff: its host hidden")
eq(picker.rows[1].name:GetText(), "Kaleidria Kashmere", "only the one elsewhere")
WoW.zone = "Orgrimmar"
lib.hosts = { HOST }
fire("HostsChanged")
ns.db.hideHostsHere = false
ns.Options.OnChanged("hideHostsHere")
eq(picker.rows[1].name:GetText(), "Kaleidria Kashmere", "the option off: listed again")
WoW.zone = nil
lib.hosts = { HOST }
fire("HostsChanged")

-- Ask: one at a time; the answer.
click(picker.rows[1])
eq(picker.travelLook.label:GetText(), "Ask Kaleidria Kashmere", "the chosen host")
click(picker.action)
eq(called("Ask Kaleidria Kashmere"), 1, "Ask(full)")
check(picker.hint:GetText():find("^Asking Kaleidria Kashmere"), "asking")
eq(picker.travelLook.label:GetText(), "Cancel", "Cancel while asking")
eq(select(2, Net:Ask(HOST, R.scroll)), "asking", "one Ask at a time")
-- An answer about someone else is ignored.
fire("Answered", "Someone", true)
eq(Net.trip.state, "asking", "another host's answer is ignored")
-- No: the reason.
fire("Answered", "Kaleidria Kashmere", false, "busy")
eq(picker.hint:GetText(), "Kaleidria Kashmere is busy", "a no says why")
eq(picker.travelLook.label:GetText(), "Ask Kaleidria Kashmere", "ask again")
-- Cancel while asking tells the host.
click(picker.action)
click(picker.action)
eq(called("Cancel Kaleidria Kashmere"), 1, "Cancel tells the host")
eq(Net.trip, nil, "and ends the trip")
-- A late answer after Cancel is ignored.
fire("Answered", "Kaleidria Kashmere", true)
eq(Net.trip, nil, "a late answer is ignored")

-- The invite: only the asked host's own ordinary one, in our window.
local function invite(name, guid, opts)
    opts = opts or {}
    WoW.fire("PARTY_INVITE_REQUEST", name, opts.tank or false, false, false, false, false, false, guid, opts.quest or false)
end
click(picker.action) -- Ask
local before = WoW.groupAccepted
invite("Someone Else", "Player-6796-00000001")
eq(WoW.groupAccepted, before, "another player's invite is left")
eq(Net.trip.invitePending, "Someone Else", "and shown to accept by hand")
invite("Kaleidria Kashmere", HOST_GUID, { tank = true })
eq(WoW.groupAccepted, before, "a role invite is left")
invite("Kaleidria Kashmere", HOST_GUID, { quest = true })
eq(WoW.groupAccepted, before, "a quest-session invite is left")
invite("Kaleidria Kashmere", "Player-1111-00EE0013")
eq(WoW.groupAccepted, before, "the host's name from another server is left")
WoW.removesQueues = true
invite("Kaleidria Kashmere", HOST_GUID)
eq(WoW.groupAccepted, before, "an invite that removes queues is left")
WoW.removesQueues = nil
-- The host's direct invite, even before their yes, inside the window.
invite("Kaleidria Kashmere", HOST_GUID)
eq(WoW.groupAccepted, before + 1, "the asked host's own invite is accepted")
eq(Net.trip.state, "joining", "joining")
invite("Kaleidria Kashmere", HOST_GUID)
eq(WoW.groupAccepted, before + 1, "once")
-- The host in the roster by GUID: the Party view, with them chosen.
WoW.inGroup, WoW.party = true, { { guid = HOST_GUID, name = "Kaleidria", full = "Kaleidria Kashmere", class = "HUNTER" } }
WoW.fire("GROUP_ROSTER_UPDATE")
WoW.advance(0)
eq(Net.trip.state, "joined", "the host is in the party")
eq(picker.view, "party", "the Party view")
eq(R.scrollSelected, HOST_GUID, "with the host chosen")
eq(called("Release"), 1, "the Find view's hold is released")
check(travel:IsShown() and travel:GetAttribute("type1") == "macro", "Travel is armed for the host")

-- Arrival needs the transfer (Codex, #74): already near the host when the
-- summon prompt opens, a declined summon is never an arrival.
WoW.positions.player = { 1990, 2010, 1454 }
WoW.positions.party1 = { 2000, 2000, 1454 }
WoW.summon = { summoner = "Kaleidria Kashmere" }
WoW.fire("CONFIRM_SUMMON", 0, false)
eq(Net.trip.state, "summoned", "the host's summon starts the arrival watch")
WoW.advance(1.1)
eq(called("Arrived"), 0, "near, but no transfer yet: not arrived")
WoW.fire("CANCEL_SUMMON")
eq(Net.trip.state, "joined", "a declined summon ends the watch")
WoW.advance(2)
eq(called("Arrived"), 0, "and nothing is told")
-- An unrelated load with the host's summon still pending (Codex, #74):
-- never an arrival, and a decline after it still ends the watch.
WoW.fire("CONFIRM_SUMMON", 0, false)
WoW.fire("LOADING_SCREEN_ENABLED")
WoW.fire("LOADING_SCREEN_DISABLED")
WoW.advance(1.1)
eq(called("Arrived"), 0, "a load with the summon still pending: not arrived")
WoW.fire("CANCEL_SUMMON")
eq(Net.trip.state, "joined", "declined after that load: the watch ends")
-- Another summoner's prompt replaces the host's pending one (Codex, #74):
-- the host's watch goes, and accepting the replacement, a load and standing
-- near the host is never an arrival.
WoW.fire("CONFIRM_SUMMON", 0, false)
eq(Net.trip.state, "summoned", "the host's summon is pending")
WoW.summon = { summoner = "Someone Else" }
WoW.fire("CONFIRM_SUMMON", 0, false)
eq(Net.trip.state, "joined", "another summon replaces it: the host's watch goes")
C_SummonInfo.ConfirmSummon()
WoW.fire("LOADING_SCREEN_ENABLED")
WoW.fire("LOADING_SCREEN_DISABLED")
WoW.advance(2.1)
eq(called("Arrived"), 0, "accepting the replacement near the host: not arrived")
-- Even accepted while the watch is armed, a replacement pending at the
-- moment of acceptance isn't the host's.
WoW.summon = { summoner = "Kaleidria Kashmere" }
WoW.fire("CONFIRM_SUMMON", 0, false)
WoW.summon = { summoner = "Someone Else" }
C_SummonInfo.ConfirmSummon()
eq(Net.trip.accepted, false, "ConfirmSummon on someone else's pending summon isn't the host's")
WoW.summon = { summoner = "Kaleidria Kashmere" }
WoW.fire("CANCEL_SUMMON")
-- The host's summon still readable when the hook runs: accepted.
WoW.fire("CONFIRM_SUMMON", 0, false)
C_SummonInfo.ConfirmSummon()
eq(Net.trip.accepted, true, "ConfirmSummon with the host's summon still pending: accepted")
WoW.fire("CANCEL_SUMMON")
eq(Net.trip.state, "summoned", "(a cancel after acceptance keeps the watch)")
Net.trip.state, Net.trip.accepted = "joined", false
-- The summon again, accepted (Blizzard's Accept or #63's call it), with the
-- client clearing the pending summon before the post-hook runs (Codex, #74),
-- then the loading screen, then standing near.
WoW.positions.player = { 100, 100, 1454 }
WoW.fire("CONFIRM_SUMMON", 0, false)
WoW.summonClearsOnConfirm = true
C_SummonInfo.ConfirmSummon()
WoW.summonClearsOnConfirm = nil
eq(WoW.summon, nil, "(the client cleared the pending summon)")
eq(Net.trip.accepted, true, "ConfirmSummon marks the host's summon accepted, even cleared by then")
WoW.fire("LOADING_SCREEN_ENABLED")
WoW.fire("LOADING_SCREEN_DISABLED")
WoW.advance(1.1)
eq(called("Arrived"), 0, "far from the host after loading: not arrived")
WoW.positions.player = { 1990, 2010, 1454 }
WoW.advance(1.1)
eq(called("Arrived Kaleidria Kashmere"), 1, "loaded and near the host: Arrived, once")
eq(Net.trip.state, "arrived", "arrived")
WoW.advance(5)
eq(called("Arrived"), 1, "only once")
WoW.summon = nil

-- Leave group: the player's click, only while the host is in the party.
click(picker.switch)
eq(picker.view, "find", "back to the Find view")
eq(picker.travelLook.label:GetText(), "Leave group", "Leave group after arriving")
check(picker.action:IsMouseEnabled(), "live while the host is in the party")
click(picker.action)
eq(WoW.leftParty, 1, "it leaves the party")
eq(Net.trip, nil, "the trip is over")
-- A host gone after arriving ends the trip; a later party is never left by
-- it (Codex, #74).
Net.trip = { name = "Kaleidria Kashmere", full = "Kaleidria Kashmere", state = "arrived", guid = HOST_GUID, at = WoW.now }
WoW.inGroup, WoW.party = true, { { guid = "Player-6796-0000BBBB", name = "Other", class = "MAGE" } }
WoW.fire("GROUP_ROSTER_UPDATE")
eq(Net.trip, nil, "the host gone after arriving: the trip ends")
Net.trip = { name = "Kaleidria Kashmere", full = "Kaleidria Kashmere", state = "joined", guid = HOST_GUID, at = WoW.now }
Net:LeaveGroup()
eq(WoW.leftParty, 1, "Leave group never leaves a party without the trip's host")
Net.trip = nil
WoW.inGroup, WoW.party = false, {}

-- Every wait ends (Codex, #74). A yes with no invite: timed out at our
-- window's end, the host told, Ask offered again.
R:RefreshScroll()
click(picker.rows[1])
click(picker.action)
fire("Answered", "Kaleidria Kashmere", true)
eq(Net.trip.state, "yes", "a yes")
local cancels = called("Cancel")
WoW.advance(Net.ASK_WINDOW + 2)
eq(Net.trip.state, "timedout", "no invite by the window's end: timed out")
eq(called("Cancel"), cancels + 1, "the host is told")
eq(picker.hint:GetText(), "Kaleidria Kashmere's invite didn't come", "said so")
eq(picker.travelLook.label:GetText(), "Ask Kaleidria Kashmere", "Ask again")
-- A join that never shows in the roster.
click(picker.action)
invite("Kaleidria Kashmere", HOST_GUID)
eq(Net.trip.state, "joining", "joining")
WoW.advance(Net.JOIN_WAIT + 2)
eq(Net.trip.state, "timedout", "not in the roster in time: timed out")
eq(picker.hint:GetText(), "Couldn't join Kaleidria Kashmere's party", "said so")
Net.trip = nil
-- The chosen host keeps its check when the pointer leaves its row.
click(picker.rows[1])
picker.rows[1]:GetScript("OnEnter")(picker.rows[1])
picker.rows[1]:GetScript("OnLeave")(picker.rows[1])
check(picker.rows[1].check:IsShown(), "the host stays checked after a hover")

-- Our window closes 60 s after Ask: a late invite is left.
WoW.inGroup, WoW.party = false, {}
R:RefreshScroll()
click(picker.rows[1])
click(picker.action)
local b2 = WoW.groupAccepted
WoW.advance(Net.ASK_WINDOW + 1)
invite("Kaleidria Kashmere", HOST_GUID)
eq(WoW.groupAccepted, b2, "an invite after our 60 s window is left")
Net:Cancel()

-- No asking in combat, nor when grouped or not resting.
eq(select(2, Net:Ask(HOST, R.scroll)), nil, "can ask out of combat")
Net:Cancel()
WoW.resting = false
R:RefreshScroll()
eq(select(2, Net:Ask(HOST, R.scroll)), "notresting", "not resting: no Ask")
WoW.resting = true
R:RefreshScroll()

-- Closing the picker releases the channel; reopening resumes nothing.
local releases = called("Release")
picker.close:GetScript("OnClick")(picker.close)
eq(called("Release"), releases + 1, "closing the picker releases")
-- Combat closes the wheel and with it the picker: released.
openPicker()
click(picker.switch)
local r2 = called("Release")
WoW.enterCombat()
eq(called("Release"), r2 + 1, "combat releases")
check(select(2, Net:Ask(HOST, { count = 3 })) == "combat", "and blocks Ask")
WoW.leaveCombat()
WoW.advance(1)

-- Preview: no network at all.
local calls = #lib.calls
H.slash("PORTALROULETTE", "preview")
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
check(not picker.switch:IsShown(), "preview: no Find a host")
R:SetPickerView("find")
eq(picker.view, "party", "preview: the Find view can't open")
eq(#lib.calls, calls, "preview: no library call")
R:SetPreview(false)
R:Close()
WoW.advance(1)

done("test_scroll_network")
