Psalm.Color = Psalm.Color or {}

local color = Psalm.Color

--- Shared palette of `PSALM_COLOR_*` global `Color` constants used across the UI.
---@realm shared
PSALM_COLOR_WHITE = Color(255, 255, 255)
PSALM_COLOR_WHITE_05 = Color(255, 255, 255, 13)
PSALM_COLOR_WHITE_10 = Color(255, 255, 255, 25)
PSALM_COLOR_WHITE_20 = Color(255, 255, 255, 51)
PSALM_COLOR_WHITE_30 = Color(255, 255, 255, 76)
PSALM_COLOR_WHITE_40 = Color(255, 255, 255, 102)
PSALM_COLOR_WHITE_50 = Color(255, 255, 255, 127)
PSALM_COLOR_WHITE_60 = Color(255, 255, 255, 153)
PSALM_COLOR_WHITE_70 = Color(255, 255, 255, 178)
PSALM_COLOR_WHITE_80 = Color(255, 255, 255, 204)

PSALM_COLOR_BLACK = Color(0, 0, 0)
PSALM_COLOR_BLACK_10 = Color(0, 0, 0, 25)
PSALM_COLOR_BLACK_20 = Color(0, 0, 0, 51)
PSALM_COLOR_BLACK_30 = Color(0, 0, 0, 76)
PSALM_COLOR_BLACK_40 = Color(0, 0, 0, 102)
PSALM_COLOR_BLACK_50 = Color(0, 0, 0, 127)
PSALM_COLOR_BLACK_60 = Color(0, 0, 0, 153)
PSALM_COLOR_BLACK_70 = Color(0, 0, 0, 178)
PSALM_COLOR_BLACK_80 = Color(0, 0, 0, 204)
PSALM_COLOR_BLACK_90 = Color(0, 0, 0, 229)

PSALM_COLOR_GRAY_LIGHT = Color(200, 200, 200)
PSALM_COLOR_GRAY = Color(100, 100, 100)
PSALM_COLOR_GRAY_DARKER = Color(50, 50, 50)

PSALM_COLOR_BLUE_10 = Color(0, 0, 255, 25)
PSALM_COLOR_BLUE_40 = Color(0, 0, 255, 102)

PSALM_COLOR_BLOOD = Color(140, 60, 60)

PSALM_COLOR_HEALTH = Color(120, 70, 70)
PSALM_COLOR_HUNGER = Color(130, 120, 90)
PSALM_COLOR_THIRST = Color(80, 100, 120)
PSALM_COLOR_ENERGY = Color(70, 80, 120)

-- Stamina bar tints. The bar art carries its own shading, so the resting fill is a plain white multiply; it only takes on colour once the player is winded.
PSALM_COLOR_STAMINA = Color(255, 255, 255)
PSALM_COLOR_STAMINA_TRACK = Color(255, 255, 255)
PSALM_COLOR_STAMINA_EXHAUSTED = Color(220, 110, 110)

PSALM_COLOR_ERROR = Color(220, 110, 110)
PSALM_COLOR_SUCCESS = Color(110, 220, 110)
PSALM_COLOR_INFO = Color(110, 140, 220)
PSALM_COLOR_WARNING = Color(220, 200, 110)

-- Item condition, one per `PSALM_DURABILITY_TIER_*` band. Deliberately monochrome until an item is actually in trouble: a well-kept weapon reads as the same grey as everything else on the panel, and colour only arrives as a warning.
PSALM_COLOR_DURABILITY_PRISTINE = Color(200, 200, 200)
PSALM_COLOR_DURABILITY_USED = Color(160, 160, 160)
PSALM_COLOR_DURABILITY_WORN = Color(220, 200, 110)
PSALM_COLOR_DURABILITY_RUINED = Color(220, 140, 110)
PSALM_COLOR_DURABILITY_BROKEN = Color(220, 110, 110)

-- Wash laid over an inventory cell holding a broken item, so a dead row reads as dead at a glance rather than only in its condition bar.
PSALM_COLOR_DURABILITY_BROKEN_WASH = Color(140, 40, 40, 60)

