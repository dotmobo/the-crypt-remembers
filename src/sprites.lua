-- src/sprites.lua : images et quads du jeu, construits une seule fois au chargement.
local M = {}

function M.load()
    local sprites = {}
    for _, n in ipairs({
        "player_idle",
        "player_walk",
        "enemy_base_idle",
        "enemy_base_walk",
        "enemy_runner_idle",
        "enemy_runner_walk",
        "enemy_tank_idle",
        "enemy_tank_walk",
        "enemy_spitter_idle",
        "enemy_spitter_walk",
        "enemy_charger_idle",
        "enemy_charger_walk",
        "enemy_splitter_idle",
        "enemy_splitter_walk",
        "fx_ember",
        "fx_spark",
        "fx_spike",
        "boss",
        "boss2_idle",
        "boss2_walk",
        "boss3_idle",
        "boss3_walk",
        "floor_a",
        "floor_b",
        "floor_c",
        "wall",
        "floor_a2",
        "floor_b2",
        "floor_c2",
        "wall2",
        "floor_a3",
        "floor_b3",
        "floor_c3",
        "wall3",
        "orb_xp",
        "orb_heal",
        "drop_fire",
        "drop_spectral",
        "drop_armor",
        "bullet_p",
        "bullet_e",
        "chest",
        "exit",
        "column",
    }) do
        sprites[n] = love.graphics.newImage("assets/sprites/" .. n .. ".png")
    end
    sprites.playerQ = {}
    for i = 0, 7 do
        sprites.playerQ[i + 1] =
            love.graphics.newQuad(i * 48, 0, 48, 48, sprites.player_idle:getWidth(), sprites.player_idle:getHeight())
    end
    sprites.playerWalkQ = {}
    for i = 0, 63 do
        sprites.playerWalkQ[i + 1] =
            love.graphics.newQuad(i * 48, 0, 48, 48, sprites.player_walk:getWidth(), sprites.player_walk:getHeight())
    end
    for _, n in ipairs({
        "enemy_base",
        "enemy_runner",
        "enemy_tank",
        "enemy_spitter",
        "enemy_charger",
        "enemy_splitter",
    }) do -- étendre la liste à chaque export 8 directions
        sprites[n .. "IdleQ"] = {}
        for i = 0, 7 do
            sprites[n .. "IdleQ"][i + 1] =
                love.graphics.newQuad(i * 48, 0, 48, 48, sprites[n .. "_idle"]:getWidth(), 48)
        end
        sprites[n .. "WalkQ"] = {}
        for i = 0, 63 do
            sprites[n .. "WalkQ"][i + 1] =
                love.graphics.newQuad(i * 48, 0, 48, 48, sprites[n .. "_walk"]:getWidth(), 48)
        end
    end
    -- boss3 (Acolyte) et boss2 (Bell-Keeper) exportés en 8 directions comme les ennemis, frames 64x64
    for _, n in ipairs({ "boss3", "boss2" }) do
        sprites[n .. "IdleQ"] = {}
        for i = 0, 7 do
            sprites[n .. "IdleQ"][i + 1] =
                love.graphics.newQuad(i * 64, 0, 64, 64, sprites[n .. "_idle"]:getWidth(), 64)
        end
        sprites[n .. "WalkQ"] = {}
        for i = 0, 63 do
            sprites[n .. "WalkQ"][i + 1] =
                love.graphics.newQuad(i * 64, 0, 64, 64, sprites[n .. "_walk"]:getWidth(), 64)
        end
    end
    sprites.q = {}
    for _, n in ipairs({ "fx_ember", "fx_spark", "fx_spike" }) do
        sprites[n .. "Q"] = {}
        for i = 0, 3 do
            sprites[n .. "Q"][i + 1] = love.graphics.newQuad(i * 8, 0, 8, 8, sprites[n]:getWidth(), sprites[n]:getHeight())
        end
    end
    for _, n in ipairs({ "boss" }) do
        local img = sprites[n]
        sprites.q[n] = {}
        local fw = img:getWidth() / 5
        for i = 0, 4 do
            sprites.q[n][i + 1] = love.graphics.newQuad(i * fw, 0, fw, img:getHeight(), img:getWidth(), img:getHeight())
        end
    end
    for _, n in ipairs({ "wall", "wall2", "wall3" }) do
        local img = sprites[n]
        -- quads demi-tuile : la bande de mur fait 8 px monde, moitie haute/gauche -> pixel 1:1
        sprites[n .. "Qh"] = love.graphics.newQuad(0, 0, img:getWidth(), img:getHeight() / 2, img)
        sprites[n .. "Qv"] = love.graphics.newQuad(0, 0, img:getWidth() / 2, img:getHeight(), img)
    end
    return sprites
end

return M
