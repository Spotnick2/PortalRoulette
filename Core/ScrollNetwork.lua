-- ============================================================
-- ScrollNetwork: "Find a host" for the Scroll of Liminal Passage (#64),
-- through LibSharedScrollsNetwork-3.0 (r9, MIT, embedded; its README is the
-- reference). Traveller only: Portal Roulette never lists the player as a
-- host, so it never calls SetOpen, SetInviteCheck or SetAudience.
--
-- The trip: browse (Refresh while the picker's Find view is open, Release
-- when it closes), Ask one host, take that host's invite (AcceptGroup works
-- from addon code, docs/FOREVER-PROBE.md), then the picker's Party view and
-- Travel finish it, with the summon accepted by Data/Scroll.lua (#63).
-- Arrived is told to the host once, only when an arrival at that host is
-- corroborated: a summon from them, then the player standing near them.
--
-- What the player exposes (README, Good to know): browsing joins the
-- library's hidden channel, where its "who's listed" query is public and
-- names the sender; Ask whispers the mage's zone, level and class to the one
-- host asked; Cancel and Arrived go to that host.
-- ============================================================

local _, ns = ...

local API = ns.API

local Net = { browsing = false }
ns.ScrollNetwork = Net

Net.LIB = "LibSharedScrollsNetwork-3.0"
-- r9: Refresh(force, owner) / Release(owner), server numbers, the 30 s
-- answer timeout. The copy we ship is r9, and LibStub loads the newest one
-- any addon carries, so it's never older (tests/test_manifest.lua checks
-- the .pkgmeta pin covers this).
local NEEDS_MINOR = 9
Net.NEEDS_MINOR = NEEDS_MINOR
Net.ASK_WINDOW = 60     -- seconds from Ask in which the host's invite is taken
Net.ARRIVE_RANGE = 40   -- yards from the host that count as arrived
Net.ARRIVE_WAIT = 150   -- seconds after the host's summon to watch for arrival
Net.JOIN_WAIT = 15      -- seconds after accepting the invite for the host to show in the roster
Net.LOOK_FOR = 5        -- seconds after the "who's listed" query goes out: hosts reply within 2 s

local function trace(text)
    if ns.Roulette and ns.Roulette.Trace then ns.Roulette:Trace("network: " .. text) end
end