-- Glow behind an inventory cell holding contraband (`canConfiscate`), so an item that can be seized reads as such at a glance.
PSALM_COLOR_CONTRABAND_GLOW = Color(210, 40, 40)

PSALM_COLOR_CROSSHAIR = Color(255, 255, 255, 255)
PSALM_COLOR_CROSSHAIR_OUTLINE = Color(0, 0, 0, 255)

PSALM_COLOR_DOOR_LOCKED = Color(140, 40, 40)

PSALM_COLOR_TOOLTIP_BACKGROUND = Color(38, 38, 38, 195)
PSALM_COLOR_TOOLTIP_BODY = Color(225, 225, 225)


color.white          = Color(255, 255, 255)
color.black          = Color(0,   0,   0)
color.red            = Color(255, 0,   0)
color.green          = Color(0,   255, 0)
color.blue           = Color(0,   0,   255)
color.yellow         = Color(255, 255, 0)
color.orange         = Color(255, 165, 0)
color.purple         = Color(128, 0,   128)
color.pink           = Color(255, 192, 203)
color.gray           = Color(128, 128, 128)
color.grey           = Color(128, 128, 128)
color.lightblue      = Color(173, 216, 230)
color.lightgreen     = Color(144, 238, 144)
color.offwhite       = Color(240, 240, 240)

