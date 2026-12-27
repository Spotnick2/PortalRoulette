-- The Scroll of Liminal Passage (#59): a satellite node at the lower left,
-- a party picker beside it, and a secure Travel button that is the only
-- thing that uses the scroll.

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")

local SCROLL, SPELL = 213548, 434752
WoW.spells[3561] = { name = "Teleport: Stormwind", known = true }
WoW.spells[10059] = { name = "Portal: Stormwind", known = true }
WoW.spells[28148] = { name = "Portal: Karazhan" }
WoW.spells[SPELL] = { name = "Liminal Passage" }
WoW.items[SCROLL] = "Scroll of Liminal Passage"
WoW.hearthstone = nil

local ns = H.loadAddon()
local R = ns.Roulette
H.slash("PORTALROULETTE", "")
check(R.open, "/pr opens the wheel")
local node = R.bonusSlots.scroll
local picker, travel = R.scrollPicker, R.scrollTravel

local function resolved() return R.assigned[node] end
local function refresh() R:Refresh() WoW.advance(0) end
local function travelMacro() return travel:GetAttribute("type1") == "macro" and travel:GetAttribute("macrotext1") or nil end
local KARUZO = { guid = "Player-1-0000000K", name = "Karuzo", class = "PRIEST" }
local KALEID = { guid = "Player-1-0000000L", name = "Kaleid", class = "HUNTER" }

-- The node: lower left, mirroring Karazhan, a bead the size of Karazhan's.
eq(node.clock, 8, "the scroll's node sits at 8 o'clock")
eq(node.radius, ns.Layout.OUTER_RADIUS, "outside the rim, as Karazhan")
eq(node.size, R.bonusSlots.karazhan.size, "the same bead size as Karazhan")
eq(node.label:GetText(), "Join party member", "its label")
-- The plate fits the label (it ran past the bead's 88 px at 1.25, owner).
check(node.plate:GetWidth() >= node.label:GetStringWidth() + 20, "the plate is as wide as its label")
local kz = R.bonusSlots.karazhan
eq(kz.plate:GetWidth(), math.max(kz.size + 24, kz.label:GetStringWidth() + 20), "a short label keeps the bead's width")
check(node.button:IsShown(), "shown")

-- No scrolls: dimmed, and says so.
WoW.counts[SCROLL] = 0
refresh()
eq(resolved().state, "none", "no scrolls")
eq(node.sub:GetText(), "No scrolls in bags", "caption: no scrolls")
eq(node.visual:GetAlpha(), 0.55, "the node is dimmed")
-- Scrolls, no party.
WoW.counts[SCROLL] = 1
refresh()
eq(node.sub:GetText(), "Join a party to use", "caption: not in a party")
eq(node.visual:GetAlpha(), 1, "not dimmed with scrolls")
-- A party, the player not resting.
WoW.inGroup, WoW.party = true, { KARUZO, KALEID }
WoW.resting = false
refresh()
eq(node.sub:GetText(), "Requires an inn or city", "caption: not resting")
-- Resting: the count.
WoW.resting = true
refresh()
eq(node.sub:GetText(), "1 scroll available", "caption: one scroll")
WoW.counts[SCROLL] = 3
refresh()
eq(node.sub:GetText(), "3 scrolls available", "caption: N scrolls")
eq(resolved().state, "ready", "ready")
check(node.icon:GetTexture() ~= nil, "the item's icon in the bead")

-- Its link: thin, quiet teal, no traveling light.
local link = R.disc.links[node.index]
check(link and link.line:IsShown(), "linked to the wheel")
eq(link.color, ns.Colors.SCROLL, "in teal")
eq(link.active, false, "no comets")

-- Quiet when idle: no catchlight sparkle on it.
eq(node.quiet, true, "the scroll's node has no idle sparkle")
R:UpdateNodes(5)
check(not node.sparkle.group:IsPlaying(), "and none plays")

-- The node casts nothing.
eq(node.button:GetAttribute("type1"), nil, "the node never uses the scroll")
eq(node.button:GetAttribute("type2"), nil, "nor on a right click")

-- Hover: what a click does, and its music (the owner's pick).
R:OnNodeEnter(node)
check(R.info.line1:GetText():find("Click: choose a party member", 1, true), "hover: the click's meaning")
eq(WoW.musicNow, 53237, "hover: the scroll's music")
R:OnNodeLeave(node)
eq(WoW.musicNow, nil, "leaving it hands the zone's music back")

-- Click: the picker opens, one row per other party member.
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
check(picker:IsShown(), "a click opens the picker")
eq(picker.title:GetText(), "Join party member", "its header")
eq(picker.hint:GetText(), "Choose a party member", "its hint")
eq(picker.rows[1].name:GetText(), "Karuzo", "row 1: Karuzo")
eq(picker.rows[1].class:GetText(), "Priest", "with the class")
eq(picker.rows[2].name:GetText(), "Kaleid", "row 2: Kaleid")
check(not picker.rows[3]:IsShown(), "no third row")
eq(picker.note:GetText(), "Both players must be resting at an inn or city.", "the requirement")
eq(picker.uses:GetText(), "Uses 1 scroll", "the cost")
check(link.target == 1, "the link is lit while the picker is up")
-- Nothing chosen: Travel is inert.
check(travel:IsShown(), "Travel's secure button is up with the picker")
eq(travel:GetParent(), R.root, "on the stationary root")
eq(travelMacro(), nil, "no member chosen: Travel does nothing")
eq(picker.travelLook.label:GetText(), "Travel", "and reads just Travel")
eq(picker.live, false, "shown as not live")
for k in pairs(travel._attrs or {}) do
    check(not k:find("^typerelease"), "Travel: never typerelease")
    check(k ~= "type", "Travel: never unnumbered type")
end
check(travel._clicks and travel._clicks[1] == "AnyUp" and travel._clicks[2] == "AnyDown", "Travel: both click edges")

-- Picking a row uses nothing: it arms Travel for that member.
local sounds, chat = #WoW.sounds, #WoW.chat
picker.rows[2]:GetScript("OnClick")(picker.rows[2])
eq(R.scrollSelected, KALEID.guid, "Kaleid is chosen, by GUID")
check(picker.rows[2].check:IsShown() and not picker.rows[1].check:IsShown(), "the chosen row has the check")
eq(travelMacro(), "/target [nocombat] party2\n/use [nocombat,@party2] item:213548", "Travel targets Kaleid and uses the scroll on them")
eq(picker.travelLook.label:GetText(), "Travel to Kaleid", "Travel to Kaleid")
eq(picker.live, true, "live")
eq(#WoW.chat, chat, "picking printed nothing")

-- The party changes: Kaleid moves to party1, the choice follows them.
WoW.party = { KALEID, KARUZO }
WoW.fire("GROUP_ROSTER_UPDATE")
WoW.advance(0)
eq(R.scrollSelected, KALEID.guid, "the choice survives a reorder")
eq(travelMacro(), "/target [nocombat] party1\n/use [nocombat,@party1] item:213548", "and Travel follows their new unit")
check(picker.rows[1].check:IsShown(), "the check moved with them")
-- Kaleid goes offline: Travel goes inert.
KALEID.online = false
WoW.fire("UNIT_CONNECTION", "party1")
WoW.advance(0)
eq(picker.rows[1].class:GetText(), "Offline", "an offline member says so")
eq(travelMacro(), nil, "Travel is inert for an offline member")
KALEID.online = true
WoW.fire("UNIT_CONNECTION", "party1")
WoW.advance(0)
check(travelMacro() ~= nil, "back online: live again")
-- Kaleid leaves the party: the choice is cleared.
WoW.party = { KARUZO }
WoW.fire("GROUP_ROSTER_UPDATE")
WoW.advance(0)
eq(R.scrollSelected, nil, "the choice is cleared when that member leaves")
eq(travelMacro(), nil, "and Travel is inert")
check(not picker.rows[2]:IsShown(), "their row is gone")

-- Not resting: Travel is inert, the picker says why.
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
check(travelMacro() ~= nil, "Karuzo chosen: live")
WoW.resting = false
WoW.fire("PLAYER_UPDATE_RESTING")
WoW.advance(0)
eq(picker.hint:GetText(), "Requires an inn or city", "the picker says the player must rest")
eq(travelMacro(), nil, "Travel is inert while not resting")
WoW.resting = true
WoW.fire("PLAYER_UPDATE_RESTING")
WoW.advance(0)
check(travelMacro() ~= nil, "resting again: live")
-- A cooldown starting is seen on its own event (Codex, #60), and the time
-- left counts down; when it ends Travel is armed again, with no other refresh.
WoW.cooldowns[SCROLL] = { WoW.now, 2 }
WoW.fire("BAG_UPDATE_COOLDOWN")
WoW.advance(0)
check(picker.hint:GetText():find("^Ready in 0:0"), "the cooldown's event shows it: " .. tostring(picker.hint:GetText()))
eq(travelMacro(), nil, "and Travel is inert at once")
WoW.advance(1)
check(picker.hint:GetText():find("^Ready in 0:01"), "the time left counts down: " .. tostring(picker.hint:GetText()))
WoW.cooldowns[SCROLL] = nil
WoW.advance(1.1)
eq(picker.hint:GetText(), "Choose a party member", "the cooldown over: back to the hint")
check(travelMacro() ~= nil, "and Travel armed again")
-- A cooldown on the scroll: inert, with the time left.
WoW.cooldowns[SCROLL] = { WoW.now - 10, 90 }
refresh()
check(picker.hint:GetText():find("^Ready in 1:20"), "the cooldown's time left: " .. tostring(picker.hint:GetText()))
eq(travelMacro(), nil, "Travel is inert on cooldown")
WoW.cooldowns[SCROLL] = nil
refresh()
-- The last scroll used: inert.
WoW.counts[SCROLL] = 0
WoW.fire("BAG_UPDATE_DELAYED")
WoW.advance(0)
eq(picker.hint:GetText(), "No scrolls in bags", "no scrolls left: the picker says so")
eq(travelMacro(), nil, "and Travel is inert")
WoW.counts[SCROLL] = 2
refresh()

-- A Travel click as the client runs it: PreClick and PostClick around the
-- secure action, on the down edge then the up edge (either may run it).
local function clickTravel()
    for _, down in ipairs({ true, false }) do
        travel:GetScript("PreClick")(travel, "LeftButton", down)
        travel:GetScript("PostClick")(travel, "LeftButton", down)
    end
end

-- Travel clicked: the macro ran (the client's). The picker waits a moment
-- for the game's answer.
check(travelMacro() ~= nil, "live before the click")
clickTravel()
check(picker:IsShown(), "Travel: the picker waits for the game's answer")
-- The request alone (UNIT_SPELLCAST_SENT) is no answer: the server may refuse.
WoW.fire("UNIT_SPELLCAST_SENT", "player", "Karuzo", "cast-1", 434752)
check(picker:IsShown(), "the request alone keeps it up")
-- The server refuses (the scroll's own failure): the generic refusal, which
-- names the requirement. Its message can't be told from another action's,
-- even in the same frame, so it is never copied (Codex, #60).
WoW.fire("UNIT_SPELLCAST_FAILED", "player", "cast-1", 434752)
WoW.fire("UI_ERROR_MESSAGE", 50, "You can't use that here.")
eq(picker.hint:GetText(), R.REFUSED, "a server refusal shows the generic refusal")
check(R.REFUSED:find("inn or city", 1, true), "which names the requirement")
local warn = ns.Colors.WARN
eq(picker.hint._textColor and picker.hint._textColor[1], warn[1], "in the warning colour")
WoW.advance(4)
check(picker:IsShown(), "a refusal keeps the picker up past the wait")
-- An unrelated error later is not taken for the scroll's answer.
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
eq(picker.hint:GetText(), "Choose a party member", "a new choice clears the refusal")
WoW.fire("UI_ERROR_MESSAGE", 50, "Not enough mana")
eq(picker.hint:GetText(), "Choose a party member", "an error outside Travel's wait is ignored")
-- An unrelated error inside the wait, in the failure's own frame or not,
-- is never shown: the generic refusal is (Codex, #60).
clickTravel()
WoW.advance(1)
WoW.fire("UI_ERROR_MESSAGE", 51, "Not enough mana")
eq(picker.hint:GetText(), "Choose a party member", "an unrelated error in the wait is ignored")
WoW.fire("UNIT_SPELLCAST_SENT", "player", "Karuzo", "cast-3", 434752)
WoW.fire("UI_ERROR_MESSAGE", 51, "Not enough mana") -- same frame as the failure, before it
WoW.fire("UNIT_SPELLCAST_FAILED", "player", "cast-3", 434752)
WoW.fire("UI_ERROR_MESSAGE", 51, "Not enough mana") -- same frame, after it
eq(picker.hint:GetText(), R.REFUSED, "an error sharing the failure's frame isn't copied: generic")
-- A client-side refusal is raised during the click itself, on the edge
-- that runs the macro: its own wording is shown.
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
WoW.advance(1)
WoW.fire("UI_ERROR_MESSAGE", 51, "Not enough mana") -- just before the click, same frame
clickTravel()
eq(picker.hint:GetText(), "Choose a party member", "an error from just before the click isn't the click's")
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
travel:GetScript("PreClick")(travel, "LeftButton", true)
travel:GetScript("PostClick")(travel, "LeftButton", true)
travel:GetScript("PreClick")(travel, "LeftButton", false)
WoW.fire("UI_ERROR_MESSAGE", 50, "You can't do that yet.") -- the macro, on the up edge
travel:GetScript("PostClick")(travel, "LeftButton", false)
eq(picker.hint:GetText(), "You can't do that yet.", "an error raised by the up edge's macro is the scroll's")
-- The macro on the down edge (ActionButtonUseKeyDown): its refusal is kept
-- for the up edge (Codex, #60).
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
WoW.advance(0.5)
travel:GetScript("PreClick")(travel, "LeftButton", true)
WoW.fire("UI_ERROR_MESSAGE", 50, "Item is not ready yet.")
travel:GetScript("PostClick")(travel, "LeftButton", true)
travel:GetScript("PreClick")(travel, "LeftButton", false)
travel:GetScript("PostClick")(travel, "LeftButton", false)
eq(picker.hint:GetText(), "Item is not ready yet.", "a refusal on the down edge is shown after the up edge")
-- The button held down: the scroll's request and its failure arrive before
-- the release. The attempt began on the down edge, so it is seen (Codex, #60).
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
WoW.advance(0.5)
travel:GetScript("PreClick")(travel, "LeftButton", true)
travel:GetScript("PostClick")(travel, "LeftButton", true)
WoW.fire("UNIT_SPELLCAST_SENT", "player", "Karuzo", "cast-7", 434752)
WoW.advance(0.4)
WoW.fire("UNIT_SPELLCAST_FAILED", "player", "cast-7", 434752)
eq(picker.hint:GetText(), R.REFUSED, "a failure before the release is shown")
travel:GetScript("PreClick")(travel, "LeftButton", false)
travel:GetScript("PostClick")(travel, "LeftButton", false)
eq(picker.hint:GetText(), R.REFUSED, "and the release doesn't restart the wait over it")
WoW.advance(R.TRAVEL_WAIT + 0.1)
check(picker:IsShown(), "the refusal stays up")
-- Held past the wait with the macro on release (ActionButtonUseKeyDown 0):
-- the timeout starts on release, so Travel is still there to be used
-- (Codex, #60).
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
WoW.advance(0.5)
travel:GetScript("PreClick")(travel, "LeftButton", true)
travel:GetScript("PostClick")(travel, "LeftButton", true)
WoW.advance(R.TRAVEL_WAIT + 0.5) -- still held
check(picker:IsShown(), "held past the wait: the picker stays")
check(travelMacro() ~= nil, "and Travel is still armed for the release")
travel:GetScript("PreClick")(travel, "LeftButton", false)
travel:GetScript("PostClick")(travel, "LeftButton", false) -- the macro runs here
check(picker:IsShown(), "released: waiting for the answer from now")
WoW.advance(R.TRAVEL_WAIT - 0.5)
check(picker:IsShown(), "not before the wait after release")
WoW.advance(0.6)
check(not picker:IsShown(), "no answer after release: closed")
node.button:GetScript("PostClick")(node.button, "LeftButton", false) -- reopened for what follows
-- A clean click leaves nothing for the next one.
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
WoW.advance(0.5)
clickTravel()
eq(picker.hint:GetText(), "Choose a party member", "no error on either edge: nothing shown")
WoW.advance(R.TRAVEL_WAIT + 0.1)
check(not picker:IsShown(), "no answer to it: closed after the wait")
node.button:GetScript("PostClick")(node.button, "LeftButton", false) -- reopened for what follows
-- Picking another member mid-wait drops the attempt: a late refusal isn't shown.
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
clickTravel()
WoW.advance(0.2)
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
WoW.fire("UNIT_SPELLCAST_FAILED", "player", "cast-5", 434752)
eq(picker.hint:GetText(), "Choose a party member", "a new choice drops the waiting attempt")
WoW.advance(R.TRAVEL_WAIT + 0.1)
check(picker:IsShown(), "and its timer leaves the picker up")
-- Travel again, and this time the cast goes through: the picker goes.
clickTravel()
WoW.fire("UNIT_SPELLCAST_SENT", "player", "Karuzo", "cast-2", 434752)
WoW.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-2", 434752)
check(not picker:IsShown(), "the scroll's cast going through closes the picker")
check(not travel:IsShown(), "and its secure button")
eq(R.scrollSelected, KARUZO.guid, "the choice is kept for next time")
-- No answer at all (a dialog of the game's own): it goes after the wait.
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
clickTravel()
check(picker:IsShown(), "waiting")
WoW.advance(R.TRAVEL_WAIT + 0.1)
check(not picker:IsShown(), "no answer: the picker closes after the wait")

-- The close button, and a second click on the node, close it too.
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
check(picker:IsShown(), "reopened")
picker.close:GetScript("OnClick")(picker.close)
check(not picker:IsShown(), "the close button closes it")
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
check(not picker:IsShown(), "a second click on the node closes it")

-- Up to a full party, no more rows than that.
WoW.party = {
    KARUZO, KALEID,
    { guid = "Player-1-0000000M", name = "Mira", class = "WARRIOR" },
    { guid = "Player-1-0000000N", name = "Nox", class = "ROGUE" },
}
refresh()
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
eq(#picker.rows, 4, "four rows at most")
check(picker.rows[4]:IsShown(), "a full party fills them")
local fullHeight = picker:GetHeight()
check(fullHeight < 330, "the panel stays compact (" .. fullHeight .. ")")

-- Opening the wheel while a cooldown runs starts its countdown, with no
-- cooldown event (Codex, #60).
R:Close()
WoW.advance(1)
WoW.cooldowns[SCROLL] = { WoW.now, 3 }
H.slash("PORTALROULETTE", "")
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
local first = picker.hint:GetText()
check(first:find("^Ready in"), "opened on a cooldown: " .. tostring(first))
WoW.advance(1)
check(picker.hint:GetText() ~= first and picker.hint:GetText():find("^Ready in"), "it counts down: " .. tostring(picker.hint:GetText()))
WoW.cooldowns[SCROLL] = nil
WoW.advance(1.1)
eq(picker.hint:GetText(), "Choose a party member", "and ends by itself")

-- Moving or scaling the wheel closes the picker first, so Travel's hitbox
-- never parts from its look (Codex, #60).
check(picker:IsShown(), "open before the move")
R:ApplyPosition()
check(not picker:IsShown() and not travel:IsShown(), "a move closes the picker and Travel")
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
R:ApplyScale()
check(not picker:IsShown(), "a rescale closes it too")
node.button:GetScript("PostClick")(node.button, "LeftButton", false)

-- Closing the wheel closes the picker.
R:Close()
WoW.advance(1)
check(not picker:IsShown() and not travel:IsShown(), "closing the wheel closes the picker")

-- Combat: the wheel closes, and with it the picker; nothing secure moves.
H.slash("PORTALROULETTE", "")
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
check(picker:IsShown(), "open before the fight")
WoW.enterCombat()
check(not picker:IsShown(), "combat closes the picker with the wheel")
WoW.leaveCombat()
WoW.advance(1)

-- Lockdown already on when the wheel learns of the fight (another handler
-- ran long): Travel can't be cleared then, but its macro is inert in combat,
-- and it is cleared when combat ends (Codex, #60).
H.slash("PORTALROULETTE", "")
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
check(travelMacro() ~= nil, "armed before the fight")
WoW.combat = true
R:OnCombatStart()
check(not picker:IsShown(), "lockdown: the picker goes")
local armed = travelMacro()
check(armed == nil or armed:find("[nocombat]", 1, true), "lockdown: whatever is left of Travel is inert in combat")
WoW.combat = false
WoW.fire("PLAYER_REGEN_ENABLED")
WoW.advance(1)
eq(travelMacro(), nil, "combat over: Travel is cleared")
check(not travel:IsShown(), "and hidden")

-- Preview changes close the picker; in preview Travel never looks live
-- (Codex, #60).
H.slash("PORTALROULETTE", "")
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
R:SetPreview(true)
check(not picker:IsShown(), "turning preview on closes the picker")
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
eq(picker.live, false, "preview: Travel never looks live")
R:SetPreview(false)
check(not picker:IsShown(), "turning preview off closes it too")
R:Close()
WoW.advance(1)

-- Preview: the picker opens, Travel never uses the scroll.
H.slash("PORTALROULETTE", "preview")
check(R.preview and R.open, "preview open")
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
check(picker:IsShown(), "preview: the picker opens")
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
eq(travelMacro(), nil, "preview: Travel does nothing")
local before = H.messagesMatching("not used in preview")
travel:GetScript("PostClick")(travel, "LeftButton", false)
check(H.messagesMatching("not used in preview") > before, "preview: a click says so")
R:SetPreview(false)
R:Close()
WoW.advance(1)

-- Horde: the node on Thunder Bluff's ray, as Karazhan is on Undercity's.
ns.db.debugFaction = "Horde"
H.slash("PORTALROULETTE", "")
eq(node.clock, 8, "Horde: the scroll's node at 8 o'clock")
check(node.button:IsShown(), "Horde: shown")
R:Close()
WoW.advance(1)
ns.db.debugFaction = "auto"

-- The cast is the wheel's own (its cast handling), never broadcast.
local info = ns.CastTracker:GetInfo(SPELL)
check(info and info.id == "scroll" and info.mode == "utility", "the cast tracker knows Liminal Passage, as a utility")

-- #63: full names, the summon Travel raises, the sleeping bag, long hints.
-- Two members share a first name; the summoner is named in full (measured).
local KASH = { guid = "Player-1-0000000P", name = "Kaleidria", full = "Kaleidria Kashmere", class = "HUNTER" }
local MOON = { guid = "Player-1-0000000Q", name = "Kaleidria", full = "Kaleidria Moonfall", class = "MAGE" }
local S = ns.Scroll
WoW.party = { KASH, MOON }
WoW.counts[SCROLL], WoW.resting = 3, true
H.slash("PORTALROULETTE", "")
local function openPicker()
    if not R.open then H.slash("PORTALROULETTE", "") end
    if not picker:IsShown() then node.button:GetScript("PostClick")(node.button, "LeftButton", false) end
    picker.rows[1]:GetScript("OnClick")(picker.rows[1])
end
openPicker()
eq(resolved().members[1].name, "Kaleidria Kashmere", "members carry their full name (GetUnitName)")
eq(picker.rows[1].name:GetText(), "Kaleidria Kashmere", "the row shows it")
eq(picker.rows[2].name:GetText(), "Kaleidria Moonfall", "so two Kaleidrias can be told apart")
eq(picker.travelLook.label:GetText(), "Travel to Kaleidria Kashmere", "Travel names the full name when it fits")

local function showDialog(which) WoW.shownDialogs[#WoW.shownDialogs + 1] = { which = which } end
local function dialogShown(which)
    for _, d in ipairs(WoW.shownDialogs) do if d.which == which then return true end end
    return false
end
local function settle() WoW.summon, WoW.shownDialogs = nil, {} end
local castN = 100
-- Travel, the scroll's cast, then the game's summon (CONFIRM_SUMMON), and the
-- frame after it (the wheel decides then).
local function trip(opts)
    opts = opts or {}
    openPicker()
    clickTravel()
    castN = castN + 1
    local guid = "cast-" .. castN
    if not opts.noCast then
        WoW.fire("UNIT_SPELLCAST_SENT", "player", "x", guid, SPELL)
        WoW.fire("UNIT_SPELLCAST_START", "player", guid, SPELL)
        WoW.fire(opts.fail and "UNIT_SPELLCAST_FAILED" or "UNIT_SPELLCAST_SUCCEEDED", "player", guid, SPELL)
    end
    if opts.between then opts.between() end
    WoW.summon = { summoner = opts.summoner or "Kaleidria Kashmere" }
    showDialog("CONFIRM_SUMMON")
    WoW.fire("CONFIRM_SUMMON", opts.reason or 0, opts.skipping or false)
    if opts.sameFrame then opts.sameFrame() end
    WoW.advance(0)
end

-- The measured case: accepted once, and Blizzard's popup closed.
local n0 = WoW.summonConfirmed
trip()
eq(WoW.summonConfirmed, n0 + 1, "summon: the Travel's own summon is accepted")
check(not dialogShown("CONFIRM_SUMMON"), "summon: and its popup is closed")
eq(S.auth, nil, "summon: the authorization is used up")
showDialog("CONFIRM_SUMMON")
WoW.fire("CONFIRM_SUMMON", 0, false)
WoW.advance(0)
eq(WoW.summonConfirmed, n0 + 1, "summon: a second CONFIRM_SUMMON isn't accepted")
check(dialogShown("CONFIRM_SUMMON"), "summon: its popup is left to the player")
settle()

-- Every other summon is left to the game's popup.
local function refused(label, opts)
    local before = WoW.summonConfirmed
    trip(opts)
    eq(WoW.summonConfirmed, before, "summon refused: " .. label)
    check(dialogShown("CONFIRM_SUMMON"), "summon refused: " .. label .. " (popup kept)")
    eq(S.auth, nil, "summon refused: " .. label .. " (authorization gone)")
    settle()
end
refused("another summoner", { summoner = "Someone Else" })
refused("the other Kaleidria", { summoner = "Kaleidria Moonfall" })
refused("a first name only", { summoner = "Kaleidria" })
refused("another reason", { reason = 2 })
refused("the starting-area summon", { skipping = true })
refused("no scroll cast for this Travel", { noCast = true })
refused("in combat by the next frame", { sameFrame = function() WoW.affecting = true end })
WoW.affecting = nil
local canTeleport = PlayerCanTeleport
refused("when the game can't teleport", { sameFrame = function() PlayerCanTeleport = function() return false end end })
PlayerCanTeleport = canTeleport
refused("after it expired", { between = function() WoW.advance(S.SUMMON_LIFE + 1) end })
refused("the member left the party", { between = function()
    WoW.party = { MOON }
    WoW.fire("GROUP_ROSTER_UPDATE")
end })
WoW.party = { KASH, MOON }
refresh()
-- A failed cast drops it at once.
openPicker()
clickTravel()
check(S.auth ~= nil, "a Travel click authorizes the summon")
WoW.fire("UNIT_SPELLCAST_SENT", "player", "x", "cast-f", SPELL)
WoW.fire("UNIT_SPELLCAST_FAILED", "player", "cast-f", SPELL)
eq(S.auth, nil, "a failed cast drops it")
-- Combat drops it.
openPicker()
clickTravel()
WoW.enterCombat()
eq(S.auth, nil, "combat drops it")
WoW.leaveCombat()
WoW.advance(1)
-- A new Travel replaces it (the choice it names is the new one's).
openPicker()
clickTravel()
picker.rows[2]:GetScript("OnClick")(picker.rows[2])
clickTravel()
eq(S.auth and S.auth.full, "Kaleidria Moonfall", "a new Travel replaces it")
S:Revoke("test")
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
settle()

-- Held: a mouse press runs the macro on the release only, so a scroll used by
-- hand in the press's frame or the next one isn't Travel's (Codex, #72).
local n1 = WoW.summonConfirmed
for ticks = 0, 1 do
    openPicker()
    travel:GetScript("PreClick")(travel, "LeftButton", true)
    travel:GetScript("PostClick")(travel, "LeftButton", true)
    for _ = 1, ticks do WoW.tick() end
    WoW.fire("UNIT_SPELLCAST_SENT", "player", "x", "cast-h" .. ticks, SPELL)
    WoW.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-h" .. ticks, SPELL)
    WoW.summon = { summoner = "Kaleidria Kashmere" }
    showDialog("CONFIRM_SUMMON")
    WoW.fire("CONFIRM_SUMMON", 0, false)
    WoW.advance(0)
    travel:GetScript("PreClick")(travel, "LeftButton", false)
    travel:GetScript("PostClick")(travel, "LeftButton", false)
    eq(WoW.summonConfirmed, n1, "a request " .. ticks .. " frame(s) after the press isn't Travel's")
    check(dialogShown("CONFIRM_SUMMON"), "its popup is left (" .. ticks .. ")")
    S:Revoke("test")
    settle()
end
-- A press whose release never comes (the picker closed under it): the frame
-- work ends with the authorization's expiry, with no further event.
openPicker()
travel:GetScript("PreClick")(travel, "LeftButton", true)
travel:GetScript("PostClick")(travel, "LeftButton", true)
check(S.auth ~= nil, "a press authorizes")
WoW.advance(S.SUMMON_LIFE + 1)
WoW.tick()
eq(rawget(S, "auth"), nil, "an abandoned press expires in the frame callback")
settle()

-- Only the cast the Travel click requested arms it (Codex, #72).
-- A scroll from the bags already casting when Travel is pressed: its success
-- and its summon are not Travel's.
local n3 = WoW.summonConfirmed
openPicker()
WoW.fire("UNIT_SPELLCAST_SENT", "player", "x", "cast-bag", SPELL)
clickTravel()
WoW.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-bag", SPELL)
WoW.summon = { summoner = "Kaleidria Kashmere" }
showDialog("CONFIRM_SUMMON")
WoW.fire("CONFIRM_SUMMON", 0, false)
WoW.advance(0)
eq(WoW.summonConfirmed, n3, "a cast already in flight when Travel was pressed isn't Travel's")
check(dialogShown("CONFIRM_SUMMON"), "its summon is left to the popup")
settle()
-- A click with no request from it (the game refused it silently), then a bag
-- use moments later: one frame after the release, the authorization goes.
openPicker()
clickTravel()
WoW.tick()
check(S.auth ~= nil, "the frame after the release: still waiting for Travel's request")
WoW.tick()
eq(S.auth, nil, "no request by then: dropped")
WoW.fire("UNIT_SPELLCAST_SENT", "player", "x", "cast-late", SPELL)
WoW.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-late", SPELL)
WoW.summon = { summoner = "Kaleidria Kashmere" }
showDialog("CONFIRM_SUMMON")
WoW.fire("CONFIRM_SUMMON", 0, false)
WoW.advance(0)
eq(WoW.summonConfirmed, n3, "so a later bag use's summon isn't accepted")
settle()
-- Travel held (a mouse press runs the macro on the release): a scroll used by
-- hand between the press and the release isn't Travel's (Codex, #72).
openPicker()
travel:GetScript("PreClick")(travel, "LeftButton", true)
travel:GetScript("PostClick")(travel, "LeftButton", true)
WoW.tick()
WoW.tick()
WoW.fire("UNIT_SPELLCAST_SENT", "player", "x", "cast-hand", SPELL)
check(S.auth and not S.auth.castGUID, "a request frames after the press doesn't bind")
travel:GetScript("PreClick")(travel, "LeftButton", false)
travel:GetScript("PostClick")(travel, "LeftButton", false)
WoW.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-hand", SPELL)
WoW.summon = { summoner = "Kaleidria Kashmere" }
showDialog("CONFIRM_SUMMON")
WoW.fire("CONFIRM_SUMMON", 0, false)
WoW.advance(0)
eq(WoW.summonConfirmed, n3, "the hand-used scroll's summon isn't accepted")
check(dialogShown("CONFIRM_SUMMON"), "and its popup is left")
settle()
-- The same held press, with Travel's own request right after the release: it
-- binds, and its summon is accepted.
openPicker()
travel:GetScript("PreClick")(travel, "LeftButton", true)
travel:GetScript("PostClick")(travel, "LeftButton", true)
WoW.tick()
WoW.tick()
travel:GetScript("PreClick")(travel, "LeftButton", false)
travel:GetScript("PostClick")(travel, "LeftButton", false)
WoW.tick()
WoW.fire("UNIT_SPELLCAST_SENT", "player", "x", "cast-rel", SPELL)
WoW.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-rel", SPELL)
WoW.summon = { summoner = "Kaleidria Kashmere" }
showDialog("CONFIRM_SUMMON")
WoW.fire("CONFIRM_SUMMON", 0, false)
WoW.advance(0)
eq(WoW.summonConfirmed, n3 + 1, "Travel's own request, the frame after the release, is accepted")
settle()
n3 = WoW.summonConfirmed
-- A release while Travel held no action yet (its attributes come on a later
-- frame): a scroll used by hand right after, inside the frame window, can't
-- take the authorization (Codex, #72).
openPicker()
ns.SecureAction.Apply(travel, {})
clickTravel()
eq(S.auth, nil, "a release with no Travel action drops it at once")
WoW.fire("UNIT_SPELLCAST_SENT", "player", "x", "cast-silent", SPELL)
WoW.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-silent", SPELL)
WoW.summon = { summoner = "Kaleidria Kashmere" }
showDialog("CONFIRM_SUMMON")
WoW.fire("CONFIRM_SUMMON", 0, false)
WoW.advance(0)
eq(WoW.summonConfirmed, n3, "the hand-used scroll's summon in the window isn't accepted")
check(dialogShown("CONFIRM_SUMMON"), "and its popup is left")
settle()
refresh()
-- Two scroll requests in the window (Travel's and one by hand, the same
-- frame): ambiguous, so the summon is left to the popup.
openPicker()
clickTravel()
WoW.fire("UNIT_SPELLCAST_SENT", "player", "x", "cast-a", SPELL)
WoW.fire("UNIT_SPELLCAST_SENT", "player", "x", "cast-b", SPELL)
eq(S.auth, nil, "two requests at the release: dropped")
settle()
refresh()
-- Accepted residual (owner, PR #72): an armed release that issued nothing,
-- and one scroll used by hand on the same member in its window, can't be told
-- from Travel's own request. It binds, and the summon accepted is the
-- player's own, to the member they chose.
local nR = WoW.summonConfirmed
trip()
eq(WoW.summonConfirmed, nR + 1, "residual: a single request in the window is taken as Travel's")
settle()
-- Travel armed for another member than the authorized one: not this click's.
openPicker()
ns.SecureAction.Apply(travel, { { type = "macro", macrotext = ns.Scroll:TravelMacro("party2") } })
clickTravel()
eq(S.auth, nil, "Travel armed for another member: dropped")
settle()
refresh()
-- A click-raised refusal drops it at once.
openPicker()
travel:GetScript("PreClick")(travel, "LeftButton", true)
travel:GetScript("PostClick")(travel, "LeftButton", true)
travel:GetScript("PreClick")(travel, "LeftButton", false)
WoW.fire("UI_ERROR_MESSAGE", 50, "You can't do that yet.")
travel:GetScript("PostClick")(travel, "LeftButton", false)
eq(S.auth, nil, "a refusal raised by the click drops it")
settle()

-- The decision on the next frame stays cancellable (Codex, #72).
local n4 = WoW.summonConfirmed
refused("a second summon before the decision, same summoner, other flags", { sameFrame = function()
    WoW.fire("CONFIRM_SUMMON", 0, true)
end })
eq(WoW.summonConfirmed, n4, "neither is accepted")
refused("cancelled before the decision", { sameFrame = function() WoW.fire("CANCEL_SUMMON") end })
refused("combat before the decision", { sameFrame = function() WoW.fire("PLAYER_REGEN_DISABLED") end })
local n5 = WoW.summonConfirmed
trip({ sameFrame = function() S:Authorize(KASH.guid, KASH.full) end })
eq(WoW.summonConfirmed, n5, "a new Travel before the decision cancels it")
check(dialogShown("CONFIRM_SUMMON"), "and leaves the popup")
check(S.auth and not S.auth.cast, "the new Travel's authorization waits for its own cast")
S:Revoke("test")
settle()
WoW.advance(1)

-- The popup is closed only when that's safe from addon code (GlassPearls#171).
local n2 = WoW.summonConfirmed
trip({ sameFrame = function() showDialog("PARTY_INVITE") end })
eq(WoW.summonConfirmed, n2 + 1, "another dialog up: still accepted")
check(dialogShown("CONFIRM_SUMMON"), "but its popup is left (another dialog is shown)")
settle()
WoW.gamepad = true
trip()
eq(WoW.summonConfirmed, n2 + 2, "gamepad UI: still accepted")
check(dialogShown("CONFIRM_SUMMON"), "but its popup is left (the gamepad UI is on)")
WoW.gamepad = nil
settle()

-- Another addon closed it first (GlassPearls#173): nothing to do, no error.
local n6 = WoW.summonConfirmed
trip({ sameFrame = function() StaticPopup_Hide("CONFIRM_SUMMON") end })
eq(WoW.summonConfirmed, n6 + 1, "popup closed by another addon first: still accepted")
check(not dialogShown("CONFIRM_SUMMON"), "and nothing is left")
eq(S:CloseSummonPopup(), nil, "closing again is a quiet no-op")
settle()

-- A Cozy Sleeping Bag's rest: the scroll refuses it (aura 1331671, measured).
openPicker()
WoW.playerAuras[S.BAG_AURA] = true
WoW.fire("UNIT_AURA", "player")
WoW.advance(0)
eq(resolved().state, "notresting", "in a sleeping bag: not resting for the scroll")
eq(node.sub:GetText(), "Sleeping bags don't count", "the node says so")
eq(picker.hint:GetText(), "A sleeping bag doesn't count: rest at an inn or in a city.", "the picker says more")
eq(travelMacro(), nil, "and Travel is inert")
WoW.playerAuras[S.BAG_AURA] = nil
WoW.fire("UNIT_AURA", "player")
WoW.advance(0)
eq(resolved().state, "ready", "up from the bag: ready again")
check(travelMacro() ~= nil, "Travel is armed again")

-- A long refusal wraps (up to three lines) and the panel grows: the owner saw
-- it cut at one line (#63).
local shortH = picker:GetHeight()
R:ShowScrollRefusal(R.REFUSED)
check(picker.hint:GetHeight() > 14, "the refusal wraps: " .. picker.hint:GetHeight())
check(picker.hint:GetHeight() <= 42, "to three lines at most")
-- The fallback font wraps by itself: test_glass has the wrap with LibGlass's.
eq(picker.hint:GetMaxLines(), 3, "the hint's own limit is three lines")
eq(picker:GetHeight(), shortH + picker.hint:GetHeight() - 14, "the panel grows by the extra lines")
-- A name too long for Travel's button: the first name, then "Travel".
WoW.party = { { guid = KASH.guid, name = "Bartholomew", full = "Bartholomew Featherstonehaugh", class = "MAGE" } }
refresh()
openPicker()
eq(picker.travelLook.label:GetText(), "Travel to Bartholomew", "a long full name: Travel names the first name")
WoW.party = { { guid = KASH.guid, name = "Wolfeschlegelsteinhausen", full = "Wolfeschlegelsteinhausen Bergerdorff", class = "MAGE" } }
refresh()
openPicker()
eq(picker.travelLook.label:GetText(), "Travel", "and \"Travel\" alone when even that doesn't fit")
R:Close()
WoW.advance(1)

done("test_scroll")
