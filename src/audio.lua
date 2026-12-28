-- src/audio.lua : SFX et musique = fichiers CC0 de assets/audio/ s'ils existent, sinon synthèse
-- (boucles sans couture : queue croisée sur la tête ; sinus à des périodes divisant la durée).
-- Pour changer un son : remplacer le fichier du même nom (voir assets/audio/CREDITS.md).
local M = {}

-- Fichier CC0 prioritaire sur la synthèse ; repli automatique si absent ou illisible.
local function audio_file(path, mode)
    local ok, src = pcall(love.audio.newSource, path, mode)
    if not ok then
        return nil
    end
    if mode == "stream" then
        src:setLooping(true)
    end
    return src
end

function M.build()
    local function synth(fn, dur)
        local rate = 22050
        local n = math.floor(dur * rate)
        local sd = love.sound.newSoundData(n, rate, 16, 1)
        for i = 0, n - 1 do
            sd:setSample(i, fn(i / rate, i / n))
        end
        return love.audio.newSource(sd)
    end
    local function nz()
        return math.random() * 2 - 1
    end
    local sfx = {}
    -- tir : fichier CC0 « Fireball » (cf. CREDITS) ; repli synthé maison, whoosh d'ignition
    local function shootFireball()
        local y, phase = 0, 0
        return synth(function(t, p)
            local fc = 300 + 6000 * math.exp(-t * 14) -- rate fixe de synth()
            local a = 1 - math.exp(-2 * math.pi * fc / 22050)
            y = y + a * (nz() - y)
            phase = phase + 2 * math.pi * (60 + 90 * math.exp(-t * 16)) / 22050
            local env = (1 - p) ^ 1.6 * math.min(1, t * 400)
            return (y * 0.9 + math.sin(phase) * 0.35) * env * 0.5
        end, 0.26)
    end
    sfx.shoot = audio_file("assets/audio/sfx/shoot.ogg", "static") or shootFireball()
    sfx.hit = audio_file("assets/audio/sfx/hit.ogg", "static")
        or synth(function(_, p)
            return nz() * (1 - p) ^ 3 * 0.35
        end, 0.05)
    sfx.kill = audio_file("assets/audio/sfx/kill.ogg", "static")
        or synth(function(t, p)
            return (math.sin(2 * math.pi * (120 * t - 250 * t * t)) * (1 - p) ^ 2 + nz() * (1 - p) ^ 3 * 0.5) * 0.5
        end, 0.12)
    sfx.dash = audio_file("assets/audio/sfx/dash.ogg", "static")
        or synth(function(_, p)
            return nz() * (1 - p) ^ 2 * 0.3
        end, 0.08)
    sfx.nova = audio_file("assets/audio/sfx/nova.ogg", "static")
        or synth(function(t, p)
            return (math.sin(2 * math.pi * (200 * t - 240 * t * t)) * (1 - p) ^ 1.5 + nz() * (1 - p) ^ 2 * 0.5) * 0.5
        end, 0.25)
    sfx.levelup = audio_file("assets/audio/sfx/levelup.ogg", "static")
        or synth(function(t, p)
            local idx = math.min(2, math.floor(p * 3))
            return math.sin(2 * math.pi * ({ 523, 659, 784 })[idx + 1] * t) * math.sin(math.pi * (p * 3 - idx)) * 0.35
        end, 0.36)
    sfx.hurt = audio_file("assets/audio/sfx/hurt.ogg", "static")
        or synth(function(t, p)
            return (math.sin(2 * math.pi * 90 * t) + 0.5 * math.sin(2 * math.pi * 137 * t)) * (1 - p) ^ 2 * 0.4
        end, 0.12)
    sfx.heal = audio_file("assets/audio/sfx/heal.ogg", "static")
        or synth(function(t, p)
            return math.sin(2 * math.pi * (400 * t + 250 * t * t)) * (1 - p) ^ 2 * 0.3
        end, 0.15)
    -- Musique : deux boucles synthétisées : ambiance vent + morceau gothique de boss.
    local function smooth_loop(sd, fadeN)
        local n = sd:getSampleCount()
        local head = {}
        for i = 0, fadeN - 1 do
            head[i + 1] = sd:getSample(i)
        end
        for i = 0, fadeN - 1 do
            local a = i / fadeN
            local j = n - fadeN + i
            sd:setSample(j, sd:getSample(j) * (1 - a) + head[i + 1] * a)
        end
    end
    local function synth_music(fn, dur)
        local n = math.floor(dur * 22050)
        local sd = love.sound.newSoundData(n, 22050, 16, 1)
        for i = 0, n - 1 do
            sd:setSample(i, fn(i / 22050))
        end
        smooth_loop(sd, math.floor(22050 * 0.4))
        local src = love.audio.newSource(sd)
        src:setLooping(true)
        return src
    end
    local music = {}
    music.explore = audio_file("assets/audio/explore.ogg", "stream")
        or (function()
            local y = 0 -- état du passe-bas un pôle
            return synth_music(function(t)
                local gust = (0.55 + 0.45 * math.sin(2 * math.pi * t / 8))
                    * (0.7 + 0.3 * math.sin(2 * math.pi * t / 4 + 1.3))
                y = y + 0.12 * ((math.random() * 2 - 1) * gust - y)
                local drone = math.sin(2 * math.pi * 55 * t) + 0.5 * math.sin(2 * math.pi * 82.5 * t)
                return (y * 1.6 + drone * 0.25 * (0.8 + 0.2 * math.sin(2 * math.pi * t / 4))) * 0.16
            end, 8)
        end)()
    local BARPAT = {
        { { 0, 293.66 }, { 1.2, 349.23 } },
        { { 0, 440 }, { 1.2, 349.23 } },
        { { 0, 293.66 }, { 1.2, 220 } },
        { { 0, 349.23 }, { 1.2, 293.66 } },
    }
    music.boss = audio_file("assets/audio/boss.ogg", "stream")
        or synth_music(function(t)
            local bar = math.floor(t / 2.4) % 4
            local bt = t - bar * 2.4
            local v = 0
            for _, k0 in ipairs({ 0, 1.2 }) do -- kick battement de coeur, temps 1 et 3
                local tau = bt - k0
                if tau >= 0 and tau < 0.3 then
                    v = v + math.sin(2 * math.pi * (100 * tau - 110 * tau * tau)) * math.exp(-12 * tau) * 0.5
                end
            end
            for _, nt in ipairs(BARPAT[bar + 1]) do -- arpège mineur rare, timbre cloche
                local tau = bt - nt[1]
                if tau >= 0 and tau < 1 then
                    v = v
                        + (
                                math.sin(2 * math.pi * nt[2] * tau) * math.exp(-5 * tau) * 0.5
                                + math.sin(4 * math.pi * nt[2] * tau) * math.exp(-9 * tau) * 0.15
                            )
                            * 0.32
                end
            end
            return v
                + (math.sin(2 * math.pi * 73.42 * t) + 0.7 * math.sin(2 * math.pi * 110 * t))
                    * (0.8 + 0.2 * math.sin(2 * math.pi * t / 1.6))
                    * 0.1
        end, 9.6)
    return sfx, music
end

return M
