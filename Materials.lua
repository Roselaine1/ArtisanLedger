-- Where to get crafting materials: how (skinning, mining, vendor...) and the best places to farm them.
-- Farming spots are the established Classic ones (Forever kept the world's zones and mob levels),
-- plus the materials Forever added. Your own loot is recorded too, so the list learns where YOU find things.
local _, ns = ...
local Mat = ns.Module("Materials")

-- How you get it. Short label for the list, and the category it's grouped under.
Mat.HOW = {
    SKIN = { label = "Skinning", group = "Leather and hides" },
    SCALE = { label = "Skinning", group = "Leather and hides" },
    MINE = { label = "Mining", group = "Ore, stone and gems" },
    GEM = { label = "Mining", group = "Ore, stone and gems" },
    BAR = { label = "Smelting", group = "Metal bars" },
    HERB = { label = "Herbalism", group = "Herbs" },
    CLOTH = { label = "Cloth drop", group = "Cloth" },
    CRAFT = { label = "Crafted", group = "Crafted materials" },
    DE = { label = "Disenchant", group = "Enchanting" },
    ELEM = { label = "Mob drop", group = "Elemental" },
    DROP = { label = "Mob drop", group = "Other drops" },
    FISH = { label = "Fishing", group = "Fish and meat" },
    MEAT = { label = "Mob drop", group = "Fish and meat" },
    VENDOR = { label = "Vendor", group = "Vendor supplies" },
}
Mat.GROUP_ORDER = { "Leather and hides", "Cloth", "Herbs", "Ore, stone and gems", "Metal bars", "Elemental",
    "Enchanting", "Fish and meat", "Other drops", "Crafted materials", "Vendor supplies", "Unknown" }

-- name = { how, best places, details }
local T = "Trade supply vendors in every city and most towns"
local D = {
    -- Leather and hides ------------------------------------------------------------
    ["Ruined Leather Scraps"] = { "SKIN", "Elwynn Forest, Durotar, Dun Morogh, Mulgore", "Skinning level 1-10 beasts" },
    ["Light Leather"] = { "SKIN", "Westfall, The Barrens, Loch Modan, Darkshore", "Skinning level 10-20 beasts" },
    ["Light Hide"] = { "SKIN", "Westfall, The Barrens, Loch Modan, Darkshore", "Skinning level 10-20 beasts (less common than leather)" },
    ["Medium Leather"] = { "SKIN", "Wetlands, Hillsbrad Foothills, Stonetalon Mountains, The Barrens (south)", "Skinning level 20-30 beasts" },
    ["Medium Hide"] = { "SKIN", "Wetlands, Hillsbrad Foothills, Stonetalon Mountains", "Skinning level 20-30 beasts" },
    ["Heavy Leather"] = { "SKIN", "Arathi Highlands, Stranglethorn Vale (north), Desolace, Dustwallow Marsh", "Skinning level 30-40 beasts" },
    ["Heavy Hide"] = { "SKIN", "Arathi Highlands, Stranglethorn Vale, Desolace, Thousand Needles", "Skinning level 30-40 beasts" },
    ["Thick Leather"] = { "SKIN", "Feralas, Tanaris, The Hinterlands, Badlands", "Skinning level 40-50 beasts" },
    ["Thick Hide"] = { "SKIN", "Feralas, Tanaris, The Hinterlands", "Skinning level 40-50 beasts" },
    ["Rugged Leather"] = { "SKIN", "Un'Goro Crater, Winterspring, Burning Steppes, Eastern Plaguelands", "Skinning level 50-60 beasts" },
    ["Rugged Hide"] = { "SKIN", "Un'Goro Crater, Winterspring, Burning Steppes", "Skinning level 50-60 beasts" },
    ["Thin Kodo Leather"] = { "SKIN", "The Barrens, Mulgore", "Skinning kodos (also from Mulgore quests)" },
    ["Devilsaur Leather"] = { "SKIN", "Un'Goro Crater", "Skinning devilsaurs (elite, wander the crater)" },
    ["Warbear Leather"] = { "SKIN", "Felwood, Winterspring", "Skinning bears level 50-60" },
    ["Chimera Leather"] = { "SKIN", "Feralas, Winterspring", "Skinning chimaeras" },
    ["Frostsaber Leather"] = { "SKIN", "Winterspring", "Skinning frostsabers" },
    ["Core Leather"] = { "SKIN", "Molten Core", "Skinning core hounds (raid)" },
    ["Black Whelp Scale"] = { "SCALE", "Wetlands, Redridge Mountains", "Drops from black whelps" },
    ["Green Whelp Scale"] = { "SCALE", "Swamp of Sorrows, Wetlands", "Drops from green whelps and dragonkin" },
    ["Slimy Murloc Scale"] = { "SCALE", "Westfall coast, Darkshore, Loch Modan", "Drops from low-level murlocs" },
    ["Thick Murloc Scale"] = { "SCALE", "Stranglethorn Vale coast, Swamp of Sorrows, Dustwallow Marsh", "Drops from level 30-40 murlocs" },
    ["Scorpid Scale"] = { "SCALE", "Tanaris, Silithus, Burning Steppes, Badlands", "Skinning scorpids" },
    ["Turtle Scale"] = { "SCALE", "Tanaris coast, Feralas coast, The Hinterlands", "Skinning sea turtles" },
    ["Black Dragonscale"] = { "SCALE", "Burning Steppes, Blackrock Spire", "Black dragonkin" },
    ["Green Dragonscale"] = { "SCALE", "Swamp of Sorrows, Feralas (Dream Bough), Ashenvale", "Green dragonkin" },
    ["Blue Dragonscale"] = { "SCALE", "Azshara", "Blue dragonkin (Lake Mennar)" },
    ["Red Dragonscale"] = { "SCALE", "Blackrock Spire, Burning Steppes", "Red dragonkin" },
    -- Cloth --------------------------------------------------------------------------------
    ["Linen Cloth"] = { "CLOTH", "Westfall (Defias), Durotar, Elwynn Forest, Tirisfal Glades", "Humanoids level 5-15" },
    ["Wool Cloth"] = { "CLOTH", "Redridge Mountains, Duskwood, Hillsbrad Foothills, The Barrens, Silverpine Forest", "Humanoids level 15-25" },
    ["Silk Cloth"] = { "CLOTH", "Stranglethorn Vale, Arathi Highlands, Desolace, Hillsbrad (Syndicate)", "Humanoids level 25-40" },
    ["Mageweave Cloth"] = { "CLOTH", "Tanaris (Wastewander), Feralas, The Hinterlands, Searing Gorge", "Humanoids level 40-50" },
    ["Runecloth"] = { "CLOTH", "Winterspring, Eastern Plaguelands, Western Plaguelands, Burning Steppes, Felwood", "Humanoids level 50-60" },
    ["Felcloth"] = { "CLOTH", "Felwood (Jadefire satyrs), Scholomance, Dire Maul East", "Satyrs and demons" },
    -- Herbs ----------------------------------------------------------------------------------
    ["Peacebloom"] = { "HERB", "Every starting zone, Westfall, The Barrens", "Herbalism 1" },
    ["Silverleaf"] = { "HERB", "Every starting zone, Westfall, Darkshore", "Herbalism 1" },
    ["Earthroot"] = { "HERB", "Starting zones, Loch Modan, The Barrens", "Herbalism 15, near rocks and hills" },
    ["Mageroyal"] = { "HERB", "Westfall, The Barrens, Darkshore, Silverpine Forest", "Herbalism 50" },
    ["Briarthorn"] = { "HERB", "The Barrens, Silverpine Forest, Darkshore, Redridge Mountains", "Herbalism 70" },
    ["Stranglekelp"] = { "HERB", "Underwater along coasts: Westfall, Darkshore, Wetlands", "Herbalism 85" },
    ["Bruiseweed"] = { "HERB", "Stonetalon Mountains, The Barrens, Hillsbrad Foothills, Wetlands", "Herbalism 100" },
    ["Wild Steelbloom"] = { "HERB", "Arathi Highlands, Stonetalon Mountains, Thousand Needles, Badlands", "Herbalism 115, on hills" },
    ["Grave Moss"] = { "HERB", "Duskwood graveyards, Desolace (Kodo Graveyard), The Barrens (Raptor Grounds)", "Herbalism 120" },
    ["Kingsblood"] = { "HERB", "Hillsbrad Foothills, Arathi Highlands, Ashenvale, Swamp of Sorrows", "Herbalism 125" },
    ["Liferoot"] = { "HERB", "Along rivers: Wetlands, Stranglethorn Vale, Arathi Highlands, Dustwallow Marsh", "Herbalism 150" },
    ["Fadeleaf"] = { "HERB", "Stranglethorn Vale, Swamp of Sorrows, Arathi Highlands, Dustwallow Marsh", "Herbalism 160" },
    ["Goldthorn"] = { "HERB", "Stranglethorn Vale, Arathi Highlands, The Hinterlands, Feralas", "Herbalism 170" },
    ["Khadgar's Whisker"] = { "HERB", "Arathi Highlands, Stranglethorn Vale, The Hinterlands, Dustwallow Marsh", "Herbalism 185" },
    ["Wintersbite"] = { "HERB", "Alterac Mountains", "Herbalism 195" },
    ["Firebloom"] = { "HERB", "Searing Gorge, Badlands, Tanaris, Blasted Lands", "Herbalism 205" },
    ["Purple Lotus"] = { "HERB", "Tanaris, Feralas, The Hinterlands, Azshara", "Herbalism 210" },
    ["Arthas' Tears"] = { "HERB", "Western Plaguelands, Eastern Plaguelands, Felwood", "Herbalism 220" },
    ["Sungrass"] = { "HERB", "Feralas, The Hinterlands, Un'Goro Crater, Azshara", "Herbalism 230" },
    ["Blindweed"] = { "HERB", "Swamp of Sorrows, Un'Goro Crater", "Herbalism 235" },
    ["Ghost Mushroom"] = { "HERB", "The Hinterlands (Skulk Rock), Maraudon, Un'Goro caves", "Herbalism 245, in caves" },
    ["Gromsblood"] = { "HERB", "Desolace, Felwood, Blasted Lands, Ashenvale (Demon Fall Canyon)", "Herbalism 250" },
    ["Golden Sansam"] = { "HERB", "Un'Goro Crater, Felwood, Burning Steppes, Azshara", "Herbalism 260" },
    ["Dreamfoil"] = { "HERB", "Un'Goro Crater, Felwood, Azshara, Silithus", "Herbalism 270" },
    ["Mountain Silversage"] = { "HERB", "Winterspring, Un'Goro Crater, Burning Steppes", "Herbalism 280" },
    ["Plaguebloom"] = { "HERB", "Eastern Plaguelands, Western Plaguelands, Felwood", "Herbalism 285" },
    ["Icecap"] = { "HERB", "Winterspring", "Herbalism 290" },
    ["Black Lotus"] = { "HERB", "Winterspring, Burning Steppes, Silithus, Eastern Plaguelands", "Herbalism 300, very rare" },
    ["Frilled Lichen"] = { "HERB", "Starting zones and the zones around them", "Forever: extra from Earthroot, Mageroyal, Briarthorn and Bruiseweed" },
    -- Ore, stone and gems ------------------------------------------------------------------------
    ["Copper Ore"] = { "MINE", "Elwynn Forest, Dun Morogh, Durotar, Mulgore, Westfall, The Barrens", "Copper veins, Mining 1" },
    ["Tin Ore"] = { "MINE", "Redridge Mountains, Wetlands, Hillsbrad Foothills, Stonetalon Mountains, Ashenvale", "Tin veins, Mining 65" },
    ["Silver Ore"] = { "MINE", "Same zones as tin (rare vein)", "Silver veins, Mining 75" },
    ["Iron Ore"] = { "MINE", "Arathi Highlands, Desolace, Thousand Needles, Stranglethorn Vale, Badlands", "Iron deposits, Mining 125" },
    ["Gold Ore"] = { "MINE", "Same zones as iron and mithril (rare vein)", "Gold veins, Mining 155" },
    ["Mithril Ore"] = { "MINE", "Badlands, Searing Gorge, Tanaris, The Hinterlands, Felwood", "Mithril deposits, Mining 175" },
    ["Truesilver Ore"] = { "MINE", "Same zones as mithril (rare vein)", "Truesilver deposits, Mining 230" },
    ["Thorium Ore"] = { "MINE", "Winterspring, Un'Goro Crater, Burning Steppes, Eastern Plaguelands, Silithus", "Thorium veins, Mining 245 (rich veins 275)" },
    ["Dark Iron Ore"] = { "MINE", "Blackrock Depths, Searing Gorge (Slag Pit), Molten Core", "Dark Iron deposits, Mining 230" },
    ["Heavy Thorium Ore"] = { "MINE", "Mount Hyjal (the Scourge area)", "Forever: Heavy Thorium Veins, Mining 300" },
    ["Pyrite"] = { "MINE", "Copper, tin and iron zones", "Forever: scarce extra from copper, tin and iron veins" },
    ["Bauxite"] = { "MINE", "Mithril zones", "Forever: scarce extra from mithril veins" },
    ["Pitchblende"] = { "MINE", "Thorium zones", "Forever: scarce extra from thorium veins" },
    ["Rough Stone"] = { "MINE", "Copper zones", "From copper veins" },
    ["Coarse Stone"] = { "MINE", "Tin zones", "From tin veins" },
    ["Heavy Stone"] = { "MINE", "Iron zones", "From iron deposits" },
    ["Solid Stone"] = { "MINE", "Mithril zones", "From mithril deposits" },
    ["Dense Stone"] = { "MINE", "Thorium zones", "From thorium veins" },
    ["Coal"] = { "VENDOR", "Blacksmithing and mining suppliers; also from Dark Iron deposits", "Sold by vendors" },
    ["Malachite"] = { "GEM", "Copper zones", "From copper veins" },
    ["Tigerseye"] = { "GEM", "Copper zones", "From copper veins" },
    ["Shadowgem"] = { "GEM", "Copper and tin zones", "From copper and tin veins" },
    ["Moss Agate"] = { "GEM", "Tin zones", "From tin veins" },
    ["Lesser Moonstone"] = { "GEM", "Tin and iron zones", "From tin and iron veins" },
    ["Jade"] = { "GEM", "Iron and silver zones", "From iron and silver veins" },
    ["Citrine"] = { "GEM", "Iron and mithril zones", "From iron and mithril deposits" },
    ["Aquamarine"] = { "GEM", "Mithril zones", "From mithril and gold deposits" },
    ["Star Ruby"] = { "GEM", "Mithril and truesilver zones", "From mithril and truesilver deposits" },
    ["Blue Sapphire"] = { "GEM", "Thorium zones", "From thorium veins" },
    ["Large Opal"] = { "GEM", "Thorium zones", "From thorium veins" },
    ["Huge Emerald"] = { "GEM", "Thorium zones", "From thorium veins" },
    ["Azerothian Diamond"] = { "GEM", "Thorium zones", "From thorium veins" },
    ["Arcane Crystal"] = { "GEM", "Thorium zones (rich veins)", "Rare from thorium veins" },
    ["Black Diamond"] = { "DROP", "Blackrock Depths", "Drops from Dark Iron dwarves" },
    -- Metal bars (smelted) --------------------------------------------------------------
    ["Copper Bar"] = { "BAR", "Smelt Copper Ore", "Mining" },
    ["Tin Bar"] = { "BAR", "Smelt Tin Ore", "Mining" },
    ["Bronze Bar"] = { "BAR", "Smelt Copper Bar + Tin Bar", "Mining" },
    ["Silver Bar"] = { "BAR", "Smelt Silver Ore", "Mining" },
    ["Iron Bar"] = { "BAR", "Smelt Iron Ore", "Mining" },
    ["Steel Bar"] = { "BAR", "Smelt Iron Bar + Coal", "Mining" },
    ["Gold Bar"] = { "BAR", "Smelt Gold Ore", "Mining" },
    ["Mithril Bar"] = { "BAR", "Smelt Mithril Ore", "Mining" },
    ["Truesilver Bar"] = { "BAR", "Smelt Truesilver Ore", "Mining" },
    ["Thorium Bar"] = { "BAR", "Smelt Thorium Ore", "Mining" },
    ["Dark Iron Bar"] = { "BAR", "Smelt 8 Dark Iron Ore at the Black Forge (Blackrock Depths)", "Mining" },
    ["Azerothium Bar"] = { "BAR", "Smelt 2 Pitchblende + Coal", "Forever, Mining 275" },
    ["Heavy Thorium Bar"] = { "BAR", "Smelt Heavy Thorium Ore", "Forever, Mining 300" },
    ["Arcanite Bar"] = { "CRAFT", "Alchemy: Transmute Arcanite (Thorium Bar + Arcane Crystal)", "Alchemist cooldown" },
    -- Elemental ---------------------------------------------------------------------------------
    ["Elemental Earth"] = { "ELEM", "Arathi Highlands, Badlands, Stonetalon Mountains", "Earth elementals" },
    ["Elemental Fire"] = { "ELEM", "Searing Gorge, Burning Steppes, Badlands", "Fire elementals" },
    ["Elemental Water"] = { "ELEM", "Dustwallow Marsh, Swamp of Sorrows, Arathi Highlands", "Water elementals (also fishing)" },
    ["Elemental Air"] = { "ELEM", "Arathi Highlands, Desolace, Stonetalon Mountains", "Air elementals" },
    ["Essence of Fire"] = { "ELEM", "Searing Gorge, Burning Steppes, Un'Goro Crater", "Higher fire elementals" },
    ["Essence of Earth"] = { "ELEM", "Silithus, Burning Steppes, Azshara", "Higher earth elementals" },
    ["Essence of Water"] = { "ELEM", "Eastern Plaguelands, Azshara, Felwood", "Water elementals (also fishing)" },
    ["Essence of Air"] = { "ELEM", "Silithus, Un'Goro Crater, Winterspring", "Air elementals" },
    ["Essence of Undeath"] = { "ELEM", "Western and Eastern Plaguelands, Stratholme", "Undead" },
    ["Living Essence"] = { "ELEM", "Un'Goro Crater, Felwood, Eastern Plaguelands", "Plant elementals and treants" },
    ["Heart of Fire"] = { "ELEM", "Searing Gorge, Burning Steppes", "Fire elementals" },
    ["Core of Earth"] = { "ELEM", "Badlands, Arathi Highlands", "Earth elementals" },
    ["Breath of Wind"] = { "ELEM", "Arathi Highlands, Desolace", "Air elementals" },
    ["Globe of Water"] = { "ELEM", "Swamp of Sorrows, Dustwallow Marsh", "Water elementals" },
    ["Ichor of Undeath"] = { "ELEM", "Western Plaguelands, Duskwood", "Undead" },
    ["Fiery Core"] = { "ELEM", "Molten Core", "Raid" },
    ["Lava Core"] = { "ELEM", "Molten Core", "Raid" },
    -- Enchanting ------------------------------------------------------------------------------
    ["Strange Dust"] = { "DE", "Disenchant green items, required level 1-20", "Or buy" },
    ["Soul Dust"] = { "DE", "Disenchant green items, required level 21-30", "Or buy" },
    ["Vision Dust"] = { "DE", "Disenchant green items, required level 31-40", "Or buy" },
    ["Dream Dust"] = { "DE", "Disenchant green items, required level 41-50", "Or buy" },
    ["Illusion Dust"] = { "DE", "Disenchant green items, required level 51-60", "Or buy" },
    ["Lesser Magic Essence"] = { "DE", "Disenchant green items, required level 1-10", "Or buy" },
    ["Greater Magic Essence"] = { "DE", "Disenchant green items, required level 11-15", "3 lesser = 1 greater" },
    ["Lesser Astral Essence"] = { "DE", "Disenchant green items, required level 16-20", "Or buy" },
    ["Greater Astral Essence"] = { "DE", "Disenchant green items, required level 21-25", "3 lesser = 1 greater" },
    ["Lesser Mystic Essence"] = { "DE", "Disenchant green items, required level 26-30", "Or buy" },
    ["Greater Mystic Essence"] = { "DE", "Disenchant green items, required level 31-35", "3 lesser = 1 greater" },
    ["Lesser Nether Essence"] = { "DE", "Disenchant green items, required level 36-40", "Or buy" },
    ["Greater Nether Essence"] = { "DE", "Disenchant green items, required level 41-45", "3 lesser = 1 greater" },
    ["Lesser Eternal Essence"] = { "DE", "Disenchant green items, required level 46-50", "Or buy" },
    ["Greater Eternal Essence"] = { "DE", "Disenchant green items, required level 51-60", "3 lesser = 1 greater" },
    ["Small Glimmering Shard"] = { "DE", "Disenchant blue items, required level 1-20", "Or buy" },
    ["Large Glimmering Shard"] = { "DE", "Disenchant blue items, required level 21-25", "Or buy" },
    ["Small Glowing Shard"] = { "DE", "Disenchant blue items, required level 26-30", "Or buy" },
    ["Large Glowing Shard"] = { "DE", "Disenchant blue items, required level 31-35", "Or buy" },
    ["Small Radiant Shard"] = { "DE", "Disenchant blue items, required level 36-40", "Or buy" },
    ["Large Radiant Shard"] = { "DE", "Disenchant blue items, required level 41-45", "Or buy" },
    ["Small Brilliant Shard"] = { "DE", "Disenchant blue items, required level 46-50", "Or buy" },
    ["Large Brilliant Shard"] = { "DE", "Disenchant blue items, required level 51-60", "Or buy" },
    ["Nexus Crystal"] = { "DE", "Disenchant epic items above level 50", "Or buy" },
    -- Other drops ---------------------------------------------------------------------------------
    ["Righteous Orb"] = { "DROP", "Stratholme", "Drops from mobs inside" },
    ["Blood of Heroes"] = { "DROP", "Eastern and Western Plaguelands", "Found on the ground near Plaguelands graveyards" },
    ["Golden Pearl"] = { "DROP", "Azshara, Feralas coast", "Big-mouth clams from level 45+ underwater mobs" },
    ["Black Pearl"] = { "DROP", "Tanaris, Feralas coasts", "Big-mouth clams" },
    ["Iridescent Pearl"] = { "DROP", "Stranglethorn Vale, Desolace coasts", "Thick-shelled clams" },
    ["Small Lustrous Pearl"] = { "DROP", "Westfall, Wetlands, Darkshore coasts", "Small barnacled clams" },
    ["Spider's Silk"] = { "DROP", "Duskwood, Wetlands, Stonetalon Mountains", "Spiders level 20-30" },
    ["Thick Spider's Silk"] = { "DROP", "Stranglethorn Vale, Arathi Highlands, Desolace", "Spiders level 35-45" },
    ["Shadow Silk"] = { "DROP", "Felwood, Searing Gorge, Burning Steppes", "Spiders level 45-55" },
    ["Ironweb Spider Silk"] = { "DROP", "Eastern Plaguelands, Winterspring", "Spiders level 55-60" },
    ["Ghost Dye"] = { "CRAFT", "Alchemy", "Purple Lotus + Ghost Mushroom" },
    ["Cerulean Dye"] = { "CRAFT", "Alchemy (2 Frilled Lichen + Empty Vial), or the auction house", "Forever: no vendor sells it" },
    ["Magenta Dye"] = { "CRAFT", "Alchemy, or the auction house", "Forever: crafted by alchemists only" },
    ["Viridian Dye"] = { "CRAFT", "Alchemy, or the auction house", "Forever: crafted by alchemists only" },
    ["Mooncloth"] = { "CRAFT", "Tailoring: Mooncloth, at a moonwell (cooldown)", "Pattern from Qia, Everlook" },
    ["Enchanted Leather"] = { "CRAFT", "Enchanting: Rugged Leather + Large Brilliant Shard", "" },
    ["Enchanted Thorium Bar"] = { "CRAFT", "Enchanting: Thorium Bar + Dream Dust", "" },
    -- Fish and meat --------------------------------------------------------------------------------
    ["Raw Brilliant Smallfish"] = { "FISH", "Starting-zone rivers and lakes", "Fishing" },
    ["Raw Longjaw Mud Snapper"] = { "FISH", "Inland water: Westfall, The Barrens, Loch Modan", "Fishing" },
    ["Raw Bristle Whisker Catfish"] = { "FISH", "Inland water: Wetlands, Ashenvale, Hillsbrad", "Fishing" },
    ["Raw Mithril Head Trout"] = { "FISH", "Inland water: Stranglethorn, Arathi, Desolace", "Fishing" },
    ["Raw Spotted Yellowtail"] = { "FISH", "Coastal water: Tanaris, Feralas, Stranglethorn", "Fishing" },
    ["Raw Whitescale Salmon"] = { "FISH", "Inland water: Winterspring, Felwood, Western Plaguelands", "Fishing" },
    ["Raw Sunscale Salmon"] = { "FISH", "Inland water: Winterspring, Western Plaguelands", "Fishing" },
    ["Raw Glossy Mightfish"] = { "FISH", "Coastal water: Stranglethorn, Feralas, Tanaris", "Fishing (daytime)" },
    ["Raw Summer Bass"] = { "FISH", "Coastal water: Feralas, Azshara, Tanaris", "Fishing (in summer)" },
    ["Raw Nightfin Snapper"] = { "FISH", "Inland water: Feralas, Western Plaguelands, Felwood", "Fishing (at night)" },
    ["Raw Redgill"] = { "FISH", "Inland water: The Hinterlands, Feralas, Felwood", "Fishing" },
    ["Large Raw Mightfish"] = { "FISH", "Coastal water: Tanaris, Feralas, Azshara", "Fishing" },
    ["Darkclaw Lobster"] = { "FISH", "Coastal water: Azshara, Feralas, The Hinterlands", "Fishing" },
    ["Plated Armorfish"] = { "FISH", "Coastal water: Azshara, Feralas, The Hinterlands", "Fishing" },
    ["Clam Meat"] = { "MEAT", "Coasts everywhere", "From clams" },
    ["Tender Wolf Meat"] = { "MEAT", "Ashenvale, Hillsbrad, Alterac Mountains", "Wolves level 25-40" },
    ["Heavy Kodo Meat"] = { "MEAT", "Desolace, Thousand Needles", "Kodos" },
    ["Red Wolf Meat"] = { "MEAT", "Wetlands, Silverpine, Hillsbrad", "Wolves level 20-30" },
    ["Buzzard Wing"] = { "MEAT", "Badlands", "Buzzards" },
    ["Turtle Meat"] = { "MEAT", "Wetlands, Stranglethorn, Dustwallow", "Turtles" },
    ["Lean Wolf Flank"] = { "MEAT", "Hillsbrad, Wetlands, Ashenvale", "Wolves" },
    -- Vendor supplies ------------------------------------------------------------------------------
    ["Coarse Thread"] = { "VENDOR", T, "Also sold by tailoring suppliers" },
    ["Fine Thread"] = { "VENDOR", T, "Also sold by tailoring suppliers" },
    ["Silken Thread"] = { "VENDOR", T, "Also sold by tailoring suppliers" },
    ["Heavy Silken Thread"] = { "VENDOR", T, "Also sold by tailoring suppliers" },
    ["Rune Thread"] = { "VENDOR", T, "Also sold by tailoring suppliers" },
    ["Salt"] = { "VENDOR", T, "Also sold by leatherworking suppliers" },
    ["Refined Deeprock Salt"] = { "CRAFT", "Use a Salt Shaker (leatherworking 250) on Deeprock Salt", "Deeprock Salt from mining" },
    ["Gray Dye"] = { "VENDOR", T, "" }, ["Blue Dye"] = { "VENDOR", T, "" }, ["Red Dye"] = { "VENDOR", T, "" },
    ["Green Dye"] = { "VENDOR", T, "" }, ["Yellow Dye"] = { "VENDOR", T, "" }, ["Black Dye"] = { "VENDOR", T, "" },
    ["Orange Dye"] = { "VENDOR", T, "" }, ["Purple Dye"] = { "VENDOR", T, "" }, ["Pink Dye"] = { "VENDOR", T, "" },
    ["Bleach"] = { "VENDOR", T, "" },
    ["Empty Vial"] = { "VENDOR", "Alchemy suppliers and trade supply vendors", "" },
    ["Leaded Vial"] = { "VENDOR", "Alchemy suppliers and trade supply vendors", "" },
    ["Crystal Vial"] = { "VENDOR", "Alchemy suppliers and trade supply vendors", "" },
    ["Imbued Vial"] = { "VENDOR", "Alchemy suppliers and trade supply vendors", "" },
    ["Weak Flux"] = { "VENDOR", "Blacksmithing suppliers", "" },
    ["Strong Flux"] = { "VENDOR", "Blacksmithing suppliers", "" },
    ["Elemental Flux"] = { "VENDOR", "Lokhtos Darkbargainer, Blackrock Depths (Thorium Brotherhood)", "" },
    ["Copper Rod"] = { "VENDOR", "Enchanting suppliers", "" },
    ["Simple Wood"] = { "VENDOR", "Trade supply vendors", "" },
    ["Star Wood"] = { "VENDOR", "Trade supply vendors", "" },
    ["Mild Spices"] = { "VENDOR", "Cooking suppliers", "" }, ["Hot Spices"] = { "VENDOR", "Cooking suppliers", "" },
    ["Soothing Spices"] = { "VENDOR", "Cooking suppliers", "" }, ["Refreshing Spring Water"] = { "VENDOR", "Innkeepers and food vendors", "" },
    ["Ice Cold Milk"] = { "VENDOR", "Innkeepers and food vendors", "" },
    ["Holy Water"] = { "VENDOR", "Trade supply vendors", "" },
    ["Blank Parchment"] = { "VENDOR", "Trade supply vendors", "" },
    -- Added 2026-12-06: Forever's endgame and "scarce" materials (wowhead.com/forever, wow-professions.com,
    -- theforeverguides.com, timesaver.gg), plus common Classic materials that were missing.
    ["Marefoil"] = { "HERB", "Mount Hyjal", "Forever: rare glowing Dreamfoil nodes (they give Dreamfoil too)" },
    ["Demonsage"] = { "HERB", "Mount Hyjal", "Forever: rare glowing Mountain Silversage nodes (they give Mountain Silversage too)" },
    ["Death Lotus"] = { "HERB", "Mount Hyjal", "Forever: a chance from any Hyjal herb with Enchant Gloves - Lotus Claw (Barkskin Burrow, Honored)" },
    ["Rosecap"] = { "HERB", "Arathi Highlands, Stranglethorn Vale, Swamp of Sorrows", "Forever: scarce extra from Kingsblood, Fadeleaf and Goldthorn" },
    ["Stranglevine"] = { "HERB", "Higher-level herb zones", "Forever: scarce extra from herb nodes (exact herbs not confirmed yet)" },
    ["Swiftthistle"] = { "HERB", "Elwynn Forest, Westfall, Silverpine Forest, The Barrens", "Extra from Mageroyal and Briarthorn" },
    ["Wildvine"] = { "HERB", "Stranglethorn Vale, The Hinterlands", "Drops from jungle trolls; extra from Purple Lotus" },
    ["Torbernite"] = { "MINE", "Mount Hyjal", "Forever: extra find from Heavy Thorium Veins" },
    ["Fel Crystal"] = { "MINE", "Mount Hyjal (not Felwood)", "Forever: extra find from Heavy Thorium Veins" },
    ["Incendicite Ore"] = { "MINE", "Wetlands (Thelgen Rock)", "Incendicite deposits, Mining 65" },
    ["Lesser Bloodstone Ore"] = { "MINE", "Arathi Highlands (Witherbark Village)", "Lesser Bloodstone deposits, Mining 75" },
    ["Indurium Ore"] = { "MINE", "Uldaman", "Indurium deposits inside Uldaman, Mining 150" },
    ["Fel Leather"] = { "SKIN", "Mount Hyjal", "Forever: skinning in Mount Hyjal; the leather behind the Artisan's Tier and other new endgame patterns" },
    ["Fel Hide"] = { "SKIN", "Mount Hyjal", "Forever: skinning in Mount Hyjal" },
    ["Pristine Leather"] = { "SKIN", "Westfall, The Barrens, Darkshore, Loch Modan", "Forever: scarce extra from skinning level 11-21 beasts" },
    ["Pristine Hide"] = { "SKIN", "Any skinning zone", "Forever: scarce extra from skinning (exact beasts not confirmed yet)" },
    ["Pristine Scale"] = { "SCALE", "Any skinning zone", "Forever: scarce extra from skinning scaled beasts (not confirmed yet)" },
    ["Deviate Scale"] = { "SCALE", "The Barrens (Wailing Caverns and the oases)", "Drops from deviate creatures" },
    ["Perfect Deviate Scale"] = { "SCALE", "Wailing Caverns", "Rare drop from deviate creatures" },
    ["Red Whelp Scale"] = { "SCALE", "Redridge Mountains, Wetlands", "Drops from red whelps" },
    ["Worn Dragonscale"] = { "SCALE", "Swamp of Sorrows, Dustwallow Marsh, Badlands", "Drops from dragonkin" },
    ["Heavy Scorpid Scale"] = { "SCALE", "Burning Steppes, Silithus", "Skinning high-level scorpids" },
    ["Malleable Essence of Nature"] = { "DE", "Hyjal Summit, Barrow Deeps (raids from December 9)", "Forever: disenchant loot from Hyjal Summit or Barrow Deeps; every Artisan's Tier craft needs 3 or 5" },
    ["Legionite Bar"] = { "CRAFT", "Alchemy transmute", "Forever: Heavy Thorium Bar + Fel Crystal (Alchemy 275)" },
    ["Sulfuric Acid"] = { "CRAFT", "Alchemy", "Forever: a new alchemy reagent other crafters use" },
    ["Cured Light Hide"] = { "CRAFT", "Leatherworking", "Light Hide + Salt" },
    ["Cured Medium Hide"] = { "CRAFT", "Leatherworking", "Medium Hide + Salt" },
    ["Cured Heavy Hide"] = { "CRAFT", "Leatherworking", "Heavy Hide + Salt" },
    ["Cured Thick Hide"] = { "CRAFT", "Leatherworking", "Thick Hide + Salt" },
    ["Cured Rugged Hide"] = { "CRAFT", "Leatherworking", "Rugged Hide + Refined Deeprock Salt" },
    ["Bolt of Linen Cloth"] = { "CRAFT", "Tailoring", "2 Linen Cloth" },
    ["Bolt of Woolen Cloth"] = { "CRAFT", "Tailoring", "3 Wool Cloth" },
    ["Bolt of Silk Cloth"] = { "CRAFT", "Tailoring", "4 Silk Cloth" },
    ["Bolt of Mageweave"] = { "CRAFT", "Tailoring", "5 Mageweave Cloth" },
    ["Bolt of Runecloth"] = { "CRAFT", "Tailoring", "5 Runecloth" },
    ["Black Dye"] = { "VENDOR", T, "Trade supplies and tailoring vendors" },
    ["Red Dye"] = { "VENDOR", T, "Trade supplies and tailoring vendors" },
    ["Blue Dye"] = { "VENDOR", T, "Trade supplies and tailoring vendors" },
    ["Yellow Dye"] = { "VENDOR", T, "Trade supplies and tailoring vendors" },
    ["Purple Dye"] = { "VENDOR", T, "Trade supplies and tailoring vendors" },
    ["Pink Dye"] = { "VENDOR", T, "Limited stock at a few tailoring vendors" },
}

