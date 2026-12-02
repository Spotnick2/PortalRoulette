-- ============================================================
-- Scroll: the Scroll of Liminal Passage (#59).
--
-- Item 213548 (Mage, stacks to 5): "Teleport to a party member. Both you and
-- the target must be resting at an inn or city." It casts spell 434752
-- "Liminal Passage": one Dummy effect aimed at the caster (SpellEffect,
-- 71139), so the server picks the party member. The wheel's Travel button
-- uses it on the chosen member through the secure `unit` attribute
-- (SecureTemplates' item action -> SecureCmdUseItem(name, bag, slot, unit)),
-- never by changing the player's target.
--
-- Only what the API can tell is shown as a state: the count in the bags
-- (C_Item.GetItemCount: carried only, no bank), the item usable, the
-- player resting (IsResting: player only), the item's cooldown, the party,
-- a member online. Another player's resting state has no API on Forever: the
-- picker states the requirement and the game checks it on use.
-- ============================================================

local _, ns = ...

local API = ns.API
local C = ns.Constants

local Scroll = {}
ns.Scroll = Scroll

Scroll.ITEM = C.ITEM_LIMINAL_SCROLL
Scroll.SPELL = C.SPELL_LIMINAL_PASSAGE
Scroll.ICON_FALLBACK = 236222 -- the spell's icon (SpellMisc), until the item is cached

-- Scrolls in the bags, a plain number (0 when unreadable).
function Scroll:Count()
    return API.ItemCount(self.ITEM) or 0
end

function Scroll:Icon()
    return API.ItemIcon(self.ITEM) or API.SpellIcon(self.SPELL) or self.ICON_FALLBACK
end

-- Seconds left on the scroll's cooldown, or 0. Unreadable counts as none:
-- the game refuses the use if there is one.
function Scroll:CooldownLeft()
    local ok, start, duration = pcall(API.ItemCooldown, self.ITEM)
    if not ok or not API.Readable(start) or not API.Readable(duration) then return 0 end
    if type(start) ~= "number" or type(duration) ~= "number" or start <= 0 or duration <= 1.5 then
        return 0
    end
    return math.max(0, start + duration - GetTime())
end

local function isResting()
    local ok, resting = pcall(IsResting)
    if not ok or not API.Readable(resting) then return nil end
    return resting == true
end

-- A member's full name, "First Surname": GetUnitName(unit, false). UnitName's
-- second return is the surname on Forever, not a realm (porting guide), and
-- the summon names its summoner the GetUnitName way (#63, measured).
local function fullName(unit)
    local ok, name = pcall(GetUnitName, unit, false)
    if ok and API.Readable(name) and type(name) == "string" and name ~= "" then return name end
    local okU, first = pcall(UnitName, unit)
    if okU and API.Readable(first) and type(first) == "string" and first ~= "" then return first end
    return nil
end

-- The other party members (not the player, no pets), in party order:
-- { guid, unit, name (full), classFile, className, online }. Empty when not
-- in a party. In a raid, the player's own subgroup (party1-4).
function Scroll:Members()
    local list = {}
    if not IsInGroup() then return list end
    for i = 1, 4 do
        local unit = "party" .. i
        local ok, exists = pcall(UnitExists, unit)
        if ok and exists then
            local guid = UnitGUID(unit)
            local name = fullName(unit)
            local className, classFile = UnitClass(unit)
            local okC, connected = pcall(UnitIsConnected, unit)
            if API.Readable(guid) and guid and API.Readable(name) and name then
                list[#list + 1] = {
                    guid = guid, unit = unit, name = name,
                    classFile = API.Readable(classFile) and classFile or nil,
                    className = API.Readable(className) and className or nil,
                    online = not (okC and API.Readable(connected) and connected == false),
                }
            end
        end
    end
    return list
end

-- The current unit token of a member, by GUID (party tokens shift when the
-- party changes), or nil when that member left.
function Scroll:UnitOf(guid, members)
    for _, m in ipairs(members or self:Members()) do
        if m.guid == guid then return m.unit, m end
    end
    return nil
end

-- Travel's secure macro for a party unit. The spell's one effect is a Dummy
-- aimed at the caster, so the server picks the member: the owner expects it
-- to take the current target. This both targets the member and uses the
-- scroll on them as the cast's unit, so it works either way. The target is
-- not switched back: the server may read it when the cast completes.
function Scroll:TravelMacro(unit)
    -- [nocombat] on both lines: a Travel left armed under lockdown (its
    -- attributes can't be cleared then) does nothing in combat (Codex, #60).
    return "/target [nocombat] " .. unit .. "\n/use [nocombat,@" .. unit .. "] item:" .. self.ITEM
end

-- A Cozy Sleeping Bag (item 211527) rests the player (IsResting is true), but
-- the scroll refuses that rest: "You can't use that here." In the bag, the
-- player has aura 1331671 "Resting", seen nowhere else, and it drops on
-- getting up (#63, docs/FOREVER-PROBE.md). Unreadable counts as no bag.
Scroll.BAG_AURA = 1331671

function Scroll:InSleepingBag()
    local auras = rawget(_G, "C_UnitAuras")
    if not (auras and auras.GetPlayerAuraBySpellID) then return false end
    local ok, aura = pcall(auras.GetPlayerAuraBySpellID, self.BAG_AURA)
    return ok and type(aura) == "table"
end

-- What the node and the picker show: a resolved-like table.
--   state: "none" (no scrolls), "noparty", "notresting", "cooldown", "ready"
--   reason: the line under the label ("No scrolls in bags", ...)
--   detail: the picker's longer hint, when it says more than the reason
function Scroll:Resolve(preview)
    local count = self:Count()
    local members = self:Members()
    local r = {
        id = "scroll", kind = "utility", name = "Join party member",
        count = count, members = members, icon = self:Icon(), preview = preview and true or false,
    }
    if preview then
        r.state, r.usable = "ready", true
    elseif count <= 0 then
        r.state, r.reason = "none", "No scrolls in bags"
    elseif #members == 0 then
        r.state, r.reason = "noparty", "Join a party to use"
    elseif isResting() == false then
        r.state, r.reason = "notresting", "Requires an inn or city"
    elseif self:InSleepingBag() then
        r.state, r.reason = "notresting", "Sleeping bags don't count"
        r.detail = "A sleeping bag doesn't count: rest at an inn or in a city."
    else
        local left = self:CooldownLeft()
        if left > 0 then
            r.state, r.reason = "cooldown", string.format("Ready in %d:%02d", math.floor(left / 60), math.floor(left % 60))
        else
            r.state = "ready"
        end
    end
    r.usable = r.state == "ready"
    r.subtitle = r.reason or (count == 1 and "1 scroll available" or (count .. " scrolls available"))
    return r
end

------------------------------------------------------------
-- The summon that follows Travel (#63)
--
-- Measured on 71139 (docs/FOREVER-PROBE.md): after the scroll's cast
-- succeeds, the game raises CONFIRM_SUMMON(0, false) on the traveller and
-- shows its ordinary CONFIRM_SUMMON popup, naming the member by full name.
-- Nothing teleports until it's accepted. C_SummonInfo.ConfirmSummon() works
-- from addon code, but the popup then stays up, blank: Blizzard closes it
-- only from its own button or on CANCEL_SUMMON. So after confirming, it's
-- closed as Blizzard does there (StaticPopup_Hide, which never runs the
-- popup's OnCancel), when that's safe (CloseSummonPopup).
--
-- One Travel click authorizes one summon: from that member (GUID and full
-- name), after the scroll's cast succeeded, within SUMMON_LIFE seconds. Any
-- CONFIRM_SUMMON consumes it, accepted or not; a failed cast, combat, a new
-- Travel or the member leaving drops it. Every other summon, and this one
-- when anything differs, is left to the game's popup.
------------------------------------------------------------

Scroll.SUMMON_LIFE = 60
Scroll.SUMMON_REASON = 0 -- CONFIRM_SUMMON's reason for the scroll's summon (measured)

local function trace(text)
    if ns.Roulette and ns.Roulette.Trace then ns.Roulette:Trace(text) end
end

local function plain(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if not ok or not API.Readable(value) then return nil end
    return value
end

-- Which request is Travel's (Codex, #72): for a mouse press, the secure macro
-- runs on the release only (SecureActionButton_OnClick: isSecureMousePress
-- turns useOnKeyDown off, 71139), and its UNIT_SPELLCAST_SENT is dispatched
-- after that edge's PostClick (the probe's run: the bag's instant refusal
-- wasn't caught inside the click). So a request binds only in the frame of
-- Travel's release or the next one. A scroll used by hand during the press or
-- after the release never binds, and neither does a request from any other
-- path (a /click or key binding acting on the press): its summon is left to
-- Blizzard's popup. One frame after the release with nothing bound, the
-- authorization goes. Frames are counted only while an authorization or a
-- decision is pending.
--
-- Accepted residual (owner, 2026-12-02, PR #72): no client signal names the
-- source of a single request. If Travel's armed release silently issued none,
-- and a scroll used by hand on the same member starts within a frame of it,
-- that request is taken as Travel's. The summon then accepted is one the
-- player started themselves, to the member they chose: harmless. Two requests
-- in the window, a release with no Travel action, or another member's summon
-- all stay with Blizzard's popup.
Scroll.frameNo = 0
local clock = CreateFrame("Frame")
clock:Hide()
clock:SetScript("OnUpdate", function()
    Scroll.frameNo = Scroll.frameNo + 1
    Scroll:OnFrame()
end)

function Scroll:Authorize(guid, full)
    self:CancelPending("a new Travel")
    self.auth = { guid = guid, full = full, at = GetTime(), cast = false }
    clock:Show()
    trace("summon authorized for " .. tostring(full))
end

-- Travel's release ran (its PostClick). `armed` is whether the secure button
-- held, at that moment, the Travel macro for this authorization's member: only
-- then did the release issue a request (Codex, #72). A release with no action
-- yet (its attributes are written on a later frame) drops the authorization,
-- so a scroll used by hand right after it can't take it.
function Scroll:OnTravelReleased(armed)
    local a = self.auth
    if not a then return end
    if not armed then
        self:Revoke("Travel held no action for " .. tostring(a.full))
        return
    end
    a.releaseFrame = self.frameNo
end

-- Whether `button`'s secure attributes are the Travel macro for this
-- authorization's member (Roulette's Travel, read in its PostClick).
function Scroll:TravelArmedFor(button)
    local a = self.auth
    if not (a and button) then return false end
    local unit = self:UnitOf(a.guid)
    if not unit then return false end
    return button:GetAttribute("type1") == "macro" and button:GetAttribute("macrotext1") == self:TravelMacro(unit)
end

-- Each counted frame. LiveAuth also expires an authorization whose release
-- never came (the picker closed under a held press), ending this work (Codex,
-- #72).
function Scroll:OnFrame()
    local a = self:LiveAuth()
    if not a and not self.pending then
        clock:Hide()
        return
    end
    if a and not a.castGUID and a.releaseFrame and self.frameNo - a.releaseFrame > 1 then
        self:Revoke("no cast request from the Travel click")
    end
end

-- Drops the authorization and any decision still pending.
function Scroll:Revoke(why)
    self:CancelPending(why)
    if not self.auth then return end
    self.auth = nil
    trace("summon authorization dropped: " .. why)
end

function Scroll:CancelPending(why)
    if not self.pending then return end
    self.pending = nil
    trace("summon decision cancelled: " .. why)
end

-- The live authorization, or nil (an expired one is dropped).
function Scroll:LiveAuth()
    local a = self.auth
    if a and GetTime() - a.at > self.SUMMON_LIFE then
        self:Revoke("expired")
        return nil
    end
    return a
end

-- The scroll's cast, followed here by its cast GUID (Codex, #72): only the
-- request Travel's secure macro made arms the summon, the first one in the
-- frame of a Travel edge or the next (above). A cast already in flight, one
-- used by hand during or after the click, never is.
function Scroll:OnCastSent(castGUID)
    local a = self:LiveAuth()
    if not a then return end
    local inWindow = a.releaseFrame and self.frameNo - a.releaseFrame <= 1
    if a.castGUID then
        -- A second scroll request in the window: which one is Travel's can't
        -- be told, so the summon is left to Blizzard's popup (Codex, #72).
        if inWindow and castGUID ~= a.castGUID then self:Revoke("two scroll requests at Travel's release") end
        return
    end
    if not inWindow then
        trace("a scroll cast outside the Travel click: not Travel's")
        return
    end
    if not API.Readable(castGUID) or castGUID == nil then
        self:Revoke("the cast can't be identified")
        return
    end
    a.castGUID = castGUID
end

function Scroll:OnCastSucceeded(castGUID)
    local a = self:LiveAuth()
    if a and a.castGUID and API.Readable(castGUID) and castGUID == a.castGUID then a.cast = true end
end

-- A failure drops it: the bound cast's, or any scroll cast's before one is
-- bound (the Travel's own request, refused).
function Scroll:OnCastFailed(castGUID)
    local a = self:LiveAuth()
    if not a then return end
    if not a.castGUID or (API.Readable(castGUID) and castGUID == a.castGUID) then
        self:Revoke("the cast failed")
    end
end

-- Why this summon is left to the game, or nil when it's the Travel's own.
function Scroll:SummonBlocker(a, reason, skipping)
    if not a.cast then return "no scroll cast for this Travel" end
    if not API.Readable(reason) or reason ~= self.SUMMON_REASON then return "reason " .. tostring(reason) end
    if not API.Readable(skipping) or skipping ~= false then return "not the ordinary summon" end
    local summonInfo = rawget(_G, "C_SummonInfo") or {}
    local summoner = plain(summonInfo.GetSummonConfirmSummoner)
    if summoner ~= a.full then return "summoner " .. tostring(summoner) .. " isn't " .. tostring(a.full) end
    if not self:UnitOf(a.guid) then return "the member left the party" end
    local left = plain(summonInfo.GetSummonConfirmTimeLeft)
    if type(left) ~= "number" or left <= 0 then return "no summon pending" end
    if InCombatLockdown() or plain(UnitAffectingCombat, "player") ~= false then return "combat" end
    if plain(PlayerCanTeleport) ~= true then return "the game can't teleport now" end
    return nil
end

-- CONFIRM_SUMMON: consumes the authorization, then decides on the next frame,
-- once Blizzard's own handler has shown its popup (so closing it sticks). The
-- decision stays cancellable until then (Codex, #72): another CONFIRM_SUMMON
-- (it replaces the pending summon, and the flags read were the first's),
-- CANCEL_SUMMON, combat or a new Travel cancels it, and the popup stays.
function Scroll:OnConfirmSummon(reason, skipping)
    if self.pending then
        self:CancelPending("another summon came before the decision")
        return
    end
    local a = self:LiveAuth()
    if not a then return end
    self.auth = nil
    local p = { a = a, reason = reason, skipping = skipping }
    self.pending = p
    C_Timer.After(0, function()
        if Scroll.pending ~= p then return end
        Scroll.pending = nil
        Scroll:TryConfirm(a, reason, skipping)
    end)
end

-- Closes the leftover popup as Blizzard does on CANCEL_SUMMON, only when it is
-- safe from addon code (GlassPearls#171's gates, from Blizzard's source):
--   * the only dialog shown: StaticPopup_CollapseTable then reallocates
--     shownDialogFrames, dropping the slot our call emptied; with another
--     dialog up, that tainted slot would stay in a table secure code iterates
--     (StaticPopup.lua, the comment in StaticPopup_CollapseTable);
--   * the gamepad UI plainly off: its PopupClosed listener would otherwise
--     run under our taint (StaticPopupGamepad.lua).
-- Otherwise the popup stays, as it does today. Already closed (another addon,
-- GlassPearls#173, did it first) is a quiet no-op. Returns why it stayed, or
-- nil.
function Scroll:CloseSummonPopup()
    local hide, each = rawget(_G, "StaticPopup_Hide"), rawget(_G, "StaticPopup_ForEachShownDialog")
    if type(hide) ~= "function" or type(each) ~= "function" then return "no popup API" end
    local shown, other, summon = 0, false, false
    local ok = pcall(each, function(dialog)
        shown = shown + 1
        if dialog.which == "CONFIRM_SUMMON" then summon = true else other = true end
    end)
    if not ok then return "the dialogs can't be read" end
    if not summon then return nil end -- already closed (other dialogs aren't ours)
    if shown ~= 1 or other then return "other dialogs are shown" end
    local input = rawget(_G, "InputUtil")
    if plain(input and input.IsGamepadUIEnabled) ~= false then return "the gamepad UI is on" end
    pcall(hide, "CONFIRM_SUMMON")
    return nil
end

function Scroll:TryConfirm(a, reason, skipping)
    local why = self:SummonBlocker(a, reason, skipping)
    if why then
        trace("summon left to the game: " .. why)
        return false
    end
    local ok, err = pcall(C_SummonInfo.ConfirmSummon)
    if not ok then
        trace("summon accept failed: " .. tostring(err))
        return false
    end
    local kept = self:CloseSummonPopup()
    trace("summon from " .. tostring(a.full) .. " accepted" .. (kept and ("; its popup stays: " .. kept) or ""))
    return true
end

function Scroll:Initialize()
    local Events = ns.Events
    Events:Register("CONFIRM_SUMMON", function(_, reason, skipping) Scroll:OnConfirmSummon(reason, skipping) end)
    Events:Register("CANCEL_SUMMON", function() Scroll:CancelPending("the summon was cancelled") end)
    local function scrollCast(spellID)
        return API.Readable(spellID) and spellID == Scroll.SPELL
    end
    Events:Register("UNIT_SPELLCAST_SENT", function(_, unit, _, castGUID, spellID)
        if unit == "player" and scrollCast(spellID) then Scroll:OnCastSent(castGUID) end
    end)
    Events:Register("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, castGUID, spellID)
        if unit == "player" and scrollCast(spellID) then Scroll:OnCastSucceeded(castGUID) end
    end)
    for _, event in ipairs({ "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
        Events:Register(event, function(_, unit, castGUID, spellID)
            if unit == "player" and scrollCast(spellID) then Scroll:OnCastFailed(castGUID) end
        end)
    end
    Events:Register("PLAYER_REGEN_DISABLED", function() Scroll:Revoke("combat") end)
    Events:Register("GROUP_ROSTER_UPDATE", function()
        local a = Scroll.auth
        if a and not Scroll:UnitOf(a.guid) then Scroll:Revoke("the member left the party") end
    end)
end