color.aliceblue      = Color(240, 248, 255)
color.antiquewhite   = Color(250, 235, 215)
color.aqua           = Color(  0, 255, 255)
color.aquamarine     = Color(127, 255, 212)
color.azure          = Color(240, 255, 255)
color.beige          = Color(245, 245, 220)
color.bisque         = Color(255, 228, 196)
color.blanchedalmond = Color(255, 235, 205)
color.blueviolet     = Color(138,  43, 226)
color.brown          = Color(165,  42,  42)
color.burlywood      = Color(222, 184, 135)
color.cadetblue      = Color( 95, 158, 160)
color.chartreuse     = Color(127, 255,   0)
color.chocolate      = Color(210, 105,  30)
color.coral          = Color(255, 127,  80)
color.cornflowerblue = Color(100, 149, 237)
color.cornsilk       = Color(255, 248, 220)
color.crimson        = Color(220,  20,  60)
color.cyan           = Color(  0, 255, 255)
color.darkblue       = Color(  0,   0, 139)
color.darkcyan       = Color(  0, 139, 139)
color.darkgoldenrod  = Color(184, 134,  11)
color.darkgreen      = Color(  0, 100,   0)
color.darkkhaki      = Color(189, 183, 107)
color.darkmagenta    = Color(139,   0, 139)
color.darkolivegreen = Color( 85, 107,  47)
color.darkorchid     = Color(153,  50, 204)
color.darkred        = Color(139,   0,   0)
color.darksalmon     = Color(233, 150, 122)
color.darkseagreen   = Color(143, 188, 143)
color.darkslateblue  = Color( 72,  61, 139)
color.darkslategray  = Color( 47,  79,  79)
color.darkturquoise  = Color(  0, 206, 209)
color.darkviolet     = Color(148,   0, 211)
color.deeppink       = Color(255,  20, 147)
color.deepskyblue    = Color(  0, 191, 255)
color.dimgray        = Color(105, 105, 105)
color.dodgerblue     = Color( 30, 144, 255)
color.firebrick      = Color(178,  34,  34)
color.floralwhite    = Color(255, 250, 240)
color.forestgreen    = Color( 34, 139,  34)
color.gainsboro      = Color(220, 220, 220)
color.ghostwhite     = Color(248, 248, 255)
color.gold           = Color(255, 215,   0)
color.goldenrod      = Color(218, 165,  32)
color.greenyellow    = Color(173, 255,  47)
color.honeydew       = Color(240, 255, 240)
color.hotpink        = Color(255, 105, 180)
color.indianred      = Color(205,  92,  92)
color.indigo         = Color( 75,   0, 130)
color.ivory          = Color(255, 255, 240)
color.khaki          = Color(240, 230, 140)
color.lavender       = Color(230, 230, 250)
color.lavenderblush  = Color(255, 240, 245)
color.lawngreen      = Color(124, 252,   0)
color.lemonchiffon   = Color(255, 250, 205)
color.lightyellow    = Color(255, 255, 224)
color.lime           = Color(  0, 255,   0)
color.limegreen      = Color( 50, 205,  50)
color.linen          = Color(250, 240, 230)
color.magenta        = Color(255,   0, 255)
color.maroon         = Color(128,   0,   0)
color.mediumaquamarine = Color(102, 205, 170)
color.mediumblue     = Color(  0,   0, 205)
color.mediumorchid   = Color(186,  85, 211)
color.mediumpurple   = Color(147, 112, 219)
color.mediumseagreen = Color( 60, 179, 113)
color.mediumslateblue= Color(123, 104, 238)
color.mediumspringgreen = Color(  0, 250, 154)
color.mediumturquoise= Color( 72, 209, 204)
color.mediumvioletred= Color(199,  21, 133)
color.midnightblue   = Color( 25,  25, 112)
color.mintcream      = Color(245, 255, 250)
color.mistyrose      = Color(255, 228, 225)
color.moccasin       = Color(255, 228, 181)
color.navajowhite    = Color(255, 222, 173)
color.oldlace        = Color(253, 245, 230)
color.olive          = Color(128, 128,   0)
color.olivedrab      = Color(107, 142,  35)
color.orangered      = Color(255,  69,   0)
color.orchid         = Color(218, 112, 214)
color.palegoldenrod  = Color(238, 232, 170)
color.palegreen      = Color(152, 251, 152)
color.paleturquoise  = Color(175, 238, 238)
color.palevioletred  = Color(219, 112, 147)
color.papayawhip     = Color(255, 239, 213)
color.peachpuff      = Color(255, 218, 185)
color.peru           = Color(205, 133,  63)
color.plum           = Color(221, 160, 221)
color.powderblue     = Color(176, 224, 230)
color.rebeccapurple  = Color(102,  51, 153)
color.rosybrown      = Color(188, 143, 143)
color.royalblue      = Color( 65, 105, 225)
color.saddlebrown    = Color(139,  69,  19)
color.salmon         = Color(250, 128, 114)
color.sandybrown     = Color(244, 164,  96)
color.seagreen       = Color( 46, 139,  87)
color.seashell       = Color(255, 245, 238)
color.sienna         = Color(160,  82,  45)
color.silver         = Color(192, 192, 192)
color.skyblue        = Color(135, 206, 235)
color.slateblue      = Color(106,  90, 205)
color.slategray      = Color(112, 128, 144)
color.snow           = Color(255, 250, 250)
color.springgreen    = Color(  0, 255, 127)
color.steelblue      = Color( 70, 130, 180)
color.tan            = Color(210, 180, 140)
color.teal           = Color(  0, 128, 128)
color.thistle        = Color(216, 191, 216)
color.tomato         = Color(255,  99,  71)
color.turquoise      = Color( 64, 224, 208)
color.violet         = Color(238, 130, 238)
color.wheat          = Color(245, 222, 179)
color.whitesmoke     = Color(245, 245, 245)
color.yellowgreen    = Color(154, 205,  50)

color.pastelpink     = Color(255, 209, 220)
color.pastelpeach    = Color(255, 218, 185)
color.pastelmint     = Color(189, 252, 201)
color.pastelsky      = Color(174, 217, 255)
color.pastellilac    = Color(216, 191, 216)
color.pastelbutter   = Color(255, 253, 208)
color.pastelrose     = Color(255, 192, 203)

color.neonpink       = Color(255,  20, 147)
color.neongreen      = Color( 57, 255,  20)
color.neonblue       = Color( 30, 144, 255)
color.neonpurple     = Color(186,  85, 211)
color.neonyellow     = Color(255, 255,   0)
color.neonorange     = Color(255, 110,  20)
color.neoncyan       = Color(  0, 255, 255)

