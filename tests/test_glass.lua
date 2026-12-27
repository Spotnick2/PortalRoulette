-- The wheel built with the real LibGlass (r13, as pinned) (from $LIBGLASS or ../LibGlass)
-- instead of the plain fallback.

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")

local root = os.getenv("LIBGLASS") or "../LibGlass"
local libFile = root .. "/LibGlass.lua"
if not io.open(libFile) then
    Kit.skip("test_glass", "no LibGlass checkout at " .. root)
end

WoW.spells[3561] = { name = "Teleport: Stormwind", known = true }
local ns = H.loadAddon({ libs = { libFile } })
local glass = ns.Skin:Glass()
check(glass ~= nil, "LibGlass r2+ is picked up")
check(glass and glass.Disc ~= nil, "it has Disc")
H.slash("PORTALROULETTE", "")
check(ns.Roulette.open, "the wheel opens with the glass material")
check(ns.Roulette.disc.glass.top ~= nil, "the disc is glass")
local g = ns.Roulette.disc.glass
eq(g.rim:GetTexture(), ns.Media.DISC_RIM, "only the wheel uses its thin rim asset")
eq(g.grain:GetAlpha(), 0.06, "wheel grain is restrained")

-- #6: the wash is a gradient, which ignores SetAlpha on Forever; its
-- strength goes through the gradient's top colour.
local function washTop(surface) return surface.wash._gradient[3].a end
local builtWash = glass.STYLE.wash
local function near(a, b) return math.abs(a - b) < 1e-6 end
check(near(washTop(g), builtWash * 0.22), "disc wash at 0.22 of the built strength")
check(near(washTop(ns.Roulette.header.glass), builtWash * 0.2), "header wash at 0.2")
ns.LauncherButton:CreatePrompt()
check(near(washTop(ns.LauncherButton.prompt.glass), builtWash * 0.3), "prompt wash at 0.3")
-- The grouped-teleport pill reads over the disc: a dark, near-opaque card
-- (LibGlass's readable-panel recipe) over a scrim that dims the disc.
ns.Roulette:ShowConfirm(ns.Roulette.assigned[ns.Roulette.slots[1]])
local confirm = ns.Roulette.confirm
local confirmTint = confirm.glass.tint._color
eq(confirmTint[4], 0.9, "the confirm card's body is near opaque")
check(confirmTint[1] < 0.1 and confirmTint[3] < 0.12, "and dark, whatever the preset's tint")
eq(washTop(confirm.glass), 0, "the card has no wash")
check(confirm.backing and confirm.backing._vertex[4] == 0.6, "a masked backing under the tint")
check(confirm.scrim:IsShown(), "the scrim dims the disc while it asks")
check(confirm.scrim:GetFrameLevel() < confirm:GetFrameLevel(), "under the card")
check(not confirm.scrim:IsMouseEnabled(), "the scrim takes no mouse")
ns.Roulette:HideConfirm()
check(not confirm.scrim:IsShown(), "the scrim goes with the card")
g.wash:SetAlpha(0)
eq(g.wash:GetAlpha(), 1, "the stub, like the client, ignores SetAlpha on a gradient")
local other = CreateFrame("Frame", nil, UIParent)
other:SetSize(440, 440)
local untouched = glass.Disc(other, "disc")
check(untouched.rim:GetTexture() ~= g.rim:GetTexture(), "surface override leaves instance defaults intact")
check(untouched.grain:GetAlpha() > g.grain:GetAlpha(), "other surfaces retain their grain")
check(ns.LauncherButton.button.glass.mask ~= nil, "launcher has a real glass mask")
eq(ns.LauncherButton.button.glass.size, "small", "launcher uses rounded-rectangle glass")
check(ns.Roulette.header.glass.grain:GetAlpha() < untouched.grain:GetAlpha(), "header uses a clearer glass surface")
local header = ns.Roulette.header
check(header.sheen ~= nil, "header uses the real LibGlass sheen")
WoW.tick(1)
check(header.sheen:IsPlaying(), "opening sweeps the title")
ns.db.animationIntensity = 0.4
WoW.tick(0)
eq(header.sheenHost:GetAlpha(), 0.2, "title scan respects intensity")
ns.db.idleAnimationsEnabled = false
WoW.tick(0)
check(not header.sheen:IsPlaying(), "idle off stops title scan")
ns.db.idleAnimationsEnabled = true
WoW.tick(1)
ns.Roulette:FinishClose()
check(not header.sheen:IsPlaying(), "close stops title scan")

-- The scroll picker's long texts wrap with LibGlass's fonts, which start
-- unwrapped (#63, #64: the owner saw both cut in game). The fallback font wraps
-- by itself, so test_scroll and test_scroll_network can't see a lost wrap.
check(not ns.Skin:Font(UIParent, 11, "LEFT"):CanWordWrap(), "LibGlass's fonts start unwrapped")
local R = ns.Roulette
R:Close() -- FinishClose alone leaves the wheel counted as open
WoW.advance(1)
H.slash("PORTALROULETTE", "")
local node, picker = R.bonusSlots.scroll, R.scrollPicker
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
check(picker:IsShown(), "the scroll picker opens")
local shortH = picker:GetHeight()
R:ShowScrollRefusal(R.REFUSED)
check(picker.hint:CanWordWrap(), "the hint wraps")
check(picker.hint:GetHeight() > 14, "a long refusal takes more than one line: " .. picker.hint:GetHeight())
eq(picker:GetHeight(), shortH + picker.hint:GetHeight() - 14, "and the panel grows with it")
check(picker.note:CanWordWrap(), "the note wraps")
eq(picker.note:GetMaxLines(), 3, "to three lines at most")
done("test_glass")
