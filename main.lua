-- Prototype technique (GDD phase 2) : arène + vagues, combat hybride (auto-attaque,
-- dash, compétence active), level-up par choix de 3, mort et rejouer.
-- Un seul fichier pour le prototype ; scindé en src/ à la phase 3 (docs/ARCHITECTURE.md).
local STEP = 1 / 60
local W, H = 320, 180      -- canvas (pixel art)
local WW, WH = 640, 360    -- world (arena)

local acc, check = 0, { frames = nil, shot = nil, count = 0, selftest = false }
local cam = { x = 0, y = 0, scale = 1 }
local canvas
local player, bullets, enemies, orbs
local time, spawnT, dead, pending, levelup

local UPGRADES = {
    { id = "dmg",  label = "Damage +1",            apply = function(p) p.dmg = p.dmg + 1 end },
    { id = "spd",  label = "Attack speed +15%",    apply = function(p) p.fireRate = p.fireRate * 0.85 end },
    { id = "hp",   label = "Max HP +15",           apply = function(p) p.maxhp = p.maxhp + 15 p.hp = p.hp + 15 end },
    { id = "move", label = "Move speed +10%",      apply = function(p) p.speed = p.speed * 1.1 end },
    { id = "dash", label = "Dash cooldown -0.25s", apply = function(p) p.dashCdMax = math.max(0.4, p.dashCdMax - 0.25) end },
    { id = "nova", label = "Nova cooldown -1s",    apply = function(p) p.novaCdMax = math.max(1.5, p.novaCdMax - 1) end },
}

local function dist2(a, b)
    local dx, dy = a.x - b.x, a.y - b.y
    return dx * dx + dy * dy
end

local function reset()
    player = {
        x = WW / 2, y = WH / 2, r = 5, speed = 110, fx = 1, fy = 0,
        hp = 50, maxhp = 50, dmg = 2, fireRate = 0.5, fireCd = 0, invuln = 0,
        level = 1, xp = 0, xpNext = 5,
        dashT = 0, dashVx = 0, dashVy = 0, dashCd = 0, dashCdMax = 1.2,
        nova = false, novaCd = 0, novaCdMax = 5, novaFlash = 0,
    }
    bullets, enemies, orbs = {}, {}, {}
    time, spawnT, dead, pending, levelup = 0, 0.5, false, 0, nil
end

local function spawnEnemy()
    local side = love.math.random(4)
    local x, y
    if side == 1 then x, y = love.math.random(WW), 8
    elseif side == 2 then x, y = love.math.random(WW), WH - 8
    elseif side == 3 then x, y = 8, love.math.random(WH)
    else x, y = WW - 8, love.math.random(WH) end
    enemies[#enemies + 1] = {
        x = x, y = y, r = 5,
        hp = 3 + math.floor(time / 20),
        speed = math.min(70, 38 + time * 0.4),
    }
end

