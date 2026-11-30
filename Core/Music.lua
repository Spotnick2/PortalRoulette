-- ============================================================
-- Music: a destination's music while its bead is hovered (#57).
--
-- Gnomesweeper's measured recipe (its Sounds.lua and docs/SOUNDS.md):
--   * PlayMusic(fileID) replaces the zone's music until StopMusic(); it
--     played on Forever (70205), and the game's Music toggle and volume
--     apply to it.
--   * StopMusic() only for music this addon started: it is the client's
--     shared music, not our handle. The zone's music then comes back.
--   * While ours plays, a zone event plays it again: the client may start
--     the zone's music on a sub-zone change.
-- The owner's choices: on by default (the note by the gear mutes it, saved
-- as cityMusic), the music stops when the pointer leaves the bead, one of
-- the city's files at random on each hover. Never in combat.
-- ============================================================

local _, ns = ...

local Music = {
    playing = nil, -- the FileDataID this addon started and hasn't stopped
    city = nil,    -- the destination it belongs to
}
ns.Music = Music

function Music:Enabled()
    return not (ns.db and ns.db.cityMusic == false)
end

function Music:IsPlaying()
    return self.playing ~= nil
end

local function trace(what)
    if ns.Roulette and ns.Roulette.Trace then ns.Roulette:Trace(what) end
end

-- Hovered: play one of the destination's files, or stop ours when it has
-- none (a destination without music never keeps the previous city's).
function Music:Play(id)
    local files = id and ns.Destinations.MUSIC[id]
    if not files or #files == 0 or not self:Enabled() or InCombatLockdown()
        or type(PlayMusic) ~= "function" then
        self:Stop()
        return false
    end
    local file = files[math.random(#files)]
    local ok, willPlay = pcall(PlayMusic, file)
    if not ok then
        trace("music " .. tostring(id) .. " " .. file .. " THREW " .. tostring(willPlay))
        return false
    end
    self.playing, self.city = file, id
    trace("music " .. tostring(id) .. " " .. file .. " willPlay " .. tostring(willPlay))
    return true
end

-- Left the bead, the wheel closed, combat, or muted: the zone's music back.
function Music:Stop()
    if not self.playing then
        return
    end
    self.playing, self.city = nil, nil
    if type(StopMusic) == "function" then
        pcall(StopMusic)
    end
    trace("music stop")
end

-- The mute button and the options page.
function Music:SetEnabled(on)
    ns.db.cityMusic = on and true or false
    if not on then
        self:Stop()
    end
end

function Music:Initialize()
    local Events = ns.Events
    Events:Register("PLAYER_REGEN_DISABLED", function() Music:Stop() end)
    local function reassert()
        if Music.playing and type(PlayMusic) == "function" then
            pcall(PlayMusic, Music.playing)
        end
    end
    for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }) do
        Events:Register(event, reassert)
    end
end