color.slate          = Color(112, 128, 144)
color.charcoal       = Color( 54,  69,  79)
color.obsidian       = Color( 14,  17,  17)
color.onyx           = Color( 53,  56,  57)
color.graphite       = Color( 47,  47,  47)
color.gunmetal       = Color( 42,  52,  57)
color.ash            = Color(178, 190, 195)
color.ebony          = Color( 85,  93,  80)

color.success        = Color( 80, 200, 120)
color.warning        = Color(240, 180,  60)
color.danger         = Color(220,  80,  80)
color.info           = Color( 80, 160, 240)
color.debug          = Color(160, 100, 220)
color.muted          = Color(120, 120, 120)
color.disabled       = Color( 90,  90,  90)

color.cmbtribunal    = Color(120,  30,  30)
color.dispatch       = Color( 70,  90, 120)
color.grid           = Color( 60, 100, 140)
color.overwatch      = Color(140, 100,  60)
color.scout          = Color( 90, 130,  90)
color.union          = Color(140, 100, 100)
color.apf            = Color( 60,  80, 140)
color.ota            = Color( 80,  60, 100)
color.elite          = Color(160,  80,  80)
color.charger        = Color(100,  70,  90)
color.grunt          = Color( 90, 110, 100)
color.synth          = Color(180, 190, 200)
color.hunter         = Color( 50,  70,  60)

color.owner          = Color(255,  90,  90)
color.administrator  = Color(220,  90,  90)
color.moderator      = Color(200, 140,  80)
color.helper         = Color(140, 200, 140)
color.vip            = Color(255, 200, 100)
color.veteran        = Color(180, 180, 220)
color.newbie         = Color(200, 200, 200)

color.palette_sunset = {
    Color(255, 180, 100), Color(255, 120,  80),
    Color(220,  70, 120), Color(140,  50, 140),
    Color( 60,  30, 100),
}
color.palette_ocean = {
    Color(200, 240, 255), Color( 90, 180, 230),
    Color( 40, 100, 180), Color( 20,  50, 120),
    Color(  5,  20,  60),
}
color.palette_forest = {
    Color(200, 230, 170), Color(120, 180,  90),
    Color( 60, 130,  60), Color( 30,  80,  40),
    Color( 10,  40,  20),
}
color.palette_rust = {
    Color(240, 200, 150), Color(200, 130,  80),
    Color(150,  80,  40), Color(100,  50,  30),
    Color( 50,  25,  15),
}
color.palette_mono = {
    Color(255, 255, 255), Color(200, 200, 200),
    Color(150, 150, 150), Color(100, 100, 100),
    Color( 50,  50,  50), Color(  0,   0,   0),
}


local clamp = math.Clamp or math.clamp
local floor = math.floor
local sqrt  = math.sqrt
local sin   = math.sin
local pow   = math.pow or function(a,b) return a^b end

function Psalm.Colors( sColor )
	if not sColor then return end
    sColor = sColor:lower()

    return color[ sColor ]
end

function color:FromHex(hex)
    if not hex or type(hex) ~= "string" then return end
    hex = hex:gsub("#", ""):gsub("%s", "")
    if #hex == 3 then
        hex = hex:gsub("(.)", "%1%1")
    end
    if #hex ~= 6 and #hex ~= 8 then return end
    return Color(
        tonumber(hex:sub(1, 2), 16),
        tonumber(hex:sub(3, 4), 16),
        tonumber(hex:sub(5, 6), 16),
        #hex == 8 and tonumber(hex:sub(7, 8), 16) or 255
    )
end

function color:Parse(str)
    if not str then return end
    if type(str) == "table" then return str end
    str = tostring(str):lower():gsub("%s", "")

    if color[str] and type(color[str]) == "table" and color[str].r then
        return color[str]
    end

    if str:sub(1, 1) == "#" or str:match("^%x%x%x%x%x%x") or str:match("^%x%x%x$") then
        return color:FromHex(str)
    end

    local r, g, b, a = str:match("(%d+)[,;]?()(%d+)[,;]?()(%d+)[,;]?()(%d*)")
    if r then
        return Color(tonumber(r), tonumber(g), tonumber(b),
            (a and a ~= "") and tonumber(a) or 255)
    end
