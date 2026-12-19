-- ============================================================
-- Roulette: the wheel controller.
--
-- Combat rules (measured on 70205):
--   * The root parents secure buttons, so it is protected: Show/Hide/move/
--     scale only out of combat.
--   * InCombatLockdown() is still false inside PLAYER_REGEN_DISABLED
--     handlers, so the wheel closes synchronously there: no invisible
--     targets are left during combat.
--   * Secure attributes are written by one coalesced sync (SecureAction)
--     that reads the current state when it runs.
-- ============================================================

local _, ns = ...

local API = ns.API
local SA = ns.SecureAction
local Anim = ns.Anim
local Layout = ns.Layout
local Node = ns.Node
local Disc = ns.Disc
local HearthOrb = ns.HearthOrb
local Panels = ns.Panels

local Roulette = {
    slots = {},
    open = false,
    preview = false,
}
ns.Roulette = Roulette

-- Each faction's layout. Alliance: the diamond of the approved mockup
-- (docs/mockups/forever-layout.png): capitals at 12, 3 and 6 inside the
-- disc, Dalaran at 9, Karazhan a satellite outside the disc at about
-- 4 o'clock, linked to the rim. Horde has no Dalaran (Alliance only, #53):
-- a tripod at 12, 4 and 8. Karazhan stays at 4 o'clock outside the rim, on
-- Undercity's ray: its link reads as that spoke's extension (owner).
-- Capitals take the clocks in Destinations.LIST order.
local LAYOUTS = {
    [ns.Constants.FACTION_ALLIANCE] = {
        capitals = { 12, 3, 6 },
        bonus = {
            dalaran = { clock = 9, radius = "NODE_RADIUS" },
            karazhan = { clock = 4, radius = "OUTER_RADIUS", outer = true },
            scroll = { clock = 8, radius = "OUTER_RADIUS", outer = true },
        },
    },
    [ns.Constants.FACTION_HORDE] = {
        capitals = { 12, 4, 8 },
        bonus = {
            karazhan = { clock = 4, radius = "OUTER_RADIUS", outer = true },
            scroll = { clock = 8, radius = "OUTER_RADIUS", outer = true },
        },
    },
}
-- The Scroll of Liminal Passage's node (#59) mirrors Karazhan at the lower
-- left, at 8 o'clock outside the rim: on Thunder Bluff's ray for the Horde.
local CAPITALS = 3
local BONUS_IDS = { "dalaran", "karazhan", "scroll" }
Roulette.LAYOUTS = LAYOUTS

local function printf(msg)
    if ns.Print then ns.Print(msg) end
end

------------------------------------------------------------
-- Construction (lazy, out of combat)
------------------------------------------------------------

