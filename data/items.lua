-- data/items.lua : objets passifs et synergies (données pures, GDD 16.9).
-- Les tags alimentent les synergies ; les mods s'appliquent aux stats du joueur.
-- lore : fragment narratif cryptique (STORY.md), affiché au ramassage de l'objet.
return {
    items = {
        {
            id = "ember_fang",
            tags = { "fire" },
            mods = { dmg = 1 },
            lore = "The first penitent's tooth. It remembers fire.",
        },
        {
            id = "cinder_brand",
            tags = { "fire" },
            mods = { dmg = 2 },
            lore = "Branded at the altar. The fire spared no one.",
        },
        {
            id = "pyre_heart",
            tags = { "fire", "armor" },
            mods = { maxhp = 10 },
            lore = "A heart that burns after the body failed.",
        },
        {
            id = "flaming_skull",
            tags = { "fire" },
            mods = { dmg = 1, maxhp = 5 },
            lore = "Choir leader's skull. His hymn still catches.",
        },
        {
            id = "wraith_silk",
            tags = { "spectral" },
            mods = { speed = 15 },
            lore = "Woven from the shroud. They remained.",
        },
        {
            id = "ghost_chain",
            tags = { "spectral" },
            mods = { fireRate = -0.05 },
            lore = "A vow broken at the altar. The vow survives.",
        },
        {
            id = "spectral_glass",
            tags = { "spectral" },
            mods = { dashCd = -0.2 },
            lore = "Confessor's lens. The past is about to happen.",
        },
        {
            id = "pale_relic",
            tags = { "spectral" },
            mods = { dmg = 1 },
            lore = "A saint with no body. Faith without remains.",
        },
        {
            id = "iron_plate",
            tags = { "armor" },
            mods = { maxhp = 15 },
            lore = "Plate of a warden who guarded from the inside.",
        },
        {
            id = "ward_stone",
            tags = { "armor" },
            mods = { maxhp = 10 },
            lore = "Stone of the ward-circle. It keeps things in.",
        },
        {
            id = "bone_idol",
            tags = { "armor", "spectral" },
            mods = { fireRate = -0.05 },
            lore = "Idol of bone and prayer. It prays for you.",
        },
        {
            id = "hollow_crown",
            tags = { "armor" },
            mods = { maxhp = 20, speed = -10 },
            lore = "The nameless king's crown outlived his name.",
        },
        -- phase 5a : élargissement du pool (30 objets au total)
        {
            id = "ash_tooth",
            tags = { "fire" },
            mods = { dmg = 1 },
            lore = "A tooth lost to the ash. The ash remembers.",
        },
        {
            id = "blaze_totem",
            tags = { "fire" },
            mods = { fireRate = -0.04 },
            lore = "Carved from a pillar that burned nine days.",
        },
        {
            id = "ember_loop",
            tags = { "fire" },
            mods = { speed = 10 },
            lore = "Smoldering wire. It tightens around runners.",
        },
        {
            id = "pyre_crown",
            tags = { "fire", "armor" },
            mods = { maxhp = 10, dmg = 1 },
            lore = "Crown of the pyre-keepers. They fed on it.",
        },
        {
            id = "cinder_ash",
            tags = { "fire", "spectral" },
            mods = { dashCd = -0.1 },
            lore = "Ash that refuses to settle. It follows you.",
        },
        {
            id = "mist_veil",
            tags = { "spectral" },
            mods = { speed = 12 },
            lore = "Mourning women's veil. He was not dead yet.",
        },
        {
            id = "shade_fang",
            tags = { "spectral" },
            mods = { dmg = 1 },
            lore = "The crypt hound's fang. It bit its feeder.",
        },
        {
            id = "void_thread",
            tags = { "spectral" },
            mods = { dashCd = -0.15 },
            lore = "Void thread. It stitches runners to the ground.",
        },
        {
            id = "wisp_lantern",
            tags = { "spectral" },
            mods = { fireRate = -0.05 },
            lore = "A wisp's lantern. Kindly is not safely.",
        },
        {
            id = "bulwark_plate",
            tags = { "armor" },
            mods = { maxhp = 18, speed = -8 },
            lore = "The bulwark fell. The plate did not ask.",
        },
        {
            id = "iron_root",
            tags = { "armor" },
            mods = { maxhp = 12 },
            lore = "Root grown through an iron helm. Iron rusts.",
        },
        {
            id = "stony_idol",
            tags = { "armor" },
            mods = { dmg = 1, maxhp = 5 },
            lore = "Stone idol that remembers being a man.",
        },
        {
            id = "ossuary_seal",
            tags = { "armor", "spectral" },
            mods = { fireRate = -0.04 },
            lore = "Seal of the ossuary. What is sealed stays.",
        },
        {
            id = "moss_plate",
            tags = { "armor", "spectral" },
            mods = { maxhp = 10 },
            lore = "Grave-moss plate. The moss grows on the loved.",
        },
        {
            id = "ember_glass",
            tags = { "fire", "spectral" },
            mods = { dmg = 1, dashCd = -0.1 },
            lore = "Confessional glass. It shows the penitent.",
        },
        {
            id = "knight_relic",
            tags = { "armor", "fire" },
            mods = { maxhp = 12, fireRate = -0.03 },
            lore = "A knight died holding a door. The door held.",
        },
        {
            id = "hollow_chalice",
            tags = { "fire", "spectral" },
            mods = { novaCd = -0.8 },
            lore = "Chalice of the last communion. Empty.",
        },
        {
            id = "grave_ember",
            tags = { "fire", "armor" },
            mods = { maxhp = 8, speed = 8 },
            lore = "Ember from an unmarked grave. Marked later.",
        },
        {
            id = "dash_core",
            tags = {},
            mods = {},
            bossDrop = true, -- drop garanti du 1er boss (étage 1) ; exclu du pool aléatoire
            lore = "A hinge the crypt never oiled. It remembers.",
        },
        {
            id = "nova_core",
            tags = {},
            mods = {},
            bossDrop = true, -- drop garanti du 2e boss (étage 2) ; exclu du pool aléatoire
            lore = "A star the crypt swallowed. It beats still.",
        },
    },
    synergies = {
        { id = "pyromancy", need = { fire = 2 }, desc = "Burn deals double damage" },
        { id = "symbiosis", need = { spectral = 1, fire = 1 }, desc = "Dash ignites enemies" },
        { id = "ward", need = { armor = 2 }, desc = "Contact damage -30%" },
        -- phase 5a : trois synergies de plus
        { id = "ember_storm", need = { fire = 3 }, desc = "Nova applies burn" },
        { id = "wraith_step", need = { spectral = 3 }, desc = "Dash cooldown -20%" },
        { id = "spiked_ward", need = { armor = 3 }, desc = "Contact damage reflects" },
        -- synergy hybride (deux tags) et finale (trois tags)
        { id = "kiln", need = { fire = 2, armor = 1 }, desc = "Kills spread burn" },
        { id = "crypt_remembers", need = { fire = 3, armor = 3, spectral = 3 }, desc = "+3 damage and +20 max HP" },
    },
}
