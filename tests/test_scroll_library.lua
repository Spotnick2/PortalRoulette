-- The real LibSharedScrollsNetwork-3.0 (r9, from its sibling checkout or
-- $LIBSHAREDSCROLLS) loaded with Portal Roulette (#64): an idle login lists
-- nobody and joins no channel; the Find view joins, Release lets go.
-- Skipped when the checkout is missing (CI fetches it at the pin).

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")

local dir = os.getenv("LIBSHAREDSCROLLS")
if not dir or dir == "" then dir = "../LibSharedScrollsNetwork" end
local libFile = dir .. "/LibSharedScrollsNetwork-3.0.lua"
local probe = io.open(libFile)
if not probe then
    print("SKIP: no LibSharedScrollsNetwork checkout at " .. dir)
    done("test_scroll_library")
    return
end
probe:close()

-- What the library reads beyond the shared stubs, each in the 71139 dump
-- (NUM_CHAT_WINDOWS and NUM_LE_LFG_CATEGORYS are FrameXML constants).
-- Channels: WoW.channels[name] = index once joined.
WoW.channels, WoW.joins, WoW.filters = {}, {}, {}
local function define(name, value) if rawget(_G, name) == nil then rawset(_G, name, value) end end
define("NUM_CHAT_WINDOWS", 10)
define("NUM_LE_LFG_CATEGORYS", 0)
define("ChatFrame_AddMessageEventFilter", function(event) WoW.filters[#WoW.filters + 1] = event end)
define("GetChannelName", function(name)
    local i = WoW.channels[name]
    if i then return i, name end
    return 0, nil
end)
define("JoinTemporaryChannel", function(name)
    WoW.joins[#WoW.joins + 1] = name
    WoW.channels[name] = 5
end)
define("LeaveChannelByName", function(name) WoW.channels[name] = nil end)
define("GetLFGMode", function() return nil end)
define("GetNumGroupMembers", function() return WoW.inGroup and (#WoW.party + 1) or 0 end)
define("GetZoneText", function() return "Orgrimmar" end)
define("GetRealZoneText", function() return "Orgrimmar" end)
define("GetSubZoneText", function() return "Valley of Strength" end)
define("IsLoggedIn", function() return true end)
define("IsInRaid", function() return false end)
define("UnitIsGroupLeader", function() return false end)
define("UnitLevel", function() return 40 end)
define("UnitAffectingCombat", function() return false end)
C_FriendList = rawget(_G, "C_FriendList") or {}
C_LFGList = rawget(_G, "C_LFGList") or {}
define("geterrorhandler", function() return function(e) error(e) end end)

WoW.inGroup, WoW.party, WoW.resting = false, {}, true
local ns = H.loadAddon({ libs = { libFile } })
local lib = LibStub("LibSharedScrollsNetwork-3.0", true)
check(lib ~= nil, "the library loads with the addon")
local _, minor = LibStub("LibSharedScrollsNetwork-3.0")
eq(minor, 9, "r9")

-- An idle login: the player is never listed, no channel is joined.
for _ = 1, 30 do WoW.tick(0.5) end
WoW.advance(60)
eq(lib:IsOpen(), false, "idle login: the player isn't listed (no SetOpen)")
eq(#WoW.joins, 0, "idle login: no channel joined")

-- The Find view joins the channel; closing it releases it.
local R, Net = ns.Roulette, ns.ScrollNetwork
H.slash("PORTALROULETTE", "")
local node = R.bonusSlots.scroll
node.button:GetScript("PostClick")(node.button, "LeftButton", false)
local picker = R.scrollPicker
check(picker.switch:IsShown(), "the real library makes Find a host available")
picker.switch:GetScript("OnClick")(picker.switch)
eq(picker.view, "find", "the Find view")
for _ = 1, 10 do WoW.tick(0.5) end
WoW.advance(5)
check(#WoW.joins >= 1, "browsing joins the network's channel (" .. #WoW.joins .. ")")
eq(lib:IsOpen(), false, "browsing never lists the player")
picker.close:GetScript("OnClick")(picker.close)
eq(Net.browsing, false, "closing the picker releases")

-- Another addon's copy of r9 (LiminalLink's) loading after ours: LibStub
-- keeps one instance, and Portal Roulette's callbacks still fire.
local chunk = assert(loadfile(libFile))
chunk()
check(LibStub("LibSharedScrollsNetwork-3.0") == lib, "a second r9 copy shares the one instance")
local before = Net.hooked
local heard = false
local onChange = Net.onChange
Net.onChange = function(what) if what == "hosts" then heard = true end end
local cb = lib.callbacks and lib.callbacks.HostsChanged and lib.callbacks.HostsChanged[Net]
check(cb and type(cb.method) == "function", "our HostsChanged registration survives the second copy")
if cb then cb.method("HostsChanged") end
check(heard, "and still reaches the adapter")
eq(Net.hooked, before, "the adapter keeps its hook")
Net.onChange = onChange
R:Close()
WoW.advance(1)

done("test_scroll_library")
