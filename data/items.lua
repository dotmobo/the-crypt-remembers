-- data/items.lua : objets passifs et synergies (données pures, GDD 16.9).
-- Les tags alimentent les synergies ; les mods s'appliquent aux stats du joueur.
return {
    items = {
        { id = "ember_fang",     tags = { "fire" },              mods = { dmg = 1 } },
        { id = "cinder_brand",   tags = { "fire" },              mods = { dmg = 2 } },
        { id = "pyre_heart",     tags = { "fire", "armor" },     mods = { maxhp = 10 } },
        { id = "flaming_skull",  tags = { "fire" },              mods = { dmg = 1, maxhp = 5 } },
        { id = "wraith_silk",    tags = { "spectral" },          mods = { speed = 15 } },
        { id = "ghost_chain",    tags = { "spectral" },          mods = { fireRate = -0.05 } },
        { id = "spectral_glass", tags = { "spectral" },          mods = { dashCd = -0.2 } },
        { id = "pale_relic",     tags = { "spectral" },          mods = { dmg = 1 } },
        { id = "iron_plate",     tags = { "armor" },             mods = { maxhp = 15 } },
        { id = "ward_stone",     tags = { "armor" },             mods = { maxhp = 10 } },
        { id = "bone_idol",      tags = { "armor", "spectral" }, mods = { fireRate = -0.05 } },
        { id = "hollow_crown",   tags = { "armor" },             mods = { maxhp = 20, speed = -10 } },
    },
    synergies = {
        { id = "pyromancy", need = { fire = 2 },                    desc = "Burn deals double damage" },
        { id = "symbiosis", need = { spectral = 1, fire = 1 },      desc = "Dash ignites enemies" },
        { id = "ward",      need = { armor = 2 },                   desc = "Contact damage -30%" },
    },
}