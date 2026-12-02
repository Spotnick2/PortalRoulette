-- The glass reskin must keep drag-to-macro behavior, action-bar visibility,
-- and the shared entry-point icon. Macro APIs are listed in
-- the 70205 dump; these fakes record their existing call contract.
dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local customIcon = "Interface\\AddOns\\PortalRoulette\\Media\\Launcher\\Portal_256.tga"
local macro = { name = "Portal Roulette", icon = customIcon, body = "/pr" }
local nativeIcon = 5929586 -- the chosen Forever macro icon
WoW.spells[10059] = { name = "Portal: Stormwind", icon = 135748 }
local edits, picked, placed = 0, nil, false
local macroIndex, reorder, refusePickup, createFails = 121, false, false, false
function GetMacroIndexByName() return macro and macroIndex or 0 end
function GetMacroInfo() if macro then return macro.name, macro.icon, macro.body end end
function CreateMacro(name, icon, body)
    if createFails then error("no free macro slots") end
    macro = { name = name, icon = icon, body = body }
    return macroIndex
end
function EditMacro(index, name, icon, body, ...)
    assert(select("#", ...) == 0, "use the current four-argument EditMacro contract")
    edits = edits + 1
    macro.name, macro.icon, macro.body = name or macro.name, icon or macro.icon, body or macro.body
    if reorder then macroIndex = 122 end
    return macroIndex
end
function PickupMacro(index)
    -- Owner reproduced this in Blizzard's macro UI too: an unset icon
    -- prevents pickup. Assigning a native icon makes that macro draggable.
    if not refusePickup and type(macro.icon) == "number" and macro.icon > 0 then picked = index end
end
function GetCursorInfo() if picked then return "macro", picked end end
function GetActionInfo(slot) if placed and slot == 10 then return "macro", 121 end end

