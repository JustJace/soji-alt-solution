-- Drawing helpers and palette (Soji family style).
local _, ns = ...
local S = {}
ns.Skin = S

local WHITE = "Interface\\Buttons\\WHITE8X8"
S.FONT = STANDARD_TEXT_FONT

S.c = {
  bg = { 0.07, 0.08, 0.10, 0.97 }, off = { 0.10, 0.11, 0.14, 1 },
  text = { 0.92, 0.94, 0.96 }, dim = { 0.50, 0.55, 0.62 },
  on = { 0.30, 0.85, 0.50 },            -- green: ready
  accent = { 0.66, 0.55, 0.96 },        -- violet title rule
  gold = { 0.92, 0.80, 0.48 },
  warn = { 0.95, 0.80, 0.35 },
  rested = { 0.35, 0.60, 1.00 },
}

function S.tex(parent, layer, c, blend)
  local t = parent:CreateTexture(nil, layer or "BACKGROUND")
  t:SetTexture(WHITE)
  if c then t:SetVertexColor(c[1], c[2], c[3], c[4] or 1) end
  if blend then t:SetBlendMode(blend) end
  return t
end

function S.text(parent, size, c, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  if not fs:SetFont(S.FONT, size or 11, "") then fs:SetFont("Fonts\\FRIZQT__.TTF", size or 11, "") end
  c = c or S.c.text
  fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  return fs
end

-- Four-sided outline; sides are inset by the thickness so corners are painted once.
function S.outline(f, th, c, layer)
  th = th or 1
  local o = { t = {} }
  local function mk(p1, p2, horizontal, dy)
    local x = S.tex(f, layer or "BORDER", c)
    x:SetPoint(p1, f, p1, 0, dy or 0); x:SetPoint(p2, f, p2, 0, -(dy or 0))
    if horizontal then x:SetHeight(th) else x:SetWidth(th) end
    o.t[#o.t + 1] = x
  end
  mk("TOPLEFT", "TOPRIGHT", true); mk("BOTTOMLEFT", "BOTTOMRIGHT", true)
  mk("TOPLEFT", "BOTTOMLEFT", false, -th); mk("TOPRIGHT", "BOTTOMRIGHT", false, -th)
  function o.Set(self, r, g, b, a) for _, x in ipairs(self.t) do x:SetVertexColor(r, g, b, a or 1) end end
  return o
end

-- Horizontal fade of one colour from alpha a1 (left) to a2 (right).
function S.gradient(t, r, g, b, a1, a2)
  t:SetTexture(WHITE); t:SetVertexColor(1, 1, 1, 1)
  local ok = CreateColor and pcall(t.SetGradient, t, "HORIZONTAL", CreateColor(r, g, b, a1), CreateColor(r, g, b, a2))
  if not ok then t:SetVertexColor(r, g, b, math.max(a1, a2) * 0.5) end
end

function S.lift(x, keep) return x * keep + (1 - keep) end

S.GLYPH = "Interface/AddOns/SojisAltSolution/media/icon.tga" -- forward slashes on purpose
function S.logo(parent, size, c)
  local t = parent:CreateTexture(nil, "OVERLAY")
  t:SetTexture(S.GLYPH); t:SetSize(size, size)
  t:SetVertexColor(c[1], c[2], c[3], 1)
  return t
end

function S.button(parent, w, h, label, size)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.bg = S.tex(b, "BACKGROUND", S.c.off); b.bg:SetAllPoints()
  S.tex(b, "HIGHLIGHT", { 1, 1, 1, 0.08 }):SetAllPoints()
  b.label = S.text(b, size or 11, S.c.text, "CENTER")
  b.label:SetPoint("CENTER"); b.label:SetText(label or "")
  function b.SetState(self, state, col)
    col = col or S.c.on
    if state == "on" then
      self.bg:SetVertexColor(col[1], col[2], col[3], 0.20)
      self.label:SetTextColor(S.lift(col[1], 0.7), S.lift(col[2], 0.7), S.lift(col[3], 0.7))
    else
      self.bg:SetVertexColor(S.c.off[1], S.c.off[2], S.c.off[3], 1)
      self.label:SetTextColor(S.c.dim[1], S.c.dim[2], S.c.dim[3])
    end
  end
  return b
end

local CLASS_CIRCLES = "Interface\\TargetingFrame\\UI-Classes-Circles"
function S.classIcon(t, classFile)
  local atlas = classFile and ("classicon-" .. classFile:lower())
  if atlas and t.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
    t:SetTexCoord(0, 1, 0, 1)
    t:SetAtlas(atlas)
    return
  end
  local c = classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile]
  if c then
    t:SetTexture(CLASS_CIRCLES)
    t:SetTexCoord(c[1], c[2], c[3], c[4])
  else
    t:SetTexture(WHITE)
    t:SetTexCoord(0, 1, 0, 1)
  end
end

function S.classColor(classFile)
  local c = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
  if c then return c.r, c.g, c.b end
  return 0.92, 0.94, 0.96
end
