-- data/items.lua : objets passifs et synergies (données pures, GDD 16.9).
-- Les tags alimentent les synergies ; les mods s'appliquent aux stats du joueur.
-- lore : fragment narratif cryptique (STORY.md), affiché au ramassage de l'objet.
return {
    items = {
        {
            id = "ember_fang",
            tags = { "fire" },
            mods = { dmg = 1 },
            lore = "Burnt tooth of the first penitent. It still remembers the fire.",
        },
        {
            id = "cinder_brand",
            tags = { "fire" },
            mods = { dmg = 2 },
            lore = "Branded at the altar to mark whom the fire would spare. It spared no one.",
        },
        {
            id = "pyre_heart",
            tags = { "fire", "armor" },
            mods = { maxhp = 10 },
            lore = "A heart kept burning after the body failed. It refuses to be outlived.",
        },
        {
            id = "flaming_skull",
            tags = { "fire" },
            mods = { dmg = 1, maxhp = 5 },
            lore = "The skull of the choir leader. His last hymn is still catching.",
        },
        {
            id = "wraith_silk",
            tags = { "spectral" },
            mods = { speed = 15 },
            lore = "Woven from the shroud of the faithful. They did not die. They remained.",
        },
        {
            id = "ghost_chain",
            tags = { "spectral" },
            mods = { fireRate = -0.05 },
            lore = "Chain of a vow broken at the altar. The vow survives the break.",
        },
        {
            id = "spectral_glass",
            tags = { "spectral" },
            mods = { dashCd = -0.2 },
            lore = "Lens of the confessor. Through it, the past is always about to happen.",
        },
        {
            id = "pale_relic",
            tags = { "spectral" },
            mods = { dmg = 1 },
            lore = "Relic of a saint with no body. Faith without remains is still faith.",
        },
        {
            id = "iron_plate",
            tags = { "armor" },
            mods = { maxhp = 15 },
            lore = "Plate of a warden who guarded a door from the inside.",
        },
        {
            id = "ward_stone",
            tags = { "armor" },
            mods = { maxhp = 10 },
            lore = "Stone of the ward-circle. Wards keep things in as much as out.",
        },
        {
            id = "bone_idol",
            tags = { "armor", "spectral" },
            mods = { fireRate = -0.05 },
            lore = "Idol of bone and prayer. It prays for you, which is worse than praying against you.",
        },
        {
            id = "hollow_crown",
            tags = { "armor" },
            mods = { maxhp = 20, speed = -10 },
            lore = "Crown of the nameless king. The kingdom outlived the name, not the king.",
        },
        -- phase 5a : élargissement du pool (30 objets au total)
        {
            id = "ash_tooth",
            tags = { "fire" },
            mods = { dmg = 1 },
            lore = "A tooth lost to the ash. The ash remembers its name.",
        },
        {
            id = "blaze_totem",
            tags = { "fire" },
            mods = { fireRate = -0.04 },
            lore = "Carved from a pillar that burned nine days. The ninth day never ended.",
        },
        {
            id = "ember_loop",
            tags = { "fire" },
            mods = { speed = 10 },
            lore = "Ring of smoldering wire. It tightens around the wrist of the one who runs.",
        },
        {
            id = "pyre_crown",
            tags = { "fire", "armor" },
            mods = { maxhp = 10, dmg = 1 },
            lore = "Crown of the pyre-keepers. They fed the fire, then fed on it.",
        },
        {
            id = "cinder_ash",
            tags = { "fire", "spectral" },
            mods = { dashCd = -0.1 },
            lore = "Ash that refuses to settle. It follows the restless.",
        },
        {
            id = "mist_veil",
            tags = { "spectral" },
            mods = { speed = 12 },
            lore = "Veil of the mourning women. They mourned a man who was not dead yet.",
        },
        {
            id = "shade_fang",
            tags = { "spectral" },
            mods = { dmg = 1 },
            lore = "Fang of the hound that guarded the crypt. It bit the hand that fed it.",
        },
        {
            id = "void_thread",
            tags = { "spectral" },
            mods = { dashCd = -0.15 },
            lore = "Thread spun in the void beneath the floor. It stitches the runner to the ground.",
        },
        {
            id = "wisp_lantern",
            tags = { "spectral" },
            mods = { fireRate = -0.05 },
            lore = "Lantern of a wisp that guides kindly. Kindly is not the same as safely.",
        },
        {
            id = "bulwark_plate",
            tags = { "armor" },
            mods = { maxhp = 18, speed = -8 },
            lore = "Plate of the bulwark guard. The bulwark fell. The plate did not ask.",
        },
        {
            id = "iron_root",
            tags = { "armor" },
            mods = { maxhp = 12 },
            lore = "Root grown through an iron helm. Iron rusts. Roots do not ask permission.",
        },
        {
            id = "stony_idol",
            tags = { "armor" },
            mods = { dmg = 1, maxhp = 5 },
            lore = "Idol of stone that remembers being a man. It prefers not to say which.",
        },
        {
            id = "ossuary_seal",
            tags = { "armor", "spectral" },
            mods = { fireRate = -0.04 },
            lore = "Seal of the ossuary door. What is sealed below stays sealed below.",
        },
        {
            id = "moss_plate",
            tags = { "armor", "spectral" },
            mods = { maxhp = 10 },
            lore = "Plate covered in grave-moss. The moss grows only on what was loved.",
        },
        {
            id = "ember_glass",
            tags = { "fire", "spectral" },
            mods = { dmg = 1, dashCd = -0.1 },
            lore = "Glass forged in the confessional fire. It shows the penitent, not the priest.",
        },
        {
            id = "knight_relic",
            tags = { "armor", "fire" },
            mods = { maxhp = 12, fireRate = -0.03 },
            lore = "Reliquary of a knight who died holding a door. The door held.",
        },
        {
            id = "hollow_chalice",
            tags = { "fire", "spectral" },
            mods = { novaCd = -0.8 },
            lore = "Chalice of the last communion. Empty, as everything there was made empty.",
        },
        {
            id = "grave_ember",
            tags = { "fire", "armor" },
            mods = { maxhp = 8, speed = 8 },
            lore = "Ember taken from an unmarked grave. The grave was marked later.",
        },
        {
            id = "dash_core",
            tags = {},
            mods = {},
            bossDrop = true, -- drop garanti du 1er boss (étage 1) ; exclu du pool aléatoire
            lore = "A hinge the crypt never oiled. It still knows every door it ever opened.",
        },
        {
            id = "nova_core",
            tags = {},
            mods = {},
            bossDrop = true, -- drop garanti du 2e boss (étage 2) ; exclu du pool aléatoire
            lore = "A star the crypt swallowed. It beats still, and remembers how to unmake.",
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