end

COLOR = FindMetaTable('Color')

function COLOR:ToHex(includeAlpha)
    local r, g, b = floor(self.r + 0.5), floor(self.g + 0.5), floor(self.b + 0.5)
    if includeAlpha then
        return string.format("#%02X%02X%02X%02X", r, g, b, floor((self.a or 255) + 0.5))
    end
    return string.format("#%02X%02X%02X", r, g, b)
end

function COLOR:Lerp(other, t)
    return Color(
        clamp(self.r + (other.r - self.r) * t, 0, 255),
        clamp(self.g + (other.g - self.g) * t, 0, 255),
        clamp(self.b + (other.b - self.b) * t, 0, 255),
        clamp((self.a or 255) + ((other.a or 255) - (self.a or 255)) * t, 0, 255)
    )
end

function color:Gradient(c1, c2, steps)
    steps = math.max(2, steps or 10)
    local out = {}
    for i = 1, steps do
        out[i] = c1:Lerp(c2, (i - 1) / (steps - 1))
    end
    return out
end

function color:GradientMulti(colors, steps)
    if not colors or #colors < 2 then return {} end
    steps = math.max(2, steps or 10)
    local segs = #colors - 1
    local out = {}
    for i = 1, steps do
        local t = (i - 1) / (steps - 1) * segs
        local seg = clamp(floor(t) + 1, 1, segs)
        out[i] = colors[seg]:Lerp(colors[seg + 1], t - (seg - 1))
    end
    return out
end

local function RGBToXYZ(c)
    local function lin(v)
        v = v / 255
        return v > 0.04045 and pow((v + 0.055) / 1.055, 2.4) or (v / 12.92)
    end
    local r, g, b = lin(c.r), lin(c.g), lin(c.b)
    return {
        x = r * 0.4124564 + g * 0.3575761 + b * 0.1804375,
        y = r * 0.2126729 + g * 0.7151522 + b * 0.0721750,
        z = r * 0.0193339 + g * 0.1191920 + b * 0.9503041,
    }
end

local function XYZToLab(xyz)
    local function f(t)
        return t > 0.008856 and pow(t, 1/3) or (7.787 * t + 16/116)
    end
    local fx, fy, fz = f(xyz.x / 0.95047), f(xyz.y), f(xyz.z / 1.08883)
    return { L = 116*fy - 16, A = 500*(fx - fy), B = 200*(fy - fz) }
end

function COLOR:ToLab()
    return XYZToLab(RGBToXYZ(self))
end

function COLOR:DeltaE(other)
    local a, b = self:ToLab(), other:ToLab()
    return sqrt((a.L - b.L)^2 + (a.A - b.A)^2 + (a.B - b.B)^2)
end

function COLOR:Equal(other, tolerance)
    tolerance = tolerance or 2
    return self:DeltaE(other) <= tolerance
end

function COLOR:RelativeLuminance()
    local function f(v)
        v = v / 255
        return v <= 0.03928 and v / 12.92 or pow((v + 0.055) / 1.055, 2.4)
    end
    return 0.2126*f(self.r) + 0.7152*f(self.g) + 0.0722*f(self.b)
end

function COLOR:ContrastRatio(other)
    local l1 = self:RelativeLuminance()
    local l2 = other:RelativeLuminance()
    local hi, lo = math.max(l1, l2), math.min(l1, l2)
    return (hi + 0.05) / (lo + 0.05)
end

function COLOR:WcagLevel(bg)
    local r = self:ContrastRatio(bg)
    if r >= 7   then return "AAA"
    elseif r >= 4.5 then return "AA"
    elseif r >= 3   then return "AA-large"
    else return "fail" end
end

function COLOR:GetTextColor(dark, light)
    dark  = dark  or color.black
    light = light or color.white
    return self:RelativeLuminance() > 0.179 and dark or light
end