local function killEnemy(j)
    orbs[#orbs + 1] = { x = enemies[j].x, y = enemies[j].y }
    table.remove(enemies, j)
end

local function shootTowards(tx, ty)
    local a = math.atan2(ty - player.y, tx - player.x)
    bullets[#bullets + 1] = {
        x = player.x, y = player.y,
        vx = math.cos(a) * 220, vy = math.sin(a) * 220, life = 1.2,
    }
    player.fireCd = player.fireRate
end

local function openChoice()
    local pool = {}
    for _, u in ipairs(UPGRADES) do
        if u.id ~= "nova" or player.nova then pool[#pool + 1] = u end
    end
    for i = #pool, 2, -1 do
        local j = love.math.random(i)
        pool[i], pool[j] = pool[j], pool[i]
    end
    levelup = { opts = { pool[1], pool[2], pool[3] } }
end

local function pickUpgrade(i)
    levelup.opts[i].apply(player)
    pending = pending - 1
    levelup = nil
    if pending > 0 then openChoice() end
end

local function gainXp(n)
    player.xp = player.xp + n
    while player.xp >= player.xpNext do
        player.xp = player.xp - player.xpNext
        player.level = player.level + 1
        player.xpNext = 5 + player.level * 3
        player.maxhp = player.maxhp + 10
        player.hp = math.min(player.maxhp, player.hp + 10)
        player.dmg = player.dmg + 1
        pending = pending + 1
        if player.level >= 3 then player.nova = true end
    end
    if pending > 0 and not levelup then openChoice() end
end

local function moveDir()
    local dx = (love.keyboard.isDown("d", "right") and 1 or 0)
             - (love.keyboard.isDown("a", "q", "left") and 1 or 0)
    local dy = (love.keyboard.isDown("s", "down") and 1 or 0)
             - (love.keyboard.isDown("w", "z", "up") and 1 or 0)
    return dx, dy
end

local function doDash()
    if dead or levelup or player.dashCd > 0 then return end
    local dx, dy = moveDir()
    if dx == 0 and dy == 0 then dx, dy = player.fx, player.fy end
    local len = math.sqrt(dx * dx + dy * dy)
    if len == 0 then dx, dy, len = 1, 0, 1 end
    player.dashVx, player.dashVy = dx / len * 330, dy / len * 330
    player.dashT = 0.15
    player.invuln = math.max(player.invuln, 0.3)
    player.dashCd = player.dashCdMax
end

local function doNova()
    if dead or levelup or not player.nova or player.novaCd > 0 then return end
    player.novaCd = player.novaCdMax
    player.novaFlash = 0.3
    for j = #enemies, 1, -1 do
        if dist2(enemies[j], player) < 45 * 45 then
            enemies[j].hp = enemies[j].hp - 6
            if enemies[j].hp <= 0 then killEnemy(j) end
        end
    end
end

local function step(dt)
    if dead or levelup then return end
    time = time + dt
    player.fireCd = player.fireCd - dt
    player.invuln = player.invuln - dt
    player.dashCd = player.dashCd - dt
    player.novaCd = player.novaCd - dt
    player.novaFlash = player.novaFlash - dt

    -- movement or dash
    if player.dashT > 0 then
        player.dashT = player.dashT - dt
        player.x = math.max(player.r, math.min(WW - player.r, player.x + player.dashVx * dt))
        player.y = math.max(player.r, math.min(WH - player.r, player.y + player.dashVy * dt))
    else
        local dx, dy = moveDir()
        if dx ~= 0 or dy ~= 0 then
            local len = math.sqrt(dx * dx + dy * dy)
            player.x = math.max(player.r, math.min(WW - player.r, player.x + dx / len * player.speed * dt))
            player.y = math.max(player.r, math.min(WH - player.r, player.y + dy / len * player.speed * dt))
            player.fx, player.fy = dx / len, dy / len
        end
    end

    -- auto-attack on nearest enemy in range
    if player.fireCd <= 0 then
        local target, best = nil, 100 * 100
        for _, e in ipairs(enemies) do
            local d = dist2(e, player)
            if d < best then best, target = d, e end
        end
        if target then shootTowards(target.x, target.y) end
    end

    -- spawn waves
    spawnT = spawnT - dt
    if spawnT <= 0 and #enemies < 60 then
        spawnEnemy()
        spawnT = math.max(0.35, 1.5 - time * 0.02)
    end

    -- bullets
    for i = #bullets, 1, -1 do
        local b = bullets[i]
        b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
        b.life = b.life - dt
        local gone = b.life <= 0 or b.x < 0 or b.x > WW or b.y < 0 or b.y > WH
        if not gone then
            for j = #enemies, 1, -1 do
                local e = enemies[j]
                if dist2(b, e) < (e.r + 2) * (e.r + 2) then
                    e.hp = e.hp - player.dmg
                    if e.hp <= 0 then killEnemy(j) end
                    gone = true
                    break
                end
            end
        end
        if gone then table.remove(bullets, i) end
    end

    -- enemies chase and touch
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        local a = math.atan2(player.y - e.y, player.x - e.x)
        e.x, e.y = e.x + math.cos(a) * e.speed * dt, e.y + math.sin(a) * e.speed * dt
        if player.invuln <= 0 and dist2(e, player) < (e.r + player.r) * (e.r + player.r) then
            player.hp = player.hp - 8
            player.invuln = 0.6
            if player.hp <= 0 then dead = true end
        end
    end

    -- xp orbs
    for i = #orbs, 1, -1 do
        if dist2(orbs[i], player) < 14 * 14 then
            table.remove(orbs, i)
            gainXp(1)
        end
    end
end

-- automated check of the critical mechanics (GDD 16.5), run with --selftest
local function selftest()
    spawnT = 999  -- no wave spawns during the test
    -- auto-attack kills an enemy in range and drops an orb
    enemies[1] = { x = player.x + 40, y = player.y, r = 5, hp = 2, speed = 0 }
    for _ = 1, 60 do step(STEP) end
    assert(#enemies == 0 and #orbs == 1, "auto-attack did not kill")
    -- the orb levels up and opens the choice of 3
    player.xp = player.xpNext - 1
    player.x, player.y = orbs[1].x, orbs[1].y
    step(STEP)
    assert(player.level == 2 and levelup and #levelup.opts == 3, "level 2 did not open a choice")
    pickUpgrade(1)
    assert(levelup == nil and pending == 0, "choice did not close")
    -- dash grants i-frames and moves the player
    player.dashCd = 0
    doDash()
    assert(player.invuln > 0 and player.dashT > 0, "dash did not trigger")
    local x0, y0 = player.x, player.y
    for _ = 1, 6 do step(STEP) end
    assert(player.x ~= x0 or player.y ~= y0, "dash did not move the player")
    -- level 3 unlocks nova, which kills a nearby enemy
    while player.level < 3 do
        gainXp(player.xpNext - player.xp)
        while levelup do pickUpgrade(1) end
    end
    assert(player.nova, "level 3 did not unlock nova")
    enemies[1] = { x = player.x + 10, y = player.y, r = 5, hp = 3, speed = 0 }
    player.novaCd = 0
    doNova()
    assert(#enemies == 0, "nova did not kill")
    -- contact damage kills the player
    player.hp = 1
    player.invuln = 0
    enemies[1] = { x = player.x, y = player.y, r = 5, hp = 100, speed = 0 }
    step(STEP)
    assert(dead, "contact damage did not kill")
    print("SELFTEST OK")
    reset()
end

function love.load(args)  -- args: command-line arguments after the game folder
    for i, a in ipairs(args or {}) do
        if a == "--frames" then
            local n = tonumber(args[i + 1])
            assert(n and n > 0 and n % 1 == 0, "expected positive --frames count")
            check.frames = n
        elseif a == "--shot" then
            check.shot = assert(args[i + 1], "missing screenshot filename")
        elseif a == "--selftest" then
            check.selftest = true
        end
    end
    assert(not check.shot or check.frames, "--shot needs --frames")
    love.graphics.setDefaultFilter("nearest", "nearest")
    canvas = love.graphics.newCanvas(W, H)
    reset()
    if check.selftest then selftest() end
end

function love.keypressed(key)
    if levelup then
        if key == "1" then pickUpgrade(1)
        elseif key == "2" then pickUpgrade(2)
        elseif key == "3" then pickUpgrade(3) end
        return
    end
    if key == "space" then doDash() return end
    if key == "r" and dead then reset() end
end

function love.mousepressed(_, _, button)
    if button == 1 then doNova() end
end

function love.update(dt)
    if check.frames == check.count then
        print(("RUN OK frames=%d dead=%s level=%d enemies=%d save=%s")
            :format(check.count, tostring(dead), player.level, #enemies,
                    love.filesystem.getSaveDirectory()))
        love.event.quit(0)
        return
    end
    if check.frames then dt = STEP end  -- repeatable scripted run
    acc = acc + math.min(dt, 0.25)
    while acc >= STEP do
        step(STEP)
        acc = acc - STEP
    end
    check.count = check.count + 1
end

function love.draw()
    -- camera follows player, clamped to world
    cam.x = math.max(0, math.min(WW - W, player.x - W / 2))
    cam.y = math.max(0, math.min(WH - H, player.y - H / 2))

    love.graphics.setCanvas(canvas)
    love.graphics.clear(0.07, 0.06, 0.09)
    love.graphics.push()
    love.graphics.translate(-math.floor(cam.x), -math.floor(cam.y))

    love.graphics.setColor(0.13, 0.11, 0.16)
    for x = 0, WW, 32 do love.graphics.line(x, 0, x, WH) end
    for y = 0, WH, 32 do love.graphics.line(0, y, WW, y) end

    love.graphics.setColor(0.4, 0.8, 1)
    for _, o in ipairs(orbs) do love.graphics.circle("fill", o.x, o.y, 2) end
    love.graphics.setColor(0.75, 0.2, 0.25)
    for _, e in ipairs(enemies) do love.graphics.circle("fill", e.x, e.y, e.r) end
    love.graphics.setColor(1, 0.9, 0.5)
    for _, b in ipairs(bullets) do love.graphics.rectangle("fill", b.x - 1, b.y - 1, 2, 2) end
    if player.dashT > 0 then love.graphics.setColor(1, 1, 1) else love.graphics.setColor(1, 0.72, 0.3) end
    love.graphics.circle("fill", player.x, player.y, player.r)
    if player.novaFlash > 0 then
        love.graphics.setColor(0.6, 0.8, 1, player.novaFlash / 0.3 * 0.6)
        love.graphics.circle("line", player.x, player.y, 45)
    end

    love.graphics.pop()
    love.graphics.setColor(1, 1, 1)

    -- HUD (screen space)
    love.graphics.setColor(0.1, 0.1, 0.12)
    love.graphics.rectangle("fill", 6, 6, 60, 4)
    love.graphics.rectangle("fill", 6, 12, 60, 3)
    love.graphics.setColor(0.8, 0.15, 0.2)
    love.graphics.rectangle("fill", 6, 6, 60 * math.max(0, player.hp / player.maxhp), 4)
    love.graphics.setColor(0.3, 0.6, 1)
    love.graphics.rectangle("fill", 6, 12, 60 * player.xp / player.xpNext, 3)
    love.graphics.print(("Lv %d  %d:%02d"):format(player.level,
        math.floor(time / 60), math.floor(time % 60)), 70, 4)
    love.graphics.setColor(1, 1, 1, 0.55)
    love.graphics.print(("Dash %s | Nova %s"):format(
        player.dashCd <= 0 and "OK" or ("%.1f"):format(player.dashCd),
        player.nova and (player.novaCd <= 0 and "OK" or ("%.1f"):format(player.novaCd)) or "lv3"), 6, H - 12)
    if time < 8 then
        love.graphics.print("ZQSD/WASD: move | SPACE: dash | CLICK: nova", 6, H - 20)
    end

    if levelup then
        love.graphics.setColor(0, 0, 0, 0.7)
        love.graphics.rectangle("fill", 0, 0, W, H)
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf("LEVEL " .. player.level .. " - CHOOSE", 0, 50, W, "center")
        for i, o in ipairs(levelup.opts) do
            love.graphics.printf(("%d) %s"):format(i, o.label), 40, 74 + i * 14, W - 80, "center")
        end
    end

    if dead then
        love.graphics.setColor(0, 0, 0, 0.6)
        love.graphics.rectangle("fill", 0, 0, W, H)
        love.graphics.setColor(0.9, 0.9, 0.9)
        love.graphics.printf("YOU DIED", 0, H / 2 - 14, W, "center")
        love.graphics.printf(("Survived %d:%02d  -  Level %d"):format(
            math.floor(time / 60), math.floor(time % 60), player.level), 0, H / 2 - 2, W, "center")
        love.graphics.printf("R: retry", 0, H / 2 + 10, W, "center")
    end
    love.graphics.setCanvas()

    local w, h = love.graphics.getDimensions()
    local s = math.max(1, math.floor(math.min(w / W, h / H)))  -- integer scale only
    cam.scale = s
    love.graphics.draw(canvas, math.floor((w - W * s) / 2), math.floor((h - H * s) / 2), 0, s, s)
    if check.frames == check.count and check.shot then
        love.graphics.captureScreenshot(check.shot)
    end
end