-- The wheel: secure attributes, preview isolation, grouped confirm, and
-- combat (closing inside PLAYER_REGEN_DISABLED, which is still unlocked).

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")

WoW.spells[3561] = { name = "Teleport: Stormwind", known = true }
WoW.spells[3562] = { name = "Teleport: Ironforge", known = true }
WoW.spells[3565] = { name = "Teleport: Darnassus" }
WoW.spells[10059] = { name = "Portal: Stormwind", known = true }
WoW.spells[11416] = { name = "Portal: Ironforge" }
WoW.spells[11419] = { name = "Portal: Darnassus" }
WoW.spells[1297659] = { name = "Teleport: Dalaran" }
WoW.spells[28148] = { name = "Portal: Karazhan" }
WoW.hearthstone = nil
WoW.counts[6948] = 1
WoW.items[6948] = "Hearthstone"

local ns = H.loadAddon()
local R = ns.Roulette
H.slash("PORTALROULETTE", "")
check(R.open, "/pr opens the wheel")
check(R.root:IsShown(), "the root is shown")

local function nodeFor(id)
    for _, node in ipairs(R.slots) do
        local r = R.assigned[node]
        if r and r.id == id then return node end
    end
end

local secure = H.framesWithTemplate("SecureActionButtonTemplate")
eq(#secure, 8, "6 node slots (the scroll's too), the hearth orb, the scroll's Travel")
local FAMILIES = { "type", "spell", "item", "toy", "macro", "macrotext" }
local function executable(button)
    for _, f in ipairs(FAMILIES) do
        for _, s in ipairs({ "", "1", "2" }) do
            if f == "type" and button:GetAttribute(f .. s) ~= nil then return true end
        end
    end
    return false
end
for _, b in ipairs(secure) do
    check(b._clicks and b._clicks[1] == "AnyUp" and b._clicks[2] == "AnyDown", "both click edges")
    for k in pairs(b._attrs or {}) do
        check(not k:find("^typerelease"), "never typerelease")
        check(k ~= "type", "never unnumbered type")
    end
end

local sw = nodeFor("stormwind")
eq(sw.button:GetAttribute("type1"), "spell", "left = teleport")
eq(sw.button:GetAttribute("spell1"), 3561, "Teleport: Stormwind by ID")
eq(sw.button:GetAttribute("type2"), "spell", "right = portal")
eq(sw.button:GetAttribute("spell2"), 10059, "Portal: Stormwind by ID")
local ifg = nodeFor("ironforge")
eq(ifg.button:GetAttribute("type2"), nil, "an unlearned portal has no action")
local darn = nodeFor("darnassus")
check(not executable(darn.button), "an unlearned destination does nothing")
eq(R.orb.button:GetAttribute("type1"), "macro", "the hearth orb")
eq(R.orb.button:GetAttribute("macrotext1"), "/use item:6948", "uses the Hearthstone")
check(nodeFor("dalaran") and not executable(nodeFor("dalaran").button), "Dalaran shown but not castable until learned")

-- Layouts (#53). Alliance: the diamond, Dalaran at 9, Karazhan at 4.
local function clockOf(id) local n = nodeFor(id) return n and n.clock end
eq(clockOf("stormwind"), 12, "Alliance: Stormwind at 12")
eq(clockOf("ironforge"), 3, "Alliance: Ironforge at 3")
eq(clockOf("darnassus"), 6, "Alliance: Darnassus at 6")
eq(clockOf("dalaran"), 9, "Alliance: Dalaran at 9")
eq(R.bonusSlots.karazhan.clock, 4, "Alliance: Karazhan's slot at 4")
-- Until it is learned, Dalaran's tooltip says it may not be in the game yet.
R:OnNodeEnter(nodeFor("dalaran"))
check(R.info.line1:GetText():find("Learn at 50", 1, true), "Dalaran: learn at 50")
check(R.info.line2:GetText():find("may not be in the game yet", 1, true), "Dalaran: may not be in the game yet")
R:OnNodeLeave(nodeFor("dalaran"))
R:OnNodeEnter(sw)
check(not (R.info.line2:GetText() or ""):find("may not be", 1, true), "a capital says nothing of the kind")
R:OnNodeLeave(sw)
-- Horde: no Dalaran, a tripod at 12/4/8, Karazhan at 2. The slots move out
-- of combat only.
WoW.spells[3567] = { name = "Teleport: Orgrimmar", known = true }
WoW.spells[3563] = { name = "Teleport: Undercity" }
WoW.spells[3566] = { name = "Teleport: Thunder Bluff" }
ns.db.debugFaction = "Horde"
WoW.combat = true
R:Refresh()
eq(R.slots[1].clock, 12, "in combat the slots stay where they are")
eq(R.slots[2].clock, 3, "in combat: still the diamond")
WoW.combat = false
R:Refresh()
WoW.advance(0)
eq(clockOf("orgrimmar"), 12, "Horde: Orgrimmar at 12")
eq(clockOf("undercity"), 4, "Horde: Undercity at 4")
eq(clockOf("thunder_bluff"), 8, "Horde: Thunder Bluff at 8")
eq(nodeFor("dalaran"), nil, "Horde: no Dalaran")
check(not R.bonusSlots.dalaran.button:IsShown(), "Horde: the Dalaran slot is hidden")
eq(R.bonusSlots.karazhan.clock, 4, "Horde: Karazhan at 4, on Undercity's ray")
eq(R.bonusSlots.karazhan.clock, nodeFor("undercity").clock, "Horde: Karazhan extends Undercity's spoke")
check(R.bonusSlots.karazhan.radius > nodeFor("undercity").radius, "Horde: outside it, past the rim")
eq(nodeFor("karazhan"), R.bonusSlots.karazhan, "Horde: Karazhan still shows")
ns.db.debugFaction = "auto"
R:Refresh()
WoW.advance(0)
eq(clockOf("ironforge"), 3, "back to Alliance: the diamond again")
eq(clockOf("dalaran"), 9, "and Dalaran at 9")

-- Visuals never take the mouse.
for _, node in ipairs(R.slots) do
    check(not node.visual:IsMouseEnabled(), "node visuals are mouse-disabled")
end

-- Preview: normal -> preview -> normal leaves no executable attribute in preview.
R:SetPreview(true)
for _, b in ipairs(secure) do
    check(not executable(b), "preview: no executable attribute on " .. tostring(b:GetName()))
end
check(nodeFor("dalaran") ~= nil, "preview shows Dalaran")
R:SetPreview(false)
eq(nodeFor("stormwind").button:GetAttribute("spell1"), 3561, "attributes come back after preview")

-- Grouped confirm: the node's teleport is withheld; the pill's Yes is a
-- secure button that casts it.
WoW.inGroup = true
R:Refresh()
WoW.advance(0)
sw = nodeFor("stormwind")
eq(sw.button:GetAttribute("type1"), nil, "grouped: teleport withheld")
eq(sw.button:GetAttribute("spell2"), 10059, "grouped: portal still direct")
sw.button:GetScript("PostClick")(sw.button, "LeftButton", false)
check(R.confirm and R.confirm:IsShown(), "our own confirm pill shows")
eq(#WoW.popups, 0, "no Blizzard StaticPopup is used (it would taint the shared dialogs)")
-- (the fallback look here: these tests load no LibGlass)
local body = R.confirm.glass.bg
check(body and body._vertex and body._vertex[4] == 0.9, "the pill's body is near opaque")
local yes = R.confirm.yes
eq(yes._template, "SecureActionButtonTemplate", "Yes is a secure button")
eq(yes:GetParent(), R.root, "on the stationary root, not the animated stage")
check(yes:IsShown(), "Yes shows with the pill")
check(yes._clicks and yes._clicks[1] == "AnyUp" and yes._clicks[2] == "AnyDown", "Yes: both click edges")
eq(yes:GetAttribute("type1"), "spell", "Yes casts a spell")
eq(yes:GetAttribute("spell1"), 3561, "Yes casts Teleport: Stormwind")
eq(yes:GetAttribute("type2"), nil, "Yes: no right-click action")
for k in pairs(yes._attrs or {}) do
    check(not k:find("^typerelease"), "Yes: never typerelease")
    check(k ~= "type", "Yes: never unnumbered type")
end
check(yes:GetFrameLevel() > R.confirm:GetFrameLevel(), "Yes sits above the pill")
check(not R.confirm.yesLook:IsMouseEnabled(), "the Yes look takes no mouse")
eq(sw.button:GetAttribute("type1"), nil, "the node still withholds the teleport")
WoW.click(yes, "LeftButton", true)
check(R.confirm:IsShown(), "the down edge leaves the pill up")
WoW.click(yes, "LeftButton", false)
check(not R.confirm:IsShown() and not yes:IsShown(), "the click closes the pill")
WoW.advance(0)
eq(yes:GetAttribute("type1"), nil, "Yes is emptied once closed")
-- No: closes without casting.
sw.button:GetScript("PostClick")(sw.button, "LeftButton", false)
eq(yes:GetAttribute("spell1"), 3561, "asked again")
WoW.click(R.confirm.no, "LeftButton", false)
check(not R.confirm:IsShown() and not yes:IsShown(), "No closes the pill")
WoW.advance(0)
eq(yes:GetAttribute("type1"), nil, "No empties Yes")
-- Preview cancels a pending question; leaving it does not bring it back (Codex, #38).
sw.button:GetScript("PostClick")(sw.button, "LeftButton", false)
check(yes:IsShown(), "asked before preview")
R:SetPreview(true)
eq(yes:GetAttribute("type1"), nil, "preview: Yes casts nothing")
check(not R.confirm:IsShown() and not yes:IsShown(), "preview closes the question")
R:ShowConfirm(R.assigned[sw])
check(not yes:IsShown(), "no question is asked in preview")
R:SetPreview(false)
check(not yes:IsShown(), "after preview: Yes stays hidden")
eq(yes:GetAttribute("type1"), nil, "after preview: Yes stays empty")
eq(R.confirmTarget, nil, "after preview: no destination kept")
-- A bead clicked during the close fade asks nothing, and the next opening
-- starts with no question (Codex, #38).
R:Close()
check(not R.open and R.closeAnim:IsPlaying(), "closing, the fade running")
sw.button:GetScript("PostClick")(sw.button, "LeftButton", false)
check(not yes:IsShown(), "no question while closing")
eq(R.confirmTarget, nil, "no destination taken while closing")
R:FinishClose()
H.slash("PORTALROULETTE", "")
WoW.advance(0)
check(R.open, "reopened")
check(not R.confirm:IsShown() and not yes:IsShown(), "the reopened wheel shows no question")
eq(yes:GetAttribute("type1"), nil, "and Yes casts nothing")
eq(sw.button:GetAttribute("type1"), nil, "the bead still asks first")
WoW.inGroup = false
R:Refresh()
WoW.advance(0)

-- Swap clicks (#49): the portal on the left, the teleport on the right, and
-- everything that names a click follows.
eq(ns.db.swapClicks, false, "swapping the clicks is off by default")
eq(R.strip.hint:GetText(), "Left-click: Teleport  ·  Right-click: Portal", "default hint")
ns.db.swapClicks = true
R:Refresh()
WoW.advance(0)
sw = nodeFor("stormwind")
eq(sw.button:GetAttribute("spell1"), 10059, "swapped: left = Portal: Stormwind")
eq(sw.button:GetAttribute("spell2"), 3561, "swapped: right = Teleport: Stormwind")
eq(nodeFor("ironforge").button:GetAttribute("type1"), nil, "swapped: an unlearned portal has no left action")
eq(nodeFor("ironforge").button:GetAttribute("spell2"), 3562, "swapped: Ironforge's teleport on the right")
eq(R.strip.hint:GetText(), "Left-click: Portal  ·  Right-click: Teleport", "swapped hint")
R:OnNodeEnter(sw)
check(R.info.line1:GetText():find("Right%-click"), "swapped: the teleport line says right-click")
check(R.info.line2:GetText():find("Left%-click"), "swapped: the portal line says left-click")
-- The pill fits its longer line (the rune count once overflowed 250 px).
local longest = math.max(R.info.line1:GetStringWidth(), R.info.line2:GetStringWidth())
check(R.info:GetWidth() >= math.min(440, longest + 24), "the info pill is as wide as its longer line")
check(R.info:GetWidth() >= 250 and R.info:GetWidth() <= 440, "within 250 and 440 px")
R:OnNodeLeave(sw)
-- The pill is shared: the hearth orb's hover sizes it for its own text, not
-- the width a long portal line left (Codex, #55).
R:OnOrbEnter(R.orb)
local orbWidth = R.info:GetWidth()
R:OnOrbLeave()
R.info.line2:SetText(string.rep("W", 60)) -- a wide pill left from another hover
R.info:SetWidth(440)
R:OnOrbEnter(R.orb)
eq(R.info:GetWidth(), orbWidth, "the orb's pill is as wide as its own text, whatever came before")
R:OnOrbLeave()
-- On screen: an outer node near the right edge (a large wheel scale) gets
-- its pill on the left instead; with room, it stays on its side.
check(R.info:IsClampedToScreen(), "the info pill is clamped to the screen")
local kz = nodeFor("karazhan")
UIParent._left, UIParent._right = 0, 1600
kz.button._left, kz.button._right = 1300, 1364
R:OnNodeEnter(kz)
eq(R.info.side, "LEFT", "no room on the right: the pill goes to the left")
local point, rel, relPoint = R.info:GetPoint(1)
check(point == "RIGHT" and rel == kz.button and relPoint == "LEFT", "anchored to the node's left")
R:OnNodeLeave(kz)
kz.button._left, kz.button._right = 900, 964
R:OnNodeEnter(kz)
eq(R.info.side, "RIGHT", "room on the right: its own side")
R:OnNodeLeave(kz)
UIParent._left, UIParent._right, kz.button._left, kz.button._right = nil, nil, nil, nil
eq(ns.Node.ModeOf("LeftButton"), ns.Mode.PORTAL, "swapped: the left button is the portal")
eq(ns.Node.ModeOf("RightButton"), ns.Mode.TELEPORT, "swapped: the right button is the teleport")
eq(ns.Node.ModeOf("MiddleButton"), nil, "another button casts nothing")
-- Preview: a swapped left click on Dalaran (no portal) names Dalaran, not
-- its teleport (Codex, #50).
R:SetPreview(true)
local dalNode = nodeFor("dalaran")
local dalName = R.assigned[dalNode].name
local before = H.messagesMatching("Teleport: Dalaran is not cast")
dalNode.button:GetScript("PostClick")(dalNode.button, "LeftButton", false)
eq(H.messagesMatching("Teleport: Dalaran is not cast"), before, "swapped preview: the left click doesn't name the teleport")
check(H.messagesMatching("Preview: " .. dalName:gsub("%p", "%%%0") .. " is not cast") > 0, "swapped preview: it names the destination")
dalNode.button:GetScript("PostClick")(dalNode.button, "RightButton", false)
check(H.messagesMatching("Teleport: Dalaran is not cast") > before, "swapped preview: the right click names the teleport")
R:SetPreview(false)
WoW.advance(0)
-- Karazhan and Dalaran, from Node.Actions directly.
local kara = { id = "karazhan", state = "ready" }
local a = ns.Node.Actions(kara, { swapped = true })
eq(a[1] and a[1].macrotext, "/use 16", "swapped: Atiesh's portal on the left")
eq(a[2], nil, "swapped: nothing on the right for Karazhan")
a = ns.Node.Actions(kara, { swapped = false })
eq(a[2] and a[2].macrotext, "/use 16", "default: Atiesh's portal on the right")
local dal = { id = "dalaran", teleportKnown = true, teleportID = 1297659 }
a = ns.Node.Actions(dal, { swapped = true })
eq(a[2] and a[2].spell, 1297659, "swapped: Dalaran teleports on the right")
eq(a[1], nil, "swapped: Dalaran has no left action")
-- Grouped: the right click (the teleport) asks; the left (the portal) casts.
WoW.inGroup = true
R:Refresh()
WoW.advance(0)
eq(sw.button:GetAttribute("type2"), nil, "swapped, grouped: the teleport is withheld on the right")
eq(sw.button:GetAttribute("spell1"), 10059, "swapped, grouped: the portal still direct on the left")
sw.button:GetScript("PostClick")(sw.button, "LeftButton", false)
check(not R.confirm:IsShown(), "swapped, grouped: the left click asks nothing")
sw.button:GetScript("PostClick")(sw.button, "RightButton", false)
check(R.confirm:IsShown(), "swapped, grouped: the right click asks first")
eq(R.confirm.yes:GetAttribute("spell1"), 3561, "and Yes casts the teleport")
WoW.click(R.confirm.no, "LeftButton", false)
WoW.inGroup = false
ns.db.swapClicks = false
R:Refresh()
WoW.advance(0)
eq(nodeFor("stormwind").button:GetAttribute("spell1"), 3561, "unswapped: left = teleport again")
eq(R.strip.hint:GetText(), "Left-click: Teleport  ·  Right-click: Portal", "unswapped hint")

-- Combat while open: the wheel closes inside PLAYER_REGEN_DISABLED, which
-- runs before lockdown, so nothing protected is blocked.
WoW.blocked = {}
WoW.enterCombat()
check(not R.open, "combat closes the wheel")
check(not R.root:IsShown(), "the root is hidden before lockdown")
eq(#WoW.blocked, 0, "no protected call was blocked: " .. table.concat(WoW.blocked, ", "))
-- Opening in combat is refused.
H.slash("PORTALROULETTE", "")
check(not R.open, "cannot open in combat")
-- A rebuild requested in combat waits for combat end.
WoW.spells[3565].known = true
R:Refresh()
WoW.advance(0)
eq(nodeFor("darnassus").button:GetAttribute("spell1"), nil, "no attribute write in combat")
WoW.leaveCombat()
eq(nodeFor("darnassus").button:GetAttribute("spell1"), 3565, "applied at combat end, from the current state")
eq(#WoW.blocked, 0, "still nothing blocked: " .. table.concat(WoW.blocked, ", "))

-- Escape: hiding the UISpecialFrames proxy closes the wheel; no keyboard
-- handler is involved.
H.slash("PORTALROULETTE", "")
check(R.open, "open before Escape")
WoW.now = WoW.now + 1
R.escape:Hide()
WoW.advance(0) -- the close is decided a frame later
check(not R.open, "Escape (CloseSpecialWindows) closes the wheel")
local found = false
for _, name in ipairs(UISpecialFrames) do if name == "PortalRouletteEscape" then found = true end end
check(found, "the proxy is registered in UISpecialFrames")
R:FinishClose()

-- Close and reopen in the same frame (a macro toggling twice): the deferred
-- Escape decision from the first opening must not close the second.
if not R.open then H.slash("PORTALROULETTE", "") end
R:Close()
R:FinishClose()
H.slash("PORTALROULETTE", "")
WoW.advance(0)
check(R.open, "a reopen in the same frame stays open")
R:Close()
R:FinishClose()

-- Close path.
H.slash("PORTALROULETTE", "")
check(R.open, "reopens after combat")
R:Close()
R:FinishClose()
check(not R.root:IsShown(), "closed")

-- Casting from the wheel (#17). By default it stays open while the cast runs
-- and closes when a teleport or portal succeeds.
local function openWheel()
    if R.open then R:Close() end
    R:FinishClose()
    H.slash("PORTALROULETTE", "")
    check(R.open, "open before the cast")
end
-- The client's order: SENT (the request), then START (the cast bar) unless
-- the request fails first, then SUCCEEDED, FAILED or INTERRUPTED.
local guid = 0
local function send(spellID)
    guid = guid + 1
    WoW.fire("UNIT_SPELLCAST_SENT", "player", "", "cast-" .. guid, spellID)
end
local function start(spellID)
    WoW.fire("UNIT_SPELLCAST_START", "player", "cast-" .. guid, spellID)
end
local function finish(event, spellID)
    WoW.fire(event, "player", "cast-" .. guid, spellID)
end
eq(ns.db.closeOnCastStart, false, "closing at cast start is off by default")
openWheel()
send(10059)
start(10059)
check(R.open, "off: the wheel stays open while the portal casts")
finish("UNIT_SPELLCAST_SUCCEEDED", 10059)
check(not R.open, "off: it closes when the portal succeeds")
openWheel()
send(3561)
start(3561)
finish("UNIT_SPELLCAST_FAILED", 3561)
check(R.open, "off: a failed teleport leaves it open")

ns.db.closeOnCastStart = true
openWheel()
send(3561)
check(R.open, "on: the request alone does not close it")
start(3561)
check(not R.open, "on: a teleport closes it when its cast bar starts")
finish("UNIT_SPELLCAST_INTERRUPTED", 3561)
check(not R.open, "on: an interrupted cast leaves it closed")
openWheel()
send(10059)
finish("UNIT_SPELLCAST_FAILED", 10059)
check(R.open, "on: a request that fails before casting leaves it open")
send(10059)
start(10059)
check(not R.open, "on: a portal closes it when its cast bar starts")
openWheel()
send(ns.Constants.SPELL_HEARTHSTONE)
start(ns.Constants.SPELL_HEARTHSTONE)
check(R.open, "on: the hearth never closes it")
finish("UNIT_SPELLCAST_SUCCEEDED", ns.Constants.SPELL_HEARTHSTONE)
send(99999)
start(99999)
check(R.open, "on: an unrelated spell does not close it")
ns.db.closeOnCastStart = false
R:Close()
R:FinishClose()

-- Moving the wheel (#67, #68): locked by default; unlocked, dragging the
-- title moves the root (movable, with the secure buttons), never the stage
-- (not movable: the client raised "Frame is not movable", #68).
local header = R.header
local function drag(script) header:GetScript(script)(header, "LeftButton") end
local function dropAt(x, y)
    R.root:ClearAllPoints()
    R.root:SetPoint("CENTER", UIParent, "CENTER", x, y)
end
H.slash("PORTALROULETTE", "")
check(R.open, "move: the wheel is open")
eq(ns.db.lockWheel, true, "move: locked by default")
check(header.lock and header.lock:IsShown(), "move: the header has the lock button")
local _, lockRel = header.lock:GetPoint(1)
eq(lockRel, header, "move: the lock sits right of the title")
eq(header.lock.icon:GetTexture(), ns.Media.LOCK, "move: a closed padlock")
drag("OnDragStart")
check(not R.root._moving and not R.stage._moving, "move: locked, a drag moves nothing")
drag("OnDragStop")
-- Unlock with the button: the padlock opens, the options follow.
header.lock:GetScript("OnClick")(header.lock)
eq(ns.db.lockWheel, false, "move: the button unlocks")
eq(header.lock.icon:GetTexture(), ns.Media.UNLOCK, "move: an open padlock")
drag("OnDragStart")
check(R.root._moving, "move: unlocked, the drag moves the root")
check(not R.stage._moving, "move: never the stage")
dropAt(120.4, -33.6)
drag("OnDragStop")
check(not R.root._moving, "move: the drop ends it")
eq(ns.db.roulette.x, 120, "move: the drop is saved (x)")
eq(ns.db.roulette.y, -34, "move: the drop is saved (y)")
-- A drag cut by combat ends at combat entry, before lockdown, and is saved.
WoW.blocked = {}
drag("OnDragStart")
dropAt(-50, 10)
WoW.enterCombat()
check(not R.root._moving, "move: combat entry ends the drag")
eq(ns.db.roulette.x, -50, "move: and keeps where it was")
eq(#WoW.blocked, 0, "move: nothing protected was blocked: " .. table.concat(WoW.blocked, ", "))
drag("OnDragStart")
check(not R.root._moving, "move: no drag starts in combat")
WoW.leaveCombat()
-- Closing ends a drag too; a reset wins over one in progress.
H.slash("PORTALROULETTE", "")
drag("OnDragStart")
dropAt(30, 40)
R:Close()
check(not R.root._moving, "move: closing ends the drag")
eq(ns.db.roulette.x, 30, "move: and saves where it was")
-- The header stays live during the close fade: no new drag then (Codex, #69).
check(R.root:IsShown(), "move: the close fade is still running")
drag("OnDragStart")
check(not R.root._moving, "move: no drag starts during the close fade")
R:FinishClose()
-- Esc / Alt+Z through LibShowcase (OnForcedExit) ends and saves it too.
H.slash("PORTALROULETTE", "")
drag("OnDragStart")
dropAt(-80, 25)
R:OnForcedExit("escape")
check(not R.root._moving, "move: a forced exit ends the drag")
eq(ns.db.roulette.x, -80, "move: and saves where it was (x)")
eq(ns.db.roulette.y, 25, "move: and (y)")
check(not R.root:IsShown(), "move: the wheel is hidden")
H.slash("PORTALROULETTE", "")
drag("OnDragStart")
ns.DB:ResetPositions()
R:ApplyPosition()
check(not R.root._moving, "move: a reset ends the drag")
eq(select(4, R.root:GetPoint(1)), ns.Constants.DEFAULTS.roulette.x or 0, "move: and the reset position holds")
-- Lock again with the button: a drag in progress ends, and nothing moves.
drag("OnDragStart")
header.lock:GetScript("OnClick")(header.lock)
eq(ns.db.lockWheel, true, "move: the button locks")
check(not R.root._moving, "move: locking ends the drag")
drag("OnDragStart")
check(not R.root._moving, "move: locked again, nothing moves")
-- The options' toggle follows the same path.
ns.db.lockWheel = false
R:SetLocked(false)
eq(header.lock.icon:GetTexture(), ns.Media.UNLOCK, "move: SetLocked(false) opens the padlock")
R:SetLocked(true)
R:Close()
R:FinishClose()

-- The options: "Lock the wheel", with "Reset position" on its row only while
-- unlocked; it puts the wheel alone back in the middle (#67).
PortalRouletteOptions:Show()
local lockBox
for _, f in ipairs(WoW.frames) do
    if f._type == "CheckButton" and f.label and f.label:GetText() == "Lock the wheel" then lockBox = f end
end
local resetWheel = ns.Options.resetWheel
check(lockBox and lockBox:GetChecked(), "options: \"Lock the wheel\", ticked by default")
check(resetWheel and not resetWheel:IsShown(), "options: no Reset position while locked")
check(lockBox and lockBox.label:GetStringWidth() + 28 + 12 + resetWheel:GetWidth() <= 300,
    "options: the lock and its reset fit the left column")
lockBox:SetChecked(false)
lockBox:GetScript("OnClick")(lockBox)
eq(ns.db.lockWheel, false, "options: unticking unlocks")
eq(header.lock.icon:GetTexture(), ns.Media.UNLOCK, "options: the header's padlock follows")
check(resetWheel:IsShown(), "options: Reset position shows while unlocked")
ns.db.launcher.x, ns.db.roulette.x, ns.db.roulette.y = 77, 150, -60
R:ApplyPosition()
resetWheel:GetScript("OnClick")(resetWheel)
eq(ns.db.roulette.x, ns.Constants.DEFAULTS.roulette.x, "options: Reset position puts the wheel back (x)")
eq(ns.db.roulette.y, ns.Constants.DEFAULTS.roulette.y, "options: and (y)")
eq(select(4, R.root:GetPoint(1)), ns.Constants.DEFAULTS.roulette.x, "options: the root is there now")
eq(ns.db.launcher.x, 77, "options: the launcher keeps its place")
header.lock:GetScript("OnClick")(header.lock)
eq(ns.db.lockWheel, true, "options: the padlock locks again")
check(lockBox:GetChecked() and not resetWheel:IsShown(), "options: the box ticks and the reset hides")
PortalRouletteOptions:Hide()

done("test_wheel")