local function plain(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if not ok or not API.Readable(value) then return nil end
    return value
end

function Net:Lib()
    local stub = rawget(_G, "LibStub")
    if type(stub) ~= "table" and type(stub) ~= "function" then return nil end
    local ok, lib = pcall(stub, self.LIB, true)
    return ok and lib or nil
end

function Net:Available()
    return self:Lib() ~= nil
end

-- A name without its realm suffix ("Name-Realm" -> "Name"), as the library
-- keys hosts. Nil for anything unreadable.
function Net.Short(name)
    if not API.Readable(name) or type(name) ~= "string" or name == "" then return nil end
    local ambiguate = rawget(_G, "Ambiguate")
    if type(ambiguate) == "function" then
        local ok, s = pcall(ambiguate, name, "none")
        if ok and type(s) == "string" and s ~= "" then return s end
    end
    return (name:gsub("%-.*$", ""))
end

-- A player GUID's server number ("Player-6796-00EE0013" -> 6796).
function Net.ServerOf(guid)
    if not API.Readable(guid) or type(guid) ~= "string" then return nil end
    return tonumber(guid:match("^Player%-(%d+)%-"))
end

function Net:Changed(what)
    if self.onChange then self.onChange(what) end
end

------------------------------------------------------------
-- Browsing
------------------------------------------------------------

function Net:Hook(lib)
    if self.hooked == lib then return end
    self.hooked = lib
    local reg = lib.RegisterCallback
    if type(reg) ~= "function" then return end
    pcall(reg, Net, "HostsChanged", function() Net:Changed("hosts") end)
    pcall(reg, Net, "ConnectionChanged", function() Net:OnConnection() Net:Changed("connection") end)
    pcall(reg, Net, "Answered", function(_, name, yes, detail) Net:OnAnswered(name, yes, detail) end)
end

-- The picker's Find view opened: join and ask who's listed. Never in
-- preview or combat.
function Net:StartBrowsing(preview)
    if self.browsing or preview or InCombatLockdown() then return false end
    local lib = self:Lib()
    if not lib then return false end
    self:Hook(lib)
    self.browsing = true
    local ok, asked = pcall(lib.Refresh, lib, false, Net)
    -- Refresh true: a new "who's listed" query went out, or waits for the
    -- channel (the library sends it on joining). False: the 30 s throttle
    -- (an earlier query, maybe ours from before a close and reopen, still
    -- counts: its state is kept, Codex #76), or past the library's first
    -- 90 s, when the list is the hosts' beacons. The library forgets a
    -- queued query only on leaving the channel, 30 s after the last release,
    -- and resets its throttle then, so a later Refresh asks anew.
    if ok and asked == true then self.queryOut, self.queryAt = true, nil end
    self:OnConnection()
    trace("browsing")
    return true
end

-- The query leaves once the channel is joined: replies are awaited for
-- LOOK_FOR from then, and an open view redrawn when that ends. Tracked
-- with the view closed too, so a quick reopen keeps the original deadline.
function Net:OnConnection()
    if not self.queryOut or self.queryAt then return end
    if not self:Connection() then return end
    local at = GetTime()
    self.queryAt = at
    C_Timer.After(self.LOOK_FOR, function()
        if Net.browsing and Net.queryAt == at then Net:Changed("looking") end
    end)
end

-- Replies to our query may still be on their way (the Find view says
-- "Looking for hosts…" instead of "No one is listed right now").
function Net:Looking()
    if not self.browsing or not self.queryOut then return false end
    return self.queryAt == nil or GetTime() - self.queryAt < self.LOOK_FOR
end

-- The Find view closed: the library leaves its channel 30 s after the last
-- owner lets go, unless a trip is under way.
function Net:StopBrowsing()
    if not self.browsing then return end
    -- The query's state stays: it's still out (Codex, #76).
    self.browsing = false
    local lib = self:Lib()
    if lib then pcall(lib.Release, lib, Net) end
    trace("released")
end

-- Listed hosts, by town then name (the library's order), never the player.
function Net:Hosts()
    local lib = self:Lib()
    if not lib then return {} end
    local ok, list = pcall(lib.GetHosts, lib)
    return ok and type(list) == "table" and list or {}
end

-- The player's zone, named as the library names a host's (GetRealZoneText,
-- else GetZoneText). Nil when unreadable.
function Net:Here()
    local zone = plain(rawget(_G, "GetRealZoneText"))
    if type(zone) ~= "string" or zone == "" then zone = plain(rawget(_G, "GetZoneText")) end
    return type(zone) == "string" and zone ~= "" and zone or nil
end

-- The hosts the Find view lists: those elsewhere first (the library's
-- order), then those in the player's own zone, marked `here` (a scroll to
-- them is a hop across town), or left out with `hideHere` (the
-- hideHostsHere option). Returns the list and how many were left out.
function Net:ViewHosts(hideHere)
    local here = self:Here()
    local list, near, hidden = {}, {}, 0
    for _, h in ipairs(self:Hosts()) do
        if here and h.zone == here then
            if hideHere then
                hidden = hidden + 1
            else
                local copy = {}
                for k, v in pairs(h) do copy[k] = v end
                copy.here = true
                near[#near + 1] = copy
            end
        else
            list[#list + 1] = h
        end
    end
    for _, h in ipairs(near) do list[#list + 1] = h end
    return list, hidden, here
end

-- true, or false and why ("joining", "slots", "idle", ..., or nil).
function Net:Connection()
    local lib = self:Lib()
    if not lib then return false, "nolib" end
    local ok, on, why = pcall(lib.IsConnected, lib)
    if not ok then return false, nil end
    return on == true, why
end

------------------------------------------------------------
-- The trip: Ask, the answer, the invite
------------------------------------------------------------

-- Why the player can't ask now, or nil.
function Net:AskBlocker(r)
    if not r or r.preview then return "preview" end
    if InCombatLockdown() then return "combat" end
    if (r.count or 0) <= 0 then return "noscrolls" end
    if plain(IsInGroup) ~= false then return "grouped" end
    if plain(IsResting) ~= true then return "notresting" end
    if ns.Scroll:InSleepingBag() then return "bag" end
    local t = self.trip
    if t and t.state == "asking" then return "asking" end
    return nil
end

function Net:Ask(host, r)
    local why = self:AskBlocker(r)
    if why then return false, why end
    local lib = self:Lib()
    if not (lib and host and host.full) then return false, "nolib" end
    if self.trip then self:Cancel() end
    local ok, sent, err = pcall(lib.Ask, lib, host.full)
    if not ok or not sent then return false, ok and err or "error" end
    self.trip = {
        name = host.name or Net.Short(host.full), full = host.full, server = host.server,
        zone = host.zone, class = host.class, state = "asking", at = GetTime(),
    }
    trace("asked " .. tostring(host.full))
    self:Changed("trip")
    self:WatchWaits()
    return true
end

-- Every wait ends (Codex, #74): asking or a yes past our invite window, or a
-- join that never shows in the roster, becomes "timedout": the host is told
-- we aren't coming, and the picker offers Ask again. r9 times out an
-- unanswered ask itself (30 s, "noanswer") but retires a yes silently.
function Net:WatchWaits()
    if self.waiting then return end
    self.waiting = true
    local function tick()
        local t = Net.trip
        local expired
        if t and (t.state == "asking" or t.state == "yes") then
            expired = GetTime() - t.at > Net.ASK_WINDOW
        elseif t and t.state == "joining" then
            expired = GetTime() - (t.joinAt or t.at) > Net.JOIN_WAIT
        else
            Net.waiting = false
            return
        end
        if expired then
            Net.waiting = false
            local lib = Net:Lib()
            if lib then pcall(lib.Cancel, lib, t.full) end
            t.why = t.state == "joining" and "nojoin" or "noinvite"
            t.state = "timedout"
            trace("timed out waiting on " .. tostring(t.name) .. " (" .. t.why .. ")")
            Net:Changed("trip")
            return
        end
        C_Timer.After(1, tick)
    end
    C_Timer.After(1, tick)
end

-- A trip the host still expects us on: they're told when it's dropped. After
-- a no, an arrival or being removed, there's nothing to tell.
local LIVE = { asking = true, yes = true, joining = true, joined = true, summoned = true }

-- The player stops: the host is told (a live trip), the trip ends.
function Net:Cancel()
    local t = self.trip
    if not t then return end
    self.trip = nil
    if LIVE[t.state] then
        local lib = self:Lib()
        if lib then pcall(lib.Cancel, lib, t.full) end
    end
    trace("cancelled " .. tostring(t.full))
    self:Changed("trip")
end

function Net:OnAnswered(name, yes, detail)
    local t = self.trip
    if not t or t.state ~= "asking" or Net.Short(name) ~= t.name then return end
    if yes then
        t.state, t.leader = "yes", API.Readable(detail) and detail or nil
    else
        t.state, t.why = "no", API.Readable(detail) and detail or "no"
    end
    trace("answer from " .. tostring(t.name) .. ": " .. (yes and "yes" or ("no, " .. tostring(t.why))))
    self:Changed("trip")
end

-- Our own window to take the host's invite: from Ask, ASK_WINDOW seconds,
-- while asking or after a yes. A no, no answer or Cancel closes it.
function Net:InviteWindowOpen()
    local t = self.trip
    return t ~= nil and (t.state == "asking" or t.state == "yes") and GetTime() - t.at <= self.ASK_WINDOW
end

-- Why this invite is left to the player, or nil when it's the asked host's
-- own ordinary invite.
function Net:InviteBlocker(name, isTank, isHealer, isDamage, inviterGUID, questSession)
    local t = self.trip
    if not self:InviteWindowOpen() then return "no ask waiting for an invite" end
    if Net.Short(name) ~= t.name then return "not from the host asked" end
    if not API.Readable(inviterGUID) or type(inviterGUID) ~= "string" or inviterGUID == "" then
        return "the inviter can't be identified"
    end
    if t.server and Net.ServerOf(inviterGUID) ~= t.server then return "another server's player" end
    if isTank or isHealer or isDamage then return "a role invite" end
    if questSession then return "a quest-session invite" end
    if plain(WillAcceptInviteRemoveQueues) ~= false then return "it would remove queues" end
    if plain(IsInGroup) ~= false then return "already in a group" end
    if InCombatLockdown() then return "combat" end
    return nil
end

-- PARTY_INVITE_REQUEST(name, isTank, isHealer, isDamage, isNativeRealm,
-- isCrossShard, allowMultipleRoles, inviterGUID, questSessionActive).
function Net:OnInvite(name, isTank, isHealer, isDamage, _, _, _, inviterGUID, questSession)
    local t = self.trip
    if not t then return end
    local why = self:InviteBlocker(name, isTank, isHealer, isDamage, inviterGUID, questSession)
    if why then
        if self:InviteWindowOpen() then
            t.invitePending = Net.Short(name) -- shown: "Accept <name>'s invite"
            trace("invite left to the player: " .. why)
            self:Changed("trip")
        end
        return
    end
    local ok = pcall(AcceptGroup)
    if not ok then
        trace("AcceptGroup failed")
        return
    end
    t.state, t.guid, t.invitePending, t.joinAt = "joining", inviterGUID, nil, GetTime()
    trace("accepted " .. tostring(t.name) .. "'s invite")
    self:Changed("trip")
end

-- The accepted inviter must be in the party (by GUID) before the host is
-- chosen for Travel. Once the host is gone from the party, nothing of the
-- trip's is left to leave (Codex, #74): before arriving it ends as "left"
-- (shown, with Ask again), after arriving it simply ends.
function Net:OnRoster()
    local t = self.trip
    if not t or not t.guid then return end
    local inParty = ns.Scroll:UnitOf(t.guid) ~= nil
    if t.state == "joining" and inParty then
        t.state = "joined"
        trace(tostring(t.name) .. " is in the party")
        self:Changed("joined")
    elseif (t.state == "joined" or t.state == "summoned") and not inParty then
        t.state = "left"
        self:Changed("trip")
    elseif t.state == "arrived" and not inParty then
        self.trip = nil
        self:Changed("trip")
    end
end

-- Whether the trip's host is in the party now: Leave group is offered, and
-- acts, only then.
function Net:HostInParty()
    local t = self.trip
    return t ~= nil and t.guid ~= nil and ns.Scroll:UnitOf(t.guid) ~= nil
end

------------------------------------------------------------
-- Arrival
------------------------------------------------------------

-- A summon from the host (by name, the summoner's full name) starts the watch
-- for arrival. Arrived needs evidence the transfer happened (Codex, #74), in
-- this order:
--   1. that summon accepted: C_SummonInfo.ConfirmSummon called while it is
--      the pending one (hooked: Blizzard's Accept button and #63's own
--      acceptance both call it). A loading screen carries no cause, and one
--      with the summon still pending (Blizzard re-shows its popup after it)
--      never counts;
--   2. a loading screen after that (measured: every accepted summon, even
--      within one city, loads);
--   3. the player standing near the host, same map, within ARRIVE_WAIT.
-- A summon declined or left to lapse (CANCEL_SUMMON) before its acceptance
-- ends the watch. An inconclusive trip is never reported.
-- The pending summon's summoner is the trip's host (read now).
function Net:HostSummonPending()
    local t = self.trip
    local summonInfo = rawget(_G, "C_SummonInfo") or {}
    return t ~= nil and Net.Short(plain(summonInfo.GetSummonConfirmSummoner)) == t.name
end

function Net:OnSummon()
    local t = self.trip
    if not t or not t.guid or (t.state ~= "joined" and t.state ~= "summoned") then return end
    if not self:HostSummonPending() then
        -- Someone else's summon (or an unreadable one) replaced the host's:
        -- the host's watch goes, and accepting this one is never theirs
        -- (Codex, #74).
        if t.state == "summoned" and not t.loaded then
            t.state = "joined"
            trace("another summon replaced " .. tostring(t.name) .. "'s")
            self:Changed("trip")
        end
        return
    end
    t.state, t.summonAt, t.accepted, t.loaded = "summoned", GetTime(), false, false
    self:WatchArrival()
end

-- C_SummonInfo.ConfirmSummon was called: the host's summon accepted.
-- The identity was checked before the call, at CONFIRM_SUMMON: "summoned"
-- means the latest prompt was the host's, since any other one drops it
-- (OnSummon). The hook runs after the call, when the client may already have
-- cleared the pending summon (not measured; Codex, #74), so a summoner that
-- reads empty is that cleared summon. Only a readable other name refuses.
function Net:OnSummonAccepted()
    local t = self.trip
    if not t or t.state ~= "summoned" then return end
    local summonInfo = rawget(_G, "C_SummonInfo") or {}
    local who = Net.Short(plain(summonInfo.GetSummonConfirmSummoner))
    if who ~= nil and who ~= t.name then return end
    t.accepted = true
end

function Net:OnLoaded()
    local t = self.trip
    if t and t.state == "summoned" and t.accepted then t.loaded = true end
end

function Net:OnSummonCancelled()
    local t = self.trip
    if t and t.state == "summoned" and not t.accepted then
        t.state = "joined"
        trace("the summon from " .. tostring(t.name) .. " was cancelled")
        self:Changed("trip")
    end
end

function Net:NearHost()
    local t = self.trip
    local unit = t and t.guid and ns.Scroll:UnitOf(t.guid)
    if not unit then return false end
    local okP, px, py, _, pm = pcall(UnitPosition, "player")
    local okH, hx, hy, _, hm = pcall(UnitPosition, unit)
    if not (okP and okH) then return false end
    for _, v in ipairs({ px, py, pm, hx, hy, hm }) do
        if not API.Readable(v) or type(v) ~= "number" then return false end
    end
    if pm ~= hm then return false end
    local dx, dy = px - hx, py - hy
    return dx * dx + dy * dy <= self.ARRIVE_RANGE * self.ARRIVE_RANGE
end

function Net:WatchArrival()
    if self.watching then return end
    self.watching = true
    local function tick()
        local t = Net.trip
        if not t or t.state ~= "summoned" or GetTime() - t.summonAt > Net.ARRIVE_WAIT then
            Net.watching = false
            return
        end
        if t.loaded and Net:NearHost() then
            Net.watching = false
            t.state = "arrived"
            local lib = Net:Lib()
            if lib then pcall(lib.Arrived, lib, t.full) end
            trace("arrived at " .. tostring(t.name))
            Net:Changed("trip")
            return
        end
        C_Timer.After(1, tick)
    end
    C_Timer.After(1, tick)
end

-- Leave the group the trip made: the player's own click. Only while the
-- trip's host is in the party, checked again now (Codex, #74): the host may
-- have removed us, and another party since must never be left by it.
function Net:LeaveGroup()
    if InCombatLockdown() then return false end
    if self:HostInParty() and C_PartyInfo and C_PartyInfo.LeaveParty then
        pcall(C_PartyInfo.LeaveParty)
    end
    if self.trip then
        self.trip = nil
        self:Changed("trip")
    end
    return true
end

function Net:Initialize()
    local Events = ns.Events
    Events:Register("PARTY_INVITE_REQUEST", function(_, ...) Net:OnInvite(...) end)
    Events:Register("GROUP_ROSTER_UPDATE", function() Net:OnRoster() end)
    Events:Register("CONFIRM_SUMMON", function() Net:OnSummon() end)
    Events:Register("CANCEL_SUMMON", function() Net:OnSummonCancelled() end)
    Events:Register("LOADING_SCREEN_DISABLED", function() Net:OnLoaded() end)
    local summonInfo = rawget(_G, "C_SummonInfo")
    if summonInfo and type(summonInfo.ConfirmSummon) == "function" then
        hooksecurefunc(summonInfo, "ConfirmSummon", function() Net:OnSummonAccepted() end)
    end
end