local ns = H.loadAddon()
local L = ns.LauncherButton
local button = L.button
eq(macro.icon, nativeIcon, "existing custom macro icon is repaired with a native file ID")
eq(macro.body, "/pr", "icon migration preserves macro body")
eq(button.art:GetTexture(), ns.Media.LAUNCHER_PORTAL, "launcher uses clear portal artwork")
check(button:IsShown(), "unplaced launcher is visible")
button:GetScript("OnDragStart")(button)
eq(picked, 121, "drag picks up a macro for the action bar")
eq(macro.body, "/pr", "dragged macro still opens the wheel")
eq(edits, 1, "dragging an already-prepared macro does not edit it again")
local wasOpen = ns.Roulette.open
button:GetScript("OnDragStop")(button)
button:GetScript("OnClick")(button, "LeftButton")
eq(ns.Roulette.open, wasOpen, "drag release cannot open the wheel and hide action bars")
placed = true
L:RefreshVisibility()
check(not button:IsShown() and not L.prompt:IsShown(), "placing the macro hides launcher and prompt")
placed = false
L:RefreshVisibility()
check(button:IsShown(), "removing macro from bars restores launcher")
-- The "Show the launcher button" option (CurseForge request, #30).
eq(ns.db.showLauncher, true, "the launcher is shown by default")
ns.db.showLauncher = false
ns.Options.OnChanged("showLauncher")
check(not button:IsShown() and not L.prompt:IsShown(), "turning the launcher off hides it and its prompt")
L:RefreshVisibility()
check(not button:IsShown(), "the macro checks keep an unwanted launcher hidden")
local other = CreateFrame("Button", nil, UIParent)
GameTooltip:SetOwner(other)
GameTooltip:Show()
L:RefreshVisibility()
check(GameTooltip:IsShown(), "a hidden launcher leaves another frame's tooltip alone")
GameTooltip:Hide()
ns.db.showLauncher = true
ns.Options.OnChanged("showLauncher")
check(button:IsShown(), "turning the launcher back on shows it")
macro = nil
L:PickupLauncherMacro()
eq(macro.icon, nativeIcon, "new macro uses a resolved native icon")
eq(picked, 121, "new macro can be dragged")

macro.body, macro.icon = "/say custom", 134414
L:RefreshExistingMacro()
eq(macro.icon, 134414, "login refresh leaves customized macros alone")
macro.body = "/pr"
L:RefreshExistingMacro()
L:PickupLauncherMacro()
eq(macro.icon, 134414, "login and drag preserve a manually chosen native icon")
macro.icon = 0
WoW.combat = true
local before = edits
L:RefreshExistingMacro()
L:PickupLauncherMacro()
eq(edits, before, "no macro edit in combat")
WoW.combat = false
WoW.fire("PLAYER_REGEN_ENABLED")
eq(macro.icon, nativeIcon, "deferred missing-icon repair runs after combat")
macro.icon = nil
L:PickupLauncherMacro()
eq(macro.icon, nativeIcon, "nil macro icon is repaired before pickup")
WoW.spells[10059] = nil
eq(L:GetDesiredMacroIcon(), 5929586, "the macro icon does not depend on any spell being cached")
WoW.spells[10059] = { name = "Portal: Stormwind", icon = 135748 }

L:ApplyTheme()
eq(button.art:GetTexture(), ns.Media.LAUNCHER_PORTAL, "the launcher keeps the portal art")
button:GetScript("OnEnter")(button)
check(button.highlight:GetAlpha() > 0, "hover adds glass light")
button:GetScript("OnLeave")(button)
eq(button.highlight:GetAlpha(), 0, "leaving clears glass light")
eq(button.art:GetTexture(), ns.Media.LAUNCHER_PORTAL, "hover preserves icon identity")

macro.icon, reorder = customIcon, true
L:PickupLauncherMacro()
eq(picked, 122, "pickup uses the index returned after a macro edit")
picked, refusePickup = nil, true
L:PickupLauncherMacro()
check(H.messagesMatching("did not put.*cursor") > 0, "silent pickup refusal gives actionable feedback")
refusePickup, createFails, macro = false, true, nil
L:PickupLauncherMacro()
check(H.messagesMatching("Macro slots may be full") > 0, "macro capacity failure is handled")
createFails = false

check(not button.attention:IsMouseEnabled(), "blue decoration cannot intercept dragging")
-- The placement hint always uses Blizzard's yellow spell alert when the client
-- has its template, as the kit's stub has since WowTestKit #113.
check(button.spellAlert and button.spellAlert:IsShown() and not button.attention:IsShown(),
    "placement hint shows the yellow spell alert")
ns.db.actionBarPromptDismissed = true
L:RefreshPromptVisibility()
check(not button.attention:IsShown() and not button.attentionPulse:IsPlaying(), "dismissing hint stops attention")
check(not button.spellAlert:IsShown(), "dismissing hint hides the yellow spell alert")
button:GetScript("OnEnter")(button)
check(button.attentionPulse:IsPlaying(), "hover tooltip brings back attention")
ns.db.animationsEnabled = false
L:ApplySettings()
check(button.attention:IsShown() and not button.attentionPulse:IsPlaying(), "master off leaves static attention")
button:Hide()
check(not button.attentionPulse:IsPlaying(), "hiding launcher stops its animation")

-- Minimal dependency fakes let us inspect the broker's actual payload.
local broker = LibStub:NewLibrary("LibDataBroker-1.1", 1)
function broker:NewDataObject(_, obj) return obj end
local dbicon = LibStub:NewLibrary("LibDBIcon-1.0", 1)
function dbicon:Register() end
function dbicon:Show() end
function dbicon:Hide() end
ns.Minimap:Initialize()
eq(ns.Minimap.object.icon, ns.Media.LAUNCHER_PORTAL, "minimap shares the portal artwork")

-- The client may hand the saved icon back in another spelling (case,
-- slashes) or as the question mark: still repaired.
macro = { name = "Portal Roulette", icon = "interface/addons/portalroulette/media/launcher/portal_256", body = "/pr" }
L:RefreshExistingMacro()
eq(macro.icon, nativeIcon, "a differently spelled addon icon path is repaired")
macro.icon = 134400
L:RefreshExistingMacro()
eq(macro.icon, nativeIcon, "a question-mark icon on our /pr macro is repaired")
macro.icon, macro.body = 134400, "/say mine"
L:RefreshExistingMacro()
eq(macro.icon, 134400, "someone else's macro body is never touched")

-- Macros not loaded at login: the repair runs again on UPDATE_MACROS.
macro = { name = "Portal Roulette", icon = customIcon, body = "/pr" }
local loaded = false
local realIndex = GetMacroIndexByName
GetMacroIndexByName = function() return loaded and realIndex() or 0 end
L:RefreshExistingMacro()
eq(macro.icon, customIcon, "nothing to repair before macros load")
loaded = true
WoW.fire("UPDATE_MACROS")
eq(macro.icon, nativeIcon, "repaired once UPDATE_MACROS arrives")
GetMacroIndexByName = realIndex

-- The previous default (Portal: Stormwind's texture) upgrades to the new icon.
macro = { name = "Portal Roulette", icon = 135748, body = "/pr" }
L:RefreshExistingMacro()
eq(macro.icon, nativeIcon, "the old default icon is upgraded")

-- The rune count on the action bar (#52): "#show item:<rune>" above /pr,
-- the icon kept (docs/FOREVER-PROBE.md, run 5).
local TELEPORT_BODY, PORTAL_BODY = "#show item:17031\n/pr", "#show item:17032\n/pr"
eq(ns.db.actionBarCount, "off", "the action-bar count is off by default")
macro = { name = "Portal Roulette", icon = nativeIcon, body = "/pr" }
ns.db.actionBarCount = "teleport"
ns.Options.OnChanged("actionBarCount")
eq(macro.body, TELEPORT_BODY, "teleport: the macro shows the Rune of Teleportation")
eq(macro.icon, nativeIcon, "and keeps its icon")
ns.db.actionBarCount = "portal"
ns.Options.OnChanged("actionBarCount")
eq(macro.body, PORTAL_BODY, "portal: the macro shows the Rune of Portals")
before = edits
L:RefreshExistingMacro()
eq(edits, before, "a body already right is not edited again")
-- Reagents free (the counts option on Hide, as the perk): plain /pr.
ns.db.reagentDisplay = "hide"
ns.Options.OnChanged("reagentDisplay")
eq(macro.body, "/pr", "reagents free: no count on the bar")
ns.db.reagentDisplay = "auto"
ns.Options.OnChanged("reagentDisplay")
eq(macro.body, PORTAL_BODY, "back to auto (unknown keeps the count): the count returns")
-- The perk learned: SPELLS_CHANGED brings the body back to /pr.
WoW.spells[1262636] = { name = "Reagent Economy", known = true }
WoW.fire("SPELLS_CHANGED")
eq(macro.body, "/pr", "the perk learned: the count goes")
WoW.spells[1262636] = nil
WoW.fire("SPELLS_CHANGED")
eq(macro.body, PORTAL_BODY, "and comes back without it")
-- In combat the change waits for its end.
WoW.combat = true
ns.db.actionBarCount = "teleport"
ns.Options.OnChanged("actionBarCount")
eq(macro.body, PORTAL_BODY, "no macro edit in combat")
WoW.combat = false
WoW.fire("PLAYER_REGEN_ENABLED")
eq(macro.body, TELEPORT_BODY, "the deferred change runs after combat")
-- A macro the player rewrote is never touched; dragging writes ours.
macro.body = "#show item:17031\n/pr\n/say hi"
L:RefreshExistingMacro()
eq(macro.body, "#show item:17031\n/pr\n/say hi", "a player's own body is left alone")
L:PickupLauncherMacro()
eq(macro.body, TELEPORT_BODY, "dragging the launcher writes the chosen body")
macro = nil
L:PickupLauncherMacro()
eq(macro.body, TELEPORT_BODY, "a new macro is created with the count")
ns.db.actionBarCount = "off"
ns.Options.OnChanged("actionBarCount")
eq(macro.body, "/pr", "off: plain /pr again")
-- The options page picks the rune with a radio group: Off straight to
-- Portals writes the portal body only, never the teleport one (Codex, #54).
PortalRouletteOptions:Show()
local radios = {}
for _, f in ipairs(WoW.frames) do
    if f._type == "CheckButton" and f.value ~= nil then radios[f.value] = f end
end
check(radios.off and radios.teleport and radios.portal, "the options page has the three choices")
check(radios.off:GetChecked() and not radios.portal:GetChecked(), "Off is ticked by default")
local bodies = {}
local spyEdit = EditMacro
EditMacro = function(index, name, icon, body, ...)
    if body then bodies[#bodies + 1] = body end
    return spyEdit(index, name, icon, body, ...)
end
radios.portal:SetChecked(true)
radios.portal:GetScript("OnClick")(radios.portal)
EditMacro = spyEdit
eq(ns.db.actionBarCount, "portal", "one click picks Portals")
eq(#bodies, 1, "a single macro edit")
eq(bodies[1], PORTAL_BODY, "and it is the portal body")
check(radios.portal:GetChecked() and not radios.off:GetChecked() and not radios.teleport:GetChecked(),
    "only Portals is ticked")
radios.off:GetScript("OnClick")(radios.off)
eq(macro.body, "/pr", "Off from the page: plain /pr")
PortalRouletteOptions:Hide()

-- A refused EditMacro never aborts the launcher.
local realEdit = EditMacro
EditMacro = function() error("refused") end
macro = { name = "Portal Roulette", icon = customIcon, body = "/pr" }
check(pcall(L.RefreshExistingMacro, L), "a refused EditMacro is contained")
EditMacro = realEdit
-- Launcher glow styles. Without the spell-alert template the "alert" style
-- falls back to the blue border; with it, Blizzard's alert plays on our own
-- frame (never through ActionButtonSpellAlertManager).
ns.db.animationsEnabled = true -- turned off by the attention checks above
L.prompt:Hide()
button:Show()
button.hovered = true
ns.db.launcherGlow = "blue"
L:RefreshAttention()
check(button.attention:IsShown(), "blue: the border shows on hover")
ns.db.launcherGlow = "alert"
-- A client without the template (CreateFrame throws for an unknown one): the
-- alert style falls back to the blue border. The kit has the template since
-- WowTestKit #113, so this test removes it.
local withTemplate = CreateFrame
CreateFrame = function(kind, name, parent, template)
    if template == "ActionButtonSpellAlertTemplate" then error("unknown template: " .. template) end
    return withTemplate(kind, name, parent, template)
end
button.spellAlert = nil
L:RefreshAttention()
CreateFrame = withTemplate
check(button.attention:IsShown() and not button.spellAlert, "alert without the template falls back to blue")

local realCreate = CreateFrame
CreateFrame = function(kind, name, parent, template)
    local f = realCreate(kind, name, parent, template)
    if template == "ActionButtonSpellAlertTemplate" then
        f.ProcStartAnim = f:CreateAnimationGroup()
        f.ProcLoop = f:CreateAnimationGroup()
    end
    return f
end
button.spellAlert = nil
L:RefreshAttention()
CreateFrame = realCreate
check(button.spellAlert and button.spellAlert:IsShown(), "alert: Blizzard's spell alert shows on hover")
check(button.spellAlert.ProcStartAnim:IsPlaying(), "and plays its start animation")
check(not button.attention:IsShown(), "the blue border is off with the alert style")
button.hovered = false
L:RefreshAttention()
check(not button.spellAlert:IsShown(), "the alert hides when no longer hovered")
ns.db.launcherGlow = "off"
button.hovered = true
L:RefreshAttention()
check(not button.attention:IsShown() and not button.spellAlert:IsShown(), "off: no glow at all")
button.hovered = false

-- The "drag me" prompt (fresh install) always uses the spell alert, whatever
-- the hover setting says; without the prompt the setting applies.
ns.db.launcherGlow = "blue"
L.prompt:Show()
L:RefreshAttention()
check(button.spellAlert:IsShown() and not button.attention:IsShown(), "the prompt overrides the setting with the spell alert")
L.prompt:Hide()
button.hovered = true
L:RefreshAttention()
check(button.attention:IsShown() and not button.spellAlert:IsShown(), "without the prompt, hover uses the setting (blue)")
button.hovered = false
L:RefreshAttention()

-- Hiding the launcher (the wheel hides the game UI) and showing it again
-- restarts the spell alert while the prompt is up.
L.prompt:Show()
L:RefreshAttention()
button:Hide()
check(not button.spellAlert:IsShown(), "the spell alert hides with the launcher")
button:Show()
L:RefreshAttention()
check(button.spellAlert:IsShown() and button.spellAlert.ProcStartAnim:IsPlaying(),
    "and restarts when the launcher shows again")
L.prompt:Hide()
L:RefreshAttention()

-- Animation controls apply to the yellow alert too: with motion off, the
-- alert never plays and the static blue border is shown instead.
for _, off in ipairs({
    { animationsEnabled = false },
    { idleAnimationsEnabled = false },
    { animationIntensity = 0 },
}) do
    local saved = {}
    for k, v in pairs(off) do saved[k] = ns.db[k]; ns.db[k] = v end
    L.prompt:Show()
    L:RefreshAttention()
    check(not button.spellAlert:IsShown() and not button.spellAlert.ProcStartAnim:IsPlaying()
        and not button.spellAlert.ProcLoop:IsPlaying(), "motion off: the spell alert does not play")
    check(button.attention:IsShown() and not button.attentionPulse:IsPlaying(),
        "motion off: a static border keeps the launcher noticeable")
    L.prompt:Hide()
    L:RefreshAttention()
    for k, v in pairs(saved) do ns.db[k] = v end
end
done("test_launcher")
