-- src/gen.lua : génération procédurale des étages (salles façon Isaac, GDD phase 3a).
-- Chaîne start -> combats -> trésor (branche) + boss (fin), portes entre voisines.
local TILE = 16
local SIZES = { small = { 12, 7 }, normal = { 16, 8 }, big = { 18, 9 } } -- en tuiles

local M = {}

M.DIRS = {
    { n = "n", dx = 0, dy = -1 },
    { n = "s", dx = 0, dy = 1 },
    { n = "e", dx = 1, dy = 0 },
    { n = "w", dx = -1, dy = 0 },
}
M.OPP = { n = "s", s = "n", e = "w", w = "e" }

-- Points franchissables (centres des ouvertures), en coordonnées de salle.
M.GAP = {
    n = function(r)
        return r.w / 2, 6
    end,
    s = function(r)
        return r.w / 2, r.h - 6
    end,
    e = function(r)
        return r.w - 6, r.h / 2
    end,
    w = function(r)
        return 6, r.h / 2
    end,
}
-- Points posés sur le mur, pour détecter une transition.
M.GAPOUT = {
    n = function(r)
        return r.w / 2, 0
    end,
    s = function(r)
        return r.w / 2, r.h
    end,
    e = function(r)
        return r.w, r.h / 2
    end,
    w = function(r)
        return 0, r.h / 2
    end,
}

local function key(gx, gy)
    return gx .. "," .. gy
end

