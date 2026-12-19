-- Spell and item data requests never loop (a player's report on v1.6.0: the
-- game froze, error #109). The client can raise SPELL_DATA_LOAD_RESULT inside
-- C_Spell.RequestLoadSpellData, and a spell's tooltip can stay short with its
-- data loaded: the wheel read it, asked, refreshed on the answer and asked again.

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")

WoW.spells[3561] = { name = "Teleport: Stormwind", known = true }
WoW.spells[3562] = { name = "Teleport: Ironforge", known = true }
WoW.spells[10059] = { name = "Portal: Stormwind", known = true }
WoW.counts[6948] = 1
WoW.items[6948] = "Hearthstone"

-- The limit ends the test where the client would freeze; API calls are in a
-- pcall, so the count is what's checked, not an error.
local LIMIT = 200
local asked, total, sync = {}, 0, true
C_Spell.RequestLoadSpellData = function(spellID)
    total = total + 1
    asked[spellID] = (asked[spellID] or 0) + 1
    if sync and total < LIMIT then WoW.fire("SPELL_DATA_LOAD_RESULT", spellID, true) end
end
local items = {}
C_Item.RequestLoadItemDataByID = function(itemID)
    items[itemID] = (items[itemID] or 0) + 1
    if items[itemID] < LIMIT then WoW.fire("GET_ITEM_INFO_RECEIVED", itemID, true) end
end

local ns = H.loadAddon()
local R = ns.Roulette
local refreshes, realRefresh = 0, R.Refresh
function R:Refresh() refreshes = refreshes + 1 return realRefresh(self) end

local function mostAsked(t)
    local most = 0
    for _, n in pairs(t) do if n > most then most = n end end
    return most
end

-- Open, every tooltip short: one request a spell, whatever the events do.
H.slash("PORTALROULETTE", "")
check(R.open, "the wheel opens")
check(total > 0, "short tooltips: spell data was asked for")
eq(mostAsked(asked), 1, "each spell is asked for once, its answer raised inside the request")
eq(refreshes, 0, "no refresh inside the request")
WoW.advance(0)
eq(refreshes, 1, "one refresh on the next frame for all the answers")
WoW.advance(1)
eq(mostAsked(asked), 1, "still short: not asked again")
eq(refreshes, 1, "and no refresh after refresh")

-- The data arrives: the open wheel reads it.
eq(R.reagentState, "unknown", "nothing loaded: unknown")
WoW.items[ns.Constants.ITEM_RUNE_TELEPORTATION] = "Rune of Teleportation"
WoW.items[ns.Constants.ITEM_RUNE_PORTALS] = "Rune of Portals"
WoW.spellTips[3561] = { "Teleport: Stormwind", "120 Mana", "Reagents: |n|cffff2020Rune of Teleportation|r" }
for _ = 1, 5 do WoW.fire("SPELL_DATA_LOAD_RESULT", 3561, true) end
WoW.advance(0)
eq(R.reagentState, "required", "loaded: the state follows")
eq(refreshes, 2, "a burst of answers is one refresh")

-- A rune's name missing from the cache goes the same way.
WoW.items[ns.Constants.ITEM_RUNE_TELEPORTATION], WoW.items[ns.Constants.ITEM_RUNE_PORTALS] = nil, nil
R:Refresh()
WoW.advance(0)
WoW.advance(0)
check(mostAsked(items) == 1, "an item is asked for once too")

-- Closed: no event refreshes the hidden wheel.
R:Close()
R:FinishClose()
WoW.advance(1)
refreshes = 0
local paints, realPaint = 0, R.Paint
function R:Paint() paints = paints + 1 return realPaint(self) end
for _, event in ipairs({ "SPELL_DATA_LOAD_RESULT", "GET_ITEM_INFO_RECEIVED", "SPELLS_CHANGED",
    "BAG_UPDATE_DELAYED", "GROUP_ROSTER_UPDATE", "BAG_UPDATE_COOLDOWN", "SPELL_UPDATE_COOLDOWN" }) do
    WoW.fire(event, 3561, true)
end
WoW.advance(1)
eq(refreshes, 0, "closed: no refresh")
eq(paints, 0, "closed: no paint")

-- What changed meanwhile shows when it opens again.
WoW.spells[3565] = { name = "Teleport: Darnassus", known = true }
WoW.fire("SPELLS_CHANGED")
R:Open()
local darnassus
for node, r in pairs(R.assigned) do if r.id == "darnassus" then darnassus = node end end
eq(darnassus.button:GetAttribute("spell1"), 3565, "a spell learned while closed is castable on open")

-- Closing before the next frame drops the pending refresh.
refreshes = 0
WoW.fire("SPELL_DATA_LOAD_RESULT", 3561, true)
R:Close()
WoW.advance(0)
eq(refreshes, 0, "closed before the next frame: no refresh")

done("test_data_requests")