-- Same normalisation the recipe sources use: letters and digits only, lower case
local function norm(s) return (s or ""):lower():gsub("[^%w]", "") end
Mat.Norm = norm
local INDEX = {}
for name, row in pairs(D) do INDEX[norm(name)] = row end
Mat.DATA = D

-- Everything the ledger knows about how to get an item
-- returns { how, label, group, where, detail, yours = { {zone, count}... } }
function Mat:Info(itemID, name)
    name = name or ns.ItemInfo(itemID)
    local row = name and INDEX[norm(name)]
    local info = {}
    if row then
        local how = self.HOW[row[1]]
        info.how, info.label, info.group, info.where, info.detail = row[1], how.label, how.group, row[2], row[3]
    elseif ns.ForeverDB and ns.ForeverDB.mats[itemID] then
        local m = ns.ForeverDB.mats[itemID]
        local how = self.HOW[m[1]] or self.HOW.DROP
        info.how, info.label, info.group, info.where = m[1], how.label, how.group, m[2]
        info.detail = "From ForeverDB"
    elseif ns.Prices:VendorBuy(itemID) or (ns.Prices.VENDOR_REAGENTS and ns.Prices.VENDOR_REAGENTS[itemID]) then
        info.how, info.label, info.group, info.where = "VENDOR", "Vendor", "Vendor supplies", "Sold by vendors (you've seen its price)"
    else
        -- something one of your known recipes makes?
        for _, rec in pairs(ns.db.recipes) do
            if rec.out == itemID then
                info.how, info.label, info.group, info.where = "CRAFT", "Crafted", "Crafted materials", rec.n and ("Crafted: " .. rec.n) or "Crafted"
                break
            end
        end
    end
    if not info.how then info.label, info.group = "Unknown", "Unknown" end
    info.yours = self:YourZones(itemID)
    return info