function COLOR:PerceivedBrightness()
    return (self.r * 299 + self.g * 587 + self.b * 114) / 1000
end

function COLOR:GetTemperature()
    return (self.r - self.b) / 255
end

function COLOR:IsWarm() return self:GetTemperature() >  0.1 end
function COLOR:IsCool() return self:GetTemperature() < -0.1 end

function COLOR:IsNeutral()
    local r, g, b = self.r, self.g, self.b
    return (math.abs(r - g) < 12) and (math.abs(g - b) < 12) and (math.abs(r - b) < 12)
end

function COLOR:IsBright()
    return self:PerceivedBrightness() >= 128
end

function COLOR:IsDark() return not self:IsBright() end

function COLOR:Complementary()
    local h, s, l = self:ToHSL()
    return HSLToColor((h + 180) % 360, s, l)
end

function COLOR:Analogous(offset)
    offset = offset or 30
    local h, s, l = self:ToHSL()
    return { HSLToColor((h - offset) % 360, s, l),
             HSLToColor((h + offset) % 360, s, l) }
end

function COLOR:Triadic()
    local h, s, l = self:ToHSL()
    return { HSLToColor((h + 120) % 360, s, l),
             HSLToColor((h + 240) % 360, s, l) }
end

function COLOR:Tetradic()
    local h, s, l = self:ToHSL()
    return { HSLToColor((h +  90) % 360, s, l),
             HSLToColor((h + 180) % 360, s, l),
             HSLToColor((h + 270) % 360, s, l) }
end

function COLOR:SplitComplementary(offset)
    offset = offset or 30
    local h, s, l = self:ToHSL()
    return { HSLToColor((h + 180 - offset) % 360, s, l),
             HSLToColor((h + 180 + offset) % 360, s, l) }
end

