-- Prototype phase 3a (GDD) : donjon procédural en salles façon Isaac.
-- Combat hybride et level-up par choix de 3 inchangés depuis la phase 2.
-- Génération dans src/gen.lua, sprites dans src/sprites.lua, audio dans src/audio.lua ; le reste tient dans ce fichier.
local STEP = 1 / 60
local W, H = 640, 360 -- canvas (pixel art), une salle tient l'écran ; monde logique 320x180 rendu x2
local MAXFLOOR = 4
local gen = require("src.gen")
local di = require("data.items")
local ITEMS, SYNERGIES = di.items, di.synergies
local EDATA = require("data.enemies")

-- minimap: east must be right, south must be down (screen space)
local function map_pos(rm)
    return W - 92 + (rm.gx + 3) * 10, 12 + (rm.gy + 3) * 10
end

local acc, check = 0, { frames = nil, shot = nil, count = 0, selftest = false }
local testInput -- selftest only: fake held direction, so doors can be walked through
local canvas
local rooms, rmap, cur, floor, seed
local player, bullets, enemies, orbs, drops, ebullets, sprites, sfx, panelFont, fontMain, hudFont, itemTag, particles, afterimages
-- dead/victory/invOpen/pauseOpen/levelup : mutuellement exclusifs par construction (guards de keypressed et de step)
local time, dead, pending, levelup, victory, runKills, endHandled, invOpen

local usingPad = false -- dernier peripherique d'entree utilise : les indices affichent ses touches
local function hint(kb, pad)
    return usingPad and pad or kb
end

local UPGRADES = {
    {
        id = "dmg",
        label = "Damage +1",
        apply = function(p)
            p.dmg = p.dmg + 1
        end,
    },
    {
        id = "spd",
        label = "Attack speed +15%",
        apply = function(p)
            p.fireRate = p.fireRate * 0.85
        end,
    },
    {
        id = "hp",
        label = "Max HP +15",
        apply = function(p)
            p.maxhp = p.maxhp + 15
        end,
    },
    {
        id = "move",
        label = "Move speed +10%",
        apply = function(p)
            p.speed = p.speed * 1.1
        end,
    },
    {
        id = "dash",
        label = "Dash cooldown -0.25s",
        apply = function(p)
            p.dashCdMax = math.max(0.4, p.dashCdMax - 0.25)
        end,
    },
    {
        id = "nova",
        label = "Nova cooldown -1s",
        apply = function(p)
            p.novaCdMax = math.max(1.5, p.novaCdMax - 1)
        end,
    },
}

-- couleur d'accent par amélioration : bordure et barre des cartes de choix
local CHIP = {
    dmg = { 0.9, 0.3, 0.25 },
    spd = { 0.95, 0.8, 0.3 },
    hp = { 0.4, 0.85, 0.45 },
    move = { 0.4, 0.8, 0.9 },
    dash = { 1, 0.85, 0.5 },
    nova = { 0.5, 0.6, 1 },
}

-- stats de base du joueur ; toute autre valeur dérive de recalc_stats (phase 4b)
local BASE = { speed = 110, maxhp = 50, dmg = 2, fireRate = 0.5, dashCdMax = 1.2, novaCdMax = 5 }

