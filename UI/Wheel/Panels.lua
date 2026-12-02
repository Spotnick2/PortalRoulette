-- ============================================================
-- Panels: the glass pills around the disc (header, reagent strip, info
-- pill). All non-secure; they live on the protected root, so they are only
-- shown, hidden or moved out of combat.
-- ============================================================

local _, ns = ...

local Skin = ns.Skin
local Layout = ns.Layout
local C = ns.Constants

local Panels = {}
ns.Panels = Panels

------------------------------------------------------------
-- Header: title, gear, close.
------------------------------------------------------------

local function roundButton(parent, size, icon, onClick, tooltip)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    local g = Skin:Disc(b, "disc_small")
    local tex = b:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", 5, -5)
    tex:SetPoint("BOTTOMRIGHT", -5, 5)
    tex:SetTexture(icon)
    b.icon, b.glass = tex, g
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self)
        tex:SetVertexColor(1, 1, 1, 1)
        if tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(tooltip, 1, 1, 1)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function()
        tex:SetVertexColor(0.85, 0.88, 0.95, 0.9)
        GameTooltip:Hide()
    end)
    tex:SetVertexColor(0.85, 0.88, 0.95, 0.9)
    return b
end

-- The city music button (#57): the gold note (its own colour, dimmed and lit
-- like the gear's icon), greyed under a red slash while muted (as
-- Gnomesweeper's). The state is ns.db.cityMusic.
local MUSIC_ON = { 0.85, 0.88, 0.95, 0.9 }
local MUSIC_ON_HOVER = { 1, 1, 1, 1 }
local MUSIC_OFF = { 0.75, 0.75, 0.75, 0.85 }
local MUSIC_SLASH = { 0.91, 0.25, 0.22, 1 }

local function musicTooltip(b)
    GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
    if ns.Music:Enabled() then
        GameTooltip:SetText("City music: on", 1, 1, 1)
        GameTooltip:AddLine("Hover a city to hear its music. Click to mute it.", 0.8, 0.85, 0.95, true)
    else
        GameTooltip:SetText("City music: muted", 1, 1, 1)
        GameTooltip:AddLine("Click to hear each city's music when you hover it.", 0.8, 0.85, 0.95, true)
    end
    if ns.db and ns.db.cityMusicAlways then
        GameTooltip:AddLine("With the game's music off, it plays on the addon's volume channel.", 0.6, 0.65, 0.75, true)
    else
        GameTooltip:AddLine("The game's Music setting and volume apply.", 0.6, 0.65, 0.75, true)
    end
    GameTooltip:Show()
end

function Panels.UpdateMusicButton(b)
    if not b then return end
    local on = ns.Music:Enabled()
    local c = on and (b.hovered and MUSIC_ON_HOVER or MUSIC_ON) or MUSIC_OFF
    b.icon:SetDesaturated(not on)
    b.icon:SetVertexColor(c[1], c[2], c[3], c[4])
    b.slash:SetShown(not on)
end

local function musicButton(root)
    local b = CreateFrame("Button", nil, root)
    b:SetSize(30, 30)
    b.glass = Skin:Disc(b, "disc_small")
    local tex = b:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", 6, -6)
    tex:SetPoint("BOTTOMRIGHT", -6, 6)
    tex:SetTexture(ns.Media.MUSIC_NOTE)
    b.icon = tex
    local slash = b:CreateTexture(nil, "OVERLAY")
    slash:SetPoint("TOPLEFT", 5, -5)
    slash:SetPoint("BOTTOMRIGHT", -5, 5)
    slash:SetTexture(ns.Media.MUTE_SLASH)
    slash:SetVertexColor(MUSIC_SLASH[1], MUSIC_SLASH[2], MUSIC_SLASH[3], MUSIC_SLASH[4])
    b.slash = slash
    b:SetScript("OnClick", function(self)
        ns.Music:SetEnabled(not ns.Music:Enabled())
        Panels.UpdateMusicButton(self)
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
        if self.hovered then musicTooltip(self) end
    end)
    b:SetScript("OnEnter", function(self)
        self.hovered = true
        Panels.UpdateMusicButton(self)
        musicTooltip(self)
    end)
    b:SetScript("OnLeave", function(self)
        self.hovered = false
        Panels.UpdateMusicButton(self)
        GameTooltip:Hide()
    end)
    Panels.UpdateMusicButton(b)
    return b
end

-- The wheel's lock (#67): a padlock, closed by default (ns.db.lockWheel).
-- Open, it's lit blue, and dragging the title moves the wheel.
local LOCK_ON = { 0.85, 0.88, 0.95, 0.9 }
local LOCK_ON_HOVER = { 1, 1, 1, 1 }
local LOCK_OPEN = { 0.55, 0.78, 1, 1 }

local function lockTooltip(b)
    GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
    if ns.db and ns.db.lockWheel == false then
        GameTooltip:SetText("Wheel unlocked", 1, 1, 1)
        GameTooltip:AddLine("Drag the title to move the wheel. Click to lock it.", 0.8, 0.85, 0.95, true)
    else
        GameTooltip:SetText("Wheel locked", 1, 1, 1)
        GameTooltip:AddLine("Click to unlock it, then drag the title to move the wheel.", 0.8, 0.85, 0.95, true)
    end
    GameTooltip:AddLine("/pr reset puts it back in the middle.", 0.6, 0.65, 0.75, true)
    GameTooltip:Show()
end

function Panels.UpdateLockButton(b)
    if not b then return end
    local open = ns.db and ns.db.lockWheel == false
    b.icon:SetTexture(open and ns.Media.UNLOCK or ns.Media.LOCK)
    local c = open and LOCK_OPEN or (b.hovered and LOCK_ON_HOVER or LOCK_ON)
    b.icon:SetVertexColor(c[1], c[2], c[3], c[4])
end

local function lockButton(root)
    local b = CreateFrame("Button", nil, root)
    b:SetSize(30, 30)
    b.glass = Skin:Disc(b, "disc_small")
    local tex = b:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", 6, -6)
    tex:SetPoint("BOTTOMRIGHT", -6, 6)
    b.icon = tex
    b:SetScript("OnClick", function(self)
        if ns.Roulette then ns.Roulette:SetLocked(ns.db.lockWheel == false) end
        if self.hovered then lockTooltip(self) end
    end)
    b:SetScript("OnEnter", function(self)
        self.hovered = true
        Panels.UpdateLockButton(self)
        lockTooltip(self)
    end)
    b:SetScript("OnLeave", function(self)
        self.hovered = false
        Panels.UpdateLockButton(self)
        GameTooltip:Hide()
    end)
    Panels.UpdateLockButton(b)
    return b
end

function Panels.CreateHeader(root)
    local header = CreateFrame("Frame", nil, root)
    header:SetSize(280, Layout.HEADER_H)
    -- Left of center by half the buttons on its right (lock, music, gear,
    -- close): 19 more for the lock's 38 (#67).
    header:SetPoint("TOP", root, "TOP", -62, -4)
    header.glass = Skin:Pill(header)
    local g = header.glass
    -- Retain liquid glass, with a much clearer reading surface and thin lip.
    -- Our own look: suspended while following Glass UI's Pearl.
    if Skin:OwnLook() then
        if g.tint then g.tint:SetColorTexture(0.10, 0.13, 0.22, 0.12) end
        if g.grain then g.grain:SetAlpha(0.025) end
        Skin:SetWash(g, 0.2)
        if g.shadow then g.shadow:SetAlpha(0.35) end
        if g.rim then g.rim:SetAlpha(0.3) end
        if g.dark then g.dark:SetAlpha(0.4) end
    end
    local top = g.top or header
    local title = Skin:Font(top, 20, "CENTER")
    title:SetFont("Fonts\\FRIZQT__.TTF", 20, "")
    title:SetWidth(232)
    title:SetPoint("CENTER")
    title:SetText("PORTAL ROULETTE")
    title:SetTextColor(0.82, 0.86, 1, 1)
    title:SetShadowOffset(1.5, -1.5)
    title:SetShadowColor(0.02, 0.03, 0.08, 1)
    header.title = title

    header.glints = {}
    header.time = 0
    -- Same masked LibGlass sweep used by GlassUnitFrames on target change.
    -- A separate visual host lets intensity dim the sweep without dimming text.
    local scan = CreateFrame("Frame", nil, header)
    scan:SetAllPoints(header)
    scan:SetFrameLevel(header:GetFrameLevel() + 9)
    scan:EnableMouse(false)
    header.sheenHost = scan
    header.sheen = Skin:Sheen({ size = g.size, top = scan }, scan, 280, Layout.HEADER_H)
    header.sheenWait = 0.8
    for i, side in ipairs({ "LEFT", "RIGHT" }) do
        local glint = top:CreateTexture(nil, "OVERLAY", nil, 6)
        glint:SetSize(24, 24)
        glint:SetPoint(side, header, side, i == 1 and 8 or -8, 0)
        glint:SetTexture(ns.Media.TITLE_GLINT)
        glint:SetBlendMode("ADD")
        glint:SetVertexColor(0.58, 0.68, 1)
        header.glints[i] = glint
    end
    Panels.UpdateHeader(header, 0)

    header.gear = roundButton(root, 30, "Interface\\Buttons\\UI-OptionsButton", function()
        if ns.Roulette then ns.Roulette:OpenOptions() end
    end, "Options")
    header.lock = lockButton(root)
    header.lock:SetPoint("LEFT", header, "RIGHT", 10, 0)
    header.music = musicButton(root)
    header.music:SetPoint("LEFT", header.lock, "RIGHT", 8, 0)
    header.gear:SetPoint("LEFT", header.music, "RIGHT", 8, 0)
    header.close = roundButton(root, 30, "Interface\\Buttons\\UI-StopButton", function()
        if ns.Roulette then ns.Roulette:Close() end
    end, "Close")
    header.close:SetPoint("LEFT", header.gear, "RIGHT", 8, 0)

    -- Unlocked (the lock button, #67), dragging the title moves the wheel, out
    -- of combat. What moves is the wheel's root, which holds the secure
    -- buttons: never `root` here, the stage, which is anchored to it and isn't
    -- movable (#68: "Frame is not movable").
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function()
        if ns.Roulette then ns.Roulette:StartMove() end
    end)
    header:SetScript("OnDragStop", function()
        if ns.Roulette then ns.Roulette:StopMove(true) end
    end)
    header:SetScript("OnEnter", function(self)
        if ns.db and ns.db.lockWheel == false then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText("Drag to move the wheel", 1, 1, 1)
            GameTooltip:AddLine("Lock it again with the padlock. /pr reset puts it back.", 0.8, 0.85, 0.95, true)
            GameTooltip:Show()
        end
    end)
    header:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return header
end

-- Shares the wheel's visible-only updater (also works with UIParent hidden).
-- Only the ornament light breathes; the wordmark and glass remain stationary.
function Panels.UpdateHeader(header, elapsed)
    local intensity = ns.Anim.Intensity()
    local idle = ns.Anim.Enabled("idle") and intensity > 0
    if idle then header.time = header.time + elapsed end
    if header.sheen then
        header.sheenHost:SetAlpha(0.5 * intensity)
        if idle then
            header.sheenWait = header.sheenWait - elapsed
            if header.sheenWait <= 0 then
                header.sheen:Stop()
                header.sheen:Play()
                header.sheenWait = 8
            end
        else
            Panels.StopHeader(header)
        end
    end
    for i, glint in ipairs(header.glints) do
        local wave = idle and (0.5 + 0.5 * math.sin(header.time * math.pi / 3.5 + i * math.pi)) or 0
        glint:SetAlpha(0.35 + 0.3 * wave * intensity)
    end
end

function Panels.StopHeader(header)
    if header.sheen then header.sheen:Stop() end
    header.sheenWait = 0.8
end

------------------------------------------------------------
-- Reagent strip: rune counts + click hint. Counts may be secret in
-- combat; they go to SetText untouched (FontStrings accept secrets).
------------------------------------------------------------

local function reagentCell(parent, icon)
    local tex = parent:CreateTexture(nil, "ARTWORK")
    tex:SetSize(24, 24)
    tex:SetTexture(icon)
    local text = Skin:Font(parent, 14, "LEFT")
    text:SetPoint("LEFT", tex, "RIGHT", 4, 0)
    return tex, text
end

function Panels.CreateReagentStrip(root)
    local strip = CreateFrame("Frame", nil, root)
    strip:SetSize(Layout.DISC - 20, Layout.STRIP_H)
    strip:SetPoint("BOTTOM", root, "BOTTOM", 0, 4)
    strip.glass = Skin:Pill(strip)
    local top = strip.glass.top or strip

    strip.tIcon, strip.tCount = reagentCell(top, ns.API.ItemIcon(C.ITEM_RUNE_TELEPORTATION) or ns.Media.REAGENT_ICON_TELEPORT)
    strip.pIcon, strip.pCount = reagentCell(top, ns.API.ItemIcon(C.ITEM_RUNE_PORTALS) or ns.Media.REAGENT_ICON_PORTAL)
    strip.tIcon:SetPoint("LEFT", top, "LEFT", 14, 0)
    strip.pIcon:SetPoint("LEFT", strip.tCount, "RIGHT", 14, 0)

    local divider = top:CreateTexture(nil, "ARTWORK")
    divider:SetSize(1, Layout.STRIP_H - 18)
    divider:SetTexture(ns.Media.WHITE)
    divider:SetVertexColor(1, 1, 1, 0.25)
    divider:SetPoint("LEFT", strip.pCount, "RIGHT", 14, 0)
    strip.divider = divider

    local hint = Skin:Font(top, 12, "CENTER")
    hint:SetTextColor(1, 1, 1, 0.7)
    hint:SetText(Panels.ClickHint())
    strip.hint = hint
    return strip
end

-- The strip's hint, left button first, following the swapClicks option.
function Panels.ClickHint()
    if ns.Node.Swapped() then
        return "Left-click: Portal  ·  Right-click: Teleport"
    end
    return "Left-click: Teleport  ·  Right-click: Portal"
end

-- A count that may be secret: a secret goes to SetText untouched (never
-- compared or truth-tested); a readable nil shows "?".
function Panels.SetCount(fontString, raw)
    if not ns.API.Readable(raw) then
        fontString:SetText(raw)
    elseif type(raw) == "number" then
        fontString:SetText(raw)
    else
        fontString:SetText("?")
    end
end

-- state: "required" / "unknown" show counts; "free" shows the hint only.
function Panels.UpdateReagentStrip(strip, reagentState)
    local showCounts = reagentState ~= "free"
    local tRaw, pRaw = ns.Reagents:Counts()
    strip.hint:SetText(Panels.ClickHint())
    for _, region in ipairs({ strip.tIcon, strip.tCount, strip.pIcon, strip.pCount, strip.divider }) do
        region:SetShown(showCounts)
    end
    strip.hint:ClearAllPoints()
    if showCounts then
        Panels.SetCount(strip.tCount, tRaw)
        Panels.SetCount(strip.pCount, pRaw)
        local warn = ns.Colors.WARN
        local tMissing, pMissing = ns.Reagents:IsMissing("teleport"), ns.Reagents:IsMissing("portal")
        strip.tCount:SetTextColor(tMissing and warn[1] or 1, tMissing and warn[2] or 1, tMissing and warn[3] or 1)
        strip.pCount:SetTextColor(pMissing and warn[1] or 1, pMissing and warn[2] or 1, pMissing and warn[3] or 1)
        strip.hint:SetPoint("LEFT", strip.divider, "RIGHT", 14, 0)
        strip.hint:SetPoint("RIGHT", strip, "RIGHT", -14, 0)
    else
        strip.hint:SetPoint("CENTER", strip, "CENTER")
    end
end

------------------------------------------------------------
-- Confirm pill: the grouped-teleport question, on our own glass (never a
-- Blizzard StaticPopup, which addon code would taint). It sits over the
-- hearth orb, the beads and their labels, so it reads as a dialog: a dark,
-- near-opaque card over a scrim that dims the disc while it asks.
--
-- Yes casts the teleport: it is a secure button on the stationary root
-- (pill.yes), laid over the Yes look, with the spell written by the wheel's
-- secure sync. Its look lives on the pill, on the stage, so it fades with
-- the rest of the wheel. No is a plain button. The card only fades in,
-- never scales: the Yes look must stay over the stationary secure Yes.
------------------------------------------------------------

local CONFIRM_W, CONFIRM_H = 340, 92
local CHOICE_W, CHOICE_H, CHOICE_X, CHOICE_BOTTOM = 100, 26, 58, 12
-- The card's body: LibGlass's readable-panel recipe (GLASS-MATERIAL.md),
-- a little more opaque since it sits on the busiest part of the wheel.
local CONFIRM_BODY = { 0.085, 0.095, 0.115, 0.9 }
local CONFIRM_BACKING = { 0.02, 0.02, 0.03, 0.6 }
local SCRIM_ALPHA = 0.6

local function fadeIn(region, duration)
    local group = region:CreateAnimationGroup()
    local fade = group:CreateAnimation("Alpha")
    fade:SetFromAlpha(0)
    fade:SetToAlpha(1)
    fade:SetDuration(duration)
    fade:SetSmoothing("OUT")
    group:SetToFinalAlpha(true)
    return group
end

-- A dark disc over the wheel, under the card: the question is the only
-- bright thing left. It takes no mouse.
local function createScrim(stage, level)
    local scrim = CreateFrame("Frame", nil, stage)
    scrim:SetSize(Layout.DISC, Layout.DISC)
    scrim:SetPoint("CENTER", stage, "CENTER", 0, Layout.DISC_Y)
    scrim:SetFrameLevel(level)
    scrim:EnableMouse(false)
    local shade = Skin:RoundTexture(scrim, "BACKGROUND")
    shade:SetTexture(ns.Media.WHITE)
    shade:SetVertexColor(0, 0, 0, SCRIM_ALPHA)
    scrim.shade = shade
    scrim.fade = fadeIn(scrim, 0.15)
    scrim:Hide()
    return scrim
end

local function choiceLook(parent, pill, label, x)
    local look = CreateFrame("Frame", nil, parent)
    look:SetSize(CHOICE_W, CHOICE_H)
    look:SetPoint("BOTTOM", pill, "BOTTOM", x, CHOICE_BOTTOM)
    look:EnableMouse(false)
    look.glass = Skin:Pill(look)
    local fs = Skin:Font(look.glass.top or look, 13, "CENTER")
    fs:SetPoint("CENTER")
    fs:SetText(label)
    look.label = fs
    return look
end

local function hoverLabel(fs, on)
    if on then
        fs:SetTextColor(0.7, 0.85, 1)
    else
        fs:SetTextColor(1, 1, 1)
    end
end

--   onCast: after a left click on Yes (the secure cast has run)
--   onNo:   after a click on No
function Panels.CreateConfirm(stage, root, onCast, onNo)
    local pill = CreateFrame("Frame", nil, stage)
    pill:SetSize(CONFIRM_W, CONFIRM_H)
    pill:SetPoint("CENTER", stage, "CENTER", 0, Layout.DISC_Y)
    pill:SetFrameLevel(stage:GetFrameLevel() + 60)
    pill:EnableMouse(true) -- a click on the text never reaches the hearth orb below
    pill.scrim = createScrim(stage, stage:GetFrameLevel() + 55)
    pill.glass = Skin:Pill(pill)
    local body = CONFIRM_BODY
    Skin:SetBodyTint(pill.glass, body[1], body[2], body[3], body[4])
    Skin:SetWash(pill.glass, 0)
    if pill.glass.mask then
        -- Under the tint (BACKGROUND -6): the recipe's extra backing.
        local backing = pill:CreateTexture(nil, "BACKGROUND", nil, -7)
        backing:SetAllPoints(pill)
        backing:SetTexture(ns.Media.WHITE)
        local c = CONFIRM_BACKING
        backing:SetVertexColor(c[1], c[2], c[3], c[4])
        backing:AddMaskTexture(pill.glass.mask)
        pill.backing = backing
    end
    local top = pill.glass.top or pill
    pill.subtitle = Skin:Font(top, 12, "CENTER")
    pill.subtitle:SetPoint("TOP", 0, -10)
    pill.subtitle:SetWidth(CONFIRM_W - 24)
    pill.subtitle:SetTextColor(1, 1, 1, 0.65)
    pill.text = Skin:Font(top, 15, "CENTER")
    pill.text:SetPoint("TOP", pill.subtitle, "BOTTOM", 0, -4)
    pill.text:SetWidth(CONFIRM_W - 24)
    pill.fade = fadeIn(pill, 0.15)
    pill:SetScript("OnShow", function(self)
        self.scrim:Show()
        if ns.Anim.Enabled() then
            self.fade:Play()
            self.scrim.fade:Play()
        end
    end)
    pill:SetScript("OnHide", function(self)
        self.fade:Stop()
        self.scrim.fade:Stop()
        self.scrim:Hide()
    end)

    local yesLook = choiceLook(top, pill, YES or "Yes", -CHOICE_X)
    -- Yes is the teleport: the teleport's colour, faintly.
    local tc = ns.Colors.TELEPORT
    Skin:SetBodyTint(yesLook.glass, tc[1], tc[2], tc[3], 0.35)
    local yes = ns.SecureAction.Create(root)
    yes:SetSize(CHOICE_W, CHOICE_H)
    -- Same spot as yesLook, but anchored to the root: secure buttons never
    -- follow the animated stage.
    yes:SetPoint("CENTER", root, "CENTER", -CHOICE_X,
        Layout.DISC_Y - CONFIRM_H / 2 + CHOICE_BOTTOM + CHOICE_H / 2)
    yes:SetFrameLevel(pill:GetFrameLevel() + 20)
    yes:SetScript("OnEnter", function() hoverLabel(yesLook.label, true) end)
    yes:SetScript("OnLeave", function() hoverLabel(yesLook.label, false) end)
    yes:SetScript("PostClick", function(_, mouseButton, down)
        if down or mouseButton ~= "LeftButton" then return end
        onCast()
    end)
    yes:Hide()
    pill.yes, pill.yesLook = yes, yesLook

    local no = CreateFrame("Button", nil, top)
    no:SetSize(CHOICE_W, CHOICE_H)
    no:SetPoint("BOTTOM", pill, "BOTTOM", CHOICE_X, CHOICE_BOTTOM)
    local noLook = choiceLook(no, pill, NO or "No", CHOICE_X)
    no:SetScript("OnClick", onNo)
    no:SetScript("OnEnter", function() hoverLabel(noLook.label, true) end)
    no:SetScript("OnLeave", function() hoverLabel(noLook.label, false) end)
    pill.no = no

    pill:Hide()
    return pill
end

------------------------------------------------------------
-- Info pill: the hovered node's actions, outside the disc on its side.
------------------------------------------------------------

function Panels.CreateInfoPill(root)
    local pill = CreateFrame("Frame", nil, root)
    pill:SetSize(250, 52)
    pill:SetFrameLevel(root:GetFrameLevel() + 40)
    pill:SetClampedToScreen(true)
    pill.glass = Skin:Pill(pill)
    local top = pill.glass.top or pill
    pill.line1 = Skin:Font(top, 13, "LEFT")
    pill.line1:SetPoint("TOPLEFT", 12, -9)
    pill.line1:SetPoint("RIGHT", -12, 0)
    pill.line2 = Skin:Font(top, 13, "LEFT")
    pill.line2:SetPoint("TOPLEFT", pill.line1, "BOTTOMLEFT", 0, -4)
    pill.line2:SetPoint("RIGHT", -12, 0)
    pill:Hide()
    return pill
end

local function hex(color)
    return string.format("|cff%02x%02x%02x", color[1] * 255, color[2] * 255, color[3] * 255)
end

-- Show the pill for `node` (side-aware) with its two action lines.
-- The pill's width: its longer line's own width (the reagent count on the
-- portal line made it overflow 250 px), between INFO_MIN_W and INFO_MAX_W.
local INFO_MIN_W, INFO_MAX_W, INFO_PAD = 250, 440, 24
-- The larger of the unbounded width (not clipped by the anchors) and the
-- rendered one.
local function textWidth(fs)
    local widest = 0
    for _, method in ipairs({ "GetUnboundedStringWidth", "GetStringWidth" }) do
        local fn = fs[method]
        local ok, w = false, nil
        if type(fn) == "function" then ok, w = pcall(fn, fs) end
        if ok and type(w) == "number" and w > widest then widest = w end
    end
    return widest
end

-- Would the pill, put on `side` of the node `gap` px away, stay on screen?
-- Measured from the node's stationary button, in the pill's own scale (the
-- pill and the buttons share the root). True when anything is unknown.
local function fitsOnScreen(pill, node, side, gap)
    local s, us = pill:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local left, right = node.button:GetLeft(), node.button:GetRight()
    local screenL, screenR = UIParent:GetLeft(), UIParent:GetRight()
    if not (left and right and screenL and screenR and s and us and s > 0) then
        return true
    end
    screenL, screenR = screenL * us / s, screenR * us / s
    local w = pill:GetWidth()
    if side == "RIGHT" then
        return right + gap + w <= screenR
    end
    return left - gap - w >= screenL
end

-- The pill's text and its size for that text. Every hover sets both: the
-- pill is shared, so a size left from another node's text never carries
-- over (the hearth orb's after a long portal line, Codex, #55).
function Panels.SetInfoText(pill, lines)
    pill.line1:SetText(lines[1] or "")
    pill.line2:SetText(lines[2] or "")
    local h = (lines[2] and lines[2] ~= "") and 52 or 32
    local w = math.max(textWidth(pill.line1), textWidth(pill.line2)) + INFO_PAD + 2
    pill:SetSize(math.max(INFO_MIN_W, math.min(INFO_MAX_W, math.ceil(w))), h)
end

function Panels.ShowInfo(pill, node, discCenter, lines)
    Panels.SetInfoText(pill, lines)
    pill:ClearAllPoints()
    -- Its side of the disc, unless it would leave the screen there and fits
    -- on the other: a large wheel scale put Karazhan's pill past the right
    -- edge (owner, UI scale 1.25). Clamped to the screen as a backstop.
    local clockSide = Layout.Side(node.clock or 0)
    local side = clockSide == "LEFT" and "LEFT" or "RIGHT"
    local gap = (clockSide == "LEFT" or clockSide == "RIGHT") and 30 or 24
    local other = side == "LEFT" and "RIGHT" or "LEFT"
    if not fitsOnScreen(pill, node, side, gap) and fitsOnScreen(pill, node, other, gap) then
        side = other
    end
    if side == "LEFT" then
        pill:SetPoint("RIGHT", node.button, "LEFT", -gap, 0)
    else
        pill:SetPoint("LEFT", node.button, "RIGHT", gap, 0)
    end
    pill.side = side
    pill:Show()
end

------------------------------------------------------------
-- Scroll picker (#59): join a party member with a Scroll of Liminal Passage.
-- A compact glass panel beside the scroll's node: a header with a close
-- button, one row per other party member (class icon, class-coloured name),
-- the requirement, and Travel. Picking a row uses nothing: only Travel does.
-- Travel's look lives here; the secure button that uses the scroll is the
-- wheel's own (on the stationary root, laid over the look), as the grouped
-- confirmation's Yes is. Readable body: the confirmation card's recipe.
------------------------------------------------------------

local PICK_W, PICK_PAD, ROW_H, ROW_GAP, PICK_ROWS = 250, 10, 36, 4, 4
local TRAVEL_W, TRAVEL_H = 190, 26
local HINT_LINES, HINT_LINE_H = 3, 14
local NOTE_LINES = 3

-- The note's height: one line, up to NOTE_LINES when it wraps.
local function noteHeight(p)
    return math.min(NOTE_LINES * HINT_LINE_H, math.max(HINT_LINE_H, p.note:GetStringHeight() or 0))
end
Panels.PICK_ROWS = PICK_ROWS

local function scrollColor(a)
    local c = ns.Colors.SCROLL
    return c[1], c[2], c[3], a
end

-- The class icon from FrameXML's circle sheet, when the client has it.
local function setClassIcon(tex, classFile)
    local coords = rawget(_G, "CLASS_ICON_TCOORDS")
    local tc = classFile and type(coords) == "table" and coords[classFile]
    if tc then
        tex:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
        tex:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
        tex:Show()
    else
        tex:Hide()
    end
end

local function classRGB(classFile)
    local cc = rawget(_G, "C_ClassColor")
    if classFile and cc and cc.GetClassColor then
        local ok, color = pcall(cc.GetClassColor, classFile)
        if ok and color and color.r then return color.r, color.g, color.b end
    end
    return 1, 1, 1
end

local function newRow(p, i)
    local row = CreateFrame("Button", nil, p.content)
    row:SetSize(PICK_W - 2 * PICK_PAD, ROW_H)
    row:SetPoint("TOPLEFT", p.hint, "BOTTOMLEFT", 0, -6 - (i - 1) * (ROW_H + ROW_GAP))
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetTexture(ns.Media.WHITE)
    row.edge = row:CreateTexture(nil, "BORDER")
    row.edge:SetPoint("TOPLEFT")
    row.edge:SetPoint("BOTTOMLEFT")
    row.edge:SetWidth(2)
    row.edge:SetTexture(ns.Media.WHITE)
    row.edge:SetVertexColor(scrollColor(0.9))
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(22, 22)
    row.icon:SetPoint("LEFT", 8, 0)
    row.name = Skin:Font(row, 13, "LEFT")
    row.name:SetPoint("TOPLEFT", 38, -4)
    row.name:SetPoint("RIGHT", -28, 0)
    row.class = Skin:Font(row, 11, "LEFT")
    row.class:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -1)
    row.class:SetTextColor(1, 1, 1, 0.55)
    row.check = row:CreateTexture(nil, "OVERLAY")
    row.check:SetSize(18, 18)
    row.check:SetPoint("RIGHT", -6, 0)
    row.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    row.check:SetVertexColor(scrollColor(1))
    row:SetScript("OnClick", function(self)
        if self.member and self.member.online and p.onPick then p.onPick(self.member.guid) end
        if self.host and p.onPickHost then p.onPickHost(self.host.name) end
    end)
    row:SetScript("OnEnter", function(self) self.hovered = true Panels.PaintRow(self, p.selected) end)
    row:SetScript("OnLeave", function(self) self.hovered = false Panels.PaintRow(self, p.selected) end)
    return row
end

-- A row's look: restrained teal and a check when selected, quieter offline.
-- A row is a party member (selected by GUID) or a listed host (#64,
-- selected by name).
function Panels.PaintRow(row, selected)
    local m, h = row.member, row.host
    local on = (m and selected == m.guid) or (h and selected == h.name)
    local live = (m and m.online) or h
    if on then
        row.bg:SetVertexColor(scrollColor(0.22))
    else
        row.bg:SetVertexColor(1, 1, 1, row.hovered and live and 0.08 or 0.035)
    end
    row.edge:SetShown(on and true or false)
    row.check:SetShown(on and true or false)
    row:SetAlpha(m and not m.online and 0.45 or 1)
end

--   onPick(guid), onClose(): the wheel's handlers.
-- handlers: onPick(guid), onClose(), and for the Find view (#64)
-- onView(view), onPickHost(name), onAction(), findState() -> its state.
function Panels.CreateScrollPicker(root, onPick, onClose, handlers)
    handlers = handlers or {}
    local p = CreateFrame("Frame", nil, root)
    p:SetSize(PICK_W, 200)
    p:SetFrameLevel(root:GetFrameLevel() + 70)
    p:EnableMouse(true) -- clicks on the panel never reach the wheel below
    p:SetClampedToScreen(true)
    p.onPick, p.onClose = onPick, onClose
    p.onView, p.onPickHost, p.onAction, p.findState = handlers.onView, handlers.onPickHost, handlers.onAction,
        handlers.findState
    p.view, p.offset = "party", 0
    p.glass = Skin:Pill(p)
    local body = CONFIRM_BODY
    Skin:SetBodyTint(p.glass, body[1], body[2], body[3], body[4])
    Skin:SetWash(p.glass, 0)
    if p.glass.mask then
        local backing = p:CreateTexture(nil, "BACKGROUND", nil, -7)
        backing:SetAllPoints(p)
        backing:SetTexture(ns.Media.WHITE)
        local c = CONFIRM_BACKING
        backing:SetVertexColor(c[1], c[2], c[3], c[4])
        backing:AddMaskTexture(p.glass.mask)
    end
    if p.glass.rim then Skin:SetRimColor(p.glass, scrollColor(0.55)) end
    local content = p.glass.top or p
    p.content = content

    p.title = Skin:Font(content, 15, "LEFT")
    p.title:SetPoint("TOPLEFT", PICK_PAD + 2, -10)
    p.title:SetText("Join party member")
    local close = CreateFrame("Button", nil, content)
    close:SetSize(18, 18)
    close:SetPoint("TOPRIGHT", -8, -8)
    local x = Skin:Font(close, 14, "CENTER")
    x:SetPoint("CENTER", 0, 1)
    x:SetText("×")
    x:SetTextColor(1, 1, 1, 0.6)
    close:SetScript("OnEnter", function() x:SetTextColor(1, 1, 1, 1) end)
    close:SetScript("OnLeave", function() x:SetTextColor(1, 1, 1, 0.6) end)
    close:SetScript("OnClick", function() if p.onClose then p.onClose() end end)
    p.close = close
    -- The view switch (#64): "Find a host" in the Party view, "Party" in the
    -- Find view. Hidden when the network can't be used (no library, preview).
    local switch = CreateFrame("Button", nil, content)
    switch:SetSize(80, 18)
    switch:SetPoint("RIGHT", close, "LEFT", -4, 0)
    switch.label = Skin:Font(switch, 11, "RIGHT")
    switch.label:SetPoint("RIGHT")
    switch.label:SetTextColor(scrollColor(0.95))
    switch:SetScript("OnEnter", function(self) self.label:SetTextColor(1, 1, 1, 1) end)
    switch:SetScript("OnLeave", function(self) self.label:SetTextColor(scrollColor(0.95)) end)
    switch:SetScript("OnClick", function()
        if p.onView then p.onView(p.view == "find" and "party" or "find") end
    end)
    p.switch = switch
    -- More than PICK_ROWS hosts: the mouse wheel pages through them.
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, delta)
        if p.view ~= "find" then return end
        p.offset = math.max(0, (p.offset or 0) - delta)
        if p.onScroll then p.onScroll() end
    end)

    p.hint = Skin:Font(content, 11, "LEFT")
    p.hint:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -6)
    p.hint:SetWidth(PICK_W - 2 * PICK_PAD)
    p.hint:SetTextColor(1, 1, 1, 0.6)
    -- The game's refusal can be long: it wraps (LibGlass's fonts don't), up to
    -- HINT_LINES, and the panel grows with it (#63: the owner saw it cut).
    p.hint:SetWordWrap(true)
    p.hint:SetMaxLines(HINT_LINES)
    p.hint:SetJustifyV("TOP")

    p.rows = {}
    for i = 1, PICK_ROWS do p.rows[i] = newRow(p, i) end

    p.note = Skin:Font(content, 11, "CENTER")
    p.note:SetWidth(PICK_W - 2 * PICK_PAD)
    p.note:SetTextColor(1, 1, 1, 0.6)
    -- Find a host's privacy note takes up to three lines: it wraps (LibGlass's fonts
    -- don't), and the panel sizes to it (the owner saw it cut, #64).
    p.note:SetWordWrap(true)
    p.note:SetMaxLines(NOTE_LINES)
    p.note:SetText("Both players must be resting at an inn or city.")

    local look = CreateFrame("Frame", nil, content)
    look:SetSize(TRAVEL_W, TRAVEL_H)
    look:EnableMouse(false)
    look.glass = Skin:Pill(look)
    look.label = Skin:Font(look.glass.top or look, 13, "CENTER")
    look.label:SetPoint("CENTER")
    p.travelLook = look
    p.uses = Skin:Font(content, 10, "CENTER")
    p.uses:SetTextColor(1, 1, 1, 0.55)
    p.uses:SetText("Uses 1 scroll")
    -- The Find view's action (Ask, Cancel, Leave group): a plain button laid
    -- over Travel's look. Travel's secure button is cleared and hidden in that
    -- view (Roulette:SyncSecure), so the two never share the spot.
    local action = CreateFrame("Button", nil, content)
    action:SetAllPoints(look)
    action:SetScript("OnClick", function() if p.onAction then p.onAction() end end)
    action:Hide()
    p.action = action
    p:Hide()
    return p
end

-- A listed host's line under their name: town, district, and how long
-- they've been listed.
local function hostWhere(h)
    local parts = {}
    -- In the player's own zone: "Here" (listed last, Net:ViewHosts).
    if h.here then parts[#parts + 1] = "Here"
    elseif h.zone and h.zone ~= "" then parts[#parts + 1] = h.zone end
    if h.subzone and h.subzone ~= "" then parts[#parts + 1] = h.subzone end
    local since = tonumber(h.since)
    if since then
        local mins = math.max(0, math.floor((time() - since) / 60))
        parts[#parts + 1] = mins < 1 and "just now" or (mins .. " min")
    end
    return table.concat(parts, " · ")
end
Panels.HostWhere = hostWhere

local CONNECTION_TEXT = {
    joining = "Joining the network…",
    slots = "No free chat channel for the network",
    idle = "Joining the network…",
    password = "The network's channel is locked",
    banned = "Shut out of the network's channel",
    left = "Joining the network…",
    nolib = "The network isn't available",
}

-- The Find view (#64): hosts listed on the shared network, Ask, the trip's
-- state. `f` is Roulette's state: { hosts, selected (name), trip,
-- connected, connWhy, blocker, hint, actionLabel, actionLive }.
function Panels.UpdateHostPicker(p, r, f)
    p.title:SetText("Find a host")
    p.switch.label:SetText("Party")
    -- The rows' hover repaints read p.selected: the view's own (Codex, #74).
    p.selected = f.selected
    local hosts = f.hosts or {}
    local maxOffset = math.max(0, #hosts - PICK_ROWS)
    p.offset = math.min(p.offset or 0, maxOffset)
    local hint = f.hint
    if not hint then
        if not f.connected then
            hint = CONNECTION_TEXT[f.connWhy or "joining"] or ("The network is unavailable (" .. tostring(f.connWhy) .. ")")
        elseif #hosts == 0 then
            -- Not before the hosts had time to reply to our query.
            if f.looking then
                hint = "Looking for hosts…"
            elseif (f.hiddenHere or 0) > 0 then
                -- The option hid them: say so, not "no one".
                hint = "Only hosts in " .. (f.here or "this zone") .. " (hidden in options)"
            else
                hint = "No one is listed right now"
            end
        else
            hint = "Choose a host (" .. #hosts .. " listed" .. (maxOffset > 0 and ", scroll for more" or "") .. ")"
        end
    end
    p.hint:SetText(hint)
    p.hint:SetTextColor(1, 1, 1, f.warn and 1 or 0.8)
    if f.warn then local w = ns.Colors.WARN p.hint:SetTextColor(w[1], w[2], w[3], 1) end

    local shown = math.min(#hosts - p.offset, PICK_ROWS)
    for i, row in ipairs(p.rows) do
        local h = hosts[p.offset + i]
        row.member, row.host = nil, h
        if h then
            setClassIcon(row.icon, h.class)
            row.name:SetText(h.name or h.full or "?")
            row.name:SetTextColor(classRGB(h.class))
            row.class:SetText(hostWhere(h))
            row:Show()
        else
            row:Hide()
        end
        Panels.PaintRow(row, f.selected)
    end
    shown = math.max(shown, 0)
    local rowsH = shown > 0 and (shown * ROW_H + (shown - 1) * ROW_GAP) or 0
    p.note:SetText("Lists hosts anywhere. Browsing joins a shared hidden channel; Ask tells that host where you are, your level and class.")
    p.note:ClearAllPoints()
    p.note:SetPoint("TOP", p.hint, "BOTTOM", 0, -(rowsH + 14))
    p.note:SetPoint("LEFT", p, "LEFT", PICK_PAD, 0)
    p.travelLook:ClearAllPoints()
    p.travelLook:SetPoint("TOP", p.note, "BOTTOM", 0, -8)
    p.travelLook:SetPoint("LEFT", p, "LEFT", (PICK_W - TRAVEL_W) / 2, 0)
    p.uses:ClearAllPoints()
    p.uses:SetPoint("TOP", p.travelLook, "BOTTOM", 0, -3)
    p.uses:SetText(f.caption or "")

    local live = f.actionLive and true or false
    p.travelLook.label:SetText(f.actionLabel or "Ask")
    Skin:SetBodyTint(p.travelLook.glass, scrollColor(live and 0.45 or 0.12))
    p.travelLook.label:SetTextColor(1, 1, 1, live and 1 or 0.45)
    p.travelLook:SetAlpha(live and 1 or 0.7)
    p.action:SetShown(true)
    p.action:EnableMouse(live)
    p.live = false -- Travel is never live in this view
    local hintH = math.min(HINT_LINES * HINT_LINE_H, math.max(HINT_LINE_H, p.hint:GetStringHeight() or 0))
    p.hint:SetHeight(hintH)
    local noteH = noteHeight(p)
    p.note:SetHeight(noteH)
    -- No caption under the action, no room for one.
    local captionH = (f.caption and f.caption ~= "") and (3 + 12) or 0
    p:SetHeight(10 + 18 + 6 + hintH + 6 + rowsH + 14 + noteH + 8 + TRAVEL_H + captionH + 10)
    return false
end

-- Fill the picker from the scroll's state (Scroll:Resolve) and the selected
-- member's GUID; returns whether Travel is live. `refusal` is the game's own
-- answer to the last Travel, shown in place of the hint until the next one.
function Panels.UpdateScrollPicker(p, r, selected, refusal)
    if p.view == "find" and p.findState then
        return Panels.UpdateHostPicker(p, r, p.findState())
    end
    p.title:SetText("Join party member")
    p.switch.label:SetText(p.findState and p.findState("available") and "Find a host" or "")
    p.switch:SetShown(p.findState ~= nil and p.findState("available") == true)
    p.action:Hide()
    p.note:SetText("Both players must be resting at an inn or city.")
    p.uses:SetText("Uses 1 scroll")
    for _, row in ipairs(p.rows) do row.host = nil end
    p.selected = selected
    local members = r.members or {}
    local hint
    if r.state == "none" then hint = "No scrolls in bags"
    elseif r.state == "noparty" then hint = "Join a party to use"
    elseif r.state == "notresting" then hint = r.detail or r.reason or "Requires an inn or city"
    elseif r.state == "cooldown" then hint = r.reason
    else hint = "Choose a party member" end
    if refusal then
        local w = ns.Colors.WARN
        p.hint:SetText(refusal)
        p.hint:SetTextColor(w[1], w[2], w[3], 1)
    else
        p.hint:SetText(hint)
        p.hint:SetTextColor(1, 1, 1, r.state == "ready" and 0.6 or 0.8)
    end

    local shown = math.min(#members, PICK_ROWS)
    local chosen
    for i, row in ipairs(p.rows) do
        local m = members[i]
        row.member = m
        if m then
            setClassIcon(row.icon, m.classFile)
            row.name:SetText(m.name)
            row.name:SetTextColor(classRGB(m.classFile))
            row.class:SetText(m.online and (m.className or "") or "Offline")
            if selected == m.guid then chosen = m end
            row:Show()
        else
            row:Hide()
        end
        Panels.PaintRow(row, selected)
    end
    local rowsH = shown > 0 and (shown * ROW_H + (shown - 1) * ROW_GAP) or 0
    p.note:ClearAllPoints()
    p.note:SetPoint("TOP", p.hint, "BOTTOM", 0, -(rowsH + 14))
    p.note:SetPoint("LEFT", p, "LEFT", PICK_PAD, 0)
    p.travelLook:ClearAllPoints()
    p.travelLook:SetPoint("TOP", p.note, "BOTTOM", 0, -8)
    p.travelLook:SetPoint("LEFT", p, "LEFT", (PICK_W - TRAVEL_W) / 2, 0)
    p.uses:ClearAllPoints()
    p.uses:SetPoint("TOP", p.travelLook, "BOTTOM", 0, -3)

    -- Never live in preview: nothing is used then (Codex, #60).
    local live = r.state == "ready" and chosen ~= nil and chosen.online and not r.preview
    -- "Travel to First Surname", else the first name alone when the full one
    -- doesn't fit the button, else "Travel" (the row shows who is chosen).
    local label = p.travelLook.label
    label:SetText(chosen and ("Travel to " .. chosen.name) or "Travel")
    if chosen and label:GetStringWidth() > TRAVEL_W - 16 then
        label:SetText("Travel to " .. (chosen.name:match("^(%S+)") or chosen.name))
        if label:GetStringWidth() > TRAVEL_W - 16 then label:SetText("Travel") end
    end
    Skin:SetBodyTint(p.travelLook.glass, scrollColor(live and 0.45 or 0.12))
    p.travelLook.label:SetTextColor(1, 1, 1, live and 1 or 0.45)
    p.travelLook:SetAlpha(live and 1 or 0.7)
    p.live = live
    -- Title, hint (one to HINT_LINES lines), rows, the note (one to NOTE_LINES
    -- lines), Travel and its caption.
    local hintH = math.min(HINT_LINES * HINT_LINE_H, math.max(HINT_LINE_H, p.hint:GetStringHeight() or 0))
    p.hint:SetHeight(hintH)
    local noteH = noteHeight(p)
    p.note:SetHeight(noteH)
    p:SetHeight(10 + 18 + 6 + hintH + 6 + rowsH + 14 + noteH + 8 + TRAVEL_H + 3 + 12 + 10)
    return live
end

-- Beside the scroll's node, toward the room on screen: its left by default
-- (the node sits at the wheel's lower left), else its right. The panel's
-- bottom sits level with the bead's top.
function Panels.PlaceScrollPicker(p, node)
    p:ClearAllPoints()
    local side = fitsOnScreen(p, node, "LEFT", 6) and "LEFT" or "RIGHT"
    if side == "LEFT" then
        p:SetPoint("BOTTOMRIGHT", node.button, "TOPLEFT", 6, -10)
    else
        p:SetPoint("BOTTOMLEFT", node.button, "TOPRIGHT", -6, -10)
    end
    p.side = side
end

-- Lay a secure button exactly over a look inside the panel, anchored to the
-- stationary root (secure buttons never follow other frames). Out of combat.
function Panels.AlignSecure(secure, look, root)
    if InCombatLockdown() then return false end
    local x, y = look:GetCenter()
    local rx, ry = root:GetCenter()
    if not (x and y and rx and ry) then return false end
    local w, h = look:GetSize()
    secure:SetSize(w, h)
    secure:ClearAllPoints()
    secure:SetPoint("CENTER", root, "CENTER", x - rx, y - ry)
    return true
end

Panels.Hex = hex