function COLOR:GenerateHarmony(count)
    count = math.max(2, count or 5)
    local h, s, l = self:ToHSL()
    local out = { self }
    for i = 1, count - 1 do
        local nh = (h + (360 / count) * i) % 360
        local nl = clamp(l + ((i % 2 == 0) and 0.12 or -0.12), 0.08, 0.92)
        out[#out + 1] = HSLToColor(nh, s, nl)
    end
    return out
end

function COLOR:RotateHue(deg)
    local h, s, l = self:ToHSL()
    return HSLToColor((h + deg) % 360, s, l)
end

function COLOR:Saturate(amount)
    local h, s, l = self:ToHSL()
    return HSLToColor(h, clamp(s + amount, 0, 1), l)
end

function COLOR:Desaturate(amount)
    return self:Saturate(-(amount or 0.2))
end

function COLOR:AdjustBrightness(amount)
    return Color(
        clamp(self.r + amount * 255, 0, 255),
        clamp(self.g + amount * 255, 0, 255),
        clamp(self.b + amount * 255, 0, 255),
        self.a or 255)
end

function COLOR:AdjustContrast(amount)
    local f = (259 * (amount * 255 + 255)) / (255 * (259 - amount * 255))
    local function adj(v) return clamp(f * (v - 128) + 128, 0, 255) end
    return Color(adj(self.r), adj(self.g), adj(self.b), self.a or 255)
end

function COLOR:ToPastel(amount)
    amount = amount or 0.5
    local h, s, l = self:ToHSL()
    return HSLToColor(h, s * (1 - amount), clamp(l + (1 - l) * amount * 0.7, 0, 1))
end

function COLOR:ToNeon(amount)
    amount = amount or 0.5
    local h, s, l = self:ToHSL()
    return HSLToColor(h, clamp(s + amount, 0, 1), clamp(l * (1 - amount * 0.4), 0.15, 0.85))
end

function COLOR:ToVivid(amount)
    amount = amount or 0.3
    local h, s, l = self:ToHSL()
    return HSLToColor(h, clamp(s + amount, 0, 1), clamp(l, 0.35, 0.65))
end

function COLOR:ToMuted(amount)
    amount = amount or 0.3
    local h, s, l = self:ToHSL()
    return HSLToColor(h, clamp(s - amount, 0, 1), l)
end

function COLOR:WithAlpha(a)
    return Color(self.r, self.g, self.b, clamp(a, 0, 255))
end

function COLOR:Fade(t)
    return Color(self.r, self.g, self.b, clamp((self.a or 255) * t, 0, 255))
end

function COLOR:Blend(other, mode, t)
    t = t or 0.5
    mode = (mode or "normal"):lower()

    if mode == "multiply" then
        return Color(self.r * other.r / 255, self.g * other.g / 255,
                     self.b * other.b / 255, self.a or 255)
    elseif mode == "screen" then
        return Color(255 - (255 - self.r) * (255 - other.r) / 255,
                     255 - (255 - self.g) * (255 - other.g) / 255,
                     255 - (255 - self.b) * (255 - other.b) / 255,
                     self.a or 255)
    elseif mode == "add" then
        return Color(clamp(self.r + other.r, 0, 255),
                     clamp(self.g + other.g, 0, 255),
                     clamp(self.b + other.b, 0, 255), self.a or 255)
    elseif mode == "subtract" then
        return Color(clamp(self.r - other.r, 0, 255),
                     clamp(self.g - other.g, 0, 255),
                     clamp(self.b - other.b, 0, 255), self.a or 255)
    elseif mode == "difference" then
        return Color(math.abs(self.r - other.r),
                     math.abs(self.g - other.g),
                     math.abs(self.b - other.b), self.a or 255)
    elseif mode == "overlay" then
        local function f(a, b)
            a, b = a / 255, b / 255
            return (a < 0.5 and 2 * a * b or 1 - 2 * (1 - a) * (1 - b)) * 255
        end
        return Color(f(self.r, other.r), f(self.g, other.g), f(self.b, other.b), self.a or 255)
    end
    return self:Lerp(other, t)
end

function COLOR:Mult(other)
    return self:Blend(other, "multiply")
end

function color:Average(colors)
    if not colors or #colors == 0 then return Color(0, 0, 0) end
    local r, g, b, a = 0, 0, 0, 0
    for _, c in ipairs(colors) do
        r = r + c.r; g = g + c.g; b = b + c.b; a = a + (c.a or 255)
    end
    local n = #colors
    return Color(r / n, g / n, b / n, a / n)
end

function color:SortByHue(palette)
    local copy = {}
    for i, c in ipairs(palette) do
        local h = c:ToHSL()
        copy[i] = { c = c, h = h }
    end
    table.sort(copy, function(a, b) return a.h < b.h end)
    local out = {}
    for i, v in ipairs(copy) do out[i] = v.c end
    return out
end

function color:PickDistinct(count, minDelta)
    count = count or 5
    minDelta = minDelta or 25
    local out = {}
    local tries = 0
    while #out < count and tries < count * 200 do
        tries = tries + 1
        local c = Color(math.random(0, 255), math.random(0, 255), math.random(0, 255))
        local ok = true
        for _, e in ipairs(out) do
            if c:DeltaE(e) < minDelta then ok = false; break end
        end
        if ok then out[#out + 1] = c end
    end
    return out
end

function color:RandomRGB()
    return Color(math.random(0, 255), math.random(0, 255), math.random(0, 255))
end

function color:RandomHSL(sMin, sMax, lMin, lMax)
    sMin = sMin or 0.5; sMax = sMax or 1.0
    lMin = lMin or 0.35; lMax = lMax or 0.65
    return HSLToColor(
        math.random() * 360,
        sMin + math.random() * (sMax - sMin),
        lMin + math.random() * (lMax - lMin)
    )
end

function COLOR:RandomNear(tolerance)
    tolerance = tolerance or 20
    local dr = math.random(-tolerance, tolerance)
    local dg = math.random(-tolerance, tolerance)
    local db = math.random(-tolerance, tolerance)
    return Color(clamp(self.r + dr, 0, 255),
                 clamp(self.g + dg, 0, 255),
                 clamp(self.b + db, 0, 255), self.a or 255)
end

function color:FromTemperature(kelvin)
    local k = clamp(kelvin, 1000, 40000) / 100
    local r, g, b
    if k <= 66 then
        r = 255
        g = 99.4708025861 * math.log(k) - 161.1195681661
    else
        r = 329.698727446 * pow(k - 60, -0.1332047592)
        g = 288.1221695283 * pow(k - 60, -0.0755148492)
    end
    if k >= 66 then b = 255
    elseif k <= 19 then b = 0
    else b = 138.5177312231 * math.log(k - 10) - 305.0447927307 end
    return Color(clamp(r, 0, 255), clamp(g, 0, 255), clamp(b, 0, 255))
end

local BLINDNESS_MATRICES = {
    protanopia    = {{0.567, 0.433, 0}, {0.558, 0.442, 0}, {0, 0.242, 0.758}},
    protanomaly   = {{0.817, 0.183, 0}, {0.333, 0.667, 0}, {0, 0.125, 0.875}},
    deuteranopia  = {{0.625, 0.375, 0}, {0.7,   0.3,   0}, {0, 0.3,   0.7}},
    deuteranomaly = {{0.8,   0.2,   0}, {0.258, 0.742, 0}, {0, 0.142, 0.858}},
    tritanopia    = {{0.95,  0.05,  0}, {0, 0.433, 0.567}, {0, 0.475, 0.525}},
    tritanomaly   = {{0.967, 0.033, 0}, {0, 0.733, 0.267}, {0, 0.183, 0.817}},
    achromatopsia = {{0.299, 0.587, 0.114}, {0.299, 0.587, 0.114}, {0.299, 0.587, 0.114}},
}

function COLOR:SimulateBlindness(kind)
    local m = BLINDNESS_MATRICES[(kind or ""):lower()]
    if not m then return self end
    return Color(
        clamp(m[1][1]*self.r + m[1][2]*self.g + m[1][3]*self.b, 0, 255),
        clamp(m[2][1]*self.r + m[2][2]*self.g + m[2][3]*self.b, 0, 255),
        clamp(m[3][1]*self.r + m[3][2]*self.g + m[3][3]*self.b, 0, 255),
        self.a or 255)
end

function COLOR:ApproximateName()
    local best, bestD
    for k, v in pairs(color) do
        if type(v) == "table" and v.r and v.g and v.b then
            local d = self:DeltaE(v)
            if not bestD or d < bestD then
                best, bestD = k, d
            end
        end
    end
    return best, bestD
end

function COLOR:Pulse(speed, amount, time)
    speed  = speed  or 1
    amount = amount or 0.3
    time   = time   or RealTime()
    local h, s, l = self:ToHSL()
    local wobble = sin(time * math.pi * 2 * speed) * 0.5 + 0.5
    return HSLToColor(h, s, clamp(l + (wobble - 0.5) * amount, 0.02, 0.98))
end

function COLOR:ToHSV()
    local r, g, b = self.r / 255, self.g / 255, self.b / 255
    local mx, mn = math.max(r, g, b), math.min(r, g, b)
    local d = mx - mn
    local h
    if d == 0 then h = 0
    elseif mx == r then h = 60 * (((g - b) / d) % 6)
    elseif mx == g then h = 60 * ((b - r) / d + 2)
    else h = 60 * ((r - g) / d + 4) end
    return h, (mx == 0 and 0 or d / mx), mx
end

function HSVToColor(h, s, v)
    h = h % 360
    local c = v * s
    local x = c * (1 - math.abs((h / 60) % 2 - 1))
    local m = v - c
    local r, g, b
    if     h <  60 then r, g, b = c, x, 0
    elseif h < 120 then r, g, b = x, c, 0
    elseif h < 180 then r, g, b = 0, c, x
    elseif h < 240 then r, g, b = 0, x, c
    elseif h < 300 then r, g, b = x, 0, c
    else               r, g, b = c, 0, x end
    return Color(clamp((r + m) * 255, 0, 255),
                 clamp((g + m) * 255, 0, 255),
                 clamp((b + m) * 255, 0, 255))
end