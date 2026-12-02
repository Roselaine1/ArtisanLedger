-- HD window skin: race artwork, layered bevel edges and ornate race corners
local _, ns = ...
local Skin = ns.Module("Skin")

local WHITE = "Interface\\Buttons\\WHITE8X8"
local CORNERS = "Interface\\AddOns\\ArtisanLedger\\Media\\Corners\\"
local CORNER_COORDS = {
    TOPLEFT = { 0, 1, 0, 1 }, TOPRIGHT = { 1, 0, 0, 1 },
    BOTTOMLEFT = { 0, 1, 1, 0 }, BOTTOMRIGHT = { 1, 0, 1, 0 },
}
local CORNER_OFFSET = { TOPLEFT = { -7, 7 }, TOPRIGHT = { 7, 7 }, BOTTOMLEFT = { -7, -7 }, BOTTOMRIGHT = { 7, -7 } }

-- Four thin textures forming a rectangle outline `inset` pixels inside the frame
local function outline(fr, inset, thick, layer, sub)
    local r = {}
    local function line()
        local t = fr:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(WHITE)
        r[#r + 1] = t
        return t
    end
    local top = line()
    top:SetPoint("TOPLEFT", inset, -inset) top:SetPoint("TOPRIGHT", -inset, -inset) top:SetHeight(thick)
    local bottom = line()
    bottom:SetPoint("BOTTOMLEFT", inset, inset) bottom:SetPoint("BOTTOMRIGHT", -inset, inset) bottom:SetHeight(thick)
    local left = line()
    left:SetPoint("TOPLEFT", inset, -inset) left:SetPoint("BOTTOMLEFT", inset, inset) left:SetWidth(thick)
    local right = line()
    right:SetPoint("TOPRIGHT", -inset, -inset) right:SetPoint("BOTTOMRIGHT", -inset, inset) right:SetWidth(thick)
    return r
end

local function color(list, r, g, b, a)
    for _, t in ipairs(list) do t:SetVertexColor(r, g, b, a) end
end

-- o = { noArt, shadeTop, shadeBottom, corner = size, noCorners }
function Skin:Decorate(fr, o)
    o = o or {}
    local s = { o = o }
    fr.skin = s
    s.base = fr:CreateTexture(nil, "BACKGROUND", nil, -8)
    s.base:SetAllPoints()
    s.base:SetColorTexture(0.025, 0.025, 0.03, 0.97)

    if not o.noArt then
        fr.art = fr:CreateTexture(nil, "BACKGROUND", nil, 1)
        fr.art:SetPoint("TOPLEFT", 4, -4)
        fr.art:SetPoint("BOTTOMRIGHT", -4, 4)
    end
    if o.shadeTop then
        -- a soft dark glass panel behind the content so text stays readable over the art
        fr.shade = fr:CreateTexture(nil, "BACKGROUND", nil, 2)
        local inset = o.shadeInset or 10
        fr.shade:SetPoint("TOPLEFT", inset, o.shadeTop)
        fr.shade:SetPoint("BOTTOMRIGHT", -inset, o.shadeBottom or 10)
        fr.shade:SetTexture(WHITE)
        fr.shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.74), CreateColor(0, 0, 0, 0.56))
        s.shadeEdge = outline(fr, 0, 1, "BACKGROUND", 3)
        for i, t in ipairs(s.shadeEdge) do
            t:ClearAllPoints()
            local pts = { { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }
            local pp = pts[i]
            t:SetPoint(pp[1], fr.shade, pp[1]) t:SetPoint(pp[2], fr.shade, pp[2])
            if pp[3] then t:SetHeight(1) else t:SetWidth(1) end
        end
    end

    s.outer = outline(fr, 0, 1, "BORDER", 0)   -- dark rim
    s.mid = outline(fr, 1, 2, "BORDER", 1)     -- race metal
    s.inner = outline(fr, 3, 1, "BORDER", 2)   -- highlight bevel

    if not o.noCorners then
        s.corners = {}
        local size = o.corner or 64
        for pt, tc in pairs(CORNER_COORDS) do
            local c = fr:CreateTexture(nil, "OVERLAY", nil, 6)
            c:SetSize(size, size)
            local off = CORNER_OFFSET[pt]
            c:SetPoint(pt, fr, pt, off[1], off[2])
            c:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
            s.corners[#s.corners + 1] = c
        end
    end
    return s
end

-- Painted art keeps its real shape: crop it to the window instead of squashing it.
-- Up to 15% horizontal squeeze is allowed so more of the painting's sides stay visible.
local SQUEEZE = 0.85
function Skin:FitArt(fr)
    local tex, th = fr and fr.art, fr and fr.skinTheme
    if not tex then return end
    local A = th and th.artAspect
    local w, h = tonumber(fr:GetWidth()) or 0, tonumber(fr:GetHeight()) or 0
    fr.artCrop = { 0, 1, 0, 1 }
    if A and w > 0 and h > 0 then
        local F = (w - 8) / (h - 8)
        if F >= A then
            local frac = A / F
            local top = (1 - frac) * (th.artFocusY or 0.5)
            fr.artCrop = { 0, 1, top, top + frac }
        else
            local view = math.min(A, F / SQUEEZE)
            local frac = view / A
            local left = (1 - frac) * (th.artFocusX or 0.5)
            fr.artCrop = { left, left + frac, 0, 1 }
        end
    end
    local c = fr.artCrop
    tex:SetTexCoord(c[1], c[2], c[3], c[4])
end

-- Where a point of the painting (0-1 across, 0-1 down) lands in the frame (0-1 from left, 0-1 from bottom)
function Skin:ArtToFrame(fr, ix, iy)
    local c = fr.artCrop or { 0, 1, 0, 1 }
    local fx = (ix - c[1]) / (c[2] - c[1])
    local fy = 1 - (iy - c[3]) / (c[4] - c[3])
    return fx, fy
end

function Skin:Apply(fr, theme, key)
    local s = fr and fr.skin
    if not s then return end
    local br = theme.border
    color(s.outer, 0, 0, 0, 0.95)
    color(s.mid, br[1], br[2], br[3], 1)
    color(s.inner, math.min(1, br[1] + 0.35), math.min(1, br[2] + 0.35), math.min(1, br[3] + 0.35), 0.45)
    if s.shadeEdge then color(s.shadeEdge, br[1], br[2], br[3], 0.35) end
    if fr.art then
        fr.skinTheme = theme
        fr.art:SetTexture(theme.art)
        local tint = theme.artTint or 1
        fr.art:SetVertexColor(tint, tint, tint)
        if not fr.artHooked then
            fr.artHooked = true
            fr:HookScript("OnSizeChanged", function(self) Skin:FitArt(self) end)
        end
        self:FitArt(fr)
    end
    for _, c in ipairs(s.corners or {}) do c:SetTexture(CORNERS .. (key or "Default")) end
end