function M.genFloor(floor, seed)
    local rng = love.math.newRandomGenerator(seed)
    local rooms, byKey = {}, {}

    local function add(gx, gy, typ)
        local sz = "normal"
        if typ == "fight" then
            sz = ({ "small", "normal", "big" })[rng:random(3)]
        elseif typ == "boss" then
            sz = "big"
        end
        local r = {
            gx = gx,
            gy = gy,
            type = typ,
            w = SIZES[sz][1] * TILE,
            h = SIZES[sz][2] * TILE,
            doors = {},
            cleared = typ ~= "fight" and typ ~= "boss",
            entered = false,
            spawned = false,
            chest = typ == "treasure",
            count = (typ == "fight") and (2 + floor + rng:random(3)) or 0,
        }
        -- colonnes : salles de combat seulement, parcimonie (50% rien, 30% une, 20% deux en diagonale)
        r.columns = {}
        if typ == "fight" and sz ~= "small" then
            local roll = rng:random(10)
            local qs = { { 1, 1 }, { 3, 3 }, { 3, 1 }, { 1, 3 } }
            if roll > 5 and roll <= 8 then
                local i = rng:random(4)
                r.columns = { { x = r.w * qs[i][1] / 4, y = r.h * qs[i][2] / 4 } }
            elseif roll > 8 then
                local i = (rng:random(2) == 1) and 1 or 3
                r.columns = {
                    { x = r.w * qs[i][1] / 4, y = r.h * qs[i][2] / 4 },
                    { x = r.w * qs[i + 1][1] / 4, y = r.h * qs[i + 1][2] / 4 },
                }
            end
        end
        rooms[#rooms + 1] = r
        byKey[key(gx, gy)] = r
        return r
    end

    local function free_dir(r)
        local dirs = {}
        for _, d in ipairs(M.DIRS) do
            if
                not byKey[key(r.gx + d.dx, r.gy + d.dy)]
                and math.abs(r.gx + d.dx) <= 3
                and math.abs(r.gy + d.dy) <= 3
            then
                dirs[#dirs + 1] = d
            end
        end
        return dirs
    end

    -- chaîne principale : start puis combats
    local start = add(0, 0, "start")
    local cur, fights = start, { start }
    for _ = 1, math.min(7, 4 + floor) do
        local dirs = free_dir(cur)
        assert(#dirs > 0, "no free neighbor while chaining")
        local d = dirs[rng:random(#dirs)]
        cur = add(cur.gx + d.dx, cur.gy + d.dy, "fight")
        fights[#fights + 1] = cur
    end

    -- salle de trésor : branche d'un combat ; une chaîne en lacet peut encercler une
    -- salle, donc scan circulaire jusqu'au premier ancrage avec direction libre
    -- (le bout de chaîne a toujours au moins une direction libre).
    local anchor, dirs
    local first = 2 + rng:random(#fights - 2)
    for k = 0, #fights - 2 do
        local i = 2 + (first - 2 + k) % (#fights - 1)
        local ds = free_dir(fights[i])
        if #ds > 0 then
            anchor, dirs = fights[i], ds
            break
        end
    end
    assert(anchor, "no free neighbor for treasure")
    local d = dirs[rng:random(#dirs)]
    add(anchor.gx + d.dx, anchor.gy + d.dy, "treasure")

    -- boss : au bout de la chaîne (ou branche de secours sur n'importe quelle salle)
    local placed = false
    for _, r in ipairs({ fights[#fights] }) do
        local ds = free_dir(r)
        if #ds > 0 then
            local dd = ds[rng:random(#ds)]
            add(r.gx + dd.dx, r.gy + dd.dy, "boss")
            placed = true
        end
    end
    for _, r in ipairs(rooms) do
        if not placed then
            local ds = free_dir(r)
            if #ds > 0 then
                local dd = ds[rng:random(#ds)]
                add(r.gx + dd.dx, r.gy + dd.dy, "boss")
                placed = true
                break
            end
        end
    end
    assert(placed, "no room for boss")

    -- portes entre salles voisines
    for _, r in ipairs(rooms) do
        for _, dd in ipairs(M.DIRS) do
            if byKey[key(r.gx + dd.dx, r.gy + dd.dy)] then
                r.doors[dd.n] = true
            end
        end
    end
    -- lore narratif (STORY.md) : salles marquées — trésorerie, puis premières salles de combat
    local n_fights = 0
    for _, r in ipairs(rooms) do
        if r.type == "treasure" then
            r.lore = "F02"
        elseif r.type == "fight" then
            n_fights = n_fights + 1
            if n_fights == 1 then
                r.lore = "F03"
            elseif n_fights == 2 then
                r.lore = "F04"
            end
        end
    end
    return rooms
end

-- Mode ENFER : une seule carte continue, 12 zones en grille 4x3 sans portes ;
-- des seuils de colonnes (avec ouvertures) dessinent les zones entre elles.
function M.genInferno(seed)
    local rng = love.math.newRandomGenerator(seed)
    local ZW, ZH, ZC, ZR = 288, 144, 4, 3
    local r = {
        gx = 0,
        gy = 0,
        type = "inferno",
        w = ZW * ZC,
        h = ZH * ZR,
        zw = ZW,
        zh = ZH,
        zcols = ZC,
        zrows = ZR,
        zspawn = {},
        doors = {},
        cleared = false,
        entered = true,
        spawned = true,
        chest = false,
        count = 0,
        columns = {},
    }
    -- seuils : chaque frontière interne porte une rangée de colonnes sur toute la
    -- carte, ouvertures en 1re et 3e position pour laisser passer le joueur
    for c = 1, ZC - 1 do
        for k = 1, 5 do
            if k ~= 1 and k ~= 3 then
                r.columns[#r.columns + 1] = { x = c * ZW, y = (k - 0.5) / 5 * (ZR * ZH) }
            end
        end
    end
    for z = 1, ZR - 1 do
        for k = 1, 5 do
            if k ~= 1 and k ~= 3 then
                r.columns[#r.columns + 1] = { x = (k - 0.5) / 5 * (ZC * ZW), y = z * ZH }
            end
        end
    end
    -- une colonne éparsse par zone au hasard, pour le jeu d'ombre et la trajectoire
    for z = 1, ZC * ZR do
        if rng:random(2) == 1 then
            local a, b = rng:random(2), rng:random(2)
            r.columns[#r.columns + 1] = {
                x = ((z - 1) % ZC) * ZW + ZW * (a == 1 and 0.3 or 0.7),
                y = math.floor((z - 1) / ZC) * ZH + ZH * (b == 1 and 0.3 or 0.7),
            }
        end
    end
    return { r }
end

-- BFS depuis la salle de départ : renvoie les salles atteignables (test de connexion).
function M.reachable(rooms)
    local byKey = {}
    for _, r in ipairs(rooms) do
        byKey[key(r.gx, r.gy)] = r
    end
    local seen, queue = {}, { rooms[1] }
    seen[key(rooms[1].gx, rooms[1].gy)] = true
    while #queue > 0 do
        local r = table.remove(queue)
        for _, d in ipairs(M.DIRS) do
            local n = byKey[key(r.gx + d.dx, r.gy + d.dy)]
            if n and not seen[key(n.gx, n.gy)] then
                seen[key(n.gx, n.gy)] = true
                queue[#queue + 1] = n
            end
        end
    end
    local count = 0
    for _, r in ipairs(rooms) do
        if seen[key(r.gx, r.gy)] then
            count = count + 1
        end
    end
    return count
end

return M