function Roulette:Create()
    if self.root then
        return self.root
    end
    local root = CreateFrame("Frame", "PortalRouletteFrame", UIParent)
    root:SetSize(Layout.ROOT_W, Layout.ROOT_H)
    root:SetFrameStrata("HIGH")
    root:SetClampedToScreen(true)
    root:SetMovable(true)
    root:EnableMouse(false)
    root:Hide()
    self.root = root

    -- Full-screen dimmer behind the wheel (lifted along with the root).
    local dimmer = CreateFrame("Frame", nil, root)
    dimmer:SetFrameStrata("BACKGROUND")
    dimmer:SetAllPoints(WorldFrame)
    dimmer:EnableMouse(false)
    local shade = dimmer:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetTexture(ns.Media.WHITE)
    shade:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0.55))
    self.dimmer = dimmer

    -- Everything visual hangs off `stage`, which the open/close animation
    -- scales and fades. Secure buttons are children of the root, not of
    -- the stage, so they never move.
    local stage = CreateFrame("Frame", nil, root)
    stage:SetAllPoints()
    stage:EnableMouse(false)
    self.stage = stage

    self.disc = Disc.Create(stage)
    self.header = Panels.CreateHeader(stage)
    self.strip = Panels.CreateReagentStrip(stage)
    self.info = Panels.CreateInfoPill(stage)
    self.orb = HearthOrb.Create(root)

    local previewChip = CreateFrame("Frame", nil, stage)
    previewChip:SetSize(90, 20)
    previewChip:SetPoint("BOTTOM", self.header, "TOP", 0, 2)
    local chipGlass = ns.Skin:Pill(previewChip)
    local chipText = ns.Skin:Font(chipGlass.top or previewChip, 11, "CENTER")
    chipText:SetPoint("CENTER")
    chipText:SetText("PREVIEW")
    previewChip:Hide()
    self.previewChip = previewChip

    -- Node slots, created once: 3 capitals + 3 bonus (Dalaran, Karazhan, the
    -- scroll). Where they sit is the
    -- faction's layout (ApplyLayout).
    for i = 1, CAPITALS do
        self.slots[i] = Node.Create(root, i, Layout.NODE)
    end
    self.bonusSlots = {}
    for _, id in ipairs(BONUS_IDS) do
        local node = Node.Create(root, #self.slots + 1, Layout.BONUS)
        self.slots[#self.slots + 1] = node
        self.bonusSlots[id] = node
    end
    self:ApplyLayout(ns.Destinations:GetPlayerFaction())

    -- The scroll's party picker (#59), on the stationary root, and its secure
    -- Travel button laid over the picker's Travel look (as the confirmation's
    -- Yes): only that button uses the scroll.
    self.scrollPicker = Panels.CreateScrollPicker(root,
        function(guid) Roulette:PickMember(guid) end,
        function() Roulette:HideScrollPicker() end,
        -- Its Find view (#64): hosts on the shared network.
        {
            onView = function(view) Roulette:SetPickerView(view) end,
            onPickHost = function(name) Roulette:PickHost(name) end,
            onAction = function() Roulette:OnHostAction() end,
            findState = function(query) return Roulette:FindState(query) end,
        })
    self.scrollPicker.onScroll = function() Roulette:UpdatePicker() end
    local travel = SA.Create(root, "PortalRouletteScrollTravel")
    travel:SetFrameLevel(self.scrollPicker:GetFrameLevel() + 20)
    -- PreClick and PostClick run around the secure action on BOTH edges
    -- (AnyDown, AnyUp): the macro runs on one of them (the down edge with
    -- ActionButtonUseKeyDown). Errors raised between an edge's PreClick and
    -- PostClick were raised by the click itself, on whichever edge ran it;
    -- one caught on the down edge is kept for the up edge (Codex, #60).
    -- The attempt that waits for the game's answer begins on the first edge
    -- of the click, before the macro can run (it may run on mouse-down, and
    -- its failure arrive before the release, Codex, #60).
    travel:SetScript("PreClick", function(_, mouseButton, down)
        if mouseButton ~= "LeftButton" then return end
        if down then Roulette.clickError, Roulette.clickBegun = nil, nil end
        Roulette.errorsAtClick = Roulette.uiErrors or 0
        if not Roulette.clickBegun then
            Roulette.clickBegun = true
            Roulette:BeginTravelAttempt()
        end
    end)
    travel:SetScript("PostClick", function(_, mouseButton, down)
        if mouseButton ~= "LeftButton" then return end
        local last = Roulette.lastUIError
        if last and Roulette.errorsAtClick and (Roulette.uiErrors or 0) > Roulette.errorsAtClick then
            Roulette.clickError = last.message
        end
        Roulette.errorsAtClick = nil
        if down then return end
        -- A mouse press runs the secure action on the release: its request
        -- comes now or next frame, if Travel held the member's macro then
        -- (#63, Codex #72).
        ns.Scroll:OnTravelReleased(ns.Scroll:TravelArmedFor(Roulette.scrollTravel))
        Roulette.clickBegun = nil
        Roulette:OnTravelClick()
    end)
    travel:Hide()
    self.scrollTravel = travel

    self.openAnim = Anim.Appear(stage, 0.35, 0.7)
    self.closeAnim = Anim.Disappear(stage, 0.18, 0.9)
    self.closeAnim:SetScript("OnFinished", function()
        Roulette:FinishClose()
    end)

    self:ApplyPosition()
    self:ApplyScale()
    SA.RegisterSync(function() Roulette:SyncSecure() end)

    -- Escape: a plain proxy frame in UISpecialFrames. CloseSpecialWindows
    -- hides it and its OnHide closes the wheel. Not a keyboard handler: an
    -- insecure OnKeyDown that touches SetPropagateKeyboardInput taints the
    -- Escape binding (measured on 70205: ToggleGameMenu then trips
    -- ADDON_ACTION_FORBIDDEN on SpellStopCasting). No parent, so hiding the
    -- game UI does not hide it.
    local escape = CreateFrame("Frame", "PortalRouletteEscape")
    escape:Hide()
    escape:SetScript("OnHide", function()
        if Roulette.syncingEscape then return end -- our own SyncEscape
        if not Roulette.open then return end -- hidden by our own Close
        Roulette:Trace("escape proxy hidden")
        -- Decide a frame later. Measured on 70205: a ready check hides
        -- special windows from client code, in the same frame as its event.
        -- A prompt in that frame means it was not an Escape press: re-arm.
        local hiddenAt, generation = GetTime(), Roulette.openGeneration
        C_Timer.After(0, function()
            -- Only for the opening that was hidden: never a later reopen.
            if not Roulette.open or Roulette.openGeneration ~= generation then return end
            if Roulette.promptAt and Roulette.promptAt >= hiddenAt then
                Roulette:Trace("special windows hidden by a prompt: kept open")
                Roulette:SyncEscape()
                return
            end
            Roulette:Close()
        end)
    end)
    if UISpecialFrames then
        table.insert(UISpecialFrames, "PortalRouletteEscape")
    end
    self.escape = escape
    return root
end

-- The Escape proxy is armed only while the game UI is visible. With the UI
-- hidden, Escape goes through LibShowcase (the engine's SetUIVisibility(true)
-- -> onForcedExit), and the proxy must stay out of the way: measured on
-- 70205, a ready check hides special windows from client code, which closed
-- the wheel through the proxy before the library could reveal the UI.
function Roulette:SyncEscape()
    if not self.escape then return end
    local want = self.open and not ns.Presentation:IsGameUIHidden()
    if want ~= self.escape:IsShown() then
        self.syncingEscape = true
        self.escape:SetShown(want)
        self.syncingEscape = false
    end
end

-- The game UI came back while the wheel stays open (a dialog, chat): arm the
-- proxy a frame later, after whatever hid special windows has run.
function Roulette:OnGameUIShown()
    C_Timer.After(0, function() Roulette:SyncEscape() end)
end

------------------------------------------------------------
-- State
------------------------------------------------------------

function Roulette:IsGrouped()
    return IsInGroup() and true or false
end

-- Places the slots for `faction`'s layout. The node buttons are secure:
-- out of combat only, so a change in combat waits for the next Resolve
-- after it. A bonus slot the layout has no place for stays empty.
function Roulette:ApplyLayout(faction)
    local layout = LAYOUTS[faction] or LAYOUTS[ns.Constants.FACTION_ALLIANCE]
    if self.layout == layout or InCombatLockdown() then
        return
    end
    for i, clock in ipairs(layout.capitals) do
        Node.Place(self.slots[i], self.root, clock, Layout.NODE_RADIUS)
    end
    for id, node in pairs(self.bonusSlots) do
        local slot = layout.bonus[id]
        node.placed = slot ~= nil
        if slot then
            node.outer = slot.outer
            Node.Place(node, self.root, slot.clock, Layout[slot.radius])
        end
    end
    self.layout = layout
end

-- Assign resolved destinations to slots.
function Roulette:Resolve()
    self:ApplyLayout(ns.Destinations:GetPlayerFaction())
    local list = ns.Destinations:Resolve(self.preview)
    -- Capitals in Destinations.LIST order: the layout's clocks in turn.
    local capitals, bonus = {}, {}
    for _, r in ipairs(list) do
        if r.kind == "capital" then
            capitals[#capitals + 1] = r
        else
            bonus[r.id] = r
        end
    end
    self.assigned = {}
    for i = 1, CAPITALS do
        self.assigned[self.slots[i]] = capitals[i]
    end
    for id, node in pairs(self.bonusSlots) do
        self.assigned[node] = node.placed and bonus[id] or nil
    end
    -- The scroll's node: what the API can tell (Data/Scroll.lua). The chosen
    -- member is kept by GUID, and dropped when they leave the party.
    self.scroll = ns.Scroll:Resolve(self.preview)
    local scrollNode = self.bonusSlots.scroll
    self.assigned[scrollNode] = scrollNode.placed and self.scroll or nil
    if self.scrollSelected and not ns.Scroll:UnitOf(self.scrollSelected, self.scroll.members) then
        self.scrollSelected = nil
    end

    local spellIDs = {}
    for _, r in ipairs(list) do
        spellIDs[#spellIDs + 1] = r.teleportID
        spellIDs[#spellIDs + 1] = r.portalID
    end
    self.reagentState = ns.Reagents:State(spellIDs)
    self.hearthSource = ns.Hearth:Current()
end

-- Grouped, with the option on: the teleport click asks first, and the pill's Yes
-- casts the teleport.
function Roulette:NeedsConfirm()
    if not (ns.db and ns.db.confirmGroupedTeleport) then
        return false
    end
    return self:IsGrouped()
end

-- The coalesced secure rebuild (registered with SecureAction).
function Roulette:SyncSecure()
    if not self.root then
        return
    end
    local opts = { preview = self.preview, confirmTeleport = self:NeedsConfirm(), swapped = Node.Swapped() }
    local preview = opts.preview
    for _, node in ipairs(self.slots) do
        local resolved = self.assigned and self.assigned[node]
        SA.Apply(node.button, Node.Actions(resolved, opts))
        node.button:SetShown(resolved ~= nil)
    end
    SA.Apply(self.orb.button, HearthOrb.Actions(self.hearthSource, preview))
    if self.confirm then
        local target = self.confirmTarget
        local actions = {}
        if target and not preview and target.teleportKnown and target.teleportID then
            actions[1] = { type = "spell", spell = target.teleportID }
        end
        SA.Apply(self.confirm.yes, actions)
    end
    -- Travel: only while the picker is up, with scrolls, the player resting
    -- and a member chosen and online. It targets the member and uses the
    -- scroll on them (Scroll:TravelMacro). Never in preview.
    if self.scrollTravel then
        local picker = self.scrollPicker
        local actions = {}
        local r = self.scroll
        -- Never in the Find view (#64): its own action button sits there.
        if not preview and picker:IsShown() and picker.view ~= "find" and r and r.state == "ready" then
            local unit, m = ns.Scroll:UnitOf(self.scrollSelected, r.members)
            if unit and m.online then
                actions[1] = { type = "macro", macrotext = ns.Scroll:TravelMacro(unit) }
            end
        end
        SA.Apply(self.scrollTravel, actions)
        local party = picker:IsShown() and picker.view ~= "find"
        if party then
            Panels.AlignSecure(self.scrollTravel, picker.travelLook, self.root)
        end
        self.scrollTravel:SetShown(party)
    end
end

-- Repaint everything non-secure. Safe in combat.
function Roulette:Paint()
    if not self.root then
        return
    end
    local state = {
        preview = self.preview,
        reagentState = self.reagentState,
        missingTeleport = ns.Reagents:IsMissing("teleport"),
        missingPortal = ns.Reagents:IsMissing("portal"),
    }
    for _, node in ipairs(self.slots) do
        local resolved = self.assigned and self.assigned[node]
        if resolved then
            Node.Update(node, resolved, state)
            local x, y = Layout.ClockOffset(node.clock, node.radius or Layout.NODE_RADIUS)
            -- Inside nodes link to the orb; a satellite links to the rim.
            local inner = node.outer and (Layout.DISC / 2 - 2) or (Layout.ORB / 2 + 2)
            -- Energy flows to every destination; ones not learned yet get a
            -- dimmer flow. Only an unavailable Karazhan (no Atiesh) is quiet.
            local level = (resolved.teleportKnown or resolved.portalKnown or self.preview) and 1 or 0.45
            if resolved.id == "karazhan" and resolved.state ~= "ready" and not self.preview then
                level = 0
            end
            local color = resolved.kind == "bonus" and ns.Colors.BONUS or ns.Colors.TELEPORT
            if resolved.kind == "utility" then
                -- The scroll: a thin, quiet teal line, no traveling light; lit
                -- on hover and while its picker is up (#59).
                color, level = ns.Colors.SCROLL, 0
            end
            Disc.Link(self.disc, node.index, x, y, inner, node.size, color, level)
            if resolved.kind == "utility" and self.scrollPicker:IsShown() then
                Disc.SetLinkLit(self.disc, node.index, true)
            end
        else
            Disc.HideLink(self.disc, node.index)
        end
    end
    HearthOrb.Update(self.orb, self.hearthSource)
    Panels.UpdateReagentStrip(self.strip, self.reagentState)
    if self.scrollPicker:IsShown() then
        if self.scroll and self.bonusSlots.scroll.placed then
            Panels.UpdateScrollPicker(self.scrollPicker, self.scroll, self.scrollSelected, self.scrollError)
        else
            self:HideScrollPicker()
        end
    end
    self.previewChip:SetShown(self.preview)
end

-- The scroll's state alone (count, party, rest, cooldown), then its node,
-- picker and Travel. While its cooldown runs and the wheel is open, again
-- each second: the time left counts down and Travel is armed when it ends.
function Roulette:RefreshScroll()
    if not self.root then return end
    local node = self.bonusSlots.scroll
    self.scroll = ns.Scroll:Resolve(self.preview)
    if self.assigned then
        self.assigned[node] = node.placed and self.scroll or nil
    end
    if self.scrollSelected and not ns.Scroll:UnitOf(self.scrollSelected, self.scroll.members) then
        self.scrollSelected = nil
    end
    SA.MarkDirty()
    self:Paint()
    if self.scroll.state == "cooldown" and self.open and not self.scrollTick then
        self.scrollTick = true
        C_Timer.After(1, function()
            Roulette.scrollTick = nil
            if Roulette.open then Roulette:RefreshScroll() end
        end)
    end
end

-- Full refresh: resolve, then secure sync (deferred if needed) and paint.
function Roulette:Refresh()
    if not self.root then
        return
    end
    self:Resolve()
    SA.MarkDirty()
    self:Paint()
    if self.scroll and self.scroll.state == "cooldown" then self:RefreshScroll() end
end

------------------------------------------------------------
-- Open / close
------------------------------------------------------------

function Roulette:Open()
    if InCombatLockdown() then
        printf("Can't open in combat.")
        if ns.Sound then ns.Sound:Play("Error") end
        return
    end
    self:Create()
    if self.open then
        return
    end
    self.open = true
    self.openGeneration = (self.openGeneration or 0) + 1
    self:Resolve()
    SA.RunSyncs() -- out of combat: attributes are current before the first click
    self:Paint()
    -- A scroll cooldown already running: its countdown starts (Codex, #60).
    if self.scroll and self.scroll.state == "cooldown" then self:RefreshScroll() end

    self.closeAnim:Stop()
    self.root:Show()
    -- (armed after Presentation:Enter below, once we know the UI state)
    ns.Presentation:Enter(self.root)
    self:SyncEscape()
    Disc.Start(self.disc)
    if Anim.Enabled() then
        self.stage:SetAlpha(1)
        self.openAnim:Play()
        for _, visual in ipairs(self:Visuals()) do
            visual.disappear:Stop()
            visual.appear:Play()
        end
        self.disc.shimmerT, self.disc.shimmerWait = -1, 0.4 -- one streak right after opening
    end
    if ns.Sound then ns.Sound:Play("Open") end
end

-- Diagnostics: the last 20 close reasons (with a short call stack) and
-- LibShowcase debug lines, kept in PortalRouletteDB.trace so a report can be
-- read from SavedVariables after /reload.
function Roulette:Trace(what)
    local db = ns.db
    if not db or not db.debugTrace then return end
    if type(db.trace) ~= "table" then db.trace = {} end
    local stack = debugstack and debugstack(3, 3, 0) or ""
    stack = stack:gsub("Interface/AddOns/", ""):gsub("\n", " | ")
    table.insert(db.trace, date("%H:%M:%S") .. " " .. tostring(what) .. " :: " .. stack)
    while #db.trace > 20 do table.remove(db.trace, 1) end
end

function Roulette:Close()
    if not self.open then
        return
    end
    self:Trace("Close")
    if InCombatLockdown() then
        return -- closed at combat entry; nothing to do under lockdown
    end
    self:StopMove(true)
    self.open = false
    self.escape:Hide()
    self:HideConfirm()
    self:HideInfo()
    self:HideScrollPicker()
    ns.Music:Stop()
    if ns.Sound then ns.Sound:Play("Close") end
    if Anim.Enabled() then
        self.openAnim:Stop()
        self.closeAnim:Play()
        for _, visual in ipairs(self:Visuals()) do
            visual.appear:Stop()
            visual.disappear:Play()
        end
    else
        self:FinishClose()
    end
end

-- Per frame while open (driven by Disc's updater): smooth each node's
-- hover glow.
function Roulette:UpdateNodes(elapsed)
    -- Repaint a node's glow only when its hover amount or the animation
    -- intensity changed: no per-frame work for idle or hidden nodes.
    local strength = Anim.HoverStrength()
    for _, node in ipairs(self.slots) do
        if node.button:IsShown() then
            local before = node.hover
            node.hover = Anim.ApproachHover(node.hover, node.hoverTarget, elapsed)
            if node.hover ~= before or node.paintedStrength ~= strength then
                node.paintedStrength = strength
                ns.Node.PaintGlow(node)
            end
            Anim.UpdateSparkle(node.sparkle, elapsed, node.usable and not node.quiet)
        end
    end
    self.retryHideIn = (self.retryHideIn or 1) - elapsed
    if self.retryHideIn <= 0 then
        self.retryHideIn = 1
        if ns.Presentation:RetryHide(self.root) then
            self:SyncEscape()
        end
    end
    ns.HearthOrb.UpdateHover(self.orb, elapsed)
    Anim.UpdateSparkle(self.orb.sparkle, elapsed, self.orb.source ~= nil or self.preview)
    Panels.UpdateHeader(self.header, elapsed)
end

-- Node and orb visuals animate with their own groups: they hang off the
-- secure buttons, not off the stage.
function Roulette:Visuals()
    local list = { self.orb }
    for _, node in ipairs(self.slots) do
        list[#list + 1] = node
    end
    return list
end

function Roulette:ResetVisuals()
    for _, visual in ipairs(self:Visuals()) do
        visual.appear:Stop()
        visual.disappear:Stop()
        visual.visual:SetAlpha(1)
    end
end

function Roulette:FinishClose()
    ns.Music:Stop() -- every way out, the forced ones included
    Disc.Stop(self.disc)
    Panels.StopHeader(self.header)
    ns.HearthOrb.ResetHover(self.orb)
    for _, node in ipairs(self.slots) do
        ns.Node.SetHover(node, false)
        node.hover = 0
        ns.Node.PaintGlow(node)
        Anim.StopSparkle(node.sparkle)
    end
    self:ResetVisuals()
    self:HideConfirm() -- nothing outlives the opening it was asked in
    if InCombatLockdown() then
        self.pendingHide = true
        return
    end
    self.root:Hide()
    self.stage:SetAlpha(1)
    ns.Presentation:Exit("close")
end

function Roulette:Toggle()
    if self.open then
        self:Close()
    else
        self:Open()
    end
end

-- Combat entry: runs inside PLAYER_REGEN_DISABLED, which is still
-- unlocked (measured), so the wheel can close synchronously.
function Roulette:OnCombatStart()
    if self.open then self:Trace("combat start") end
    self:StopMove(true) -- a drag ends where it is, while still unlocked
    self:HideConfirm()
    if not self.open then
        return
    end
    self.open = false
    self.escape:Hide()
    self.openAnim:Stop()
    self.closeAnim:Stop()
    self:ResetVisuals()
    Disc.Stop(self.disc)
    self:HideInfo()
    -- Still unlocked here (PLAYER_REGEN_DISABLED): Travel's secure button can
    -- go with the picker. Under lockdown it stays, inert, with the hidden root.
    self:HideScrollPicker()
    ns.Presentation:ForceExit("combat")
    if InCombatLockdown() then
        -- Lockdown already on (another handler ran long): fade the visuals
        -- and hide at combat end. The buttons stay where they are.
        self.stage:SetAlpha(0)
        self.pendingHide = true
        return
    end
    self.root:Hide()
end

function Roulette:OnCombatEnd()
    if self.confirmPendingHide then
        self:HideConfirm()
    end
    if self.travelPendingClear and self.scrollTravel then
        self.travelPendingClear = false
        if not (self.scrollPicker and self.scrollPicker:IsShown()) then
            SA.Apply(self.scrollTravel, {})
            self.scrollTravel:Hide()
        end
    end
    if self.pendingHide and not self.open then
        self.pendingHide = false
        self.root:Hide()
        self.stage:SetAlpha(1)
    end
end

-- Esc / Alt+Z through LibShowcase, or another forced restore.
function Roulette:OnForcedExit(reason)
    self:Trace("forced exit: " .. tostring(reason))
    self:StopMove(true) -- a drag ends where it is, as on any close (Codex, #69)
    ns.Presentation:MarkClosed()
    self:HideConfirm()
    self:HideInfo()
    self:HideScrollPicker()
    if self.open and not InCombatLockdown() then
        self.open = false
        self:SyncEscape()
        Disc.Stop(self.disc)
        self.root:Hide()
    end
end

------------------------------------------------------------
-- Preview (no casting possible)
------------------------------------------------------------

function Roulette:SetPreview(on)
    if InCombatLockdown() then
        printf("Can't change preview in combat.")
        return
    end
    self.preview = on and true or false
    self:Create()
    self:HideConfirm() -- a pending question never comes back castable after preview
    self:HideScrollPicker() -- nor a choice made in preview (Codex, #60)
    self:Resolve()
    SA.RunSyncs() -- clears every attribute family while in preview
    self:Paint()
    printf(self.preview and "Preview on: every destination is shown, nothing can be cast."
        or "Preview off.")
end

------------------------------------------------------------
-- Grouped-teleport confirmation
------------------------------------------------------------

-- Our own glass prompt, not a Blizzard StaticPopup: StaticPopup_Show from
-- addon code taints the shared dialog frames, and a later Quit / Logout /
-- invite dialog reusing one then fails its protected call (measured on
-- 70205: ADDON_ACTION_FORBIDDEN on ForceQuit after a probe's StaticPopup).
-- Its Yes is a secure button holding the teleport: one click casts it.
-- Shown and hidden out of combat only (Yes is protected).
function Roulette:ShowConfirm(resolved)
    -- Not while closing (the 0.18 s fade leaves the beads clickable) or in
    -- preview: a question asked then would outlive this opening.
    if InCombatLockdown() or not self.open or self.preview then
        return
    end
    local pill = self.confirm
    if not pill then
        pill = Panels.CreateConfirm(self.stage, self.root,
            function() Roulette:OnConfirmCast() end,
            function() Roulette:HideConfirm() end)
        self.confirm = pill
    end
    self.confirmTarget = resolved
    SA.RunSyncs() -- Yes holds this destination's teleport before it shows
    local tc = ns.Colors.TELEPORT
    local name = string.format("|cff%02x%02x%02x%s|r", math.floor(tc[1] * 255 + 0.5), math.floor(tc[2] * 255 + 0.5),
        math.floor(tc[3] * 255 + 0.5), resolved.name or "?")
    pill.subtitle:SetText("You are in a group.")
    pill.text:SetText("Teleport to " .. name .. " yourself?")
    pill:Show()
    pill.yes:Show()
end

-- Clears the destination now; the pill hides now, or at combat end when
-- lockdown is already on (the stage is faded then).
function Roulette:HideConfirm()
    local had = self.confirmTarget ~= nil
    self.confirmTarget = nil
    if had then
        SA.MarkDirty()
    end
    local pill = self.confirm
    if not pill then
        return
    end
    if InCombatLockdown() then
        self.confirmPendingHide = true
        return
    end
    self.confirmPendingHide = false
    pill:Hide()
    pill.yes:Hide()
    if pill.yesLook then pill.yesLook.label:SetTextColor(1, 1, 1) end
end

-- Yes was clicked: the secure cast has run.
function Roulette:OnConfirmCast()
    self:HideConfirm()
    if ns.Sound then ns.Sound:Play("NodeClick") end
end

------------------------------------------------------------
-- Node interaction (all insecure: visuals, sounds, messages)
------------------------------------------------------------

local function teleportLine(resolved)
    local c = Panels.Hex(ns.Colors.TELEPORT)
    if not resolved.teleportID then
        return nil
    end
    local name = API.SpellName(resolved.teleportID) or resolved.name
    if resolved.teleportKnown then
        return c .. name .. "|r  ·  " .. Node.ClickLabel(ns.Mode.TELEPORT)
    end
    return "|cff999999" .. name .. "  ·  Learn at " .. (resolved.entry.tLevel or "?") .. "|r"
end

local function portalLine(resolved, reagentState)
    local c = Panels.Hex(ns.Colors.PORTAL)
    if resolved.id == "karazhan" then
        if resolved.state == "ready" then
            return c .. "Portal: Karazhan|r  ·  " .. Node.ClickLabel(ns.Mode.PORTAL)
        end
        return "|cff999999Equip Atiesh to open Portal: Karazhan|r"
    end
    if not resolved.portalID then
        return nil
    end
    local name = API.SpellName(resolved.portalID) or resolved.name
    if not resolved.portalKnown then
        return "|cff999999" .. name .. "  ·  Learn at " .. (resolved.entry.pLevel or "?") .. "|r"
    end
    local line = c .. name .. "|r  ·  " .. Node.ClickLabel(ns.Mode.PORTAL)
    if reagentState ~= "free" then
        local raw = API.ItemCountRaw(ns.Constants.ITEM_RUNE_PORTALS)
        if API.Readable(raw) and type(raw) == "number" then
            line = line .. "  —  Rune of Portals ×" .. raw
        end
    end
    return line
end

function Roulette:OnNodeEnter(node)
    local resolved = self.assigned and self.assigned[node]
    if not resolved then
        return
    end
    Disc.SetIntent(self.disc, ns.Mode.TELEPORT)
    Disc.SetLinkLit(self.disc, node.index, true)
    if resolved.kind == "utility" then
        -- The scroll: what a click does, and why it can't be used now.
        local c = Panels.Hex(ns.Colors.SCROLL)
        local lines = { c .. "Scroll of Liminal Passage|r  ·  Click: choose a party member" }
        lines[2] = resolved.reason and ("|cffbbbbbb" .. resolved.reason .. "|r") or ("|cffbbbbbb" .. resolved.subtitle .. "|r")
        Panels.ShowInfo(self.info, node, self.disc, lines)
        if ns.Sound then ns.Sound:Play("NodeHover") end
        if self.open then ns.Music:Play(resolved.id) end -- its own music (#59)
        return
    end
    local lines = {}
    lines[#lines + 1] = teleportLine(resolved)
    lines[#lines + 1] = portalLine(resolved, self.reagentState)
    -- A destination nobody is known to learn yet (Dalaran) says so until it is.
    if resolved.entry and resolved.entry.unsure and not resolved.teleportKnown then
        lines[#lines + 1] = "|cff999999" .. resolved.entry.unsure .. "|r"
    end
    if #lines == 0 then
        lines[1] = resolved.name
    end
    Panels.ShowInfo(self.info, node, self.disc, lines)
    if ns.Sound then
        ns.Sound:Play(resolved.id == "karazhan" and "KarazhanHover" or "NodeHover")
    end
    -- The city's music while the bead is hovered (#57).
    if self.open then ns.Music:Play(resolved.id) end
end

function Roulette:OnNodeLeave(node)
    -- The scroll's node and link stay lit while its picker is up.
    local held = node == (self.bonusSlots and self.bonusSlots.scroll) and self.scrollPicker
        and self.scrollPicker:IsShown()
    Disc.SetLinkLit(self.disc, node.index, held and true or false)
    if held then Node.SetHover(node, true) end
    self:HideInfo()
    ns.Music:Stop()
end

function Roulette:HideInfo()
    if self.info then
        self.info:Hide()
    end
end

------------------------------------------------------------
-- The scroll's party picker (#59)
------------------------------------------------------------

-- Shown out of combat only (the wheel never is open in combat): its Travel
-- button is secure.
function Roulette:ShowScrollPicker()
    local node = self.bonusSlots and self.bonusSlots.scroll
    if not (self.open and node and node.placed and self.scroll) or InCombatLockdown() then
        return
    end
    local picker = self.scrollPicker
    self.scrollError, self.travelAttempt = nil, nil -- a fresh opening
    -- A trip under way reopens on the Find view (#64).
    local t = ns.ScrollNetwork.trip
    picker.view = (t and (t.state == "asking" or t.state == "yes" or t.state == "joining")
        and self:FindState("available")) and "find" or "party"
    if picker.view == "find" then ns.ScrollNetwork:StartBrowsing(self.preview) end
    Panels.UpdateScrollPicker(picker, self.scroll, self.scrollSelected)
    Panels.PlaceScrollPicker(picker, node)
    picker:Show()
    Node.SetHover(node, true)
    Disc.SetLinkLit(self.disc, node.index, true)
    SA.RunSyncs() -- Travel holds the chosen member before it can be clicked
end

function Roulette:HideScrollPicker()
    local picker = self.scrollPicker
    if not picker or not picker:IsShown() then
        return
    end
    self.travelAttempt = nil -- closed: no answer is waited for any more
    picker:Hide()
    ns.ScrollNetwork:StopBrowsing() -- a trip under way carries on (#64)
    local node = self.bonusSlots and self.bonusSlots.scroll
    if node then
        Node.SetHover(node, false)
        if self.disc then Disc.SetLinkLit(self.disc, node.index, false) end
    end
    if not InCombatLockdown() then
        SA.Apply(self.scrollTravel, {})
        self.scrollTravel:Hide()
    else
        -- Under lockdown its attributes can't change: it stays (inert, its
        -- macro is [nocombat]) until combat ends, then goes (Codex, #60).
        self.travelPendingClear = true
    end
end

------------------------------------------------------------
-- The picker's Find view (#64): hosts on the shared network
------------------------------------------------------------

function Roulette:UpdatePicker()
    local picker = self.scrollPicker
    if picker and picker:IsShown() and self.scroll then
        Panels.UpdateScrollPicker(picker, self.scroll, self.scrollSelected, self.scrollError)
    end
end

-- Out of combat only: it shows or hides Travel's secure button.
function Roulette:SetPickerView(view)
    local picker = self.scrollPicker
    if InCombatLockdown() or not picker:IsShown() then return end
    if view == "find" and not self:FindState("available") then return end
    picker.view, picker.offset = view, 0
    self.scrollError, self.travelAttempt = nil, nil
    if view == "find" then
        ns.ScrollNetwork:StartBrowsing(self.preview)
    else
        ns.ScrollNetwork:StopBrowsing()
    end
    self:UpdatePicker()
    SA.RunSyncs()
end

function Roulette:PickHost(name)
    self.hostSelected = name
    self:UpdatePicker()
end

local NO_TEXT = {
    closed = "isn't listed any more", unlisted = "isn't listed any more", rest = "isn't resting",
    combat = "is in a fight", busy = "is busy", no = "said no", noanswer = "didn't answer",
    offline = "is offline",
}
local BLOCKED_TEXT = {
    grouped = "Leave your group to join a host", notresting = "Rest at an inn or in a city first",
    bag = "Sleeping bags don't count: rest at an inn or in a city", noscrolls = "No scrolls in bags",
    combat = "Not in combat",
}

-- What the Find view shows. FindState("available"): whether it can be used.
function Roulette:FindState(query)
    local Net = ns.ScrollNetwork
    if query == "available" then
        return not self.preview and Net:Available()
    end
    local f = {}
    f.hosts, f.hiddenHere, f.here = Net:ViewHosts(ns.db and ns.db.hideHostsHere == true)
    f.connected, f.connWhy = Net:Connection()
    f.looking = Net:Looking()
    local selected
    for _, h in ipairs(f.hosts) do
        if h.name == self.hostSelected then selected = h end
    end
    f.selected = selected and selected.name or nil
    local t = Net.trip
    local blocker = Net:AskBlocker(self.scroll)
    local state = t and t.state
    if state == "asking" then
        local left = math.max(0, math.ceil(30 - (GetTime() - t.at)))
        f.hint = "Asking " .. t.name .. "… (" .. left .. " s)"
        f.actionLabel, f.actionLive = "Cancel", true
    elseif state == "yes" then
        f.hint = t.invitePending and ("Accept " .. t.invitePending .. "'s invite yourself")
            or (t.name .. " said yes" .. (t.leader and (": " .. t.leader .. " sends the invite") or ": waiting for the invite"))
        f.actionLabel, f.actionLive = "Cancel", true
    elseif state == "joining" then
        f.hint = "Joining " .. t.name .. "'s party…"
        f.actionLabel, f.actionLive = "Cancel", true
    elseif state == "joined" or state == "summoned" or state == "arrived" then
        f.hint = state == "arrived" and ("You arrived at " .. t.name .. "'s")
            or (t.name .. " is in your party: Travel from the Party view")
        -- Only while the trip's host is in the party (Codex, #74).
        f.actionLabel, f.actionLive = "Leave group", Net:HostInParty()
    else
        if state == "no" then
            f.hint, f.warn = t.name .. " " .. (NO_TEXT[t.why] or "said no"), true
        elseif state == "left" then
            f.hint, f.warn = t.name .. " removed you from the party", true
        elseif state == "timedout" then
            f.hint, f.warn = t.why == "nojoin" and ("Couldn't join " .. t.name .. "'s party")
                or (t.name .. "'s invite didn't come"), true
        elseif blocker and blocker ~= "asking" and blocker ~= "preview" then
            f.hint = BLOCKED_TEXT[blocker]
        end
        f.actionLabel = selected and ("Ask " .. selected.name) or "Ask"
        f.actionLive = selected ~= nil and blocker == nil and f.connected
    end
    return f
end

-- The Find view's button: Ask the chosen host, Cancel the trip, or leave the
-- group the trip made. Never in combat.
function Roulette:OnHostAction()
    if InCombatLockdown() then return end
    local Net = ns.ScrollNetwork
    local f = self:FindState()
    if not f.actionLive then return end
    local t = Net.trip
    local state = t and t.state
    if state == "asking" or state == "yes" or state == "joining" then
        Net:Cancel()
    elseif state == "joined" or state == "summoned" or state == "arrived" then
        Net:LeaveGroup()
    else
        for _, h in ipairs(f.hosts) do
            if h.name == self.hostSelected then
                Net:Ask(h, self.scroll)
                break
            end
        end
    end
    if ns.Sound then ns.Sound:Play("NodeClick") end
    self:UpdatePicker()
end

-- The network or the trip changed. The host's invite accepted and the host
-- in the party: the Party view, with them chosen, ready for Travel.
function Roulette:OnNetworkChange(what)
    local Net = ns.ScrollNetwork
    local t = Net.trip
    if what == "joined" and t and t.guid then
        self.scrollSelected = t.guid
        if self.root then self:RefreshScroll() end
        if self.scrollPicker:IsShown() and not InCombatLockdown() then
            self:SetPickerView("party")
            self:PickMember(t.guid)
            return
        end
    end
    self:UpdatePicker()
    -- The countdown while asking.
    if t and t.state == "asking" and self.scrollPicker:IsShown() and not self.netTick then
        self.netTick = true
        C_Timer.After(1, function()
            Roulette.netTick = nil
            local trip = ns.ScrollNetwork.trip
            if trip and trip.state == "asking" then Roulette:OnNetworkChange("tick") end
        end)
    end
end

-- A row was picked: selecting uses nothing, it only arms Travel.
function Roulette:PickMember(guid)
    if InCombatLockdown() then return end
    self.scrollSelected = guid
    -- A new choice: the last refusal no longer applies, and a Travel still
    -- waiting for its answer is not this one's (Codex, #60).
    self.scrollError, self.travelAttempt = nil, nil
    if self.scroll then
        Panels.UpdateScrollPicker(self.scrollPicker, self.scroll, guid)
    end
    SA.RunSyncs()
end

-- The first edge of a Travel click (PreClick): when Travel is live, the
-- attempt begins, before the macro runs. The picker then waits a moment for
-- the game's answer: a refusal is shown in it; the scroll's cast going
-- through closes it; so does silence (a dialog of the game's own, say).
function Roulette:BeginTravelAttempt()
    local r = self.scroll
    local _, m = ns.Scroll:UnitOf(self.scrollSelected, r and r.members)
    if self.preview or not (r and r.state == "ready" and m and m.online) then
        return false -- Travel is inert then: nothing is used
    end
    self:Trace("scroll travel to " .. tostring(m.name) .. " (" .. tostring(m.unit) .. ")")
    if ns.Sound then ns.Sound:Play("NodeClick") end
    self.scrollError = nil
    self.travelPending = (self.travelPending or 0) + 1
    self.travelAttempt = { token = self.travelPending, at = GetTime() }
    -- The summon this Travel will raise is accepted for the player, once,
    -- if it's this member's (#63; Scroll:OnConfirmSummon).
    ns.Scroll:Authorize(m.guid, m.name)
    return true
end

-- The no-answer timeout starts on release, once the macro has run on
-- either edge: a press held past it (cast on release) never loses Travel
-- before it is used (Codex, #60).
function Roulette:StartTravelTimeout()
    local attempt = self.travelAttempt
    if not attempt or attempt.timing then return end
    attempt.timing = true
    local token = attempt.token
    C_Timer.After(self.TRAVEL_WAIT, function()
        local current = Roulette.travelAttempt
        if current and current.token == token then
            Roulette.travelAttempt = nil
            if not Roulette.scrollError then Roulette:HideScrollPicker() end
        end
    end)
end

-- The click is over (PostClick of the up edge): preview says so; a refusal
-- raised by the macro itself, on whichever edge ran it, is shown.
function Roulette:OnTravelClick()
    if self.preview then
        printf("Preview: the Scroll of Liminal Passage is not used in preview.")
        return
    end
    if self.clickError then
        -- Refused before any cast: no summon follows this click (Codex, #72).
        ns.Scroll:Revoke("the game refused the click")
        self:ShowScrollRefusal(self.clickError)
    end
    self.clickError = nil
    -- Still waiting for the game's answer (no refusal, no cast yet): from
    -- now on, for TRAVEL_WAIT.
    self:StartTravelTimeout()
end

Roulette.TRAVEL_WAIT = 3 -- seconds the picker waits for the game's answer to Travel
Roulette.REFUSED = "The game refused the scroll: both players must be resting at an inn or city."

-- The game's error event carries no item or cast (UI_ERROR_MESSAGE: an error
-- type and its text, 71139), so its wording is shown as the scroll's only
-- when raised by the Travel click itself, on the edge that ran the macro (a
-- client-side refusal, caught between that edge's PreClick and PostClick:
-- counted, not timed). A server-side refusal comes later, as the scroll's own
-- failure event (UNIT_SPELLCAST_FAILED names the spell): it shows the generic
-- refusal, since a message arriving then can't be told from another action's
-- (Codex, #60). The game's own red error text still shows as usual.
function Roulette:OnUIError(message)
    if not API.Readable(message) or type(message) ~= "string" or message == "" then return end
    self.uiErrors = (self.uiErrors or 0) + 1
    self.lastUIError = { message = message, at = GetTime(), seq = self.uiErrors }
end

-- The scroll's own failure during the attempt: the generic refusal.
function Roulette:OnScrollCastEvent(failed)
    if failed and self.travelAttempt then
        self:ShowScrollRefusal(self.REFUSED)
    end
end

function Roulette:ShowScrollRefusal(message)
    if not (self.scrollPicker and self.scrollPicker:IsShown()) then return end
    self.travelAttempt = nil
    self.scrollError = message
    self:Trace("scroll refused: " .. message)
    if self.scroll then
        Panels.UpdateScrollPicker(self.scrollPicker, self.scroll, self.scrollSelected, message)
    end
end

function Roulette:OnNodeClick(node, mouseButton)
    local resolved = self.assigned and self.assigned[node]
    if not resolved then
        return
    end
    if resolved.kind == "utility" then
        -- The scroll's node toggles its picker; it never uses the scroll.
        if self.scrollPicker:IsShown() then
            self:HideScrollPicker()
        else
            self:ShowScrollPicker()
        end
        if ns.Sound then ns.Sound:Play("NodeClick") end
        return
    end
    local mode = Node.ModeOf(mouseButton)
    if mode == ns.Mode.PORTAL then
        Disc.SetIntent(self.disc, ns.Mode.PORTAL)
    end
    if self.preview then
        -- An explicit branch: a click with no spell (Dalaran's portal) names the
        -- destination, never the other click's spell (Codex, #50).
        local spellID
        if mode == ns.Mode.PORTAL then
            spellID = resolved.portalID
        elseif mode == ns.Mode.TELEPORT then
            spellID = resolved.teleportID
        end
        printf("Preview: " .. ((spellID and API.SpellName(spellID)) or resolved.name) .. " is not cast in preview.")
        return
    end
    if mode == ns.Mode.TELEPORT and resolved.teleportKnown and self:NeedsConfirm() and not InCombatLockdown() then
        self:ShowConfirm(resolved)
        return
    end
    if ns.Sound then ns.Sound:Play("NodeClick") end
end

function Roulette:OnOrbEnter(orb)
    local source = orb.source
    local lines = {}
    if source then
        lines[1] = Panels.Hex(ns.Colors.TELEPORT) .. (source.name or "Hearthstone") .. "|r  ·  Left-click"
        local where = ns.Hearth:BindLocation()
        if where then lines[2] = "|cffbbbbbb" .. where .. "|r" end
    else
        lines[1] = "|cff999999No Hearthstone|r"
    end
    Panels.SetInfoText(self.info, lines)
    self.info:ClearAllPoints()
    self.info:SetPoint("LEFT", self.disc, "RIGHT", 12, 0)
    self.info:Show()
end

function Roulette:OnOrbLeave()
    self:HideInfo()
end

function Roulette:OnOrbClick(orb)
    if self.preview then
        printf("Preview: the hearth is not used in preview.")
        return
    end
    if ns.Sound then ns.Sound:Play("HearthstoneClick") end
end

------------------------------------------------------------
-- Casting
------------------------------------------------------------

-- The request (UNIT_SPELLCAST_SENT, or START when it comes first).
-- The scroll's cast went through (its cast bar started, or an instant one
-- succeeded): Travel's answer is in, the picker goes. Not on the request
-- (UNIT_SPELLCAST_SENT): the server may still refuse it, and the picker
-- then shows why.
function Roulette:OnScrollCastAccepted()
    self.travelAttempt, self.scrollError = nil, nil
    self:HideScrollPicker()
end

function Roulette:OnCastStart(info)
    if info.id == "scroll" then self:OnScrollCastEvent(false) end -- the request (SENT)
    if not self.open then
        return
    end
    Disc.SetIntent(self.disc, info.mode == ns.Mode.PORTAL and ns.Mode.PORTAL or ns.Mode.TELEPORT)
end

-- With closeOnCastStart, a teleport or portal closes the wheel once its cast
-- bar starts (UNIT_SPELLCAST_START), not on the request: a request that fails
-- before casting leaves it open (#17). Otherwise it stays open until the cast
-- ends. The hearth never closes it. These casts never start in combat, and
-- Close() does nothing under lockdown anyway.
function Roulette:OnCastConfirmed(info)
    if info.id == "scroll" then self:OnScrollCastAccepted() end
    if self.open and ns.db and ns.db.closeOnCastStart and info.mode ~= "utility" then
        self:Close()
    end
end

function Roulette:OnCastEnd(info, succeeded)
    if info.id == "scroll" then
        if succeeded then self:OnScrollCastAccepted() else self:OnScrollCastEvent(true) end
    end
    if succeeded and self.open and info.mode ~= "utility" then
        self:Close()
    end
end

------------------------------------------------------------
-- Position, scale, options
------------------------------------------------------------

function Roulette:ApplyPosition()
    if not self.root or InCombatLockdown() then
        return
    end
    -- The picker is clamped to the screen on its own: moving the wheel under
    -- it would part Travel's look from its secure hitbox (Codex, #60).
    self:HideScrollPicker()
    self:StopMove(false) -- a reset wins over a drag in progress
    local pos = ns.db.roulette
    self.root:ClearAllPoints()
    self.root:SetPoint(pos.point or "CENTER", UIParent, pos.point or "CENTER", pos.x or 0, pos.y or 0)
end

function Roulette:ApplyScale()
    if not self.root or InCombatLockdown() then
        return
    end
    self:HideScrollPicker() -- as for a move
    self.root:SetScale(tonumber(ns.db.uiScale) or 1)
end

function Roulette:SavePosition()
    local point, _, _, x, y = self.root:GetPoint(1)
    ns.db.roulette.point = point
    ns.db.roulette.x = math.floor((x or 0) + 0.5)
    ns.db.roulette.y = math.floor((y or 0) + 0.5)
end

-- Moving the wheel (#67, #68): the title drags the root (the movable frame,
-- with the secure buttons) while the lock is open, out of combat, and only
-- while the wheel is open: never during the close fade (Codex, #69).
function Roulette:StartMove()
    local root = self.root
    if not root or not self.open or root.moving or ns.db.lockWheel ~= false or InCombatLockdown() then
        return
    end
    self:HideScrollPicker() -- as for any move (Codex, #60)
    root:StartMoving()
    root.moving = true
end

-- Ends a drag: `save` keeps where it was dropped. Combat entry ends it while
-- still unlocked (PLAYER_REGEN_DISABLED), since a protected frame can't stop
-- moving under lockdown.
function Roulette:StopMove(save)
    local root = self.root
    if not (root and root.moving) or InCombatLockdown() then
        return
    end
    root.moving = false
    root:StopMovingOrSizing()
    if save then self:SavePosition() end
end

-- The wheel alone back in the middle (#67; /pr reset does every position).
function Roulette:ResetPosition()
    if InCombatLockdown() then
        return
    end
    ns.db.roulette = ns.DB.DeepCopy(ns.Constants.DEFAULTS.roulette)
    self:ApplyPosition()
end

function Roulette:SetLocked(locked)
    ns.db.lockWheel = locked and true or false
    if locked then self:StopMove(true) end
    if self.header then ns.Panels.UpdateLockButton(self.header.lock) end
    if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
end

function Roulette:OpenOptions()
    if InCombatLockdown() then
        return
    end
    self:Close()
    if ns.Options then
        -- After the close: the game UI is back once the fade has run.
        C_Timer.After(0.2, function() ns.Options:Open() end)
    end
end

------------------------------------------------------------
-- Events
------------------------------------------------------------

function Roulette:Initialize()
    local Events = ns.Events
    ns.Music:Initialize()
    ns.Scroll:Initialize() -- the summon that follows Travel (#63)
    ns.ScrollNetwork:Initialize() -- "Find a host" (#64)
    ns.ScrollNetwork.onChange = function(what) Roulette:OnNetworkChange(what) end
    -- Only while open: Open resolves and paints everything again, so a closed
    -- wheel has nothing to keep current.
    local function refresh()
        if Roulette.open then Roulette:Refresh() end
    end
    local function paint()
        if Roulette.open then Roulette:Paint() end
    end
    -- Loaded data: on the next frame, once for a burst. The client can raise
    -- these inside our own request, in the middle of a Resolve (Core/Compat.lua).
    local dataPending = false
    local function refreshForData()
        if dataPending or not Roulette.open then return end
        dataPending = true
        C_Timer.After(0, function()
            dataPending = false
            refresh()
        end)
    end
    for _, event in ipairs({ "GET_ITEM_INFO_RECEIVED", "SPELL_DATA_LOAD_RESULT" }) do
        Events:Register(event, refreshForData)
    end
    -- The answer to RequestLoadItemDataByID: GET_ITEM_INFO_RECEIVED came with
    -- only half of the cold items measured (GlassGear, docs/FOREVER-PROBE.md).
    -- Other addons raise it by the thousand, so only for items we asked for.
    Events:Register("ITEM_DATA_LOAD_RESULT", function(_, itemID)
        if API.AskedForItem(itemID) then refreshForData() end
    end)
    Events:Register("PLAYER_REGEN_DISABLED", function() Roulette:OnCombatStart() end)
    Events:Register("PLAYER_REGEN_ENABLED", function() Roulette:OnCombatEnd() end)
    for _, event in ipairs({ "SPELLS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED",
        "GROUP_ROSTER_UPDATE", "HEARTHSTONE_BOUND", "TRAIT_CONFIG_UPDATED", "PLAYER_LEVEL_UP",
        -- The scroll's node and picker (#59): resting, members going offline.
        "PLAYER_UPDATE_RESTING", "UNIT_CONNECTION" }) do
        Events:Register(event, refresh)
    end
    -- Find a host lists the player's own zone last or hides it: a new zone
    -- redraws the open view (Codex, #76). ZONE_CHANGED_INDOORS only moves
    -- the subzone.
    for _, event in ipairs({ "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED" }) do
        Events:Register(event, function()
            local p = Roulette.scrollPicker
            if p and p:IsShown() and p.view == "find" then Roulette:UpdatePicker() end
        end)
    end
    -- The game's answer to the scroll's Travel, when it refuses (#59).
    Events:Register("UI_ERROR_MESSAGE", function(_, _, message) Roulette:OnUIError(message) end)
    -- A Cozy Sleeping Bag's rest doesn't count for the scroll: its aura
    -- comes and goes with the bag (#63).
    Events:Register("UNIT_AURA", function(_, unit)
        if unit == "player" and Roulette.open then Roulette:RefreshScroll() end
    end)
    -- The scroll's readiness follows its cooldown (Codex, #60).
    Events:Register("BAG_UPDATE_COOLDOWN", function()
        if Roulette.open then Roulette:RefreshScroll() end
    end)
    for _, event in ipairs({ "SPELL_UPDATE_COOLDOWN", "BAG_UPDATE_COOLDOWN" }) do
        Events:Register(event, paint)
    end
    Events:Register("PLAYER_LOGOUT", function()
        ns.Presentation:ForceExit("logout")
    end)

    -- Pressing Enter (or /) to type opens the chat edit box, which lives in
    -- the hidden game UI: bring the UI back so the player can see and type.
    -- The wheel stays open.
    local function onChatActivated()
        if Roulette.open then
            ns.Presentation:ShowGameUI()
        end
    end
    if ChatFrameUtil and ChatFrameUtil.ActivateChat then
        hooksecurefunc(ChatFrameUtil, "ActivateChat", onChatActivated)
    elseif ChatEdit_ActivateChat then
        hooksecurefunc("ChatEdit_ActivateChat", onChatActivated)
    end

    -- When did a prompt last appear? The Escape proxy uses it to tell a
    -- client-side close of special windows from an Escape press.
    local function promptShown()
        Roulette.promptAt = GetTime()
    end
    for _, event in ipairs({ "READY_CHECK", "LFG_PROPOSAL_SHOW", "LFG_ROLE_CHECK_SHOW",
        "ROLE_POLL_BEGIN", "PVP_ROLE_POPUP_SHOW", "START_LOOT_ROLL" }) do
        Events:Register(event, promptShown)
    end
    if StaticPopup_Show then
        hooksecurefunc("StaticPopup_Show", promptShown)
    end

    -- Dialogs (guild/party invites, ready checks) shown while the game UI is
    -- hidden: LibShowcase brings the UI back by itself and tells us through
    -- onGameUIShown. Blizzard's dialog frames are never touched.
end