end

-- Can you gather or loot it yourself? (Not vendor goods, not crafted materials.)
local GATHER = { SKIN = true, SCALE = true, MINE = true, GEM = true, BAR = true, HERB = true, CLOTH = true,
    ELEM = true, DROP = true, FISH = true, MEAT = true, DE = true }
function Mat:IsFarmable(itemID, info)
    info = info or self:Info(itemID)
    return GATHER[info.how] == true and not ns.Prices:IsVendorItem(itemID)
end

------------------------------------------------------------------------
-- Your own loot: which zones you actually find each material in
------------------------------------------------------------------------
function Mat:YourZones(itemID)
    local z = ns.db.lootZones and ns.db.lootZones[itemID]
    if not z then return {} end
    local list = {}
    for zone, n in pairs(z) do list[#list + 1] = { zone, n } end
    table.sort(list, function(a, b) return a[2] > b[2] end)
    return list
end

local reagentSet, reagentStamp
local function isReagent(itemID)
    -- rebuilt when the recipe list grows
    local n = 0
    for _ in pairs(ns.db.recipes) do n = n + 1 end
    if not reagentSet or reagentStamp ~= n then
        reagentSet, reagentStamp = {}, n
        for _, rec in pairs(ns.db.recipes) do
            for _, r in ipairs(rec.r or {}) do reagentSet[r.id] = true end
        end
    end
    return reagentSet[itemID]
end
Mat.IsReagent = isReagent

function Mat:RecordLoot(itemID, count, zone)
    if not (itemID and zone and zone ~= "") then return end
    if not isReagent(itemID) then return end
    ns.db.lootZones = ns.db.lootZones or {}
    local z = ns.db.lootZones[itemID] or {}
    ns.db.lootZones[itemID] = z
    z[zone] = (z[zone] or 0) + (count or 1)
end

ns.On("LOOT_READY", function()
    if not (GetNumLootItems and GetLootSlotLink) then return end
    local zone = GetRealZoneText and GetRealZoneText() or (GetZoneText and GetZoneText())
    for slot = 1, GetNumLootItems() do
        local link = GetLootSlotLink(slot)
        local id = link and tonumber(link:match("item:(%d+)"))
        if id then
            local _, _, qty = GetLootSlotInfo(slot)
            Mat:RecordLoot(id, qty or 1, zone)
        end
    end
end)
