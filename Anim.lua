-- Race animations: an entrance when the ledger opens, a living background while it's open,
-- and a flourish every time a craft is booked.
local _, ns = ...
local Anim = ns.Module("Anim")

local FX = "Interface\\AddOns\\ArtisanLedger\\Media\\FX\\"
local MAX_PARTICLES = 80
local rand = math.random

local f, fx, top         -- main frame, particle layer, layer above particles
local pool, live = {}, 0
local spec, specKey
local timers = {}        -- per-emitter countdowns
local decor = {}         -- persistent decorations for the current theme
local entrances = {}     -- entrance animation groups, built on first use

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------
local function level()
    return (ns.db and ns.db.settings.anim) or "full"
end

local function rr(a, b) return a + (b - a) * rand() end

local function pick(list) return list[rand(#list)] end

------------------------------------------------------------------------
-- Particle pool
------------------------------------------------------------------------
local function newParticle()
    local p = {}
    p.tex = fx:CreateTexture(nil, "ARTWORK")
    p.tex:Hide()
    local ag = p.tex:CreateAnimationGroup()
    p.ag = ag
    p.move = ag:CreateAnimation("Translation")
    p.fadeIn = ag:CreateAnimation("Alpha")
    p.fadeOut = ag:CreateAnimation("Alpha")
    p.scale = ag:CreateAnimation("Scale")
    p.rot = ag:CreateAnimation("Rotation")
    for _, a in ipairs({ p.move, p.fadeIn, p.fadeOut, p.scale, p.rot }) do a:SetOrder(1) end
    ag:SetScript("OnFinished", function()
        p.tex:Hide()
        p.busy = false
        live = live - 1
    end)
    pool[#pool + 1] = p
    return p
end

local function getParticle()
    for _, p in ipairs(pool) do if not p.busy then return p end end
    if #pool < MAX_PARTICLES then return newParticle() end
end

-- o = { tex, x, y, w, h, color, alpha, dur, dx, dy, s0, s1, rot, blend, angle }
local function spawn(o)
    if not fx or not fx:IsVisible() then return end
    local p = getParticle()
    if not p then return end
    p.busy = true
    live = live + 1
    local t, dur = p.tex, o.dur or 2
    t:SetTexture(FX .. (o.tex or "glow"))
    t:SetBlendMode(o.blend or "ADD")
    local c = o.color or { 1, 1, 1 }
    t:SetVertexColor(c[1], c[2], c[3])
    t:SetSize(o.w or 16, o.h or o.w or 16)
    t:SetRotation(o.angle or 0)
    t:ClearAllPoints()
    t:SetPoint("CENTER", fx, "BOTTOMLEFT", o.x or 0, o.y or 0)
    local a = (o.alpha or 0.8) * (((o.blend or "ADD") == "ADD") and 0.8 or 1)
    t:SetAlpha(a) -- base alpha; the fade animations shape it in and out
    t:Show()

    p.fadeIn:SetFromAlpha(0) p.fadeIn:SetToAlpha(a)
    p.fadeIn:SetDuration(dur * (o.inFrac or 0.25)) p.fadeIn:SetStartDelay(0)
    p.fadeOut:SetFromAlpha(a) p.fadeOut:SetToAlpha(0)
    p.fadeOut:SetStartDelay(dur * (1 - (o.outFrac or 0.4))) p.fadeOut:SetDuration(dur * (o.outFrac or 0.4))
    p.move:SetOffset(o.dx or 0, o.dy or 0) p.move:SetDuration(dur)
    p.move:SetSmoothing(o.smooth or "NONE")
    p.scale:SetScaleFrom(o.s0 or 1, o.s0 or 1) p.scale:SetScaleTo(o.s1 or 1, o.s1 or 1) p.scale:SetDuration(dur)
    p.rot:SetDegrees(o.rot or 0) p.rot:SetDuration(dur)
    p.ag:Stop()
    p.ag:Play()
end
Anim.Spawn = spawn

local function clearParticles()
    for _, p in ipairs(pool) do
        if p.busy then p.ag:Stop() p.tex:Hide() p.busy = false end
    end
    live = 0
end

------------------------------------------------------------------------
-- Persistent decorations (rotating gears, pulsing glows...)
------------------------------------------------------------------------
local function clearDecor()
    for _, d in ipairs(decor) do
        if d.ag then d.ag:Stop() end
        d.tex:Hide()
    end
    wipe(decor)
end

-- fx-relative position from fractions of the window (0..1, measured from top-left)
local function at(fxw, fyFromTop)
    return fx:GetWidth() * fxw, fx:GetHeight() * (1 - fyFromTop)
end

local function addDecor(o)
    local t = fx:CreateTexture(nil, "BORDER")
    t:SetTexture(o.path or (FX .. (o.tex or "glow")))
    t:SetBlendMode(o.blend or "ADD")
    local c = o.color or { 1, 1, 1 }
    t:SetVertexColor(c[1], c[2], c[3], 1)
    t:SetSize(o.w or 64, o.h or o.w or 64)
    local px, py = o.fx or 0.5, o.fy or 0.5
    if o.ix then
        -- a point on the painting: follow the art's crop so the glow sits on the painted light
        local ffx, ffy = ns.Skin:ArtToFrame(f, o.ix, o.iy)
        if ffx < -0.05 or ffx > 1.05 or ffy < -0.05 or ffy > 1.05 then t:Hide() return { tex = t } end
        px, py = ffx, 1 - ffy
    end
    local x, y = at(px, py)
    t:SetPoint("CENTER", fx, "BOTTOMLEFT", x, y)
    t:SetAlpha(o.alpha or 0.5)
    local d = { tex = t }
    if o.spin then
        local ag = t:CreateAnimationGroup()
        local r = ag:CreateAnimation("Rotation")
        r:SetDegrees(o.spin > 0 and -360 or 360)
        r:SetDuration(math.abs(o.spin))
        ag:SetLooping("REPEAT")
        ag:Play()
        d.ag = ag
    elseif o.pulse then
        local ag = t:CreateAnimationGroup()
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(o.pulse[1]) a:SetToAlpha(o.pulse[2])
        a:SetDuration(o.pulse[3] or 1.5)
        a:SetSmoothing("IN_OUT")
        if o.pulse[4] then a:SetStartDelay(o.pulse[4]) end
        ag:SetLooping("BOUNCE")
        ag:Play()
        d.ag = ag
    end
    t:Show()
    decor[#decor + 1] = d
    return d
end

-- A soft flickering glow laid over a light source in the painting
local function lamp(ix, iy, w, color, lo, hi, speed, delay)
    return addDecor({ tex = "glow", ix = ix, iy = iy, w = w, color = color, alpha = lo,
        pulse = { lo, hi, speed or 1.6, delay } })
end

------------------------------------------------------------------------
-- Shared effects
------------------------------------------------------------------------
local flash -- full-window flash texture

local edges -- soft glow along the window edges (used instead of full-window flashes)

local function edgePulse(r, g, b, peak, dur)
    if level() ~= "full" or not edges then return end
    for _, e in ipairs(edges) do
        e:SetVertexColor(r, g, b)
        e.a1:SetToAlpha(peak) e.a1:SetDuration(dur * 0.3)
        e.a2:SetFromAlpha(peak) e.a2:SetDuration(dur * 0.7)
        e.ag:Stop()
        e:Show()
        e.ag:Play()
    end
end

local function doFlash(r, g, b, peak, dur)
    peak = math.min(peak, 0.12) -- never blind the reader
    if level() ~= "full" or not flash then return end
    flash:SetVertexColor(r, g, b)
    flash.a1:SetToAlpha(peak) flash.a1:SetDuration(dur * 0.3)
    flash.a2:SetFromAlpha(peak) flash.a2:SetDuration(dur * 0.7)
    flash.ag:Stop()
    flash:Show()
    flash.ag:Play()
end

local function thump()
    if level() ~= "full" or not f or not f.art then return end
    if not Anim.thumpAG then
        local ag = f.art:CreateAnimationGroup()
        local a = ag:CreateAnimation("Scale")
        a:SetScaleFrom(1, 1) a:SetScaleTo(1.012, 1.012) a:SetDuration(0.07) a:SetOrder(1)
        local b = ag:CreateAnimation("Scale")
        b:SetScaleFrom(1.012, 1.012) b:SetScaleTo(1, 1) b:SetDuration(0.16) b:SetOrder(2)
        Anim.thumpAG = ag
    end
    Anim.thumpAG:Stop()
    Anim.thumpAG:Play()
end

------------------------------------------------------------------------
-- Theme specs
--   entrance: how the window appears
--   emit: { [name] = { every = seconds, fn = function(W, H) ... end } }
--   setup: persistent decor
------------------------------------------------------------------------
local GOLD = { 1.0, 0.82, 0.35 }
local SPECS = {}

SPECS.Human = {
    entrance = "unfurl",
    setup = function()
        local warm = { 1, 0.72, 0.3 }
        lamp(0.041, 0.569, 70, warm, 0.18, 0.42, 0.9)
        lamp(0.965, 0.581, 70, warm, 0.18, 0.42, 1.1, 0.3)
        lamp(0.840, 0.462, 46, warm, 0.14, 0.34, 0.8, 0.5)
        lamp(0.474, 0.085, 260, { 1, 0.75, 0.4 }, 0.06, 0.14, 4)   -- sunset behind the spires
    end,
    emit = {
        motes = { every = 0.35, fn = function(W, H)
            spawn({ tex = "glow", x = rr(0, W), y = rr(0, H * 0.6), w = rr(5, 11), color = GOLD, alpha = rr(0.35, 0.7),
                dx = rr(-15, 15), dy = rr(60, 130), dur = rr(4, 6.5) })
        end },
        glint = { every = 6, fn = function(W, H)
            spawn({ tex = "glow", x = -40, y = H - 22, w = 50, h = 90, color = { 1, 0.95, 0.75 }, alpha = 0.45,
                dx = W + 80, dur = 1.3, inFrac = 0.15, outFrac = 0.3, smooth = "IN_OUT" })
        end },
    },
}

SPECS.Dwarf = {
    entrance = "slam",
    setup = function()
        local molten = { 1, 0.45, 0.1 }
        -- the painted molten channels breathe
        lamp(0.216, 0.86, 150, molten, 0.16, 0.38, 1.4)
        lamp(0.784, 0.87, 150, molten, 0.16, 0.38, 1.6, 0.4)
        lamp(0.326, 0.961, 110, molten, 0.08, 0.2, 1.2, 0.2)
        lamp(0.662, 0.962, 110, molten, 0.08, 0.2, 1.3, 0.6)
    end,
    emit = {
        embers = { every = 0.08, fn = function(W)
            local c = pick({ { 1, 0.55, 0.1 }, { 1, 0.75, 0.25 }, { 1, 0.35, 0.05 } })
            spawn({ tex = "spark", x = rr(0, W), y = rr(-5, 25), w = rr(4, 7), h = rr(10, 18), color = c, alpha = rr(0.6, 1),
                dx = rr(-40, 40), dy = rr(120, 280), dur = rr(1.4, 2.8), s1 = 0.4, outFrac = 0.5 })
        end },
    },
}

SPECS.NightElf = {
    entrance = "fade",
    setup = function()
        -- moon halo (kept faint so the tabs in front stay readable) and the violet fire at the roots
        lamp(0.646, 0.131, 150, { 0.75, 0.8, 1 }, 0.05, 0.12, 3.5)
        local violet = { 0.6, 0.4, 1 }
        lamp(0.085, 0.62, 110, violet, 0.12, 0.3, 1.8)
        lamp(0.145, 0.682, 60, violet, 0.1, 0.26, 1.3, 0.5)
        lamp(0.92, 0.56, 110, violet, 0.12, 0.3, 2.0, 0.3)
    end,
    emit = {
        twinkle = { every = 0.14, fn = function(W, H)
            spawn({ tex = "star", x = rr(0, W), y = rr(H * 0.25, H), w = rr(10, 22), color = pick({ { 0.85, 0.85, 1 }, { 0.75, 0.65, 1 }, { 1, 1, 1 } }),
                alpha = rr(0.5, 0.95), dur = rr(1.2, 2.6), s0 = 0.4, s1 = 1.1, inFrac = 0.45, outFrac = 0.5 })
        end },
        wisps = { every = 0.7, fn = function(W, H)
            spawn({ tex = "glow", x = rr(0, W), y = rr(0, H * 0.4), w = rr(14, 26), color = { 0.6, 0.5, 1 }, alpha = 0.5,
                dx = rr(-50, 50), dy = rr(40, 90), dur = rr(4, 7) })
        end },
        shootingStar = { every = 8, jitter = 4, fn = function(W, H)
            local dx, dy = rr(260, 380), -rr(90, 150)
            spawn({ tex = "streak", x = rr(W * 0.05, W * 0.5), y = H - rr(20, 70), w = 110, h = 10, color = { 0.9, 0.9, 1 },
                alpha = 0.95, dx = dx, dy = dy, dur = 0.85, angle = (math.atan2 or math.atan)(dy, dx), inFrac = 0.1, outFrac = 0.5 })
        end },
    },
}

SPECS.Gnome = {
    entrance = "slide",
    setup = function()
        local teal = { 0.35, 1, 0.9 }
        -- the painted hanging lamps flicker
        lamp(0.291, 0.281, 54, teal, 0.15, 0.4, 0.5)
        lamp(0.351, 0.213, 40, teal, 0.12, 0.34, 0.7, 0.2)
        lamp(0.571, 0.208, 54, teal, 0.15, 0.4, 0.6, 0.35)
        lamp(0.711, 0.335, 54, teal, 0.15, 0.4, 0.45, 0.1)
    end,
    emit = {
        blink = { every = 0.45, fn = function(W, H)
            spawn({ tex = "glow", x = rr(0, W), y = rr(0, H), w = rr(6, 10), color = pick({ { 0.3, 1, 0.9 }, { 1, 0.3, 0.3 }, { 1, 0.9, 0.3 } }),
                alpha = 0.9, dur = 0.6, inFrac = 0.1, outFrac = 0.5 })
        end },
        steam = { every = 1.2, fn = function(W)
            spawn({ tex = "mist", x = rr(W * 0.6, W * 0.95), y = rr(0, 30), w = rr(40, 70), color = { 0.8, 0.95, 0.95 }, alpha = 0.25, blend = "BLEND",
                dx = rr(-20, 20), dy = rr(80, 140), dur = rr(2.5, 4), s0 = 0.5, s1 = 1.6 })
        end },
    },
}

SPECS.Orc = {
    entrance = "stamp",
    emit = {
        embers = { every = 0.12, fn = function(W)
            spawn({ tex = "spark", x = rr(0, W), y = rr(-5, 20), w = rr(4, 7), h = rr(10, 16), color = pick({ { 1, 0.25, 0.1 }, { 1, 0.5, 0.15 } }),
                alpha = rr(0.6, 1), dx = rr(-30, 30), dy = rr(100, 220), dur = rr(1.5, 2.8), s1 = 0.5 })
        end },
        drums = { every = 3.6, fn = function()
            -- war drums: two quick beats
            thump() edgePulse(0.9, 0.12, 0.05, 0.35, 0.3)
            C_Timer.After(0.28, function() if fx and fx:IsVisible() then thump() edgePulse(0.9, 0.12, 0.05, 0.5, 0.4) end end)
        end },
    },
}

SPECS.Scourge = {
    entrance = "mist",
    emit = {
        mist = { every = 0.6, fn = function(W, H)
            spawn({ tex = "mist", x = rr(-60, W * 0.8), y = rr(0, H * 0.7), w = rr(160, 260), h = rr(90, 150),
                color = pick({ { 0.4, 0.9, 0.3 }, { 0.5, 0.25, 0.7 } }), alpha = rr(0.12, 0.25), blend = "ADD",
                dx = rr(40, 110), dy = rr(-10, 20), dur = rr(6, 9), inFrac = 0.4, outFrac = 0.4 })
        end },
        bubbles = { every = 0.22, fn = function(W)
            spawn({ tex = "ring", x = rr(0, W), y = rr(-5, 30), w = rr(6, 14), color = { 0.55, 1, 0.35 }, alpha = 0.7,
                dx = rr(-18, 18), dy = rr(70, 170), dur = rr(1.8, 3.2), smooth = "OUT", s1 = 1.3 })
        end },
    },
}

SPECS.Tauren = {
    entrance = "rise",
    setup = function()
        -- the five faces of the totem in the artwork light up one after another
        for k = 0, 4 do
            local fy = (60 + 63 * k) / 480
            addDecor({ tex = "glow", fx = 0.847, fy = fy, w = 16, color = { 1, 0.75, 0.35 }, alpha = 0.0, pulse = { 0.0, 0.8, 0.9, k * 0.5 } })
            addDecor({ tex = "glow", fx = 0.880, fy = fy, w = 16, color = { 1, 0.75, 0.35 }, alpha = 0.0, pulse = { 0.0, 0.8, 0.9, k * 0.5 } })
        end
    end,
    emit = {
        leaves = { every = 0.45, fn = function(W, H)
            spawn({ tex = "leaf", x = rr(-20, W * 0.8), y = H + 10, w = rr(10, 16), h = rr(14, 20),
                color = pick({ { 0.9, 0.55, 0.15 }, { 0.6, 0.4, 0.15 }, { 0.5, 0.7, 0.25 }, { 0.85, 0.3, 0.1 } }),
                alpha = 0.85, blend = "BLEND", dx = rr(80, 180), dy = -rr(180, 300), rot = rr(-540, 540), dur = rr(5, 8), inFrac = 0.1, outFrac = 0.25 })
        end },
        dust = { every = 0.35, fn = function(W, H)
            spawn({ tex = "glow", x = rr(0, W), y = rr(0, H * 0.5), w = rr(4, 8), color = { 1, 0.85, 0.6 }, alpha = 0.5,
                dx = rr(20, 60), dy = rr(10, 50), dur = rr(3, 5) })
        end },
    },
}

SPECS.Troll = {
    entrance = "drop",
    setup = function()
        -- tiki mask eyes in the artwork
        for _, fxp in ipairs({ 0.815, 0.882 }) do
            addDecor({ tex = "glow", fx = fxp, fy = 0.377, w = 34, color = { 0.3, 1, 0.75 }, alpha = 0.3, pulse = { 0.25, 1.0, 1.4 } })
        end
    end,
    emit = {
        spirits = { every = 0.25, fn = function(W, H)
            spawn({ tex = "glow", x = rr(0, W), y = rr(0, H * 0.4), w = rr(8, 16), color = pick({ { 0.3, 1, 0.8 }, { 0.5, 1, 0.4 }, { 0.3, 0.8, 1 } }),
                alpha = 0.75, dx = rr(-40, 40), dy = rr(80, 160), dur = rr(2.5, 4.5), s1 = 0.3, smooth = "IN_OUT" })
        end },
        hex = { every = 5, jitter = 3, fn = function(W, H)
            local x, y = rr(W * 0.1, W * 0.7), rr(H * 0.2, H * 0.7)
            for i = 1, 10 do
                local a = i / 10 * math.pi * 2
                spawn({ tex = "glow", x = x, y = y, w = 9, color = { 0.4, 1, 0.6 }, alpha = 0.9,
                    dx = math.cos(a) * 60, dy = math.sin(a) * 60, dur = 1.1, smooth = "OUT", s1 = 0.3 })
            end
        end },
    },
}

SPECS.SkyborneHighOrder = {
    entrance = "descend",
    setup = function()
        lamp(0.514, 0.288, 300, { 1, 0.9, 0.6 }, 0.08, 0.2, 3)   -- the sun on the horizon
    end,
    emit = {
        clouds = { every = 1.3, fn = function(W, H)
            spawn({ tex = "cloud", x = rr(-120, W * 0.6), y = rr(H * 0.1, H * 0.9), w = rr(150, 240), h = rr(90, 140), color = { 1, 1, 1 },
                alpha = rr(0.18, 0.35), blend = "BLEND", dx = rr(140, 240), dy = rr(-6, 6), dur = rr(10, 14), inFrac = 0.3, outFrac = 0.35 })
        end },
        motes = { every = 0.4, fn = function(W, H)
            spawn({ tex = "star", x = rr(0, W), y = rr(0, H), w = rr(6, 12), color = GOLD, alpha = 0.8, dx = rr(10, 50), dy = rr(-20, 20),
                dur = rr(1.5, 3), s0 = 0.5, s1 = 1.2, inFrac = 0.4, outFrac = 0.5 })
        end },
    },
}

SPECS.SkyborneWindshaper = {
    entrance = "gust",
    setup = function()
        addDecor({ tex = "swirl", fx = 0.818, fy = 0.319, w = 150, color = { 0.6, 0.95, 1 }, alpha = 0.45, spin = 7 })
        addDecor({ tex = "swirl", fx = 0.212, fy = 0.723, w = 105, color = { 0.6, 0.95, 1 }, alpha = 0.45, spin = 5 })
    end,
    emit = {
        wind = { every = 0.12, fn = function(W, H)
            spawn({ tex = "streak", x = -100, y = rr(0, H), w = rr(110, 220), h = rr(6, 10), color = { 0.6, 0.95, 1 },
                alpha = rr(0.3, 0.7), dx = W + rr(150, 300), dy = rr(-25, 25), dur = rr(0.8, 1.5), inFrac = 0.15, outFrac = 0.3 })
        end },
        lightning = { every = 10, jitter = 5, fn = function(W, H)
            -- a distant strike: local glow in the clouds, faint flicker of the sky
            local x, y = rr(W * 0.1, W * 0.9), rr(H * 0.7, H * 0.95)
            spawn({ tex = "mist", x = x, y = y, w = 260, h = 160, color = { 0.7, 0.9, 1 }, alpha = 0.45, dur = 0.35, inFrac = 0.1, outFrac = 0.8 })
            doFlash(0.7, 0.85, 1, 0.05, 0.15)
            C_Timer.After(0.2, function()
                if fx and fx:IsVisible() then
                    spawn({ tex = "mist", x = x + rr(-30, 30), y = y, w = 300, h = 180, color = { 0.8, 0.95, 1 }, alpha = 0.55, dur = 0.5, inFrac = 0.1, outFrac = 0.8 })
                end
            end)
        end },
    },
}

SPECS.Default = { entrance = "fade", emit = {} }

------------------------------------------------------------------------
-- Entrances (frames can translate, scale and fade)
------------------------------------------------------------------------
local function buildEntrance(kind)
    local ag = f:CreateAnimationGroup()
    local function tr(order, dx, dy, dur, smooth)
        local a = ag:CreateAnimation("Translation")
        a:SetOrder(order) a:SetOffset(dx, dy) a:SetDuration(dur) a:SetSmoothing(smooth or "NONE")
        return a
    end
    local function fade(dur)
        local a = ag:CreateAnimation("Alpha")
        a:SetOrder(1) a:SetFromAlpha(0) a:SetToAlpha(1) a:SetDuration(dur)
    end
    local function scale(order, x0, y0, x1, y1, dur, origin, smooth)
        local a = ag:CreateAnimation("Scale")
        a:SetOrder(order) a:SetScaleFrom(x0, y0) a:SetScaleTo(x1, y1) a:SetDuration(dur)
        if origin then a:SetOrigin(origin, 0, 0) end
        a:SetSmoothing(smooth or "OUT")
    end

    if kind == "unfurl" then       -- a scroll rolling open
        fade(0.15) scale(1, 1, 0.03, 1, 1, 0.45, "TOP", "OUT")
    elseif kind == "slam" then     -- dropped on the anvil
        fade(0.1) tr(1, 0, 90, 0) tr(2, 0, -90, 0.2, "IN") tr(3, 0, -7, 0.04) tr(4, 0, 11, 0.06) tr(5, 0, -4, 0.05)
    elseif kind == "slide" then    -- gnomish conveyor
        fade(0.2) tr(1, -160, 0, 0) tr(2, 172, 0, 0.32, "OUT") tr(3, -12, 0, 0.14, "IN_OUT")
    elseif kind == "stamp" then    -- war banner slammed down
        fade(0.08) scale(1, 1.25, 1.25, 1, 1, 0.14, "CENTER", "IN") tr(2, 6, 0, 0.04) tr(3, -10, 0, 0.05) tr(4, 4, 0, 0.04)
    elseif kind == "mist" then     -- materialises from the fog
        fade(1.0) scale(1, 0.92, 0.92, 1, 1, 1.0, "CENTER", "OUT")
    elseif kind == "rise" then     -- rises from the earth
        fade(0.35) tr(1, 0, -70, 0) tr(2, 0, 70, 0.5, "OUT")
    elseif kind == "drop" then     -- swings down on vines
        fade(0.2) tr(1, 0, 70, 0) tr(2, 0, -82, 0.3, "IN") tr(3, 0, 18, 0.18, "OUT") tr(4, 0, -6, 0.12, "IN")
    elseif kind == "descend" then  -- floats down from the sky
        fade(0.6) tr(1, 0, 80, 0) tr(2, 0, -86, 0.8, "OUT") tr(3, 0, 6, 0.4, "IN_OUT")
    elseif kind == "gust" then     -- blown in on the wind
        fade(0.15) tr(1, 200, 0, 0) tr(2, -214, 0, 0.28, "OUT") tr(3, 14, 0, 0.16, "IN_OUT")
    else
        fade(0.35) scale(1, 0.97, 0.97, 1, 1, 0.35, "CENTER", "OUT")
    end
    return ag
end

function Anim:PlayEntrance()
    if not f or level() == "off" then return end
    local kind = spec and spec.entrance or "fade"
    local ag = entrances[kind]
    if not ag then ag = buildEntrance(kind) entrances[kind] = ag end
    ag:Stop()
    ag:Play()
end

------------------------------------------------------------------------
-- Driver
------------------------------------------------------------------------
local function resetTimers()
    wipe(timers)
    if not spec then return end
    for name, e in pairs(spec.emit or {}) do
        timers[name] = rr(0, e.every) -- stagger
    end
end

local function onUpdate(_, elapsed)
    if not spec or level() == "off" then return end
    local W, H = fx:GetWidth(), fx:GetHeight()
    local slow = level() == "low" and 2.5 or 1
    for name, e in pairs(spec.emit or {}) do
        timers[name] = (timers[name] or 0) - elapsed
        if timers[name] <= 0 then
            timers[name] = e.every * slow + (e.jitter and rr(0, e.jitter) or 0)
            local ok, err = pcall(e.fn, W, H)
            if not ok then geterrorhandler()(err) end
        end
    end
end

function Anim:SetTheme(key)
    specKey = key
    spec = SPECS[key] or SPECS.Default
    if not fx then return end
    clearParticles()
    clearDecor()
    if level() ~= "off" and spec.setup then spec.setup() end
    resetTimers()
end

-- Called once by the UI after the window is built
function Anim:Attach(frame)
    f = frame
    fx = CreateFrame("Frame", nil, f)
    fx:SetPoint("TOPLEFT", f.art, "TOPLEFT")
    fx:SetPoint("BOTTOMRIGHT", f.art, "BOTTOMRIGHT")
    fx:SetFrameLevel(f:GetFrameLevel() + 1)
    if fx.SetClipsChildren then fx:SetClipsChildren(true) end
    fx:SetScript("OnUpdate", onUpdate)

    -- Lift the interactive parts (and everything inside them) above the particles
    local function raise(fr, lvl)
        fr:SetFrameLevel(lvl)
        for _, c in ipairs({ fr:GetChildren() }) do raise(c, lvl + 1) end
    end
    for _, child in ipairs({ f:GetChildren() }) do
        if child ~= fx then raise(child, f:GetFrameLevel() + 4) end
    end
    top = CreateFrame("Frame", nil, f)
    top:SetAllPoints(f)
    top:SetFrameLevel(f:GetFrameLevel() + 6)
    for _, region in ipairs({ f.title, f.flavor, f.footer, f.scanStatus, f.favorText }) do
        if region then region:SetParent(top) end
    end
    -- race corner ornaments sit on top of everything
    for _, c in ipairs(f.skin and f.skin.corners or {}) do c:SetParent(top) end

    flash = fx:CreateTexture(nil, "OVERLAY")
    flash:SetAllPoints(fx)
    flash:SetTexture("Interface\\Buttons\\WHITE8X8")
    flash:SetBlendMode("ADD")
    flash:SetAlpha(0)
    flash:Hide() -- only exists on screen while a flash is playing
    local ag = flash:CreateAnimationGroup()
    flash.a1 = ag:CreateAnimation("Alpha") flash.a1:SetOrder(1) flash.a1:SetFromAlpha(0)
    flash.a2 = ag:CreateAnimation("Alpha") flash.a2:SetOrder(2) flash.a2:SetToAlpha(0)
    flash.ag = ag
    ag:SetScript("OnFinished", function() flash:Hide() end)

    edges = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local e = fx:CreateTexture(nil, "OVERLAY")
        e:SetTexture("Interface\\Buttons\\WHITE8X8")
        e:SetBlendMode("ADD")
        local depth = 70
        if side == "TOP" or side == "BOTTOM" then
            e:SetPoint(side .. "LEFT") e:SetPoint(side .. "RIGHT") e:SetHeight(depth)
            local inner, outer = CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 1)
            if side == "TOP" then e:SetGradient("VERTICAL", inner, outer) else e:SetGradient("VERTICAL", outer, inner) end
        else
            e:SetPoint("TOP" .. side) e:SetPoint("BOTTOM" .. side) e:SetWidth(depth)
            local inner, outer = CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 1)
            if side == "LEFT" then e:SetGradient("HORIZONTAL", outer, inner) else e:SetGradient("HORIZONTAL", inner, outer) end
        end
        e:SetAlpha(0)
        e:Hide() -- only exists on screen while a pulse is playing
        local eag = e:CreateAnimationGroup()
        eag:SetScript("OnFinished", function() e:Hide() end)
        e.a1 = eag:CreateAnimation("Alpha") e.a1:SetOrder(1) e.a1:SetFromAlpha(0)
        e.a2 = eag:CreateAnimation("Alpha") e.a2:SetOrder(2) e.a2:SetToAlpha(0)
        e.ag = eag
        edges[#edges + 1] = e
    end

    -- Floating profit text for the craft flourish
    self.floatText = top:CreateFontString(nil, "OVERLAY")
    self.floatText:SetFont("Fonts\\FRIZQT__.TTF", 16, "OUTLINE")
    self.floatText:Hide()
    local fag = self.floatText:CreateAnimationGroup()
    local up = fag:CreateAnimation("Translation") up:SetOffset(0, 70) up:SetDuration(1.8) up:SetSmoothing("OUT")
    local fin = fag:CreateAnimation("Alpha") fin:SetFromAlpha(0) fin:SetToAlpha(1) fin:SetDuration(0.15)
    local fout = fag:CreateAnimation("Alpha") fout:SetFromAlpha(1) fout:SetToAlpha(0) fout:SetStartDelay(1.1) fout:SetDuration(0.7)
    local pop = fag:CreateAnimation("Scale") pop:SetScaleFrom(1.6, 1.6) pop:SetScaleTo(1, 1) pop:SetDuration(0.25)
    fag:SetScript("OnFinished", function() self.floatText:Hide() end)
    self.floatAG = fag

    f:HookScript("OnShow", function() self:SetTheme(specKey or "Default") self:PlayEntrance() end)
    f:HookScript("OnHide", function() clearParticles() end)
    self:SetTheme(specKey or "Default")
end

------------------------------------------------------------------------
-- Craft flourish: floating profit and a burst in the race's colours
------------------------------------------------------------------------
function Anim:Flourish(profit)
    if not f or not f:IsShown() or level() == "off" or profit == nil then return end
    local t = ns.UI.theme or ns.Themes.list.Default
    local good = profit >= 0
    local c = good and { t.titleColor[1], t.titleColor[2], t.titleColor[3] } or { 1, 0.2, 0.15 }

    self.floatText:ClearAllPoints()
    self.floatText:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 40, 44)
    self.floatText:SetText(ns.Profit(profit))
    self.floatText:Show()
    self.floatAG:Stop()
    self.floatAG:Play()

    local x, y = 110, 46
    for i = 1, (level() == "low" and 8 or 18) do
        local a = rr(0, math.pi * 2)
        local d = rr(30, 90)
        spawn({ tex = good and "star" or "spark", x = x, y = y, w = rr(8, 14), color = c, alpha = 1,
            dx = math.cos(a) * d, dy = math.sin(a) * d + (good and 20 or -10), dur = rr(0.7, 1.2), smooth = "OUT", s1 = 0.3 })
    end
    if good then
        if SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND then pcall(PlaySound, SOUNDKIT.LOOT_WINDOW_COIN_SOUND) end
    else
        edgePulse(1, 0.12, 0.05, 0.45, 0.6)
    end
end
