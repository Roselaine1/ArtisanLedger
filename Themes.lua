-- Race-based art styles for the ledger window
local _, ns = ...
local Themes = ns.Module("Themes")

local MEDIA = "Interface\\AddOns\\ArtisanLedger\\Media\\"
local FONT_FRIZ = "Fonts\\FRIZQT__.TTF"
local FONT_MORPHEUS = "Fonts\\MORPHEUS.TTF"
local FONT_SKURRI = "Fonts\\SKURRI.TTF"

-- Colours are {r, g, b, a}
Themes.list = {
    Human = {
        label = "Human", title = "Ledger of the Stormwind Guilds",
        flavor = "By order of the House of Nobles",
        artAspect = 1.831, artTint = 0.85, painted = true, art = MEDIA .. "Human", font = FONT_MORPHEUS, titleSize = 20,
        border = { 0.85, 0.68, 0.25, 1 }, accent = { 0.18, 0.32, 0.70, 1 },
        titleColor = { 0.98, 0.86, 0.45 }, text = { 0.95, 0.92, 0.85 },
        rowAlt = { 0.12, 0.20, 0.45, 0.35 }, highlight = { 0.95, 0.80, 0.35, 0.18 },
    },
    Dwarf = {
        label = "Dwarf", title = "Ironforge Artisans' Tally",
        flavor = "Hammered out in the Great Forge",
        artAspect = 2.333, painted = true, art = MEDIA .. "Dwarf", font = FONT_MORPHEUS, titleSize = 20,
        border = { 0.72, 0.45, 0.20, 1 }, accent = { 0.55, 0.30, 0.12, 1 },
        titleColor = { 1.00, 0.70, 0.30 }, text = { 0.93, 0.88, 0.80 },
        rowAlt = { 0.35, 0.20, 0.10, 0.35 }, highlight = { 1.00, 0.55, 0.15, 0.18 },
    },
    NightElf = {
        label = "Night Elf", title = "Moonlit Codex of Crafts",
        flavor = "Elune watches every stitch",
        artAspect = 1.781, painted = true, art = MEDIA .. "NightElf", font = FONT_MORPHEUS, titleSize = 20,
        border = { 0.62, 0.55, 0.90, 1 }, accent = { 0.35, 0.20, 0.60, 1 },
        titleColor = { 0.80, 0.85, 1.00 }, text = { 0.88, 0.88, 0.98 },
        rowAlt = { 0.25, 0.15, 0.45, 0.35 }, highlight = { 0.55, 0.75, 1.00, 0.18 },
    },
    Gnome = {
        label = "Gnome", title = "Gnomeregan Fabrication Register",
        flavor = "Calibrated to 0.003% accuracy",
        artAspect = 2.333, painted = true, art = MEDIA .. "Gnome", font = FONT_FRIZ, titleSize = 17,
        border = { 0.30, 0.85, 0.80, 1 }, accent = { 0.75, 0.45, 0.20, 1 },
        titleColor = { 0.55, 1.00, 0.90 }, text = { 0.88, 0.96, 0.95 },
        rowAlt = { 0.10, 0.35, 0.35, 0.35 }, highlight = { 0.35, 1.00, 0.90, 0.16 },
    },
    Orc = {
        label = "Orc", title = "Orgrimmar War-Craft Tally",
        flavor = "Lok'tar! Every coin counts",
        art = MEDIA .. "Orc", font = FONT_SKURRI, titleSize = 20,
        border = { 0.75, 0.15, 0.10, 1 }, accent = { 0.40, 0.08, 0.05, 1 },
        titleColor = { 1.00, 0.45, 0.30 }, text = { 0.95, 0.88, 0.82 },
        rowAlt = { 0.40, 0.08, 0.05, 0.35 }, highlight = { 1.00, 0.30, 0.15, 0.18 },
    },
    Scourge = {
        label = "Undead", title = "Ledger of the Royal Apothecary",
        flavor = "Ingredients may be... recycled",
        art = MEDIA .. "Scourge", font = FONT_SKURRI, titleSize = 20,
        border = { 0.45, 0.75, 0.25, 1 }, accent = { 0.30, 0.12, 0.40, 1 },
        titleColor = { 0.65, 1.00, 0.45 }, text = { 0.85, 0.90, 0.80 },
        rowAlt = { 0.15, 0.25, 0.10, 0.35 }, highlight = { 0.55, 1.00, 0.30, 0.16 },
    },
    Tauren = {
        label = "Tauren", title = "Thunder Bluff Trade Hide",
        flavor = "As the Earth Mother provides",
        art = MEDIA .. "Tauren", font = FONT_MORPHEUS, titleSize = 20,
        border = { 0.70, 0.52, 0.30, 1 }, accent = { 0.35, 0.55, 0.30, 1 },
        titleColor = { 0.98, 0.85, 0.60 }, text = { 0.95, 0.90, 0.82 },
        rowAlt = { 0.35, 0.25, 0.12, 0.35 }, highlight = { 0.95, 0.80, 0.45, 0.18 },
    },
    Troll = {
        label = "Troll", title = "Darkspear Trade Totem",
        flavor = "Ya mon, de loa see ya profit",
        art = MEDIA .. "Troll", font = FONT_SKURRI, titleSize = 20,
        border = { 0.20, 0.75, 0.65, 1 }, accent = { 0.85, 0.40, 0.15, 1 },
        titleColor = { 0.45, 1.00, 0.85 }, text = { 0.92, 0.95, 0.88 },
        rowAlt = { 0.05, 0.30, 0.25, 0.35 }, highlight = { 1.00, 0.55, 0.20, 0.18 },
    },
    -- Skyborne have two faction-specific playable races in Forever.
    SkyborneHighOrder = {
        label = "Skyborne (High Order)", title = "High Order Sky-Ledger",
        flavor = "Written on the winds of Zephras",
        artAspect = 2.333, artTint = 0.68, painted = true, art = MEDIA .. "SkyborneHighOrder", font = FONT_MORPHEUS, titleSize = 20,
        border = { 0.95, 0.85, 0.50, 1 }, accent = { 0.40, 0.65, 0.95, 1 },
        titleColor = { 1.00, 0.95, 0.70 }, text = { 0.95, 0.97, 1.00 },
        rowAlt = { 0.30, 0.50, 0.85, 0.30 }, highlight = { 1.00, 0.95, 0.60, 0.18 },
    },
    SkyborneWindshaper = {
        label = "Skyborne (Windshaper)", title = "Windshaper Storm-Ledger",
        flavor = "Where the convergences gather",
        art = MEDIA .. "SkyborneWindshaper", font = FONT_MORPHEUS, titleSize = 20,
        border = { 0.40, 0.90, 0.95, 1 }, accent = { 0.25, 0.30, 0.65, 1 },
        titleColor = { 0.65, 0.95, 1.00 }, text = { 0.90, 0.96, 1.00 },
        rowAlt = { 0.15, 0.30, 0.50, 0.35 }, highlight = { 0.50, 0.95, 1.00, 0.18 },
    },
    Default = {
        label = "Classic", title = "Artisan Ledger",
        flavor = "",
        art = MEDIA .. "Default", font = FONT_FRIZ, titleSize = 16,
        border = { 0.70, 0.70, 0.70, 1 }, accent = { 0.30, 0.30, 0.30, 1 },
        titleColor = { 1.00, 0.82, 0.00 }, text = { 0.95, 0.95, 0.95 },
        rowAlt = { 0.25, 0.25, 0.25, 0.35 }, highlight = { 1.00, 1.00, 1.00, 0.12 },
    },
}

