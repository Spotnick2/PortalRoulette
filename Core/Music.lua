-- ============================================================
-- Music: a destination's signature theme while its bead is hovered (#57).
--
-- Gnomesweeper's measured recipe (its Sounds.lua and docs/SOUNDS.md):
--   * PlayMusic(fileID) replaces the zone's music until StopMusic(); it
--     played on Forever (70205), and the game's Music toggle and volume
--     apply to it.
--   * StopMusic() only for music this addon started: it is the client's
--     shared music, not our handle. The zone's music then comes back.
--   * While ours plays, a zone event plays it again: the client may start
--     the zone's music on a sub-zone change.
-- With the game's music off (Sound_EnableMusic 0) PlayMusic is silent. The
-- cityMusicAlways option then plays the theme as a sound instead:
-- PlaySoundFile(fileID, channel) on the addon's sound channel (porting guide:
-- FileDataIDs play through it), stopped with StopSound(handle, fade).
-- The owner's choices: on by default (the note by the gear mutes it, saved
-- as cityMusic), the theme stops when the pointer leaves the bead. Never in
-- combat.
-- ============================================================

local _, ns = ...

local Music = {
    hovered = nil, -- the destination whose bead is hovered, played or not
    playing = nil, -- the FileDataID this addon started and hasn't stopped
    city = nil,    -- the destination it belongs to
    handle = nil,  -- PlaySoundFile's handle when it plays as a sound
}
ns.Music = Music

Music.FADE_MS = 600 -- the sound fallback's fade-out on leave

function Music:Enabled()
    return not (ns.db and ns.db.cityMusic == false)
end

function Music:IsPlaying()
    return self.playing ~= nil
end

local function trace(what)
    if ns.Roulette and ns.Roulette.Trace then ns.Roulette:Trace(what) end
end

-- Is the game's music on? Unknown (no CVar API, a secret) counts as on: the
-- normal PlayMusic path, which the game's own setting governs.
function Music:GameMusicOn()
    local get = C_CVar and C_CVar.GetCVar
    if type(get) ~= "function" then return true end
    local ok, value = pcall(get, "Sound_EnableMusic")
    if not ok or not ns.API.Readable(value) then return true end
    return value ~= "0"
end

-- The game's music off and the option on: as a sound, on the addon's channel.
function Music:AsSound()
    return ns.db and ns.db.cityMusicAlways == true and not self:GameMusicOn()
end

-- Stops what this addon plays, keeping the hovered city: for a replay the
-- other way when the Music setting changes.
function Music:StopPlayback()
    if not self.playing then
        return
    end
    local handle = self.handle
    self.playing, self.city, self.handle = nil, nil, nil
    if handle then
        if type(StopSound) == "function" then pcall(StopSound, handle, self.FADE_MS) end
    elseif type(StopMusic) == "function" then
        pcall(StopMusic)
    end
    trace("music stop")
end

-- Hovered: play the destination's theme, or stop ours when it has none (a
-- destination without music never keeps the previous city's). The hovered
-- city is kept apart from what plays (Codex, #58): a start the client
-- refuses can still be tried the other way when the Music setting changes.
function Music:Play(id)
    local file = id and ns.Destinations.MUSIC[id]
    if not file or not self:Enabled() or InCombatLockdown() then
        self:Stop()
        return false
    end
    self:StopPlayback()
    self.hovered = id
    if self:AsSound() then
        if type(PlaySoundFile) ~= "function" then return false end
        local channel = ns.Sound and ns.Sound:GetChannel() or "SFX"
        local ok, willPlay, handle = pcall(PlaySoundFile, file, channel)
        trace("music " .. tostring(id) .. " " .. file .. " as sound on " .. channel .. ": "
            .. (ok and ("willPlay " .. tostring(willPlay)) or ("THREW " .. tostring(willPlay))))
        if not ok or not willPlay then return false end
        self.playing, self.city, self.handle = file, id, handle
        return true
    end
    if type(PlayMusic) ~= "function" then return false end
    local ok, willPlay = pcall(PlayMusic, file)
    trace("music " .. tostring(id) .. " " .. file .. ": "
        .. (ok and ("willPlay " .. tostring(willPlay)) or ("THREW " .. tostring(willPlay))))
    -- A refusal (an explicit false) is not ours: nothing to stop or replay
    -- later, and StopMusic must never touch music we didn't start (Codex, #58).
    if not ok or willPlay == false then return false end
    self.playing, self.city = file, id
    return true
end

-- The game's Music setting changed while a city is hovered: play it again
-- the way the setting now calls for (as music, or as the fallback's sound),
-- without waiting for the next hover (Codex, #58).
function Music:OnMusicSettingChanged()
    local id = self.hovered
    if not id then return end
    if self.playing then
        local asSound = self:AsSound()
        if (asSound and self.handle) or (not asSound and not self.handle) then
            return -- already played the right way
        end
    end
    -- Playing the other way, or nothing playing (a refused start): try again.
    self:Play(id)
end

-- Left the bead, the wheel closed, combat, or muted: nothing hovered any
-- more, and the zone's music back.
function Music:Stop()
    self.hovered = nil
    self:StopPlayback()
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
    -- Only for PlayMusic: a sound isn't the zone's music to take back.
    local function reassert()
        if Music.playing and not Music.handle and type(PlayMusic) == "function" then
            pcall(PlayMusic, Music.playing)
        end
    end
    for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }) do
        Events:Register(event, reassert)
    end
    -- The Toggle Music binding or the sound options, mid-hover.
    Events:Register("CVAR_UPDATE", function(_, cvar)
        if type(cvar) == "string" and cvar:lower() == "sound_enablemusic" then
            Music:OnMusicSettingChanged()
        end
    end)
end