-- Méta : monnaie (âmes) + améliorations permanentes achetées entre les runs.
-- Les rangs sont appliqués par recalc_stats() aux stats de base (seul écrivain).
local meta = {
    souls = 0,
    upg = {},
    fullscreen = false,
    cleared = false,
    bossKills = 0,
    unl = { dash = false, nova = false, shop = false },
    ach = {},
    items = {},
}
local unlock_ach -- déclarée tôt : give_item (avant meta_save) débloque au ramassage
local META_UPG = {
    {
        id = "vit",
        name = "VITALITY",
        max = 3,
        base = 50,
        desc = "+5 MAX HP",
        apply = function(p)
            p.maxhp = p.maxhp + 5
        end,
    },
    {
        id = "str",
        name = "STRENGTH",
        max = 3,
        base = 80,
        desc = "+1 DAMAGE",
        apply = function(p)
            p.dmg = p.dmg + 1
        end,
    },
    {
        id = "spi",
        name = "SWIFTNESS",
        max = 3,
        base = 60,
        desc = "-0.1s DASH CD",
        apply = function(p)
            p.dashCdMax = p.dashCdMax - 0.1
        end,
    },
    {
        id = "nov",
        name = "NOVA",
        max = 3,
        base = 70,
        desc = "-0.5s NOVA CD",
        apply = function(p)
            p.novaCdMax = math.max(1.5, p.novaCdMax - 0.5)
        end,
    },
    {
        id = "agi",
        name = "AGILITY",
        max = 3,
        base = 60,
        desc = "+5% SPEED",
        apply = function(p)
            p.speed = p.speed * 1.05
        end,
    },
    {
        id = "has",
        name = "HASTE",
        max = 3,
        base = 65,
        desc = "-10% ATTACK CD",
        apply = function(p)
            p.fireRate = p.fireRate * 0.9
        end,
    },
    {
        id = "ign",
        name = "IGNITION",
        max = 3,
        base = 75,
        desc = "R1: DASH IGNITES; +50% BURN/RANK",
        apply = function(p, r)
            if r == 1 then
                p.dashIgnite = true
            end
            p.burnMult = p.burnMult * 1.5
        end,
    },
    {
        id = "greed",
        name = "GREED",
        max = 3,
        base = 80,
        desc = "+15% SOULS / RANK",
        apply = function(p, r)
            p.soulMult = 1 + 0.15 * r
        end,
    },
}
local function meta_upg_str()
    local t = {}
    for _, u in ipairs(META_UPG) do
        t[#t + 1] = meta.upg[u.id] or 0
    end
    return table.concat(t, ",")
end

-- États de menu : title | help | shop | play, plus l'overlay pause en jeu
local mode, pauseOpen, menuSel, shopSel, pauseSel, levelSel = "title", false, 1, 1, 1, 1
-- Musique : 0 = ambiance vent (exploration), 1 = morceau de boss ; fondu 0,5 s (GDD 12.2)
local music, musicF, musicTarget = {}, 0, 0
local MUS_VOL = 0.55

-- Fragments narratifs (STORY.md v0) : textes cryptiques via un overlay unique ; anglais en jeu
local LORE = {
    F01 = "You woke nameless. The crypt kept yours.",
    F02 = "Offerings left here were returned, not taken.",
    F03 = "The faithful did not die. They remained.",
    F04 = "Do not pray. It answers prayers here.",
    F08 = "THE LAST CONFESSOR - You always come back.",
    F08B = "THE BELL-KEEPER - The bell tolls for you.",
    F08A = "THE ACOLYTE - Buried you once. Will again.",
    F10 = "Souls carried, names forgotten. One was yours.",
    F12 = "They are all here. All three.",
}
local EPITAPHS = {
    "The crypt keeps what it is given.",
    "Another name forgotten.",
    "The bell does not ring for you.",
    "Sleep. The descent is patient.",
}
local loreText, loreT, loreDur = "", 0, 0
local function set_lore(t, dur)
    loreText, loreT, loreDur = t, 0, dur
end
local endLine
local TITLE_ITEMS = { "ENTER THE CRYPT", "HOW TO PLAY", "UPGRADES", "ACHIEVEMENTS", "OPTIONS", "QUIT" }
local PAUSE_ITEMS = { "RESUME", "TITLE", "QUIT GAME" }
local ACHIEVEMENTS = {
    { id = "descend", name = "DESCEND", desc = "Finish the campaign" },
    { id = "the_deep", name = "THE DEEP", desc = "Reach floor 4" },
    { id = "unl_dash", name = "DASH", desc = "Claim dash from the first boss" },
    { id = "unl_nova", name = "NOVA", desc = "Claim nova from the second boss" },
    { id = "unl_shop", name = "OFFERINGS", desc = "Open the upgrades shop with the third boss" },

    { id = "pyromaniac", name = "PYROMANIAC", desc = "End a run with 8 fire tags" },
    { id = "full_synergy", name = "FULL SYNERGY", desc = "All synergies active in one run" },
    { id = "exterminator", name = "EXTERMINATOR", desc = "100 kills in one run" },
    { id = "untouchable", name = "UNTOUCHABLE", desc = "Kill a boss without taking a hit" },
    { id = "cremated", name = "CREMATED", desc = "50 burn kills in one run" },
    { id = "collector", name = "COLLECTOR", desc = "Discover every item" },
}

local function dist2(a, b)
    local dx, dy = a.x - b.x, a.y - b.y
    return dx * dx + dy * dy
end

-- colonnes : pousse circulaire hors du fut (joueur, dash, ennemis)
local COL_R = 8
local function push_out_columns(x, y, rad, r)
    for _, c in ipairs(r.columns) do
        local dx, dy = x - c.x, y - c.y
        local mr = rad + COL_R
        local d2 = dx * dx + dy * dy
        if d2 < mr * mr and d2 > 0.0001 then
            local d = math.sqrt(d2)
            x, y = c.x + dx / d * mr, c.y + dy / d * mr
        end
    end
    return x, y
end

local function mk_enemy(x, y, typ)
    local st = EDATA[typ or "base"]
    local speed = st.speed
    if typ ~= "runner" then
        speed = math.min(70, st.speed + floor * 4)
    end
    local m = {
        x = x,
        y = y,
        r = st.r,
        hp = st.hp + (floor - 1) * 3,
        speed = speed,
        dmg = st.dmg + (floor - 1) * 3,
        typ = typ or "base",
        mode = "chase",
    }
    -- un ennemi peut être dessiné avant son premier update (enfants splitter) : anim par défaut
    -- 4e étage : palier de difficulté dédié, le scaling linéaire par étage ne suffit pas
    if floor >= 4 then
        m.hp = m.hp * 1.4
        m.dmg = m.dmg * 1.3
    end
    local en = "enemy_" .. m.typ
    if sprites[en .. "_walk"] then
        m.dir = 2
        m.animImg = sprites[en .. "_idle"]
        m.animQ = sprites[en .. "IdleQ"][3]
    end
    return m
end

-- boss de l'étage : cycle de 3 sprites (1→boss3, 2→boss2, 3→boss) ; l'étage 4 réunît les trois
local function boss_kind(f)
    local b = (f - 1) % 3
    return b == 0 and "boss3" or (b == 1 and "boss2" or "boss")
end

local function mk_boss(x, y, bk)
    local b2 = bk == "boss2"
    local b3 = bk == "boss3"
    local e = {
        x = x,
        y = y,
        r = 10,
        hp = 50 + floor * 30,
        speed = b3 and 24 or (b2 and 26 or 32),
        dmg = b3 and 10 or (b2 and 12 or 15),
        boss = true,
        boss2 = b2 or nil,
        boss3 = b3 or nil,
        maxhp = 50 + floor * 30,
        mode = "chase",
        t = 1.5,
        next = b2 and "peal" or "ring",
        tx = 0,
        ty = 0,
        vx = 0,
        vy = 0,
    }
    -- les boss peuvent être dessinés avant leur premier update : anim par défaut
    e.animImg, e.animQ = sprites[bk .. "_idle"], sprites[bk .. "IdleQ"][3]
    return e
end

local function enter_room(r)
    cur = r
    r.entered = true
    musicTarget = (r.type == "boss" and not r.cleared) and 1 or 0
    if r.type == "boss" and not r.cleared then
        if floor == MAXFLOOR then
            set_lore(LORE.F12, 3)
        elseif floor == 3 then
            set_lore(LORE.F08, 3)
        elseif floor == 2 then
            set_lore(LORE.F08B, 3)
        else
            set_lore(LORE.F08A, 3)
        end
    end
    if r.lore and not r.loreDone then
        r.loreDone = true
        set_lore(LORE[r.lore], 3)
    end
    enemies, orbs = r.enemies or {}, r.orbs or {}
    particles = {}
    afterimages = {}
    r.enemies, r.orbs = enemies, orbs
    drops = r.drops or {}
    r.drops = drops
    ebullets = r.ebullets or {}
    r.ebullets = ebullets
    bullets = {}
    if not r.spawned then
        r.spawned = true
        if r.type == "fight" then
            local gaps = {}
            for _, d in ipairs(gen.DIRS) do
                local gx, gy = gen.GAP[d.n](r)
                gaps[#gaps + 1] = { x = gx, y = gy }
            end
            for k = 1, r.count do
                local typ = "base"
                -- splitter en premier : k%8==0 implique k%4==0, sinon la branche runner avalerait toujours
                if k % 8 == 0 and floor >= 3 then
                    typ = "splitter"
                elseif k % 4 == 0 then
                    typ = "runner"
                elseif k % 5 == 0 then
                    typ = "tank"
                elseif k % 6 == 0 and floor >= 2 then
                    typ = "spitter"
                elseif k % 7 == 0 and floor >= 2 then
                    typ = "charger"
                end
                local x, y = 12, 12
                for _ = 1, 10 do -- not on the entry point, not at room centre
                    x, y = love.math.random(12, r.w - 12), love.math.random(12, r.h - 12)
                    local ok = (x - r.w / 2) ^ 2 + (y - r.h / 2) ^ 2 > 1600
                    for _, g in ipairs(gaps) do
                        if (x - g.x) ^ 2 + (y - g.y) ^ 2 <= 576 then
                            ok = false
                        end
                    end
                    if ok then
                        break
                    end
                end
                enemies[#enemies + 1] = mk_enemy(x, y, typ)
            end
        elseif r.type == "boss" then
            if floor == MAXFLOOR then
                -- finale : les trois boss ensemble dans la grande salle
                for b = 1, 3 do
                    local a = (b - 1) / 3 * math.pi * 2
                    enemies[b] = mk_boss(r.w / 2 + math.cos(a) * 70, r.h / 2 + math.sin(a) * 45, boss_kind(b))
                end
            else
                enemies[1] = mk_boss(r.w / 2, r.h / 2, boss_kind(floor))
                enemies[2] = mk_enemy(r.w - 20, 20)
                enemies[3] = mk_enemy(20, r.h - 20)
            end
            player.bossClean = true
        end
    end
    if #enemies == 0 then
        r.cleared = true
    end
end

local function neighbor(r, dname)
    for _, d in ipairs(gen.DIRS) do
        if d.n == dname then
            return rmap[(r.gx + d.dx) .. "," .. (r.gy + d.dy)]
        end
    end
end

local function go_room(dname)
    local nr = neighbor(cur, dname)
    if not nr or not cur.cleared then
        return
    end
    enter_room(nr)
    player.x, player.y = gen.GAP[gen.OPP[dname]](nr)
end

local function new_floor()
    rooms = gen.genFloor(floor, seed + floor)
    rmap = {}
    for _, r in ipairs(rooms) do
        rmap[r.gx .. "," .. r.gy] = r
    end
    cur = rooms[1]
    enter_room(cur)
    player.x, player.y = cur.w / 2, cur.h / 2
end

-- seul écrivain des stats du joueur : base + niveau + améliorations + objets + synergies.
-- Le heal suit le delta de maxhp, jamais une mutation isolée.
local function recalc_stats()
    local hp, oldMax = player.hp or 0, player.maxhp or 0
    player.speed = BASE.speed
    player.dmg = BASE.dmg + (player.level - 1)
    player.maxhp = BASE.maxhp + (player.level - 1) * 10
    player.fireRate = BASE.fireRate
    player.dashCdMax = BASE.dashCdMax
    player.novaCdMax = BASE.novaCdMax
    player.burnMult, player.dashIgnite, player.armorMult, player.soulMult = 1, false, 1, 1
    player.novaBurn, player.thorns, player.wraith, player.kiln = false, false, false, false
    for _, u in ipairs(META_UPG) do
        for r = 1, meta.upg[u.id] or 0 do
            u.apply(player, r)
        end
    end
    player.nova = player.items.nova_core or false -- nova vient du coffre du 2e boss, plus du niveau
    for _, id in ipairs(player.upgrades) do
        for _, u in ipairs(UPGRADES) do
            if u.id == id then
                u.apply(player)
                break
            end
        end
    end
    player.tags = {}
    for _, id in ipairs(player.itemList) do
        for _, it in ipairs(ITEMS) do
            if it.id == id then
                for _, t in ipairs(it.tags) do
                    player.tags[t] = (player.tags[t] or 0) + 1
                end
                for k, v in pairs(it.mods) do
                    if k == "dashCd" then
                        player.dashCdMax = math.max(0.4, player.dashCdMax + v)
                    elseif k == "novaCd" then
                        player.novaCdMax = math.max(1.5, player.novaCdMax + v)
                    else
                        player[k] = player[k] + v
                    end
                end
                break
            end
        end
    end
    for _, s in ipairs(SYNERGIES) do
        local ok = true
        for tag, n in pairs(s.need) do
            if (player.tags[tag] or 0) < n then
                ok = false
            end
        end
        if ok then
            if s.id == "pyromancy" then
                player.burnMult = player.burnMult * 2
            elseif s.id == "symbiosis" then
                player.dashIgnite = true
            elseif s.id == "ward" then
                player.armorMult = 0.7
            elseif s.id == "ember_storm" then
                player.novaBurn = true
            elseif s.id == "wraith_step" then
                player.dashCdMax = player.dashCdMax * 0.8
                player.wraith = true
            elseif s.id == "spiked_ward" then
                player.thorns = true
            elseif s.id == "kiln" then
                player.kiln = true
            elseif s.id == "crypt_remembers" then
                player.dmg = player.dmg + 3
                player.maxhp = player.maxhp + 20
            end
        end
    end
    player.hp = math.min(hp + math.max(0, player.maxhp - oldMax), player.maxhp)
end

local function give_item(id)
    if player.items[id] then
        return -- pas de doublon dans itemList (coffre déjà consommé)
    end
    player.items[id] = true
    meta.items[id] = true -- collector : découverts entre les runs, persistés
    local all = true
    for _, it in ipairs(ITEMS) do
        if not meta.items[it.id] then
            all = false
        end
    end
    if all then
        unlock_ach("collector")
    end
    player.itemList[#player.itemList + 1] = id
    for _, it in ipairs(ITEMS) do
        if it.id == id and it.lore then
            local txt = it.lore
            -- les deux abilities sont annoncees en tete de banniere au ramassage
            if id == "dash_core" then
                txt = "DASH UNLOCKED — " .. hint("SPACE", "A") .. ". " .. txt
            elseif id == "nova_core" then
                txt = "NOVA UNLOCKED — " .. hint("E", "X") .. ". " .. txt
            else
                -- nom de l'objet en tete de banniere (les ids sont deja des noms lisibles)
                txt = (id:gsub("_", " ")):upper() .. " — " .. txt
            end
            set_lore(txt, 2.5)
            break
        end
    end
    recalc_stats()
end

local function random_item()
    local pool = {}
    for _, it in ipairs(ITEMS) do
        if not player.items[it.id] and not it.bossDrop then
            pool[#pool + 1] = it.id
        end
    end
    if #pool == 0 then
        return nil
    end
    return pool[love.math.random(#pool)]
end

-- Une sauve est intacte si elle va de souls= à la ligne items= sans coupure :
-- une écriture interrompue perd la queue (déblocages, items), pas la tête.
local function meta_intact(content)
    return content ~= nil
        and content:match("^souls=%d+\n") ~= nil
        and content:match("\nitems=[%w_,]*\n$") ~= nil
end

-- meta-currency: souls banked at run end, persisted in save dir (meta déclaré près de BASE)
local function meta_parse(file)
    local sawBK = false
    for line in love.filesystem.lines(file) do
            local v = line:match("^souls=(%d+)$")
            if v then
                meta.souls = tonumber(v)
            end
            local f = line:match("^fullscreen=(%d+)$")
            if f then
                meta.fullscreen = f == "1"
            end
            local c = line:match("^cleared=(%d+)$")
            if c then
                meta.cleared = c == "1"
            end

            local bk = line:match("^bossKills=(%d+)$")
            if bk then
                meta.bossKills = tonumber(bk)
                sawBK = true
            end
            local ul = line:match("^unl=([dns]*)$")
            for ch in (ul or ""):gmatch("%a") do
                meta.unl[ch == "d" and "dash" or (ch == "n" and "nova" or "shop")] = true
            end
            local a = line:match("^ach=([%w_,]*)$")
            -- %w ne contient pas le _ : découper sur les virgules, sinon les ids
            -- à underscore (unl_dash, dash_core) se reconnectent mal au chargement
            for id in (a or ""):gmatch("[^,]+") do
                meta.ach[id] = true
            end
            local its = line:match("^items=([%w_,]*)$")
            for id in (its or ""):gmatch("[^,]+") do
                meta.items[id] = true
            end
            local raw = line:match("^upg=([%d,]+)$")
            local u = {}
            for d in (raw or ""):gmatch("%d+") do
                u[#u + 1] = tonumber(d)
            end
            if #u > 0 then
                for i, up in ipairs(META_UPG) do
                    meta.upg[up.id] = tonumber(u[i]) or 0
                end
            end
        end
    if not sawBK and meta.cleared then
        meta.bossKills = 2 -- ancienne sauve : jeu déjà fini, on préserve les rangs ouverts
    end
    -- ancienne sauve sans la ligne unl : déblocages reconstruits depuis bossKills
    -- (ancien schéma : moitiés de rangs au 1er et 2e boss, tout ouvert dès 2)
    if not sawBK then
        if meta.bossKills >= 1 then
            meta.unl.dash = true
        end
        if meta.bossKills >= 2 then
            meta.unl.nova, meta.unl.shop = true, true
        end
    end
    -- rattrapage : un déblocage déjà en sauve mérite son achievement ; sans ça un
    -- jalon de mort déjà passé (ou une sauve héritée) le rendrait inaccessible à jamais
    if meta.unl.dash and meta.bossKills >= 1 then
        unlock_ach("unl_dash")
    end
    if meta.unl.nova and meta.bossKills >= 2 then
        unlock_ach("unl_nova")
    end
    if meta.unl.shop and meta.bossKills >= 3 then
        unlock_ach("unl_shop")
    end
    return sawBK
end

local function meta_load()
    local content = love.filesystem.getInfo("meta.json") and love.filesystem.read("meta.json")
    if meta_intact(content) then
        meta_parse("meta.json")
    else
        -- sauve corrompue ou tronquée : on restaure la dernière sauve intacte en backup
        local bak = love.filesystem.getInfo("meta.json.bak") and love.filesystem.read("meta.json.bak")
        if meta_intact(bak) then
            love.filesystem.write("meta.json", bak)
            meta_parse("meta.json")
            print("meta.json corrompue : restaurée depuis meta.json.bak")
        elseif content then
            -- ni l'une ni l'autre valides (ancienne sauve, fichier neuf) : parseur tolérant
            meta_parse("meta.json")
        end
    end
end
-- ids en ordre de table : sauvegarde lisible et roundtrip déterministe
local function meta_ids_str(tbl, list)
    local t = {}
    for _, v in ipairs(list) do
        if tbl[v.id] then
            t[#t + 1] = v.id
        end
    end
    return table.concat(t, ",")
end

local function meta_save()
    if check.selftest or check.soak then
        return
    end
    local data = "souls="
        .. meta.souls
        .. "\nupg="
        .. meta_upg_str()
        .. "\nfullscreen="
        .. (meta.fullscreen and "1" or "0")
        .. "\ncleared="
        .. (meta.cleared and "1" or "0")
        .. "\nbossKills="
        .. meta.bossKills
        .. "\nunl="
        .. (meta.unl.dash and "d" or "")
        .. (meta.unl.nova and "n" or "")
        .. (meta.unl.shop and "s" or "")
        .. "\nach="
        .. meta_ids_str(meta.ach, ACHIEVEMENTS)
        .. "\nitems="
        .. meta_ids_str(meta.items, ITEMS)
        .. "\n"
    -- la dernière sauve intacte sert de backup : une écriture coupée en deux ne
    -- laisse pas seulement une sauve tronquée
    local prev = love.filesystem.getInfo("meta.json") and love.filesystem.read("meta.json")
    if meta_intact(prev) then
        love.filesystem.write("meta.json.bak", prev)
    end
    love.filesystem.write("meta.json", data)
end

unlock_ach = function(id)
    if not meta.ach[id] then
        meta.ach[id] = true
        meta_save()
    end
end

-- conditions lues sur l'état existant (tags, kills, burn, items découverts) ;
-- appelée en fin de run et au ramassage du dernier item
local function check_achievements()
    if meta.cleared then
        unlock_ach("descend")
    end

    if (player.tags.fire or 0) >= 8 then
        unlock_ach("pyromaniac")
    end
    local n = 0
    for _, s in ipairs(SYNERGIES) do
        local ok = true
        for tag, k in pairs(s.need) do
            if (player.tags[tag] or 0) < k then
                ok = false
            end
        end
        if ok then
            n = n + 1
        end
    end
    if n == #SYNERGIES then
        unlock_ach("full_synergy")
    end
    if runKills >= 100 then
        unlock_ach("exterminator")
    end
    if (player.burnKills or 0) >= 50 then
        unlock_ach("cremated")
    end
    local all = true
    for _, it in ipairs(ITEMS) do
        if not meta.items[it.id] then
            all = false
        end
    end
    if all then
        unlock_ach("collector")
    end
end

-- mode d'affichage : fenêtré par défaut — le plein écran XWayland gèle la session
-- sous mutter 51 (déc. 2026), mais l'utilisateur peut basculer via OPTIONS (persisté).
local function apply_display_mode()
    local dw, dh = love.window.getDesktopDimensions()
    if meta.fullscreen then
        love.window.setMode(dw, dh, { fullscreen = true, fullscreentype = "desktop" })
    else
        love.window.setMode(dw, dh)
    end
end
local function run_souls()
    local base = runKills + (floor - 1) * 10 + (victory and 25 or 0)
    return math.floor(base * (player.soulMult or 1))
end

-- déclarés avant reset() : sinon reset() écrirait des globales au lieu des états de jeu
local shakeT, shakeDur, shakeAmp, freezeT = 0, 1, 0, 0

local function reset()
    seed = love.math.random(1, 1000000000)
    floor = 1
    player = {
        x = 0,
        y = 0,
        r = 8,
        fx = 1,
        fy = 0,
        fireCd = 0,
        burnKills = 0,
        bossClean = false,
        invuln = 0,
        level = 1,
        xp = 0,
        xpNext = 5,
        dashT = 0,
        dashVx = 0,
        dashVy = 0,
        dashCd = 0,
        novaCd = 0,
        novaFlash = 0,
        animT = 0,
        animS = "idle",
        dir = 2,
        items = {},
        itemList = {},
        upgrades = {},
        tags = {},
    }
    -- déblocages permanents : dash et nova sont portés dès le départ de chaque run
    if meta.unl.dash then
        player.items.dash_core = true
        player.itemList[#player.itemList + 1] = "dash_core"
    end
    if meta.unl.nova then
        player.items.nova_core = true
        player.itemList[#player.itemList + 1] = "nova_core"
    end
    recalc_stats()
    player.hp = player.maxhp
    time, dead, pending, levelup, victory = 0, false, 0, nil, false
    runKills, endHandled = 0, false
    invOpen, pauseOpen, musicTarget = false, false, 0
    shakeT, freezeT = 0, 0
    -- pause -> titre -> nouveau run : la musique laissée en pause par le menu reste morte sinon
    if not music.explore:isPlaying() then
        music.explore:play()
        music.boss:play()
    end
    new_floor()
    set_lore(LORE.F01, 3)
end

local function start_run()
    reset()
    mode = "play"
end

-- méta : la boutique s'ouvre d'un coup au 3e boss tué (déblocage permanent)
local function buy_meta(i)
    local u = META_UPG[i]
    local r = meta.upg[u.id] or 0
    local c = u.base * (r + 1)
    if r >= u.max or not meta.unl.shop or meta.souls < c then
        return
    end
    meta.souls = meta.souls - c
    meta.upg[u.id] = r + 1
    meta_save()
end

local function title_activate()
    if menuSel == 1 then
        start_run()
    elseif menuSel == 2 then
        mode = "help"
    elseif menuSel == 3 then
        mode, shopSel = "shop", 1
    elseif menuSel == 4 then
        mode = "achievements"
    elseif menuSel == 5 then
        mode = "options"
    else
        love.event.quit()
    end
end

local function pause_activate()
    if pauseSel == 1 then
        pauseOpen = false
    elseif pauseSel == 2 then
        mode = "title"
    else
        love.event.quit()
    end
end

-- particules : petits carrés pixel avec fondu d'alpha (poussière, sang, étincelles)
local function do_shake(amp, dur)
    shakeT, shakeDur, shakeAmp = dur, dur, amp
end
local P_BLOOD, P_BLOODD, P_DUST, P_SPARK =
    { 0.76, 0.16, 0.22 }, { 0.45, 0.08, 0.13 }, { 0.42, 0.38, 0.48 }, { 1, 0.85, 0.5 }
local function puff(x, y, n, col, spd, life, dirA, spread, fx)
    if #particles > 400 then
        return
    end
    for _ = 1, n do
        local a = dirA and (dirA + (love.math.random() - 0.5) * (spread or 1.2)) or (love.math.random() * math.pi * 2)
        local v = spd * (0.4 + love.math.random() * 0.6)
        local l = life * (0.6 + love.math.random() * 0.4)
        particles[#particles + 1] = {
            x = x,
            y = y,
            vx = math.cos(a) * v,
            vy = math.sin(a) * v * 0.45,
            life = l,
            max = l,
            col = col,
            sz = 1,
            fx = fx,
        }
    end
end

local function kill_enemy(j)
    local e = enemies[j]
    if (e.burn or 0) > 0 then
        player.burnKills = (player.burnKills or 0) + 1
    end
    runKills = runKills + 1
    sfx.kill:play()
    orbs[#orbs + 1] = { x = e.x, y = e.y }
    if player.kiln then
        for _, o in ipairs(enemies) do
            if o ~= e and dist2(o, e) < 900 then
                o.burn = 3
            end
        end
    end
    puff(e.x, e.y, 12, P_BLOOD, 80, 0.45)
    puff(e.x, e.y, 5, P_BLOODD, 60, 0.5)
    if e.boss then
        if player.bossClean then
            unlock_ach("untouchable")
        end
        do_shake(8, 0.3)
        musicTarget = 0
        -- méta : les trois premières morts de boss ouvrent dash, nova et la boutique, pour toujours
        meta.bossKills = meta.bossKills + 1
        if meta.bossKills == 1 then
            meta.unl.dash = true
            unlock_ach("unl_dash")
            set_lore("FIRST BOSS SLAIN — DASH UNLOCKED FOR GOOD.", 3)
        elseif meta.bossKills == 2 then
            meta.unl.nova = true
            unlock_ach("unl_nova")
            set_lore("SECOND BOSS SLAIN — NOVA UNLOCKED FOR GOOD.", 3)
        end
        meta_save()
    end -- shake réservé aux moments qui comptent : boss et touché joueur
    freezeT = e.boss and 0.1 or 0.07
    if e.boss and floor < MAXFLOOR then
        -- coffre de boss : les trois premières morts livrent dash puis nova, ensuite un
        -- objet aléatoire ; la finale du 4e étage n'a pas de coffre, juste la victoire
        cur.chest = true
        cur.chestBoss = true
        cur.chestId = meta.bossKills == 1 and "dash_core" or (meta.bossKills == 2 and "nova_core" or nil)
        -- le coffre du 3e boss porte l'ouverture de la boutique ; tant qu'elle est
        -- fermée, tout coffre de boss la représente (pas de verrouillage définitif
        -- si le joueur meurt avant l'ouverture)
        cur.chestShop = (meta.bossKills >= 3 and not meta.unl.shop) or nil
        cur.chestPos = { x = e.x, y = e.y }
    end
    if e.typ == "splitter" then
        for k = 1, 2 do
            local m = mk_enemy(e.x + (k * 8 - 12), e.y, "base")
            m.hp, m.r = 6, 6
            enemies[#enemies + 1] = m
        end
    end
    -- les items ne viennent plus des monstres : coffres seulement (trésor + coffre de boss)
    if love.math.random(100) <= 7 then
        orbs[#orbs + 1] = { x = e.x, y = e.y, heal = true }
    end
    table.remove(enemies, j)
end

local function shoot_towards(tx, ty)
    local a = math.atan2(ty - player.y, tx - player.x)
    sfx.shoot:play()
    bullets[#bullets + 1] = {
        x = player.x,
        y = player.y,
        vx = math.cos(a) * 220,
        vy = math.sin(a) * 220,
        life = 1.2,
    }
    player.fireCd = player.fireRate
end

local function open_choice()
    local pool = {}
    for _, u in ipairs(UPGRADES) do
        -- les amelios d'une ability ne sortent pas si l'ability est verrouillee
        if (u.id ~= "nova" or player.nova) and (u.id ~= "dash" or player.items.dash_core) then
            pool[#pool + 1] = u
        end
    end
    for i = #pool, 2, -1 do
        local j = love.math.random(i)
        pool[i], pool[j] = pool[j], pool[i]
    end
    sfx.levelup:play()
    levelSel = 1
    levelup = { opts = { pool[1], pool[2], pool[3] }, t0 = love.timer.getTime() }
end

local function pick_upgrade(i)
    player.upgrades[#player.upgrades + 1] = levelup.opts[i].id
    recalc_stats()
    pending = pending - 1
    levelup = nil
    if pending > 0 then
        open_choice()
    end
end

local function gain_xp(n)
    player.xp = player.xp + n
    while player.xp >= player.xpNext do
        player.xp = player.xp - player.xpNext
        player.level = player.level + 1
        player.xpNext = 5 + player.level * 3
        pending = pending + 1
    end
    recalc_stats()
    if pending > 0 and not levelup then
        open_choice()
    end
end

local pad = nil -- manette en cache (love.joystickadded/removed + love.load)
function love.joystickadded(j)
    pad = j
end
function love.joystickremoved(j)
    if pad == j then
        pad = nil
    end
end

local padNavT = 0 -- cooldown : le stick ne doit pas defiler les menus image par image
local function pad_menu_nav(dt)
    if not pad or (mode == "play" and not pauseOpen and not levelup) then
        return
    end
    padNavT = padNavT - dt
    local jx, jy = pad:getAxes()
    if levelup then
        -- sur les cartes de level-up, l'axe horizontal du stick choisit gauche/droite, comme le dpad
        if math.abs(jx) <= 0.5 then
            padNavT = 0
        elseif padNavT <= 0 then
            padNavT = 0.3
            love.keypressed(jx < 0 and "left" or "right")
        end
        return
    end
    if math.abs(jy) <= 0.5 then
        padNavT = 0
    elseif padNavT <= 0 then
        padNavT = 0.3
        love.keypressed(jy < 0 and "up" or "down")
    end
end

local function move_dir()
    if testInput then
        return testInput[1], testInput[2]
    end
    local dx = (love.keyboard.isDown("d", "right") and 1 or 0) - (love.keyboard.isDown("a", "q", "left") and 1 or 0)
    local dy = (love.keyboard.isDown("s", "down") and 1 or 0) - (love.keyboard.isDown("w", "z", "up") and 1 or 0)
    if dx ~= 0 or dy ~= 0 then
        usingPad = false
    end
    if pad then
        local jx, jy = pad:getAxes() -- getAxes renvoie tous les axes d'un coup ; l'index en argument est ignoré
        local px, py = 0, 0
        if math.abs(jx) > 0.25 then
            px = jx
        end
        if math.abs(jy) > 0.25 then
            py = jy
        end
        if pad:isDown(12) then -- dpad : meme effet que le stick, en digital
            py = py - 1
        end
        if pad:isDown(13) then
            py = py + 1
        end
        if pad:isDown(14) then
            px = px - 1
        end
        if pad:isDown(15) then
            px = px + 1
        end
        if px ~= 0 or py ~= 0 then
            dx, dy = dx + px, dy + py
            usingPad = true
        end
    end
    return dx, dy
end

local function do_dash()
    if dead or levelup or victory or player.dashCd > 0 or not player.items.dash_core then
        return
    end
    local dx, dy = move_dir()
    if dx == 0 and dy == 0 then
        dx, dy = player.fx, player.fy
    end
    local len = math.sqrt(dx * dx + dy * dy)
    if len == 0 then
        dx, dy, len = 1, 0, 1
    end
    player.dashVx, player.dashVy = dx / len * 330, dy / len * 330
    sfx.dash:play()
    player.dashT = 0.15
    player.invuln = math.max(player.invuln, 0.3)
    player.dashCd = player.dashCdMax
    local bx, by = player.x - dx / len * 8, player.y - dy / len * 8
    local back = math.atan2(-dy, -dx)
    puff(bx, by, 10, P_DUST, 70, 0.4, back, 1.4)
    puff(bx, by, 5, P_SPARK, 120, 0.3, back, 0.8)
    if player.wraith then
        afterimages[#afterimages + 1] = { x = player.x, y = player.y, life = 0.22, max = 0.22, dir = player.dir }
    end
end

local function do_nova()
    if dead or levelup or victory or not player.nova or player.novaCd > 0 then
        return
    end
    player.novaCd = player.novaCdMax
    sfx.nova:play()
    player.novaFlash = 0.3
    if player.novaBurn then
        for a = 0, 7 do
            puff(
                player.x + math.cos(a * math.pi / 4) * 20,
                player.y + math.sin(a * math.pi / 4) * 12,
                1,
                { 1, 1, 1 },
                20,
                0.4,
                nil,
                nil,
                "fx_ember"
            )
        end
    end
    for j = #enemies, 1, -1 do
        if dist2(enemies[j], player) < 45 * 45 then
            enemies[j].hp = enemies[j].hp - 3 * player.dmg
            if player.novaBurn then
                enemies[j].burn = 3
            end
            if enemies[j].hp <= 0 then
                kill_enemy(j)
            end
        end
    end
end

-- boss2 (Bell-Keeper) : « sonnerie » = anneaux répétés ; phase 2 (pv<50%) accélère et double
local function boss2_ai(e, dt)
    e.phase = e.hp < e.maxhp * 0.5 and 2 or 1
    if e.phase == 2 and e.speed < 30 then
        e.speed = 36
    end
    e.t = e.t - dt
    if e.mode == "chase" then
        local a = math.atan2(player.y - e.y, player.x - e.x)
        e.x, e.y = e.x + math.cos(a) * e.speed * dt, e.y + math.sin(a) * e.speed * dt
        if e.t <= 0 then
            e.mode, e.t = "telegraph", 0.5
        end
    elseif e.mode == "telegraph" then
        if e.t <= 0 then
            e.mode, e.t = "peal", e.phase == 2 and 0.22 or 0.3
            e.pulse = e.phase == 2 and 4 or 3
        end
    elseif e.mode == "peal" then
        if e.t <= 0 then
            if e.pulse > 0 then
                e.pulse = e.pulse - 1
                local n = 10 + e.phase * 2
                local off = (e.pulse % 2) * (math.pi / n)
                for i = 0, n - 1 do
                    local a = i / n * 2 * math.pi + off
                    ebullets[#ebullets + 1] =
                        { x = e.x, y = e.y, vx = math.cos(a) * 70, vy = math.sin(a) * 70, life = 3 }
                end
                e.t = e.phase == 2 and 0.22 or 0.3
            else
                e.mode, e.t = "recover", 0.9
            end
        end
    elseif e.mode == "recover" then
        if e.t <= 0 then
            e.mode, e.t = "chase", 2.0
        end
    end
end

-- boss3 (Acolyte) : « litanie » = spirale tournante ; phase 2 (pv<50%) : double spirale + plus rapide
local function boss3_ai(e, dt)
    e.phase = e.hp < e.maxhp * 0.5 and 2 or 1
    if e.phase == 2 and e.speed < 30 then
        e.speed = 34
    end
    e.t = e.t - dt
    if e.mode == "chase" then
        local a = math.atan2(player.y - e.y, player.x - e.x)
        e.x, e.y = e.x + math.cos(a) * e.speed * dt, e.y + math.sin(a) * e.speed * dt
        if e.t <= 0 then
            e.mode, e.t = "telegraph", 0.5
        end
    elseif e.mode == "telegraph" then
        if e.t <= 0 then
            e.mode, e.t = "litany", 1.5
        end
    elseif e.mode == "litany" then
        e.emitT = (e.emitT or 0) - dt
        if e.emitT <= 0 then
            e.emitT = 0.09
            e.spirA = (e.spirA or 0) + 0.42
            local arms = e.phase == 2 and 2 or 1
            for i = 0, arms - 1 do
                local a = e.spirA + i * math.pi
                ebullets[#ebullets + 1] = { x = e.x, y = e.y, vx = math.cos(a) * 80, vy = math.sin(a) * 80, life = 3 }
            end
        end
        if e.t <= 0 then
            e.mode, e.t = "recover", 0.9
        end
    elseif e.mode == "recover" then
        if e.t <= 0 then
            e.mode, e.t = "chase", 2.0
        end
    end
end

-- boss state machine: chase -> telegraph (flash) -> ring or charge -> recover
local function boss_ai(e, r, dt)
    if e.boss2 then
        boss2_ai(e, dt)
        return
    end
    if e.boss3 then
        boss3_ai(e, dt)
        return
    end
    e.phase = e.hp < e.maxhp * 0.33 and 3 or (e.hp < e.maxhp * 0.66 and 2 or 1)
    e.t = e.t - dt
    if e.mode == "chase" then
        local a = math.atan2(player.y - e.y, player.x - e.x)
        e.x, e.y = e.x + math.cos(a) * e.speed * dt, e.y + math.sin(a) * e.speed * dt
        if e.t <= 0 then
            e.mode = "telegraph"
            e.t = 0.6
            e.atk = e.next
            e.next = e.next == "ring" and "charge" or "ring"
            local a2 = math.atan2(player.y - e.y, player.x - e.x)
            e.tx, e.ty = math.cos(a2), math.sin(a2)
        end
    elseif e.mode == "telegraph" then
        if e.t <= 0 then
            if e.atk == "ring" then
                local n = 6 + e.phase * 2
                for i = 0, n - 1 do
                    local a = i / n * 2 * math.pi
                    ebullets[#ebullets + 1] =
                        { x = e.x, y = e.y, vx = math.cos(a) * 90, vy = math.sin(a) * 90, life = 3 }
                end
                e.mode = "recover"
                e.t = 0.8
            else
                e.mode = "charge"
                e.t = 0.35
                e.vx, e.vy = e.tx * 260, e.ty * 260
            end
        end
    elseif e.mode == "charge" then
        e.x, e.y = e.x + e.vx * dt, e.y + e.vy * dt
        if e.t <= 0 or e.x < e.r or e.x > r.w - e.r or e.y < e.r or e.y > r.h - e.r then
            e.x = math.max(e.r, math.min(r.w - e.r, e.x))
            e.y = math.max(e.r, math.min(r.h - e.r, e.y))
            e.mode = "recover"
            e.t = 0.8
        end
    elseif e.mode == "recover" then
        if e.t <= 0 then
            e.mode = "chase"
            e.t = ({ [1] = 2.5, [2] = 2.0, [3] = 1.4 })[e.phase]
        end
    end
end

-- movement or dash + animation state : dash > marche > idle, facing 8 directions par le mouvement
local function move_player(dt, r)
    if player.dashT > 0 then
        player.dashT = player.dashT - dt
        player.x = math.max(player.r, math.min(r.w - player.r, player.x + player.dashVx * dt))
        player.y = math.max(player.r, math.min(r.h - player.r, player.y + player.dashVy * dt))
        if player.dashIgnite then
            if love.math.random() < 0.5 then
                puff(player.x, player.y + 4, 1, { 1, 1, 1 }, 12, 0.3, nil, nil, "fx_ember")
            end
            for _, e in ipairs(enemies) do
                if dist2(e, player) < (e.r + player.r + 2) ^ 2 then
                    e.burn = 3
                end
            end
        end
    else
        local dx, dy = move_dir()
        if dx ~= 0 or dy ~= 0 then
            local len = math.sqrt(dx * dx + dy * dy)
            player.x = math.max(player.r, math.min(r.w - player.r, player.x + dx / len * player.speed * dt))
            player.y = math.max(player.r, math.min(r.h - player.r, player.y + dy / len * player.speed * dt))
            player.fx, player.fy = dx / len, dy / len
        end
    end

    player.x, player.y = push_out_columns(player.x, player.y, player.r, r)

    local mdx, mdy = move_dir()
    local astate = (player.dashT > 0) and "dash" or ((mdx ~= 0 or mdy ~= 0) and "walk" or "idle")
    if astate ~= player.animS then
        player.animS, player.animT = astate, 0
    end
    player.animT = player.animT + dt
    if mdx ~= 0 or mdy ~= 0 then
        player.dir = ((math.floor(math.atan2(mdy, mdx) / (math.pi / 4) + 0.5) % 8) + 8) % 8
    end
    local af = astate == "idle" and 0 or math.floor(player.animT / (astate == "dash" and 0.05 or 0.07)) % 8
    player.animImg = astate == "idle" and sprites.player_idle or sprites.player_walk
    player.animQ = astate == "idle" and sprites.playerQ[player.dir + 1] or sprites.playerWalkQ[player.dir * 8 + af + 1]
end

-- bullets joueur contre ennemis, puis bullets de boss/spitters contre le joueur
local function step_bullets(dt, r)
    for i = #bullets, 1, -1 do
        local b = bullets[i]
        b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
        b.life = b.life - dt
        local gone = b.life <= 0 or b.x < 0 or b.x > r.w or b.y < 0 or b.y > r.h
        if not gone then
            for j = #enemies, 1, -1 do
                local e = enemies[j]
                if dist2(b, e) < (e.r + 2) * (e.r + 2) then
                    e.hp = e.hp - player.dmg
                    if player.tags.fire then
                        e.burn = 3
                    end
                    puff(e.x, e.y, 4, P_BLOOD, 60, 0.35)
                    if e.hp <= 0 then
                        kill_enemy(j)
                    else
                        sfx.hit:play()
                    end
                    gone = true
                    break
                end
            end
        end
        if gone then
            table.remove(bullets, i)
        end
    end

    for i = #ebullets, 1, -1 do
        local b = ebullets[i]
        b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
        b.life = b.life - dt
        local gone = b.life <= 0 or b.x < 0 or b.x > r.w or b.y < 0 or b.y > r.h
        if not gone and player.invuln <= 0 and dist2(b, player) < (4 + player.r) ^ 2 then
            player.hp = player.hp - (b.dmg or 10) * player.armorMult
            player.bossClean = false
            do_shake(6, 0.2)
            sfx.hurt:play()
            player.invuln = 0.6
            if player.hp <= 0 then
                dead = true
            end
            gone = true
        end
        if gone then
            table.remove(ebullets, i)
        end
    end
end

-- animation, brulure, IA et contact des ennemis
local function step_enemies(dt, r)
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        -- animation : lean figé en télégraphe, cycle de marche en poursuite et en charge, respiration au repos
        e.animT = (e.animT or 0) + dt
        local en = e.boss3 and "boss3"
            or (e.boss2 and "boss2" or (e.boss and "boss" or ("enemy_" .. (e.typ or "base"))))
        -- tous les ennemis et les 3 boss sont exportés en 8 directions : facing vers le joueur comme le player
        if sprites[en .. "_walk"] then
            e.dir = ((math.floor(math.atan2(player.y - e.y, player.x - e.x) / (math.pi / 4) + 0.5) % 8) + 8) % 8
            if e.mode == "chase" or e.mode == "charge" then
                e.animImg, e.animQ =
                    sprites[en .. "_walk"], sprites[en .. "WalkQ"][e.dir * 8 + math.floor(e.animT / 0.09) % 8 + 1]
            elseif e.mode == "telegraph" then
                e.animImg, e.animQ = sprites[en .. "_walk"], sprites[en .. "WalkQ"][e.dir * 8 + 1]
            else
                e.animImg, e.animQ = sprites[en .. "_idle"], sprites[en .. "IdleQ"][e.dir + 1]
            end
        end
        local gone = false
        if e.burn and e.burn > 0 then
            e.burn = e.burn - dt
            e.hp = e.hp - (1 + player.dmg) * player.burnMult * dt
            if love.math.random() < (player.burnMult > 1 and 0.3 or 0.15) then
                puff(e.x, e.y - 2, player.burnMult > 1 and 2 or 1, { 1, 1, 1 }, 16, 0.45, nil, nil, "fx_ember")
            end
            if e.hp <= 0 then
                kill_enemy(i)
                gone = true
            end
        end
        if not gone then
            if e.boss then
                boss_ai(e, r, dt)
            else
                local a = math.atan2(player.y - e.y, player.x - e.x)
                if e.typ == "spitter" then
                    local d = math.sqrt(dist2(e, player))
                    local dir = d > 70 and 1 or (d < 50 and -1 or 0)
                    e.x = e.x + math.cos(a) * e.speed * dir * dt
                    e.y = e.y + math.sin(a) * e.speed * dir * dt
                    e.shootCd = (e.shootCd or 1.2) - dt
                    if e.shootCd <= 0 and d < 120 then
                        e.shootCd = 1.6
                        ebullets[#ebullets + 1] =
                            { x = e.x, y = e.y, vx = math.cos(a) * 100, vy = math.sin(a) * 100, life = 2, dmg = e.dmg }
                    end
                elseif e.typ == "charger" then
                    e.t = (e.t or 0) - dt
                    if e.mode == "charge" then
                        e.x, e.y = e.x + e.vx * dt, e.y + e.vy * dt
                        if e.t <= 0 or e.x < 8 or e.x > r.w - 8 or e.y < 8 or e.y > r.h - 8 then
                            e.mode, e.t = "chase", 0
                        end
                    elseif e.mode == "telegraph" then
                        if e.t <= 0 then
                            local la = math.atan2(player.y - e.y, player.x - e.x)
                            e.mode, e.vx, e.vy, e.t = "charge", math.cos(la) * 260, math.sin(la) * 260, 0.45
                        end
                    else
                        e.x = e.x + math.cos(a) * e.speed * dt
                        e.y = e.y + math.sin(a) * e.speed * dt
                        if e.t <= 0 then
                            e.mode, e.t = "telegraph", 0.4
                        end
                    end
                else
                    e.x = e.x + math.cos(a) * e.speed * dt
                    e.y = e.y + math.sin(a) * e.speed * dt
                end
            end
            e.x, e.y = push_out_columns(e.x, e.y, e.r, r)
            if player.invuln <= 0 and dist2(e, player) < (e.r + player.r) * (e.r + player.r) then
                player.hp = player.hp - e.dmg * player.armorMult
                player.bossClean = false
                do_shake(6, 0.2)
                sfx.hurt:play()
                if player.armorMult < 1 then
                    puff(player.x, player.y, 6, { 1, 1, 1 }, 45, 0.35, nil, nil, "fx_spark")
                end
                player.invuln = 0.6
                if player.thorns then
                    puff((e.x + player.x) / 2, (e.y + player.y) / 2, 6, { 1, 1, 1 }, 50, 0.35, nil, nil, "fx_spike")
                    e.hp = e.hp - player.dmg
                    if e.hp <= 0 then
                        kill_enemy(i)
                    end
                end
                if player.hp <= 0 then
                    dead = true
                end
            end
        end
    end
end

-- duree de vie des particules, ramassage des orbes xp/heal et des drops
local function step_pickups(dt)
    for i = #particles, 1, -1 do
        local p = particles[i]
        p.life = p.life - dt
        if p.life <= 0 then
            table.remove(particles, i)
        else
            p.x = p.x + p.vx * dt
            p.y = p.y + p.vy * dt
            local f = 1 - 5 * dt
            p.vx, p.vy = p.vx * f, p.vy * f
        end
    end
    for i = #afterimages, 1, -1 do
        afterimages[i].life = afterimages[i].life - dt
        if afterimages[i].life <= 0 then
            table.remove(afterimages, i)
        end
    end

    for i = #orbs, 1, -1 do
        if dist2(orbs[i], player) < 20 * 20 then
            local o = table.remove(orbs, i)
            if o.heal then
                player.hp = math.min(player.maxhp, player.hp + 5)
                sfx.heal:play()
            else
                gain_xp(1)
            end
        end
    end
    for i = #drops, 1, -1 do
        if dist2(drops[i], player) < 20 * 20 then
            give_item(table.remove(drops, i).id)
        end
    end
end

local function step(dt)
    if freezeT > 0 then
        freezeT = freezeT - dt
        if freezeT < STEP then
            freezeT = 0
        end
        return
    end
    if dead or levelup or victory or invOpen or pauseOpen or mode ~= "play" then
        return
    end
    if shakeT > 0 then
        shakeT = math.max(0, shakeT - dt)
    end
    if loreT < loreDur then
        loreT = loreT + dt
    end
    local r = cur
    time = time + dt
    player.fireCd = player.fireCd - dt
    player.invuln = player.invuln - dt
    player.dashCd = player.dashCd - dt
    player.novaCd = player.novaCd - dt
    player.novaFlash = player.novaFlash - dt

    move_player(dt, r)

    -- open door touched while pushing into it -> next room
    if r.cleared then
        local dx, dy = move_dir()
        for dname in pairs(r.doors) do
            local push = (dname == "w" and dx < 0)
                or (dname == "e" and dx > 0)
                or (dname == "n" and dy < 0)
                or (dname == "s" and dy > 0)
            local px, py = gen.GAPOUT[dname](r)
            if push and (player.x - px) ^ 2 + (player.y - py) ^ 2 < 110 then
                go_room(dname)
                return
            end
        end
    end

    -- auto-attack on nearest enemy in range
    if player.fireCd <= 0 then
        local target, best = nil, 100 * 100
        for _, e in ipairs(enemies) do
            local d = dist2(e, player)
            if d < best then
                best, target = d, e
            end
        end
        if target then
            shoot_towards(target.x, target.y)
        end
    end

    step_bullets(dt, r)
    step_enemies(dt, r)

    -- room cleared -> doors open, boss room opens the exit
    if #enemies == 0 and not r.cleared then
        r.cleared = true
        if r.type == "boss" then
            r.exit = { x = r.w / 2, y = r.h / 2 }
        end
    end

    -- treasure chest gives an item; the shop chest opens the shop when opened
    local cp = r.chestPos or { x = r.w / 2, y = r.h / 2 }
    if r.chest and dist2(player, cp) < 225 then
        r.chest = false
        if r.chestShop then
            r.chestShop = nil
            if not meta.unl.shop then
                meta.unl.shop = true
                unlock_ach("unl_shop")
                set_lore("THIRD BOSS SLAIN — THE UPGRADES SHOP AWAKES.", 3)
            end
        else
            local id = r.chestId or random_item()
            r.chestId = nil
            if id then
                give_item(id)
            else
                local pool = {}
                for _, u in ipairs(UPGRADES) do
                    if u.id ~= "nova" or player.nova then
                        pool[#pool + 1] = u
                    end
                end
                local u = pool[love.math.random(#pool)]
                player.upgrades[#player.upgrades + 1] = u.id
                recalc_stats()
            end
        end
    end

    step_pickups(dt)

    -- floor exit
    if r.exit and dist2(player, r.exit) < 64 then
        if floor < MAXFLOOR then
            floor = floor + 1
            if floor == 4 then
                unlock_ach("the_deep")
            end
            new_floor()
        else
            victory = true
        end
    end

    if (dead or victory) and not endHandled then
        endHandled = true
        meta.souls = meta.souls + run_souls()
        if victory and not meta.cleared then
            meta.cleared = true -- première victoire : marque la campagne terminée (les rangs méta suivent les boss)
        end
        check_achievements()
        meta_save()
        endLine = victory and LORE.F10 or EPITAPHS[love.math.random(#EPITAPHS)]
    end
end

-- automated check of the critical mechanics (GDD 16.5), run with --selftest
local function selftest()
    for k in pairs(meta.upg) do
        meta.upg[k] = 0 -- les rangs meta du joueur ne doivent pas polluer les asserts absolus
    end
    -- idem pour les déblocages et les kills du joueur : le selftest part d'une méta vierge
    meta.unl = { dash = false, nova = false, shop = false }
    meta.bossKills = 0
    pad = nil -- xvfb expose un stick virtuel aux axes bruités : sans ça le joueur dérive et les tests de step flaken
    reset() -- load() a déjà fait un reset avec la vraie sauve : on reconstruit le joueur propre
    local function thaw()
        for _ = 1, 8 do
            step(STEP)
        end
    end -- consomme un hit-stop eventuel
    -- intégrité de la sauve : troncature et corruption doivent être détectables
    assert(not meta_intact(nil) and not meta_intact("garbage\n"), "meta_intact accepts garbage")
    assert(
        not meta_intact("souls=3\nupg=\nfullscreen=0\ncleared=0\nbossKills=1\nunl=d\nach=\nitems="),
        "meta_intact accepts a truncated save"
    )
    assert(
        meta_intact("souls=3\nupg=\nfullscreen=0\ncleared=0\nbossKills=1\nunl=d\nach=x\nitems=y\n"),
        "meta_intact rejects a complete save"
    )
    assert(
        sprites.player_idle:getWidth() == 384
            and sprites.player_idle:getHeight() == 48
            and sprites.player_walk:getWidth() == 3072,
        "player sheets 8 dirs idle + marche 8 frames"
    )
    assert(
        sprites.enemy_base_idle:getWidth() == 384
            and sprites.enemy_base_walk:getWidth() == 3072
            and sprites.enemy_runner_idle:getWidth() == 384
            and sprites.enemy_tank_idle:getWidth() == 384
            and sprites.enemy_tank_walk:getWidth() == 3072
            and sprites.enemy_spitter_idle:getWidth() == 384
            and sprites.enemy_spitter_walk:getWidth() == 3072
            and sprites.enemy_charger_idle:getWidth() == 384
            and sprites.enemy_charger_walk:getWidth() == 3072
            and sprites.enemy_splitter_idle:getWidth() == 384
            and sprites.enemy_splitter_walk:getWidth() == 3072
            and sprites.enemy_runner_walk:getWidth() == 3072
            and sprites.boss_idle:getWidth() == 512
            and sprites.boss_walk:getWidth() == 4096
            and sprites.boss2_idle:getWidth() == 512
            and sprites.boss2_walk:getWidth() == 4096
            and sprites.boss3_idle:getWidth() == 512
            and sprites.boss3_walk:getWidth() == 4096,
        "sheets ennemis+boss3 8 dirs + boss/boss2 5 frames"
    )
    assert(
        sprites.wall:getWidth() == 32
            and sprites.wall2:getWidth() == 32
            and sprites.wall3:getWidth() == 32
            and sprites.floor_a:getWidth() == 32
            and sprites.floor_b:getWidth() == 32
            and sprites.floor_c:getWidth() == 32
            and sprites.floor_a2:getWidth() == 32
            and sprites.floor_a3:getWidth() == 32,
        "tuiles biomes 32x32"
    )
    local cx, cy = push_out_columns(103, 100, 6, { columns = { { x = 100, y = 100 } } })
    assert(cx == 114 and cy == 100, "pousse circulaire hors colonne")
    local ncol = 0
    for _, r in ipairs(gen.genFloor(1, 4242)) do
        assert(type(r.columns) == "table" and #r.columns <= 2, "colonnes 0-2 par salle")
        ncol = ncol + #r.columns
    end
    assert(ncol > 0, "au moins une salle de combat avec colonnes")
    assert(
        sprites.orb_xp:getWidth() == 32
            and sprites.orb_heal:getWidth() == 32
            and sprites.chest:getWidth() == 32
            and sprites.chest:getHeight() == 32
            and sprites["boss-chest"]:getWidth() == 32
            and sprites["boss-chest"]:getHeight() == 32
            and sprites.exit:getWidth() == 32,
        "sprites G2c chargés"
    )
    -- floor gen: reproducible with the same seed, connected, right special rooms
    local f = gen.genFloor(1, 42)
    local f2 = gen.genFloor(1, 42)
    assert(#f == #f2, "gen not reproducible")
    for i = 1, #f do
        assert(f[i].gx == f2[i].gx and f[i].gy == f2[i].gy, "gen not reproducible")
    end
    assert(gen.reachable(f) == #f, "floor not connected")
    local types = {}
    for _, r in ipairs(f) do
        types[r.type] = (types[r.type] or 0) + 1
    end
    assert(types.start == 1 and types.boss == 1 and types.treasure == 1, "missing special rooms")

    -- auto-attack kills an enemy in range and drops an orb
    enemies[1] = { x = player.x + 40, y = player.y, r = 5, hp = 2, speed = 0, dmg = 8 }
    for _ = 1, 60 do
        step(STEP)
    end
    local xpOrbs = 0
    for _, o in ipairs(orbs) do
        if not o.heal then
            xpOrbs = xpOrbs + 1
        end
    end
    assert(#enemies == 0 and xpOrbs == 1, "auto-attack did not kill")
    -- the orb levels up and opens the choice of 3
    player.xp = player.xpNext - 1
    player.x, player.y = orbs[1].x, orbs[1].y
    step(STEP)
    assert(player.level == 2 and levelup and #levelup.opts == 3, "level 2 did not open a choice")
    -- dash et nova verrouilles : leurs amelios ne doivent pas sortir au choix
    for _, o in ipairs(levelup.opts) do
        assert(o.id ~= "dash" and o.id ~= "nova", "locked ability upgrade leaked into the choice")
    end
    -- gauche/droite (fleches clavier, dpad, stick) déplacent la sélection entre les cartes
    mode = "play" -- sans ça un --selftest nu restait en mode title et avalait les touches
    love.keypressed("left")
    assert(levelSel == 3, "left should wrap selection to card 3")
    love.joystickpressed(nil, 15)
    assert(levelSel == 1, "pad right should move the selection")
    pad = {
        getAxes = function()
            return -1, 0
        end,
    }
    padNavT = 0
    pad_menu_nav(0.016)
    assert(levelSel == 3, "stick left should move the selection")
    pad = nil
    padNavT = 0 -- sinon le cooldown résiduel avalerait le premier pas du test stick du titre
    local want = levelup.opts[levelSel].id
    love.keypressed("space")
    assert(levelup == nil and pending == 0, "choice did not close")
    assert(player.upgrades[#player.upgrades] == want, "space should confirm the selected card")
    -- dash verrouille jusqu'a dash_core, puis accorde i-frames et deplacement
    do_dash()
    assert(player.dashT == 0, "dash triggered while locked")
    give_item("dash_core")
    assert(loreText:find("DASH UNLOCKED", 1, true), "dash unlock not announced")
    player.dashCd = 0
    do_dash()
    assert(player.invuln > 0 and player.dashT > 0, "dash did not trigger")
    assert(#particles > 0, "dash spawns particles")
    local x0, y0 = player.x, player.y
    for _ = 1, 6 do
        step(STEP)
    end
    assert(player.x ~= x0 or player.y ~= y0, "dash did not move the player")
    -- hit-stop gèle le pas fixe
    local fx0, fy0 = player.x, player.y
    freezeT = 0.1
    for _ = 1, 6 do
        step(STEP)
    end
    assert(player.x == fx0 and player.y == fy0, "hit-stop did not freeze")
    assert(freezeT <= 0, "freeze not consumed")
    -- nova n'est plus liée au niveau : coffre du 1er boss = dash_core, du 2e = nova_core
    while player.level < 3 do
        gain_xp(player.xpNext - player.xp)
        while levelup do
            pick_upgrade(1)
        end
    end
    assert(not player.nova, "level 3 must not unlock nova anymore")
    meta.bossKills = 0 -- le coffre du 1er boss tué porte dash_core (jalon méta)
    enemies[1] = { x = player.x + 40, y = player.y, r = 10, boss = true, hp = 1 }
    kill_enemy(1)
    assert(cur.chest and cur.chestId == "dash_core", "first boss did not leave a dash chest")
    give_item("nova_core")
    assert(player.nova, "nova_core item did not unlock nova")
    assert(loreText:find("NOVA UNLOCKED", 1, true), "nova unlock not announced")
    enemies[1] = { x = player.x + 10, y = player.y, r = 5, hp = 3, speed = 0, dmg = 8 }
    player.novaCd = 0
    do_nova()
    assert(#enemies == 0, "nova did not kill")
    thaw()
    -- items: mods, tags and synergies
    local dmg0 = player.dmg
    give_item("ember_fang")
    give_item("cinder_brand")
    assert(player.dmg == dmg0 + 3, "item mods not applied")
    assert(player.burnMult == 2, "pyromancy synergy not triggered")
    give_item("wraith_silk")
    assert(player.dashIgnite, "symbiosis synergy not triggered")
    give_item("blaze_totem")
    assert(player.novaBurn, "ember_storm synergy not triggered")
    local cd0 = player.dashCdMax
    give_item("ghost_chain")
    give_item("spectral_glass")
    assert(player.dashCdMax < cd0, "wraith_step synergy not triggered")
    give_item("iron_plate")
    give_item("ward_stone")
    give_item("hollow_crown")
    assert(player.thorns, "spiked_ward synergy not triggered")
    enemies[1] = { x = player.x + 10, y = player.y, r = 5, hp = 50, speed = 0, dmg = 8 }
    player.dashCd = 0
    do_dash()
    step(STEP)
    assert(enemies[1] and (enemies[1].burn or 0) > 0, "burn not applied")
    assert(#afterimages > 0, "wraith_step afterimage missing")
    puff(0, 0, 2, { 1, 1, 1 }, 10, 0.5, nil, nil, "fx_ember")
    step(STEP)
    assert(#particles > 0 and particles[#particles].fx == "fx_ember", "fx particle not spawned")
    -- regression signature draw fx : image + quad, pas le quad seul (crashait au premier rendu)
    local cnv = love.graphics.newCanvas(8, 8)
    love.graphics.setCanvas(cnv)
    love.graphics.draw(sprites[particles[#particles].fx], sprites[particles[#particles].fx .. "Q"][1], 0, 0)
    love.graphics.setCanvas()
    -- inventory panel: toggle pauses and resumes
    love.keypressed("i")
    assert(invOpen, "key i did not open the panel")
    local t0 = time
    step(STEP)
    assert(time == t0, "panel does not pause the game")
    love.keypressed("i")
    assert(not invOpen, "key i did not close the panel")
    step(STEP)
    assert(time > t0, "game did not resume after closing the panel")
    -- l'inventaire ne s'ouvre pas par-dessus l'écran de mort
    dead = true
    love.keypressed("i")
    assert(not invOpen, "inventory opened over the death screen")
    dead = false
    -- orbe de soin : le ramassage rend 5 PV
    for i = #enemies, 1, -1 do
        enemies[i] = nil
    end
    orbs = {}
    player.hp = player.maxhp - 10
    orbs[1] = { x = player.x, y = player.y, heal = true }
    step(STEP)
    assert(player.hp == math.min(player.maxhp, player.maxhp - 5), "heal orb did not heal")
    -- treasure chest gives an item
    local tre = nil
    for _, r in ipairs(rooms) do
        if r.type == "treasure" then
            tre = r
        end
    end
    enter_room(tre)
    player.x, player.y = tre.w / 2, tre.h / 2
    local before = {
        dmg = player.dmg,
        maxhp = player.maxhp,
        speed = player.speed,
        dashCdMax = player.dashCdMax,
        novaCdMax = player.novaCdMax,
        fireRate = player.fireRate,
    }
    local function changed()
        for k, v in pairs(before) do
            if player[k] ~= v then
                return true
            end
        end
        return false
    end
    local nItems = #player.itemList
    step(STEP)
    assert(not tre.chest, "chest did not open")
    assert(#player.itemList == nItems + 1 or changed(), "chest gave nothing")
    if #player.itemList > nItems then
        -- le nom de l'objet ramasse doit apparaitre en tete de la banniere
        local newId = player.itemList[#player.itemList]
        assert(loreText:find((newId:gsub("_", " ")):upper(), 1, true), "pickup banner missing item name")
    end
    -- boss room: killing everything opens the exit, which advances the floor
    local boss = nil
    for _, r in ipairs(rooms) do
        if r.type == "boss" then
            boss = r
        end
    end
    enter_room(boss)
    player.x, player.y = boss.w / 2, boss.h / 2
    assert(#enemies == 3, "boss room did not spawn")
    -- le tick de transition dessine avant le premier update : le boss doit avoir une anim au spawn
    assert(enemies[1].animImg and enemies[1].animQ, "boss dessine avant son premier update sans anim")
    for _ = 1, 3 do
        kill_enemy(#enemies)
    end
    thaw()
    assert(boss.cleared and boss.exit, "boss room did not open the exit")
    player.x, player.y = boss.exit.x, boss.exit.y
    step(STEP)
    assert(floor == 2, "exit did not advance the floor")
    while levelup do
        pick_upgrade(1)
    end -- boss orbs may have levelled us up
    -- boss2 (Bell-Keeper, étage 2) : la « sonnerie » crache bien des anneaux de projectiles
    player.invuln = 999
    enemies[1] = {
        x = player.x + 80,
        y = player.y,
        r = 10,
        hp = 200,
        speed = 0,
        dmg = 0,
        boss = true,
        boss2 = true,
        maxhp = 200,
        mode = "chase",
        t = 0,
        next = "peal",
        tx = 0,
        ty = 0,
        vx = 0,
        vy = 0,
    }
    local seenPeal = false
    for _ = 1, 90 do
        step(STEP)
        if enemies[1] and enemies[1].mode == "peal" and #ebullets > 0 then
            seenPeal = true
        end
    end
    assert(seenPeal, "boss2 peal did not fire")
    for i = #enemies, 1, -1 do
        enemies[i] = nil
    end
    for i = #ebullets, 1, -1 do
        ebullets[i] = nil
    end
    player.invuln = 0
    -- boss3 (Acolyte) : la « litanie » (spirale tournante) crache aussi des projectiles
    player.invuln = 999
    enemies[1] = {
        x = player.x + 80,
        y = player.y,
        r = 10,
        hp = 200,
        speed = 0,
        dmg = 0,
        boss = true,
        boss3 = true,
        maxhp = 200,
        mode = "chase",
        t = 0,
        next = "ring",
        tx = 0,
        ty = 0,
        vx = 0,
        vy = 0,
    }
    local seenLit = false
    for _ = 1, 150 do
        step(STEP)
        if enemies[1] and enemies[1].mode == "litany" and #ebullets > 0 then
            seenLit = true
        end
    end
    assert(seenLit, "boss3 litany did not fire")
    for i = #enemies, 1, -1 do
        enemies[i] = nil
    end
    for i = #ebullets, 1, -1 do
        ebullets[i] = nil
    end
    player.invuln = 0
    -- facing 8 directions : le mouvement choisit la rotation
    testInput = { 1, 0 }
    step(STEP)
    assert(player.dir == 0, "facing east")
    testInput = { 0, 1 }
    step(STEP)
    assert(player.dir == 2, "facing south")
    testInput = nil
    -- enfant splitter : spawné en cours d'update, doit exister avant son premier update
    local sp = mk_enemy(player.x + 20, player.y, "splitter")
    sp.hp = 1
    enemies[#enemies + 1] = sp
    player.fireCd = 0
    local kids = 0
    for _ = 1, 40 do
        step(STEP)
        for _, e in ipairs(enemies) do
            if e.typ == "base" then
                kids = kids + 1
            end
        end
        if kids >= 2 then
            break
        end
    end
    assert(kids >= 2, "enfants splitter spawnés")
    for i = #orbs, 1, -1 do
        orbs[i] = nil
    end
    levelup = nil
    freezeT = 0
    -- walking into an open door changes room (push toward the door, like a player)
    local old = cur
    local dname = next(old.doors)
    local push = ({ w = { -1, 0 }, e = { 1, 0 }, n = { 0, -1 }, s = { 0, 1 } })[dname]
    player.x, player.y = gen.GAP[dname](old)
    player.dashT = 0 -- leftover dash would carry us past the gap before the check
    testInput = push
    step(STEP)
    testInput = nil
    assert(cur ~= old, "door did not transition")
    -- boss patterns: telegraph then ring, charge, and its bullets hurt the player
    player.x, player.y = cur.w / 2, cur.h / 2
    for i = #enemies, 1, -1 do
        enemies[i] = nil
    end
    enemies[1] = {
        x = player.x + 40,
        y = player.y,
        r = 10,
        hp = 300,
        maxhp = 300,
        speed = 0,
        dmg = 15,
        boss = true,
        mode = "chase",
        t = 0,
        next = "ring",
        tx = 0,
        ty = 0,
        vx = 0,
        vy = 0,
    }
    player.hp = 999 -- survivre aux tests du boss quel que soit le seed
    for _ = 1, 40 do
        step(STEP)
    end
    assert(#ebullets > 0, "boss ring did not fire")
    for i = #ebullets, 1, -1 do
        table.remove(ebullets, i)
    end
    player.invuln = 0
    local hpB = player.hp
    ebullets[1] = { x = player.x, y = player.y, vx = 0, vy = 0, life = 1 }
    step(STEP)
    assert(player.hp < hpB, "boss bullet did not damage player")
    local seenCharge = false
    enemies[1].mode, enemies[1].t, enemies[1].next = "chase", 0, "charge"
    for _ = 1, 60 do
        step(STEP)
        if enemies[1] and enemies[1].mode == "charge" then
            seenCharge = true
        end
    end
    assert(seenCharge, "boss charge did not happen")
    -- thorns reflects contact damage; ember_storm makes nova burn
    player.x, player.y = cur.w / 2, cur.h / 2
    player.hp = player.maxhp
    player.invuln = 0
    for i = #enemies, 1, -1 do
        enemies[i] = nil
    end
    enemies[1] = { x = player.x + 3, y = player.y, r = 5, hp = 100, speed = 0, dmg = 8 }
    local hpP, hpE = player.hp, enemies[1].hp
    step(STEP)
    assert(player.hp < hpP, "contact did not damage")
    assert(enemies[1].hp < hpE, "thorns did not reflect")
    player.novaCd = 0
    do_nova()
    assert((enemies[1].burn or 0) > 0, "ember_storm: nova did not burn")
    -- nouveaux types : spitter tire, charger télégraphe/charge, splitter se scinde
    player.hp = 999
    for i = #enemies, 1, -1 do
        enemies[i] = nil
    end
    enemies[1] = mk_enemy(player.x + 100, player.y, "spitter")
    enemies[1].hp = 999
    local shot = false
    for _ = 1, 150 do
        step(STEP)
        if #ebullets > 0 then
            shot = true
        end
    end
    assert(shot, "spitter did not shoot")
    for i = #enemies, 1, -1 do
        enemies[i] = nil
    end
    for i = #ebullets, 1, -1 do
        table.remove(ebullets, i)
    end
    enemies[1] = mk_enemy(player.x + 40, player.y, "charger")
    enemies[1].hp = 999
    local seenTele, seenCh = false, false
    for _ = 1, 120 do
        step(STEP)
        if enemies[1] and enemies[1].mode == "telegraph" then
            seenTele = true
        end
        if enemies[1] and enemies[1].mode == "charge" then
            seenCh = true
        end
    end
    assert(seenTele and seenCh, "charger telegraph/charge did not happen")
    -- un ennemi ordinaire est en mode chase : cycle de marche, pas la pose idle
    enemies[1] = mk_enemy(player.x + 60, player.y, "base")
    enemies[1].hp = 999
    step(STEP)
    assert(enemies[1].mode == "chase" and enemies[1].animImg == sprites.enemy_base_walk, "base enemy not walking")
    -- charge : le cycle de marche doit avancer (avant : frame figée, signalé par l'utilisateur)
    enemies[1] = mk_enemy(player.x + 60, player.y, "charger")
    enemies[1].hp = 999
    enemies[1].mode, enemies[1].t, enemies[1].vx, enemies[1].vy = "charge", 1, 0, 0
    enemies[1].animT = 0.095
    step(STEP)
    assert(
        enemies[1].mode == "charge"
            and enemies[1].animQ == sprites.enemy_chargerWalkQ[enemies[1].dir * 8 + 2],
        "charge should play the walk cycle, not the frozen lean frame"
    )
    for i = #enemies, 1, -1 do
        enemies[i] = nil
    end
    enemies[1] = mk_enemy(player.x + 20, player.y, "splitter")
    kill_enemy(1)
    assert(#enemies == 2, "splitter did not split")
    -- contact damage kills the player (isolated from doors and exit)
    -- run fraîche : une mort accidentelle dans les sections au-dessus (charger 120 steps)
    -- peut déjà avoir posé endHandled ; sans reset la mort de ce step ne bankait rien
    reset()
    cur.cleared, cur.exit = false, nil
    player.x, player.y = cur.w / 2, cur.h / 2
    enemies[1] = { x = player.x, y = player.y, r = 5, hp = 100, speed = 0, dmg = 8 }
    player.hp = 1
    player.invuln = 0
    thaw()
    step(STEP)
    assert(dead, "contact damage did not kill")
    -- meta: souls banked at run end, save file round-trips
    assert(endHandled, "run end not handled")
    reset() -- les sections suivantes jouent sur une carte campagne
    meta.upg.vit = 2
    love.filesystem.write("metatest.json", "souls=" .. meta.souls .. "\nupg=" .. meta_upg_str() .. "\n")
    local got, gotVit = 0, -1
    for line in love.filesystem.lines("metatest.json") do
        local v = line:match("^souls=(%d+)$")
        if v then
            got = tonumber(v)
        end
        local raw = line:match("^upg=([%d,]+)$")
        if raw then
            gotVit = tonumber(raw:match("^(%d+)"))
        end
    end
    love.filesystem.remove("metatest.json")
    assert(got == meta.souls, "meta roundtrip failed")
    assert(gotVit == 2, "meta upg roundtrip failed")
    meta.upg.vit = 0
    -- déblocages par boss : les 1re/2e/3e morts ouvrent dash, nova et la boutique pour toujours
    meta.bossKills = 0
    meta.unl = { dash = false, nova = false, shop = false }
    meta.ach.unl_dash, meta.ach.unl_nova, meta.ach.unl_shop = nil, nil, nil
    local function fake_boss()
        return { x = player.x + 40, y = player.y, r = 10, hp = 10, dmg = 1, boss = true }
    end
    enemies[1] = fake_boss()
    kill_enemy(1)
    assert(meta.unl.dash and meta.ach.unl_dash, "first boss must unlock dash")
    assert(cur.chest and cur.chestId == "dash_core", "first boss chest must hold dash")
    enemies[1] = fake_boss()
    kill_enemy(1)
    assert(meta.unl.nova and meta.ach.unl_nova and cur.chestId == "nova_core", "second boss must unlock nova")
    enemies[1] = fake_boss()
    kill_enemy(1)
    assert(not meta.unl.shop and cur.chestShop, "third boss chest must carry the shop unlock")
    player.x, player.y = cur.chestPos.x, cur.chestPos.y
    player.hp = player.maxhp
    player.invuln = 1
    freezeT = 0
    step(STEP)
    assert(meta.unl.shop and meta.ach.unl_shop, "opening the third chest must open the shop")
    -- déblocage permanent : le run suivant démarre avec dash
    meta.unl.dash = true
    reset()
    assert(player.items.dash_core, "dash unlock must be granted at run start")
    meta.unl.dash, meta.unl.nova, meta.unl.shop = false, false, false
    meta.bossKills = 0
    -- boutique : coûts escaladants, plafond de rang, application aux stats de base
    -- gate : aucun achat tant que le 3e boss n'a pas ouvert la boutique
    meta.unl.shop = false
    meta.souls = 1000
    buy_meta(1)
    assert(meta.souls == 1000 and meta.upg.vit == 0, "buy_meta must be refused while locked")
    meta.unl.shop = true
    buy_meta(1)
    assert(meta.upg.vit == 1 and meta.souls == 950, "buy vit rank 1 failed")
    buy_meta(1)
    assert(meta.upg.vit == 2 and meta.souls == 850, "buy vit rank 2 failed")
    buy_meta(1)
    assert(meta.upg.vit == 3 and meta.souls == 700, "buy vit rank 3 failed")
    buy_meta(1)
    assert(meta.souls == 700, "bought past max rank")
    reset()
    assert(player.maxhp == 65, "meta vitality not applied to base stats")
    meta.upg.vit = 0
    -- pause : escape gèle le monde puis le relance (en fin de test : le reset ci-dessus est sans risque)
    love.keypressed("escape")
    assert(pauseOpen, "escape did not pause")
    local tp = time
    step(STEP)
    assert(time == tp, "world stepped while paused")
    love.keypressed("escape")
    assert(not pauseOpen, "escape did not resume")
    step(STEP)
    assert(time > tp, "world did not resume after unpause")
    -- 4e étage : la salle finale réunit les trois boss ; l'atteindre débloque THE DEEP
    floor = 4
    new_floor()
    local finale = nil
    for _, rm in ipairs(rooms) do
        if rm.type == "boss" then
            finale = rm
        end
    end
    assert(finale, "floor 4 should have a boss room")
    assert(finale.w >= 300 and finale.h >= 160, "finale room should be bigger than a normal big room")
    enter_room(finale)
    local n3 = 0
    for _, e in ipairs(enemies) do
        if e.boss then
            n3 = n3 + 1
        end
    end
    assert(n3 == 3, "finale room should hold three bosses")
    kill_enemy(1)
    assert(not cur.chest, "finale boss must not drop a chest")
    reset()
    floor = 3
    enemies = {}
    player.hp = player.maxhp
    player.invuln = 1
    cur.exit = { x = player.x, y = player.y }
    freezeT = 0
    step(STEP)
    assert(floor == 4 and meta.ach.the_deep, "reaching floor 4 should unlock the_deep")
    reset()
    -- title : start lance une run fraîche
    meta.cleared = false -- le bouton unique lance la campagne tant que non débloqué
    mode = "title"
    menuSel = 1
    title_activate()
    assert(mode == "play" and not dead and player.hp == player.maxhp, "title start did not launch a run")
    -- manette : le dpad déplace la sélection des menus, START (7) met en pause en jeu
    mode = "title"
    menuSel = 1
    love.joystickpressed(nil, 13)
    assert(menuSel == 2, "pad dpad down should move menu selection")
    love.joystickpressed(nil, 12)
    assert(menuSel == 1, "pad dpad up should move menu selection")
    mode = "play"
    love.joystickpressed(nil, 7)
    assert(pauseOpen, "pad start should pause a run")
    love.joystickpressed(nil, 7)
    assert(not pauseOpen, "pad start should unpause a run")
    -- le stick gauche navigue aussi les menus, avec cooldown entre deux pas
    mode = "title"
    menuSel = 2
    pad = {
        getAxes = function()
            return 0, -1
        end,
    }
    pad_menu_nav(0.016)
    assert(menuSel == 1, "stick up should move menu selection")
    pad_menu_nav(0.016)
    assert(menuSel == 1, "stick should not repeat before cooldown")
    pad = {
        getAxes = function()
            return 0, 0
        end,
    }
    pad_menu_nav(0.016)
    pad = {
        getAxes = function()
            return 0, 1
        end,
    }
    pad_menu_nav(0.016)
    assert(menuSel == 2, "stick down should move menu selection after re-flick")
    -- en jeu : le dpad marche comme le stick pour bouger
    pad = {
        getAxes = function()
            return 0, 0
        end,
        isDown = function(_, b)
            return b == 13
        end,
    }
    local mdx, mdy = move_dir()
    assert(mdx == 0 and mdy == 1, "dpad down should move in game")
    pad = {
        getAxes = function()
            return -1, 0
        end,
        isDown = function()
            return false
        end,
    }
    mdx, mdy = move_dir()
    assert(mdx == -1 and mdy == 0, "stick left should move in game")
    pad = nil
    mode = "play"
    -- suivi du peripherique : bouton pad passe les indices sur pad, frappe clavier les remet sur clavier
    love.joystickpressed(nil, 12)
    assert(usingPad, "pad button should switch hints to pad")
    mode = "title"
    love.keypressed("w", "w")
    assert(not usingPad, "keyboard press should switch hints to keyboard")
    assert(hint("SPACE", "A") == "SPACE", "hint should follow device")
    usingPad = true
    assert(hint("SPACE", "A") == "A", "hint should show pad key when pad active")
    usingPad = false
    mode = "play"
    -- narratif : chaque objet a son lore ; la salle au trésor déclenche son inscription ;
    -- la ligne de fin de run (épitaphe ou révélation) est posée au dernier souffle
    for _, it in ipairs(ITEMS) do
        assert(it.lore and #it.lore > 20, "item without lore: " .. it.id)
    end
    local treasureRoom
    for _, r in ipairs(rooms) do
        if r.type == "treasure" then
            treasureRoom = r
        end
    end
    enter_room(treasureRoom)
    assert(loreText == LORE.F02, "treasure inscription not triggered")
    assert(endLine and #endLine > 0, "end line not set")
    reset()
    -- audio : boucles de musique présentes ; la cible bascule à 1 en salle boss, 0 après reset
    assert(music.explore:isLooping() and music.boss:isLooping(), "music loops missing")
    local bossRoom
    for _, r in ipairs(rooms) do
        if r.type == "boss" then
            bossRoom = r
        end
    end
    enter_room(bossRoom)
    assert(musicTarget == 1, "music target not set in boss room")
    reset()
    assert(musicTarget == 0, "music target not reset")
    -- minimap orientation: east right, south down
    local westX = map_pos({ gx = -1, gy = 0 })
    local eastX = map_pos({ gx = 1, gy = 0 })
    local _, southY = map_pos({ gx = 0, gy = 1 })
    local _, northY = map_pos({ gx = 0, gy = -1 })
    assert(eastX > westX, "minimap east is not right")
    assert(southY > northY, "minimap south is not down")
    -- etage 1 : aucun type lourd (spitter/charger/splitter gatés etages >= 2/3)
    for _, rm in ipairs(rooms) do
        if rm.type == "fight" then
            enter_room(rm)
            for _, e in ipairs(enemies) do
                assert(e.typ ~= "spitter" and e.typ ~= "charger" and e.typ ~= "splitter", "type lourd en etage 1")
            end
        end
    end
    -- boutique meta : les 3 nouveaux rangs portent bien sur les stats (recalc_stats)
    local n0, s0, f0 = player.novaCdMax, player.speed, player.fireRate
    meta.upg.nov, meta.upg.agi, meta.upg.has = 3, 2, 1
    recalc_stats()
    assert(
        math.abs(player.speed - s0 * 1.05 * 1.05) < 1e-6
            and math.abs(player.fireRate - f0 * 0.9) < 1e-9
            and math.abs(player.novaCdMax - math.max(1.5, n0 - 1.5)) < 1e-9,
        "meta upgrades applied"
    )
    meta.upg.nov, meta.upg.agi, meta.upg.has = 0, 0, 0
    recalc_stats()
    -- IGNITION : rang 1 allume le dash, chaque rang multiplie les degats de burn
    local b0 = player.burnMult
    meta.upg.ign = 1
    recalc_stats()
    assert(player.dashIgnite and math.abs(player.burnMult - b0 * 1.5) < 1e-9, "ignition rank 1")
    meta.upg.ign = 0
    recalc_stats()
    -- GREED : le multiplicateur s'applique dans run_souls, donc HUD et banque cohérents
    local k0, g0 = runKills, run_souls()
    runKills = k0 + 20
    assert(run_souls() == g0 + 20, "run souls base mismatch")
    meta.upg.greed = 1
    recalc_stats()
    assert(math.abs(player.soulMult - 1.15) < 1e-9, "greed rank 1")
    assert(run_souls() == math.floor((g0 + 20) * 1.15), "greed does not multiply run souls")
    runKills = k0
    meta.upg.greed = 0
    recalc_stats()
    -- synergies hybride et finale : kiln propage le burn a la mort, crypt_remembers en bonus de stats
    -- items choisis sans mods dmg/maxhp pour que le delta soit exact
    local fid, aid, sid = "blaze_totem", "bone_idol", "wraith_silk"
    player.itemList = { fid, fid, aid }
    recalc_stats()
    assert(player.kiln, "kiln synergy not triggered")
    enemies = { mk_enemy(0, 0, "base"), mk_enemy(10, 0, "base") }
    local e2 = enemies[2]
    kill_enemy(1)
    assert((e2.burn or 0) > 0, "kiln did not spread burn")
    player.itemList = { fid, fid, fid, aid, aid, aid, sid, sid, sid }
    local d1, h1 = player.dmg, player.maxhp
    recalc_stats()
    assert(player.dmg == d1 + 3 and player.maxhp == h1 + 20, "crypt_remembers not applied")
    player.itemList = {}
    recalc_stats()
    -- achievements : conditions lues sur l'etat existant, deblocage persistant
    local av0, ak0 = victory, runKills
    player.tags = { fire = 8, armor = 7, spectral = 5 }
    player.burnKills = 50
    runKills = 100
    check_achievements()
    assert(
        meta.ach.pyromaniac and meta.ach.full_synergy and meta.ach.cremated and meta.ach.exterminator,
        "run achievements not unlocked"
    )
    victory = true
    check_achievements()
    victory = av0
    runKills = ak0
    for _, it in ipairs(ITEMS) do
        meta.items[it.id] = true
    end
    check_achievements()
    assert(meta.ach.collector, "collector not unlocked")
    player.bossClean = true
    enemies[1] = { x = player.x, y = player.y, r = 10, boss = true, hp = 1 }
    kill_enemy(1)
    assert(meta.ach.untouchable, "untouchable not unlocked")
    meta.ach = {}
    meta.items = {}
    player.tags = {}
    player.burnKills = 0
    recalc_stats()
    print("SELFTEST OK")
    reset()
end

-- Arguments de ligne de commande des runs scriptés : --frames/--shot (runs rapides), --selftest, scènes debug
local function parse_args(args)
    for i, a in ipairs(args or {}) do
        if a == "--frames" then
            local n = tonumber(args[i + 1])
            assert(n and n > 0 and n % 1 == 0, "expected positive --frames count")
            check.frames = n
        elseif a == "--shot" then
            check.shot = assert(args[i + 1], "missing screenshot filename")
        elseif a == "--selftest" then
            check.selftest = true
        elseif a == "--bossshot" then
            check.bossshot = tonumber(args[i + 1]) or true
        elseif a == "--foeshot" then
            check.foeshot = true
        elseif a == "--invshot" then
            check.invshot = true
        elseif a == "--colshot" then
            check.colshot = true
        elseif a == "--shopshot" then
            check.shopshot = true
        elseif a == "--achshot" then
            check.achshot = true
        elseif a == "--uishot" then
            check.uishot = args[i + 1]
        elseif a == "--lvlshot" then
            check.lvlshot = true
        elseif a == "--soak" then
            check.soak = tonumber(args[i + 1]) or 100000
        elseif a == "--deep" then
            check.deep = tonumber(args[i + 1]) or true
        end
    end
    assert(not check.shot or check.frames, "--shot needs --frames")
end

-- Soak test : un bot à décisions bornées (ennemi le plus proche, sortie, coffre,
-- puis BFS vers la salle boss) joue de longues runs sur les 4 étages.
-- Rapporte les pics d'entités et fait échouer le run sur tout état impossible.
-- La graine est tirée puis affichée : le run est rejouable en la recollant ici.
local function soak(n)
    local rseed = love.math.random(1, 1e9)
    love.math.setRandomSeed(rseed)
    reset()
    if check.deep then
        -- variante finale : étage 4 d'emblée, rejoué après chaque mort
        floor = MAXFLOOR
        new_floor()
    end
    mode = "play"
    local st = { deaths = 0, wins = 0, maxfloor = 1, peaks = {} }
    local caps = { enemies = 80, bullets = 600, ebullets = 800, orbs = 400, particles = 3000 }
    local function peak(name, t)
        st.peaks[name] = math.max(st.peaks[name] or 0, #t)
        assert(#t <= caps[name], "entity leak: " .. name .. "=" .. #t)
    end
    local function boss_path()
        local seen, queue = { [cur] = true }, { { cur, {} } }
        while #queue > 0 do
            local entry = table.remove(queue, 1)
            local r, path = entry[1], entry[2]
            for d in pairs(r.doors) do
                local nr = neighbor(r, d)
                if nr and not seen[nr] then
                    seen[nr] = true
                    local p2 = {}
                    for _, v in ipairs(path) do
                        p2[#p2 + 1] = v
                    end
                    p2[#p2 + 1] = d
                    if nr.type == "boss" then
                        return p2
                    end
                    queue[#queue + 1] = { nr, p2 }
                end
            end
        end
        return nil
    end
    for f = 1, n do
        if levelup then
            levelSel = love.math.random(3)
            pick_upgrade(levelSel)
        elseif mode == "shop" then
            love.keypressed("escape")
        elseif mode == "title" then
            menuSel = 1
            title_activate()
        elseif dead or victory then
            if victory then
                st.wins = st.wins + 1
            else
                st.deaths = st.deaths + 1
                local k = floor .. ":" .. (cur.type or "?")
                st.dhist = st.dhist or {}
                st.dhist[k] = (st.dhist[k] or 0) + 1
            end
            reset()
            if check.deep then
                -- une vie perdue = on rejoue l'étage 4 : le soak arrose la finale en boucle
                floor = MAXFLOOR
                new_floor()
            end
        elseif f % 6 == 0 then
            local tx, ty
            if #enemies > 0 then
                local best, bd = nil, math.huge
                for _, e in ipairs(enemies) do
                    local d = dist2(e, player)
                    if d < bd then
                        bd, best = d, e
                    end
                end
                if bd < 50 * 50 then
                    do_dash() -- réflexe : dash vers la direction de recul en cours
                end
                if bd < 80 * 80 then
                    -- kiting : on recule en gardant la portée d'auto-attaque (100)
                    tx, ty = player.x + (player.x - best.x), player.y + (player.y - best.y)
                else
                    tx, ty = best.x, best.y
                end
                tx = math.max(20, math.min(cur.w - 20, tx))
                ty = math.max(20, math.min(cur.h - 20, ty))
                if #enemies >= 3 and bd < 60 * 60 then
                    do_nova() -- encerclé : la nova dégage, le cooldown garde le bot honnête
                end
                if player.hp < player.maxhp * 0.4 then
                    for _, o in ipairs(orbs) do
                        if o.heal and dist2(o, player) < 160 * 160 then
                            tx, ty = o.x, o.y
                            break
                        end
                    end
                end
            elseif cur.exit then
                tx, ty = cur.exit.x, cur.exit.y
            elseif cur.chest then
                local cp = cur.chestPos or { x = cur.w / 2, y = cur.h / 2 }
                tx, ty = cp.x, cp.y
            else
                local path = boss_path()
                local gx, gy = gen.GAPOUT[path and path[1] or "e"](cur)
                tx, ty = gx, gy
            end
            testInput = { tx - player.x, ty - player.y }
            if f % 90 == 0 then
                do_dash()
                do_nova()
            end
        end
        st.maxfloor = math.max(st.maxfloor, floor)
        assert(player.hp <= player.maxhp and player.x == player.x, "impossible player state")
        if f % 10 == 0 then
            peak("enemies", enemies)
            peak("bullets", bullets)
            peak("ebullets", ebullets)
            peak("orbs", orbs)
            peak("particles", particles)
        end
        step(STEP)
    end
    print(
        ("SOAK seed=%d steps=%d deaths=%d wins=%d maxfloor=%d/%d peaks enemies=%d bullets=%d ebullets=%d orbs=%d particles=%d")
            :format(
                rseed,
                n,
                st.deaths,
                st.wins,
                st.maxfloor,
                MAXFLOOR,
                st.peaks.enemies or 0,
                st.peaks.bullets or 0,
                st.peaks.ebullets or 0,
                st.peaks.orbs or 0,
                st.peaks.particles or 0
            )
    )
    local dh = {}
    for k, v in pairs(st.dhist or {}) do
        dh[#dh + 1] = k .. "=" .. v
    end
    print("SOAK deaths by floor:type -> " .. table.concat(dh, " "))
    love.event.quit()
end

-- Scènes de debug : runs scriptés et captures d'écran (bossshot/foeshot/invshot/uishot)
local function debug_scenes()
    if check.frames then
        reset()
        mode = "play"
    end
    if check.deep and not check.soak then
        -- variante perf/capture : étage demandé (défaut la finale) dessinée sans bot
        floor = type(check.deep) == "number" and check.deep or MAXFLOOR
        new_floor()
    end
    if check.uishot then
        reset()
        local uishot = check.uishot
        if uishot == "pause" then
            mode, pauseOpen = "play", true
        else
            mode = ({
                title = "title",
                help = "help",
                shop = "shop",
                options = "options",
                achievements = "achievements",
            })[uishot] or "shop"
            if mode == "shop" then
                meta.souls, meta.upg.vit = 500, 1
            end
        end
    end
    if check.lvlshot then
        -- capture du choix de level-up : trois cartes, sélection sur la 2e
        reset()
        player.level = 7
        levelup = { opts = { UPGRADES[1], UPGRADES[2], UPGRADES[3] }, t0 = love.timer.getTime() }
        levelSel = 2
    end
    if check.soak then
        soak(check.soak)
    end
    if check.selftest then
        selftest()
    end
    if check.bossshot then
        if check.bossshot ~= true then
            floor = check.bossshot
            new_floor()
        end
        for _, r in ipairs(rooms) do
            if r.type == "boss" then
                enter_room(r)
                player.x, player.y = r.w / 2 - 60, r.h / 2
                enemies[1].mode, enemies[1].t = "telegraph", 0.35
                ebullets[1] = { x = r.w / 2 + 30, y = r.h / 2 - 30, vx = 0, vy = 0, life = 1 }
                ebullets[2] = { x = r.w / 2 + 45, y = r.h / 2 - 5, vx = 0, vy = 0, life = 1 }
            end
        end
    end
    if check.foeshot then
        for i = 1, 3 do
            local ang = i * 2.1
            enemies[#enemies + 1] = mk_enemy(player.x + math.cos(ang) * 46, player.y + math.sin(ang) * 30, "base")
        end
    end
    if check.colshot then
        for _, r in ipairs(rooms) do
            if #r.columns > 0 then
                enter_room(r)
                player.x, player.y = r.columns[1].x, r.columns[1].y + 20
                break
            end
        end
    end
    if check.shopshot then
        mode, shopSel = "shop", 1
    end
    if check.achshot then
        mode = "achievements"
    end

    if check.invshot then
        for _, id in ipairs({
            "ember_fang",
            "pyre_heart",
            "ghost_chain",
            "blaze_totem",
            "spectral_glass",
            "iron_plate",
            "ward_stone",
            "hollow_crown",
            "moss_plate",
            "ember_glass",
            "knight_relic",
            "hollow_chalice",
            "grave_ember",
            "ash_tooth",
        }) do
            give_item(id)
        end
        invOpen = true
    end
end

function love.load(args) -- args: command-line arguments after the game folder
    parse_args(args)
    love.graphics.setDefaultFilter("nearest", "nearest")
    for _, j in ipairs(love.joystick.getJoysticks()) do
        pad = j
    end
    sprites = require("src.sprites").load()
    itemTag = {}
    for _, it in ipairs(di.items) do
        itemTag[it.id] = it.tags[1]
    end
    particles = {}
    afterimages = {}
    sfx, music = require("src.audio").build()
    music.explore:setVolume(MUS_VOL)
    music.boss:setVolume(0)
    music.explore:play()
    music.boss:play()
    panelFont = love.graphics.newFont("assets/fonts/PressStart2P-Regular.ttf", 8)
    fontMain = love.graphics.newFont("assets/fonts/PressStart2P-Regular.ttf", 16)
    hudFont = love.graphics.newFont("assets/fonts/PressStart2P-Regular.ttf", 12)
    love.graphics.setFont(fontMain)
    meta_load()
    -- fenêtré par défaut : mutter 51 gèle la session sur les fenêtres plein écran
    -- XWayland (déc. 2026) ; bascule possible via OPTIONS du menu titre (meta).
    apply_display_mode()
    canvas = love.graphics.newCanvas(W, H)
    debug_scenes()
end

function love.keypressed(key, scancode)
    if scancode then -- vrai frappe clavier (les appels manettes n'ont pas de scancode)
        usingPad = false
    end
    if mode == "title" then
        if key == "escape" then
            love.event.quit()
            return
        elseif key == "w" or key == "z" or key == "up" then
            menuSel = (menuSel - 2) % #TITLE_ITEMS + 1
        elseif key == "s" or key == "down" then
            menuSel = menuSel % #TITLE_ITEMS + 1
        elseif key == "space" or key == "enter" then
            title_activate()
        end
        return
    end
    if mode == "achievements" then
        if key == "escape" then
            mode = "title"
        end
        return
    end
    if mode == "options" then
        if key == "escape" then
            mode = "title"
        elseif key == "a" or key == "d" or key == "left" or key == "right" or key == "space" or key == "enter" then
            meta.fullscreen = not meta.fullscreen
            apply_display_mode()
            meta_save()
        end
        return
    end
    if mode == "help" then
        if key == "escape" or key == "space" or key == "enter" then
            mode = "title"
        end
        return
    end
    if mode == "shop" then
        if key == "escape" then
            mode = "title"
            return
        end
        if key == "w" or key == "z" or key == "up" then
            shopSel = (shopSel - 2) % #META_UPG + 1
        elseif key == "s" or key == "down" then
            shopSel = shopSel % #META_UPG + 1
        elseif key == "space" or key == "enter" then
            buy_meta(shopSel)
        end
        return
    end
    if key == "escape" then
        if not levelup and not invOpen and not dead and not victory then
            pauseOpen = not pauseOpen
            pauseSel = 1
            if pauseOpen then
                music.explore:pause()
                music.boss:pause()
            else
                music.explore:play()
                music.boss:play()
            end
        end
        return
    end
    if pauseOpen then
        if key == "w" or key == "z" or key == "up" then
            pauseSel = (pauseSel - 2) % #PAUSE_ITEMS + 1
        elseif key == "s" or key == "down" then
            pauseSel = pauseSel % #PAUSE_ITEMS + 1
        elseif key == "space" or key == "enter" then
            pause_activate()
        end
        return
    end
    if levelup then
        if key == "1" then
            pick_upgrade(1)
        elseif key == "2" then
            pick_upgrade(2)
        elseif key == "3" then
            pick_upgrade(3)
        elseif key == "left" then
            levelSel = levelSel == 1 and 3 or levelSel - 1
        elseif key == "right" then
            levelSel = levelSel % 3 + 1
        elseif key == "space" or key == "enter" then
            pick_upgrade(levelSel)
        end
        return
    end
    if invOpen then
        if key == "i" or key == "tab" then
            invOpen = false
        end
        return
    end
    if key == "i" or key == "tab" then
        if not dead and not victory then
            invOpen = true
        end
        return
    end
    if key == "space" then
        do_dash()
        return
    end
    if key == "e" then
        do_nova()
        return
    end
    if key == "r" and (dead or victory) then
        reset()
    end
    if key == "t" and (dead or victory) then
        mode = "title"
    end
end

-- manette : boutons mappes vers les memes actions que le clavier (via love.keypressed)
function love.joystickpressed(_, button)
    usingPad = true
    if levelup then
        if button == 14 or button == 15 then
            levelSel = levelSel + (button == 15 and 1 or -1)
            if levelSel < 1 then
                levelSel = 3
            elseif levelSel > 3 then
                levelSel = 1
            end
        elseif button == 1 then
            pick_upgrade(levelSel)
        end
        return
    end
    local key
    if mode ~= "play" or pauseOpen then
        key = ({ [12] = "up", [13] = "down", [1] = "space", [2] = "escape", [7] = "escape" })[button]
    elseif invOpen then
        key = ({ [1] = "i", [2] = "i" })[button]
    elseif dead or victory then
        key = ({ [1] = "r", [2] = "t", [7] = "t" })[button]
    else
        key = ({ [1] = "space", [2] = "i", [3] = "e", [7] = "escape" })[button]
    end
    if key then
        love.keypressed(key)
    end
end

function love.update(dt)
    if check.frames == check.count then
        print(
            ("RUN OK frames=%d dead=%s victory=%s floor=%d/%d level=%d save=%s"):format(
                check.count,
                tostring(dead or false),
                tostring(victory or false),
                floor or 0,
                MAXFLOOR,
                player and player.level or 0,
                love.filesystem.getSaveDirectory()
            )
        )
        love.event.quit(0)
        return
    end
    if check.frames then
        dt = STEP
    end -- repeatable scripted run
    if mode == "play" and not pauseOpen then
        musicF = musicF + math.max(-dt * 2, math.min(dt * 2, musicTarget - musicF))
        music.explore:setVolume((1 - musicF) * MUS_VOL)
        music.boss:setVolume(musicF * MUS_VOL)
        acc = acc + math.min(dt, 0.25)
        while acc >= STEP do
            step(STEP)
            acc = acc - STEP
        end
    end
    pad_menu_nav(dt)
    check.count = check.count + 1
end

local function wall_seg(x, y, w, h)
    local n = "wall" .. (floor == 2 and "2" or (floor == 3 and "3" or ""))
    -- quads demi-tuile (haut 32x16 / gauche 16x32) : une copie = 16x8 monde, pixel 1:1 dans la bande
    if h > w then
        for py = 0, h - 1, 16 do
            love.graphics.draw(sprites[n], sprites[n .. "Qv"], x, y + py, 0, w / 16, math.min(0.5, (h - py) / 32))
        end
    else
        for px = 0, w - 1, 16 do
            love.graphics.draw(sprites[n], sprites[n .. "Qh"], x + px, y, 0, math.min(0.5, (w - px) / 32), h / 16)
        end
    end
end

local function draw_orb(cx, cy, r, frac, cr, cg, cb, locked)
    love.graphics.setColor(0.06, 0.05, 0.07)
    love.graphics.circle("fill", cx, cy, r)
    if not locked and frac > 0 then
        local ri = r - 2
        frac = math.max(0, math.min(1, frac))
        local d = ri * (1 - 2 * frac)
        local ys = cy + d
        local cw = math.sqrt(math.max(0, ri * ri - d * d))
        local a = math.asin(d / ri)
        local pts = { cx + cw, ys }
        for i = 0, 8 do
            local phi = a + (math.pi - 2 * a) * i / 8
            pts[#pts + 1] = cx + ri * math.cos(phi)
            pts[#pts + 1] = cy + ri * math.sin(phi)
        end
        love.graphics.setColor(cr, cg, cb)
        love.graphics.polygon("fill", pts)
        love.graphics.setColor(math.min(1, cr + 0.3), math.min(1, cg + 0.3), math.min(1, cb + 0.3))
        love.graphics.rectangle("fill", cx - cw, ys, cw * 2, 1)
    end
    love.graphics.setColor(0.35, 0.32, 0.38)
    love.graphics.circle("line", cx, cy, r)
    love.graphics.setColor(1, 1, 1, 0.16)
    love.graphics.ellipse("fill", cx - r / 3, cy - r / 3, r / 3, r / 4)
end

local function finish_draw()
    love.graphics.setCanvas()
    local w, h = love.graphics.getDimensions()
    -- mutter place une fenêtre plus grande que la workarea sous le panneau (0,68
    -- ici, mesuré via xwininfo) : le bas déborde hors écran. On zoome sur la
    -- hauteur visible, pas sur la hauteur de fenêtre ; scale fractionnaire
    -- (~1,87 ici) car le scale entier retomberait à 1× = minuscule.
    local _, wy = love.window.getPosition()
    local _, dh = love.window.getDesktopDimensions()
    local visH = math.min(h, dh - wy)
    local s = math.max(1, math.min(w / W, visH / H))
    local ox, oy = math.floor((w - W * s) / 2), math.floor((visH - H * s) / 2)
    love.graphics.clear(0.04, 0.03, 0.05) -- bandes letterbox : pas de détritus dans la fenêtre
    love.graphics.setColor(1, 1, 1) -- le blit canvas->ecran hérite de la couleur courante : la dernière ligne HUD laisse alpha 0.55
    love.graphics.draw(canvas, ox, oy, 0, s, s)
    if check.frames == check.count and check.shot then
        love.graphics.captureScreenshot(check.shot)
    end
end

local function draw_menu()
    if mode == "title" then
        love.graphics.setColor(0.85, 0.75, 0.95)
        love.graphics.printf("The Crypt Remembers", 0, 40, W, "center")
        for i = 1, #TITLE_ITEMS do
            if i == menuSel then
                love.graphics.setColor(0.95, 0.85, 0.55)
            else
                love.graphics.setColor(0.55, 0.55, 0.62)
            end
            local label = TITLE_ITEMS[i]
            love.graphics.printf(
                i == menuSel and ("> " .. label .. " <") or ("   " .. label .. "   "),
                0,
                104 + (i - 1) * 30,
                W,
                "center"
            )
        end
        love.graphics.setFont(panelFont)
        love.graphics.setColor(0.6, 0.6, 0.7)
        love.graphics.printf("SOULS " .. meta.souls, 0, 316, W, "center")
        love.graphics.setFont(fontMain)
    elseif mode == "achievements" then
        love.graphics.setColor(0.95, 0.85, 0.55)
        love.graphics.printf("ACHIEVEMENTS", 0, 32, W, "center")
        local n = 0
        for _, a in ipairs(ACHIEVEMENTS) do
            if meta.ach[a.id] then
                n = n + 1
            end
        end
        love.graphics.printf(n .. " / " .. #ACHIEVEMENTS, 0, 60, W, "center")
        love.graphics.setFont(panelFont)
        for i, a in ipairs(ACHIEVEMENTS) do
            if meta.ach[a.id] then
                love.graphics.setColor(0.5, 0.9, 0.6)
            else
                love.graphics.setColor(0.6, 0.6, 0.6, 0.35)
            end
            -- 11 lignes : interligne réduit pour que la dernière tienne au-dessus de ESC
            love.graphics.print((meta.ach[a.id] and "+ " or "- ") .. a.name .. " - " .. a.desc, 40, 96 + (i - 1) * 22)
        end
        love.graphics.setColor(1, 1, 1, 0.55)
        love.graphics.printf("ESC: BACK", 0, 336, W, "center")
        love.graphics.setFont(fontMain)
    elseif mode == "options" then
        love.graphics.setColor(0.85, 0.75, 0.95)
        love.graphics.printf("OPTIONS", 0, 32, W, "center")
        love.graphics.setColor(0.95, 0.85, 0.55)
        love.graphics.printf("FULLSCREEN: " .. (meta.fullscreen and "ON" or "OFF"), 0, 168, W, "center")
        love.graphics.setFont(panelFont)
        love.graphics.setColor(0.4, 0.4, 0.46)
        love.graphics.printf(hint("A/D: TOGGLE   ESC: BACK", "A: TOGGLE   B: BACK"), 0, 336, W, "center")
        love.graphics.setFont(fontMain)
    elseif mode == "help" then
        love.graphics.setColor(0.85, 0.75, 0.95)
        love.graphics.printf("HOW TO PLAY", 0, 32, W, "center")
        love.graphics.setFont(panelFont)
        love.graphics.setColor(0.8, 0.8, 0.85)
        local lines = {
            { "MOVE: WASD / ZQSD / ARROWS", "LEFT STICK / DPAD" },
            { "LEVEL UP: 1-3 / ARROWS + SPACE", "DPAD L-R / STICK / A" },
            { "DASH: SPACE", "A" },
            { "NOVA: E", "X" },
            { "INVENTORY: I / TAB", "B" },
            { "PAUSE: ESC", "START" },
            { "CONFIRM: SPACE / ENTER", "A" },
            { "BACK: ESC", "B" },
            { "MENU: ARROWS / W-S", "DPAD / LEFT STICK" },
        }
        love.graphics.setColor(0.55, 0.55, 0.62)
        love.graphics.printf("KEYBOARD", 8, 60, 300, "left")
        love.graphics.printf("GAMEPAD", 332, 60, 300, "left")
        love.graphics.setColor(0.8, 0.8, 0.85)
        for i, l in ipairs(lines) do
            love.graphics.printf(l[1], 8, 76 + (i - 1) * 16, 300, "left")
            love.graphics.printf(l[2], 332, 76 + (i - 1) * 16, 300, "left")
        end
        local tips = {
            "KILLS DROP XP ORBS AND SOULS.",
            "HEARTS RESTORE 5 HP.",
            "CLEAR EVERY FLOOR OF THE CRYPT.",
            "SOULS BUY PERMANENT UPGRADES.",
        }
        for i, s in ipairs(tips) do
            love.graphics.printf(s, 0, 224 + (i - 1) * 16, W, "center") -- 9e ligne de contrôles : les tips descendent
        end
        love.graphics.setColor(0.4, 0.4, 0.46)
        love.graphics.printf(hint("ESC: BACK", "B: BACK"), 0, 320, W, "center")
        love.graphics.setFont(fontMain)
    else -- shop
        love.graphics.setColor(0.85, 0.75, 0.95)
        love.graphics.printf("UPGRADES", 0, 28, W, "center")
        love.graphics.setColor(0.9, 0.9, 0.9)
        love.graphics.printf("SOULS " .. meta.souls, 0, 56, W, "center")
        if not meta.unl.shop then
            love.graphics.setColor(0.95, 0.85, 0.55)
            love.graphics.printf("KILL BOSSES TO UNLOCK UPGRADES", 0, 72, W, "center")
        end
        local cols = #META_UPG <= 6 and 1 or 2
        local rowsPer = math.ceil(#META_UPG / cols)
        local rstep = cols == 1 and (#META_UPG <= 3 and 52 or 34) or 52
        local y0 = cols == 1 and #META_UPG > 3 and 92 or 104
        for i, u in ipairs(META_UPG) do
            local r = meta.upg[u.id] or 0
            local sel = i == shopSel
            local c = math.floor((i - 1) / rowsPer)
            local x, w = 0, W
            if cols == 2 then
                x, w = (c == 0 and 8 or 328), 300
            end
            local y = y0 + ((i - 1) % rowsPer) * rstep
            local un = meta.unl.shop
            if sel and un then
                love.graphics.setColor(0.95, 0.85, 0.55)
            elseif not un then
                love.graphics.setColor(0.35, 0.35, 0.42) -- rang verrouille : ligne grisee, pas de doré
            else
                love.graphics.setColor(0.55, 0.55, 0.62)
            end
            love.graphics.printf(
                (sel and un and "> " or "   ") .. u.name .. "  " .. r .. "/" .. u.max .. (sel and un and " <" or ""),
                x,
                y,
                w,
                "center"
            )
            love.graphics.setFont(panelFont)
            love.graphics.printf(
                u.desc
                    .. "     "
                    .. ((not un) and "LOCKED" or (r >= u.max and "MAXED" or "COST " .. (u.base * (r + 1)) .. " SOULS")),
                x,
                y + 20,
                w,
                "center"
            )
            love.graphics.setFont(fontMain)
        end
        love.graphics.setFont(panelFont)
        love.graphics.setColor(0.4, 0.4, 0.46)
        love.graphics.printf(hint("< BACK (ESC)", "< BACK (B)"), 0, 296, W, "center")
        love.graphics.printf(hint("W/S: SELECT   SPACE: BUY", "DPAD: SELECT   A: BUY"), 0, 320, W, "center")
        love.graphics.setFont(fontMain)
    end
end

local function draw_room()
    love.graphics.setCanvas(canvas)
    love.graphics.clear(0.04, 0.03, 0.05)
    if mode ~= "play" then
        draw_menu()
        finish_draw()
        return
    end
    local r = cur
    local ox, oy = math.floor((W - r.w * 2) / 2), math.floor((H - r.h * 2) / 2)
    love.graphics.push()
    local k = shakeT / shakeDur
    love.graphics.translate(
        ox + (love.math.random() * 2 - 1) * shakeAmp * k,
        oy + (love.math.random() * 2 - 1) * shakeAmp * k
    )
    love.graphics.scale(2) -- G1a : monde 320x180 rendu x2 sur canvas 640x360

    if floor == 2 then
        love.graphics.setColor(0.09, 0.10, 0.14)
    elseif floor == 3 then
        love.graphics.setColor(0.14, 0.09, 0.10)
    else
        love.graphics.setColor(0.12, 0.10, 0.14)
    end
    love.graphics.rectangle("fill", 0, 0, r.w, r.h)
    love.graphics.setColor(1, 1, 1)
    local suf = floor == 2 and "2" or (floor >= 3 and "3" or "")
    for ty = 0, r.h / 16 - 1 do
        for tx = 0, r.w / 16 - 1 do
            -- hash multiplicatif deterministe : ~60% lisse, 30% variante, 10% fissure (pas de damier)
            local h = (tx * 2654435761 + ty * 40503 + r.gx * 97 + r.gy * 131) % 100
            local fimg = sprites["floor_a" .. suf]
            if h < 10 then
                fimg = sprites["floor_c" .. suf]
            elseif h < 40 then
                fimg = sprites["floor_b" .. suf]
            end
            local fs = 16 / fimg:getWidth()
            love.graphics.draw(fimg, tx * 16, ty * 16, 0, fs, fs)
        end
    end
    if floor >= 4 then
        -- le dernier étage se lit d'un coup d'œil : teinte braise sur le sol
        love.graphics.setColor(0.35, 0.1, 0.08, 0.16)
        love.graphics.rectangle("fill", 0, 0, r.w, r.h)
    end
    -- ombre de contact le long des murs interieurs : profondeur immediate (coins plus fonces par superposition)
    for _, band in ipairs({ { 6, 0.1 }, { 3, 0.14 } }) do
        local t, a = band[1], band[2]
        love.graphics.setColor(0, 0, 0, a)
        love.graphics.rectangle("fill", 0, 0, r.w, t)
        love.graphics.rectangle("fill", 0, r.h - t, r.w, t)
        love.graphics.rectangle("fill", 0, 0, t, r.h)
        love.graphics.rectangle("fill", r.w - t, 0, t, r.h)
    end
    love.graphics.setColor(1, 1, 1)

    -- walls with gaps at doors
    love.graphics.setColor(1, 1, 1)
    local half = 14
    if r.doors.n then
        wall_seg(0, -8, r.w / 2 - half, 8)
        wall_seg(r.w / 2 + half, -8, r.w / 2 - half, 8)
    else
        wall_seg(0, -8, r.w, 8)
    end
    if r.doors.s then
        wall_seg(0, r.h, r.w / 2 - half, 8)
        wall_seg(r.w / 2 + half, r.h, r.w / 2 - half, 8)
    else
        wall_seg(0, r.h, r.w, 8)
    end
    if r.doors.w then
        wall_seg(-8, 0, 8, r.h / 2 - half)
        wall_seg(-8, r.h / 2 + half, 8, r.h / 2 - half)
    else
        wall_seg(-8, 0, 8, r.h)
    end
    if r.doors.e then
        wall_seg(r.w, 0, 8, r.h / 2 - half)
        wall_seg(r.w, r.h / 2 + half, 8, r.h / 2 - half)
    else
        wall_seg(r.w, 0, 8, r.h)
    end
    -- portes verrouillees : herse (creux sombre, rails et barres rouges)
    if not r.cleared then
        for dname in pairs(r.doors) do
            local px, py = gen.GAPOUT[dname](r)
            local horiz = dname == "n" or dname == "s"
            local x = horiz and px - half or px - 2
            local y = horiz and py - 2 or py - half
            local w = horiz and half * 2 or 4
            local h = horiz and 4 or half * 2
            love.graphics.setColor(0.14, 0.05, 0.07)
            love.graphics.rectangle("fill", x, y, w, h)
            love.graphics.setColor(0.58, 0.16, 0.18)
            if horiz then
                love.graphics.rectangle("fill", x, y, 2, h)
                love.graphics.rectangle("fill", x + w - 2, y, 2, h)
                love.graphics.rectangle("fill", x + 2, y, w - 4, 1)
                love.graphics.rectangle("fill", x + 2, y + h - 1, w - 4, 1)
                for bx = x + 4, x + w - 5, 3 do
                    love.graphics.rectangle("fill", bx, y + 1, 1, h - 2)
                end
            else
                love.graphics.rectangle("fill", x, y, w, 2)
                love.graphics.rectangle("fill", x, y + h - 2, w, 2)
                love.graphics.rectangle("fill", x, y + 2, 1, h - 4)
                love.graphics.rectangle("fill", x + w - 1, y + 2, 1, h - 4)
                for by = y + 4, y + h - 5, 3 do
                    love.graphics.rectangle("fill", x + 1, by, w - 2, 1)
                end
            end
        end
    end

    -- entities
    love.graphics.setColor(1, 1, 1)
    if r.chest then
        local cp = r.chestPos or { x = r.w / 2, y = r.h / 2 }
        -- coffre de boss (mort de boss) vs coffre tresor : source 32x32 -> 16x16 a l'ecran
        local img = r.chestBoss and sprites["boss-chest"] or sprites.chest
        love.graphics.draw(img, cp.x - 8, cp.y - 8, 0, 0.5, 0.5)
    end
    if r.exit then
        -- art 32x32 avec marges interieures (porte utile 22x28) : scale 1 pour la taille visible
        love.graphics.draw(sprites.exit, r.exit.x - 16, r.exit.y - 16)
    end
    for _, o in ipairs(orbs) do
        love.graphics.draw(o.heal and sprites.orb_heal or sprites.orb_xp, o.x - 8, o.y - 8, 0, 0.5, 0.5)
    end
    for _, d in ipairs(drops) do
        love.graphics.draw(sprites["drop_" .. (itemTag[d.id] or "armor")], d.x - 8, d.y - 8, 0, 0.5, 0.5)
    end
    for _, b in ipairs(bullets) do
        -- boule de feu à l'échelle entière (6x6) : plus lisible qu'à 0.5, pixels nets
        love.graphics.draw(sprites.bullet_p, math.floor(b.x - 3), math.floor(b.y - 3), 0, 1, 1)
    end
    for _, b in ipairs(ebullets) do
        love.graphics.draw(sprites.bullet_e, math.floor(b.x - 3), math.floor(b.y - 3), 0, 0.5, 0.5)
    end
    -- 2.5D : entites et colonnes dans un seul passe trie par y de pied ; une colonne
    -- derivee devant une entite dont le pied y est plus petit, derriere sinon
    -- teinte des colonnes par étage ; le fallback évite un crash si un étage sans entrée apparaît
    local ctint = ({
        [1] = { 1.0, 0.97, 1.06 },
        [2] = { 0.97, 1.02, 1.08 },
        [3] = { 1.08, 0.97, 0.95 },
        [4] = { 1.14, 0.9, 0.86 },
    })[floor] or { 1, 1, 1 }
    local drawlist = {}
    for _, c in ipairs(r.columns) do
        drawlist[#drawlist + 1] = { y = c.y, x = c.x, c = c }
    end
    for _, e in ipairs(enemies) do
        drawlist[#drawlist + 1] = { y = e.y, x = e.x, e = e }
    end
    drawlist[#drawlist + 1] = { y = player.y, x = player.x }
    table.sort(drawlist, function(a, b)
        if a.y ~= b.y then
            return a.y < b.y
        end
        return a.x < b.x -- ordre total : deux entités à pied égal ne doivent pas inverser le comparateur
    end)
    for _, d in ipairs(drawlist) do
        if d.c then
            love.graphics.setColor(ctint[1], ctint[2], ctint[3])
            love.graphics.draw(sprites.column, math.floor(d.c.x - 16), math.floor(d.c.y - 16))
            love.graphics.setColor(1, 1, 1)
        elseif d.e then
            local e = d.e
            local img = e.animImg
            if e.mode == "telegraph" and math.floor(e.t * 12) % 2 == 0 then
                love.graphics.setColor(2.5, 2.5, 2.5)
            elseif e.mode == "charge" then
                love.graphics.setColor(1.6, 0.8, 0.5)
            else
                love.graphics.setColor(1, 1, 1)
            end
            local fw = e.boss and 48 or 24
            local s = fw / img:getHeight()
            love.graphics.draw(img, e.animQ, math.floor(e.x - fw / 2), math.floor(e.y - fw / 2), 0, s, s)
        else
            local ps = 24 / sprites.player_idle:getHeight()
            for _, a in ipairs(afterimages) do
                love.graphics.setColor(0.6, 0.9, 0.85, 0.35 * a.life / a.max)
                love.graphics.draw(
                    sprites.player_idle,
                    sprites.playerQ[a.dir + 1],
                    math.floor(a.x - 12),
                    math.floor(a.y - 12),
                    0,
                    ps,
                    ps
                )
            end
            love.graphics.setColor(1, 1, 1)
            love.graphics.draw(
                player.animImg or sprites.player_idle,
                player.animQ or sprites.playerQ[3],
                math.floor(player.x - 12),
                math.floor(player.y - 12),
                0,
                ps,
                ps
            )
        end
    end
    love.graphics.setColor(1, 1, 1)
    for _, p in ipairs(particles) do
        love.graphics.setColor(p.col[1], p.col[2], p.col[3], math.max(0, p.life / p.max))
        if p.fx then
            local f = math.min(4, math.floor((1 - p.life / p.max) * 4) + 1)
            love.graphics.draw(sprites[p.fx], sprites[p.fx .. "Q"][f], math.floor(p.x) - 4, math.floor(p.y) - 4)
        else
            love.graphics.rectangle("fill", math.floor(p.x), math.floor(p.y), p.sz, p.sz)
        end
    end
    love.graphics.setColor(1, 1, 1)
    if player.novaFlash > 0 then
        love.graphics.setColor(0.6, 0.8, 1, player.novaFlash / 0.3 * 0.6)
        love.graphics.circle("line", player.x, player.y, 45)
    end

    love.graphics.pop()
    love.graphics.setColor(1, 1, 1)

    -- HUD (screen space)
    local ix = 12
    for _, id in ipairs(player.itemList) do
        love.graphics.draw(sprites["drop_" .. (itemTag[id] or "armor")], ix, 36, 0, 0.5, 0.5)
        ix = ix + 12
    end
    local hud = ("Lv %d  Floor %d/%d  %d:%02d"):format(
        player.level,
        floor,
        MAXFLOOR,
        math.floor(time / 60),
        math.floor(time % 60)
    )
    love.graphics.setFont(hudFont)
    love.graphics.printf(hud, 0, 8, W - 12, "right")
    love.graphics.setColor(0.85, 0.75, 0.95)
    -- la reco du run est visible à côté du portefeuille ; masquée à zéro et en fin
    -- de run (là où meta.souls a déjà été versé)
    love.graphics.print(
        "Souls " .. meta.souls .. ((dead or victory or run_souls() == 0) and "" or (" +" .. run_souls())),
        12,
        10
    )
    love.graphics.setFont(fontMain)
    draw_orb(44, 316, 30, player.hp / player.maxhp, 0.72, 0.1, 0.16, false)
    local novaFrac = player.nova and (player.novaCd > 0 and (1 - player.novaCd / player.novaCdMax) or 1) or 0
    draw_orb(596, 316, 30, novaFrac, 0.2, 0.35, 0.8, not player.nova)
    -- orbe dash a cote de nova : plein = pret, or = etincelles du dash (P_SPARK)
    -- verrouille (orbe vide) tant que dash_core n'est pas obtenu, comme nova
    local dashFrac = (player.items.dash_core and (player.dashCd > 0 and (1 - player.dashCd / player.dashCdMax) or 1))
        or 0
    draw_orb(528, 316, 30, dashFrac, 1, 0.85, 0.5, not player.items.dash_core)
    love.graphics.setColor(0.1, 0.1, 0.12)
    love.graphics.rectangle("fill", 218, 334, 204, 12)
    love.graphics.setColor(0.85, 0.7, 0.25)
    love.graphics.rectangle("fill", 220, 336, 200 * math.max(0, math.min(1, player.xp / player.xpNext)), 8)
    -- minimap: current room white, visited grey, unknown dark
    for _, rm in ipairs(rooms) do
        love.graphics.setColor(1, 1, 1, rm == cur and 1 or (rm.entered and 0.45 or 0.18))
        local mx, my = map_pos(rm)
        love.graphics.rectangle("fill", mx, my, 8, 8)
    end

    if levelup then
        love.graphics.setColor(0, 0, 0, 0.7)
        love.graphics.rectangle("fill", 0, 0, W, H)
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf("LEVEL " .. player.level, 0, 76, W, "center")
        love.graphics.setFont(panelFont)
        love.graphics.setColor(1, 1, 1, 0.6)
        love.graphics.printf("CHOOSE ONE", 0, 100, W, "center")
        -- apparition : les cartes montent et se révèlent en 0.15 s
        local a = math.min(1, (love.timer.getTime() - (levelup.t0 or 0)) / 0.15)
        for i, o in ipairs(levelup.opts) do
            local sel = i == levelSel
            local cx = 28 + (i - 1) * 204
            local cy = 128 - (sel and 6 or 0) + (1 - a) * 14
            local cw, ch = 176, 96
            if sel then
                -- halo d'or qui respire sur la carte choisie
                love.graphics.setColor(0.95, 0.85, 0.55, (0.16 + 0.07 * math.sin(love.timer.getTime() * 5)) * a)
                love.graphics.rectangle("fill", cx - 6, cy - 6, cw + 12, ch + 12)
            end
            love.graphics.setColor(0.1, 0.08, 0.14, 0.92 * a)
            love.graphics.rectangle("fill", cx, cy, cw, ch)
            local c = CHIP[o.id] or CHIP.dmg
            love.graphics.setColor(c[1], c[2], c[3], (sel and 1 or 0.45) * a)
            love.graphics.rectangle("line", cx, cy, cw, ch)
            love.graphics.setFont(fontMain)
            love.graphics.setColor(0.95, 0.85, 0.55, a)
            love.graphics.print(tostring(i), cx + 10, cy + 8)
            love.graphics.setFont(panelFont)
            love.graphics.setColor(1, 1, 1, a)
            love.graphics.printf(o.label, cx, cy + 40, cw, "center")
            love.graphics.setColor(c[1], c[2], c[3], 0.9 * a)
            love.graphics.rectangle("fill", cx + 48, cy + 62, cw - 96, 3)
        end
        love.graphics.setColor(1, 1, 1, 0.55)
        love.graphics.printf("1-3 / ARROWS + SPACE / PAD: LEFT-RIGHT + A", 0, 252, W, "center")
        love.graphics.setFont(fontMain)
    end

    if loreT < loreDur then
        -- narration légère : petite police en bas, fondu rapide, le gameplay reste visible ;
        -- y=316 laisse passer deux lignes (le texte le plus long en fait 63 caractères)
        -- sans toucher la barre d'XP à 334
        love.graphics.setFont(panelFont)
        love.graphics.setColor(0.9, 0.85, 0.95, math.min(1, loreT / 0.4, (loreDur - loreT) / 0.4))
        love.graphics.printf(loreText, 130, 316, W - 260, "center")
        love.graphics.setColor(1, 1, 1)
        love.graphics.setFont(fontMain)
    end

    if invOpen then
        love.graphics.setFont(panelFont)
        love.graphics.setColor(0, 0, 0, 0.75)
        love.graphics.rectangle("fill", 0, 0, W, H)
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf("ITEMS (" .. #player.itemList .. ")", 0, 28, W, "center")
        if #player.itemList == 0 then
            love.graphics.setColor(1, 1, 1, 0.5)
            love.graphics.printf("none yet", 0, 72, W, "center")
        end
        for i = 1, math.min(14, #player.itemList) do
            local col, row = math.floor((i - 1) / 7), (i - 1) % 7
            local it
            for _, cand in ipairs(ITEMS) do
                if cand.id == player.itemList[i] then
                    it = cand
                    break
                end
            end
            local name = (player.itemList[i]:gsub("_", " "):gsub("^%l", string.upper))
            love.graphics.setColor(0.85, 0.75, 0.95)
            local itsTags = table.concat(it.tags, ", ")
            love.graphics.print(name .. (itsTags ~= "" and " (" .. itsTags .. ")" or ""), 40 + col * 300, 68 + row * 20)
        end
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf("SYNERGIES", 0, 208, 320, "center")
        local sstep = #SYNERGIES <= 6 and 20 or 16
        for si, s in ipairs(SYNERGIES) do
            local ok = true
            for tag, n in pairs(s.need) do
                if (player.tags[tag] or 0) < n then
                    ok = false
                end
            end
            if ok then
                love.graphics.setColor(0.5, 0.9, 0.6)
            else
                love.graphics.setColor(0.6, 0.6, 0.6, 0.35)
            end
            local need = {}
            for tag, n in pairs(s.need) do
                need[#need + 1] = tag .. " " .. (player.tags[tag] or 0) .. "/" .. n
            end
            table.sort(need)
            love.graphics.print(
                (ok and "+ " or "- ") .. s.id .. " (" .. table.concat(need, ", ") .. ")",
                40,
                228 + (si - 1) * sstep
            )
        end
        -- STATS : lecture seule des stats derivees (recalc_stats est le seul écrivain)
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf("STATS", 320, 208, 320, "center")
        local statLines = {
            ("DMG %d"):format(player.dmg),
            ("HP %d/%d"):format(player.hp, player.maxhp),
            ("MOV %.0f"):format(player.speed),
            ("ATK %.1f/s"):format(1 / player.fireRate),
            ("DASH %.1fs"):format(player.dashCdMax),
            player.nova and ("NOVA %.1fs"):format(player.novaCdMax) or "NOVA -",
        }
        for i, s in ipairs(statLines) do
            love.graphics.print(s, 340, 228 + (i - 1) * 20)
        end
        love.graphics.setColor(1, 1, 1, 0.55)
        love.graphics.printf(hint("I / tab: close", "B: close"), 0, 350, W, "center")
        love.graphics.setFont(fontMain)
    end

    if dead or victory then
        love.graphics.setColor(0, 0, 0, 0.6)
        love.graphics.rectangle("fill", 0, 0, W, H)
        love.graphics.setColor(0.9, 0.9, 0.9)
        love.graphics.printf(dead and "YOU DIED" or "VICTORY", 0, H / 2 - 30, W, "center")
        love.graphics.printf("+" .. run_souls() .. " souls", 0, H / 2 + 10, W, "center")
        -- ni level ni floor : la durée suffit
        love.graphics.printf(
            ("Survived %d:%02d"):format(math.floor(time / 60), math.floor(time % 60)),
            0,
            H / 2 - 6,
            W,
            "center"
        )
        love.graphics.printf(hint("R: retry   T: title", "A: retry   B: title"), 0, H / 2 + 30, W, "center")
        love.graphics.setFont(panelFont)
        love.graphics.setColor(0.7, 0.65, 0.75)
        love.graphics.printf(endLine or "", 60, H / 2 + 48, W - 120, "center")
        love.graphics.setFont(fontMain)
    end

    if pauseOpen then
        love.graphics.setColor(0, 0, 0, 0.6)
        love.graphics.rectangle("fill", 0, 0, W, H)
        -- panneau : sinon le sprite joueur au centre traverse le texte du menu
        love.graphics.setColor(0, 0, 0, 0.75)
        love.graphics.rectangle("fill", 0, 96, W, 180)
        love.graphics.setColor(0.95, 0.85, 0.55)
        love.graphics.printf("PAUSED", 0, 108, W, "center")
        for i = 1, #PAUSE_ITEMS do
            if i == pauseSel then
                love.graphics.setColor(0.95, 0.85, 0.55)
            else
                love.graphics.setColor(0.55, 0.55, 0.62)
            end
            love.graphics.printf(
                i == pauseSel and (" > " .. PAUSE_ITEMS[i] .. " < ") or ("   " .. PAUSE_ITEMS[i] .. "   "),
                0,
                152 + (i - 1) * 28,
                W,
                "center"
            )
        end
        love.graphics.setFont(panelFont)
        love.graphics.setColor(0.55, 0.55, 0.62)
        love.graphics.printf(
            hint("W/S: SELECT   SPACE: CONFIRM   ESC: RESUME", "DPAD: SELECT   A: CONFIRM   START: RESUME"),
            0,
            260,
            W,
            "center"
        )
        love.graphics.setFont(fontMain)
    end
    love.graphics.setCanvas()
    finish_draw()
end

love.draw = draw_room
