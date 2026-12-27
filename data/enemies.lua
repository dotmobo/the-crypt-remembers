-- data/enemies.lua : types d'ennemis (données pures, GDD 16.9).
return {
    base   = { hp = 3,  speed = 38, dmg = 8,  r = 5 },
    runner = { hp = 2,  speed = 70, dmg = 6,  r = 4 },
    tank   = { hp = 10, speed = 25, dmg = 12, r = 7 },
    -- phase 5b : comportements distincts (voir step)
    spitter = { hp = 14, speed = 40, dmg = 8,  r = 6 },
    charger = { hp = 16, speed = 55, dmg = 12, r = 6 },
    splitter = { hp = 18, speed = 45, dmg = 8,  r = 7 },
}