Themes.order = { "Human", "Dwarf", "NightElf", "Gnome", "Orc", "Scourge", "Tauren", "Troll",
    "SkyborneHighOrder", "SkyborneWindshaper" }

-- Forever race IDs for Skyborne (95 = High Order / Alliance, 96 = Windshaper / Horde)
local SKYBORNE_BY_ID = { [95] = "SkyborneHighOrder", [96] = "SkyborneWindshaper" }

function Themes:Resolve()
    local override = ns.db and ns.db.settings.themeOverride
    if override and self.list[override] then return self.list[override], override end

    local ok, _, raceFile, raceID = pcall(UnitRace, "player")
    if ok and ns.Readable(raceID) and SKYBORNE_BY_ID[raceID] then
        local key = SKYBORNE_BY_ID[raceID]
        return self.list[key], key
    end
    if ok and ns.Readable(raceFile) and raceFile then
        if self.list[raceFile] then return self.list[raceFile], raceFile end
        if raceFile:lower():find("skyborne") then
            local faction = UnitFactionGroup("player")
            local key = faction == "Horde" and "SkyborneWindshaper" or "SkyborneHighOrder"
            return self.list[key], key
        end
        if raceFile == "Undead" then return self.list.Scourge, "Scourge" end
    end
    -- Fall back to the last race saved for this character
    local saved = ns.char and ns.char.race
    if saved and self.list[saved] then return self.list[saved], saved end
    return self.list.Default, "Default"
end

function Themes:FindByName(text)
    text = text:lower():gsub("[%s%-_()]", "")
    if text == "undead" then return "Scourge" end
    if text == "skyborne" then
        return UnitFactionGroup("player") == "Horde" and "SkyborneWindshaper" or "SkyborneHighOrder"
    end
    for key, t in pairs(self.list) do
        local a = key:lower()
        local b = t.label:lower():gsub("[%s%-_()]", "")
        if a == text or b == text or a:find(text, 1, true) == 1 then return key end
    end
end

function Themes:ListNames()
    local out = {}
    for _, k in ipairs(self.order) do out[#out + 1] = self.list[k].label:lower() end
    return table.concat(out, ", ")
end
