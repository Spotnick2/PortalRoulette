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

-- The other party members (not the player, no pets), in party order:
-- { guid, unit, name, classFile, className, online }. Empty when not in a
-- party. In a raid, the player's own subgroup (party1-4).
function Scroll:Members()
    local list = {}
    if not IsInGroup() then return list end
    for i = 1, 4 do
        local unit = "party" .. i
        local ok, exists = pcall(UnitExists, unit)
        if ok and exists then
            local guid = UnitGUID(unit)
            local name = UnitName(unit)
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

-- What the node and the picker show: a resolved-like table.
--   state: "none" (no scrolls), "noparty", "notresting", "cooldown", "ready"
--   reason: the line under the label ("No scrolls in bags", ...)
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
