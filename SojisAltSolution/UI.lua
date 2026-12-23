-- The window: one line per character, told with pictograms and bars. No column headers or labels;
-- tooltips carry the words.
local _, ns = ...
local S, Calc = ns.Skin, ns.Calc
local c = S.c
local K = {}
ns.Kit = K

local I = "Interface\\Icons\\"
local PROF = { [171] = "Trade_Alchemy", [197] = "Trade_Tailoring", [165] = "Trade_LeatherWorking",
  [393] = "INV_Misc_Pelt_Wolf_01", [182] = "Trade_Herbalism", [186] = "Trade_Mining",
  [164] = "Trade_BlackSmithing", [333] = "Trade_Engraving", [202] = "Trade_Engineering" }
local CD = { study = "INV_Misc_Book_08", mooncloth = "INV_Fabric_MoonRag_01", transmute = "INV_Misc_StoneTablet_05",
  essence = "Spell_Nature_Acid_01", salt = "INV_Egg_05" }
-- used until the game reports a craft's real duration
local USUAL = { study = 23 * 3600, salt = 71 * 3600, mooncloth = 95 * 3600, transmute = 47 * 3600, essence = 23 * 3600 }
local COIN = "Interface\\MoneyFrame\\UI-"
local MEDIA = "Interface/AddOns/SojisAltSolution/media/"
local ORDER = { transmute = 1, essence = 2, mooncloth = 3, salt = 4 }
-- Gathering goes in the left profession slot, crafting in the right. The numbers fix the order within
-- each kind (alphabetical), for characters with two of one.
local GATHER = { [182] = 1, [186] = 2, [393] = 3 } -- herbalism, mining, skinning
local CRAFT = { [171] = 11, [164] = 12, [333] = 13, [202] = 14, [165] = 15, [197] = 16 } -- alch, BS, ench, eng, LW, tailor
local function profRank(p) return GATHER[p.line] or CRAFT[p.line] or 99 end
local function profSlots(profs)
  local list = {}
  for i, p in ipairs(profs) do list[i] = p end
  table.sort(list, function(a, b)
    local x, y = profRank(a), profRank(b)
    if x ~= y then return x < y end
    return (a.name or "") < (b.name or "")
  end)
  -- a lone crafting profession still belongs on the right
  if #list == 1 and not GATHER[list[1].line] then return { nil, list[1] } end
  return list
end
K.XP = { 0.58, 0.36, 0.93 }   -- the game's XP purple
K.REST = { 0.25, 0.55, 1.00 } -- and its rested blue

local function tip(owner, title, lines, r, g, b)
  GameTooltip:SetOwner(owner, "ANCHOR_TOP")
  GameTooltip:AddLine(title, r or 1, g or 1, b or 1)
  for _, l in ipairs(lines or {}) do GameTooltip:AddLine(l, c.dim[1], c.dim[2], c.dim[3]) end
  GameTooltip:Show()
end

-- How many UI units one screen pixel is, at this frame's scale.
local function pixel(f)
  local _, height = GetPhysicalScreenSize()
  return 768 / height / f:GetEffectiveScale()
end

-- A square game icon with its border trimmed
function K.icon(parent, size)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(size, size)
  f.tex = f:CreateTexture(nil, "ARTWORK")
  f.tex:SetAllPoints()
  f.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  f.edge = S.outline(f, 1, { 0, 0, 0, 0.9 }, "OVERLAY")
  return f
end

-- Class crest with the level on a tag. Max level turns the tag and ring gold.
function K.crest(parent, size, font)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(size, size)
  f.tex = f:CreateTexture(nil, "ARTWORK")
  f.tex:SetPoint("TOPLEFT", 2, -2); f.tex:SetPoint("BOTTOMRIGHT", -2, 2)
  f.ring = S.outline(f, 2, { 1, 1, 1, 0.3 }, "OVERLAY")
  local tag = CreateFrame("Frame", nil, f)
  tag:SetSize(math.floor(font * 1.9), font + 4)
  tag:SetPoint("BOTTOMLEFT", -7, -5)
  tag:SetFrameLevel(f:GetFrameLevel() + 2)
  tag.bg = S.tex(tag, "BACKGROUND", { 0.04, 0.05, 0.07, 0.95 }); tag.bg:SetAllPoints()
  tag.edge = S.outline(tag, 1, { 1, 1, 1, 0.25 })
  tag.text = S.text(tag, font, c.gold, "CENTER")
  tag.text:SetPoint("CENTER", 0, 0)
  function f:Set(rec, maxed)
    S.classIcon(self.tex, rec.class)
    local r, g, b = S.classColor(rec.class)
    if maxed then
      self.ring:Set(c.gold[1], c.gold[2], c.gold[3], 1)
      tag.bg:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], 1)
      tag.text:SetTextColor(0.08, 0.07, 0.03)
      tag.edge:Set(0, 0, 0, 1)
    else
      self.ring:Set(r, g, b, 1)
      tag.bg:SetVertexColor(0.04, 0.05, 0.07, 0.95)
      tag.text:SetTextColor(1, 1, 1)
      tag.edge:Set(1, 1, 1, 0.25)
    end
    tag.text:SetText(rec.level or "?")
  end
  return f
end

-- "MAX LEVEL" engraved into the row: a warm dark cut with a soft gold lip below.
-- Nothing moves; a finished character shouldn't pull the eye.
local ENGRAVE_SIZE = 12
function K.engraved(parent, words)
  local f = CreateFrame("Frame", nil, parent)
  local function letters(layer, sub, y, r, g, b, a)
    local t = f:CreateFontString(nil, layer, nil, sub)
    if not t:SetFont(S.FONT, ENGRAVE_SIZE, "") then t:SetFont("Fonts\\FRIZQT__.TTF", ENGRAVE_SIZE, "") end
    t:SetPoint("CENTER", f, "CENTER", 0, y)
    t:SetTextColor(r, g, b, a)
    t:SetText(words)
  end
  letters("BORDER", 0, 1, 0, 0, 0, 1)                -- the cut's shaded upper edge
  letters("BORDER", 1, -1, 0.55,0.49,0.34,0.45)   -- a soft gold glint on its lower one
  letters("ARTWORK", 0, 0, 0.20,0.17,0.11,1)   -- the floor of the cut, a warm dark
  return f
end

-- The XP bar as 20 chunks side by side, like the game's 20 notches, each with a window in it.
-- Only the windows fill: earned, then rested ahead of it, part way when the XP ends inside
-- one. Underneath, a thin strip carries on where the bar runs out: its two halves are the next level
-- and the one after, filled with whatever rested spills past this level. Rested tops out at 180% of
-- a level, so the strip never needs a third.
--
-- The colours come from the game's XP bar: a hairline frame in a muted cool grey,
-- and flat fills with no shading. It is all flat blocks placed in whole SCREEN pixels, so every chunk comes out
-- identical and sharp at any UI scale.
local function rgb(hex, a)
  return { math.floor(hex / 65536) / 255, math.floor(hex / 256) % 256 / 255, hex % 256 / 255, a or 1 }
end
local STRIP = rgb(0x2F4FC0)        -- rested past this level: a thin line, so brighter than NAVY
local EDGE = rgb(0x3A3F4C)         -- cool grey: sits with both blues, lighter than navy or empty
-- as the game does it: earned XP is purple, or light blue while there is any rested XP, with how far
-- the rested reaches in a very dark blue ahead of it
local PURPLE, BLUE, NAVY = rgb(0x9851A6), rgb(0x3B5EF3), rgb(0x1C2441)
function K.xpBar(parent, w, h, reserveH)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(w, h + reserveH + 2)
  local nominal = w
  local function block(layer, sub, color)
    local t = S.tex(f, layer, color)
    t:SetDrawLayer(layer, sub)
    return t
  end
  local frame = { base = block("BACKGROUND", 0, EDGE) }
  frame.all = { frame.base }
  local segs = {}
  for i = 1, 20 do
    local t = {
      back = block("BACKGROUND", 4, { 0.03, 0.03, 0.05, 1 }),
      rest = block("BORDER", 0, NAVY),
      fill = block("ARTWORK", 0, PURPLE),
    }
    segs[i] = t
  end
  f.segs = segs
  local halves = {}
  for i = 1, 2 do halves[i] = block("BACKGROUND", 4, { 0.03, 0.03, 0.05, 1 }) end
  local stripFrame = block("BACKGROUND", 0, EDGE)
  local res = block("ARTWORK", 0, STRIP)
  local split = block("ARTWORK", 1, EDGE)
  -- stands in for the whole bar at max level
  local maxed = K.engraved(f, "MAX LEVEL")
  maxed:Hide()
  local textFrame = CreateFrame("Frame", nil, f)
  f.text = S.text(textFrame, 10, { 1, 1, 1 }, "CENTER")
  f.text:SetPoint("CENTER", 0, 0)
  f.text:SetFont(S.FONT, 10, "OUTLINE") -- it sits across the cells

  local g = {}      -- the sizes, in screen pixels
  local px, dx, dy  -- one screen pixel, and how far our corner sits from a whole one
  local seen        -- where we were when last laid out

  -- x, y (downwards), width and height in whole screen pixels
  local function place(t, x, y, width, height)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", f, "TOPLEFT", dx + x * px, dy - y * px)
    t:SetSize(width * px, height * px)
  end
  local function round(v) return math.floor(v + 0.5) end

  local function snap()
    px = pixel(f)
    local left, top = f:GetLeft(), f:GetTop()
    seen = left and (left .. ":" .. top .. ":" .. px)
    dx = left and (round(left / px) * px - left) or 0
    dy = top and (round(top / px) * px - top) or 0
    g.step = math.max(5, round(nominal / 20 / px))
        g.line = math.max(1, round(0.6 / px))
    g.sep = g.line                        -- between windows
    g.rim = g.line                        -- around the bar
    g.ww = g.step - g.sep
    g.wh = g.ww                           -- square windows; they set the height of the bar
    g.h = g.wh + 2 * g.rim
    g.all = g.step * 20 - g.sep + 2 * g.rim
    g.strip = math.max(2, round(reserveH / px))
    f:SetSize(g.all * px, (g.h + g.strip + g.line) * px)
    textFrame:SetSize(g.all * px, g.h * px); textFrame:ClearAllPoints(); textFrame:SetPoint("TOPLEFT", dx, dy)

    place(frame.base, 0, 0, g.all, g.h)

    for i, t in ipairs(segs) do
      local x = g.step * (i - 1) + g.rim
      place(t.back, x, g.rim, g.ww, g.wh)
      t.x = x
    end
    local mid = g.rim + g.step * 10 - g.sep -- between the 10th and 11th windows
    place(stripFrame, 0, g.h, g.all, g.strip + g.line)
    place(halves[1], g.rim, g.h, mid - g.rim, g.strip)
    place(halves[2], mid + g.sep, g.h, g.all - g.rim - mid - g.sep, g.strip)
    place(split, mid, g.h, g.sep, g.strip)
  end

  -- the left part of a window, to the nearest pixel
  local function upTo(tex, x, part)
    local width = round(g.ww * math.max(0, math.min(1, part)))
    if width < 1 then tex:Hide() return end
    place(tex, x, g.rim, width, g.wh); tex:Show()
  end

  local shown
  local function paint()
    local d = shown
    if not d then return end
    local earned = d.maxed and 0 or d.frac * 20
    local rested = d.maxed and 0 or math.min(1, d.frac + d.rested) * 20
    maxed:SetShown(d.maxed)
    maxed:ClearAllPoints(); maxed:SetAllPoints(f) -- level with the name: there is no strip under it
    for _, t in ipairs(frame.all) do t:SetShown(not d.maxed) end
    for _, t in ipairs(segs) do
      t.back:SetShown(not d.maxed)
    end
    local col = d.rested > 0 and BLUE or PURPLE
    for i, t in ipairs(segs) do
      t.fill:SetVertexColor(col[1], col[2], col[3], 1)
      upTo(t.fill, t.x, earned - (i - 1))
      upTo(t.rest, t.x, rested - (i - 1))
    end
    for _, t in ipairs(halves) do t:SetShown(not d.maxed) end
    stripFrame:SetShown(not d.maxed); split:SetShown(not d.maxed)
    res:Hide()
    if d.maxed then return end
    local over = math.max(0, d.frac + d.rested - 1) -- levels of rested past the end of this one
    local width = round((g.all - 2 * g.rim) * math.min(1, over / 2))
    if width >= 1 then place(res, g.rim, g.h, width, g.strip); res:Show() end
  end

  f.Snap = snap
  function f:Set(d)
    shown = d
    snap(); paint()
    self.text:SetText(d.maxed and "" or (math.floor(d.frac * 100) .. "%"))
  end
  -- the window can move (drag, slide, resize) after a fill, which changes where the pixels fall
  f:SetScript("OnUpdate", function()
    local left, top = f:GetLeft(), f:GetTop()
    if left and seen ~= left .. ":" .. top .. ":" .. pixel(f) then snap(); paint() end
  end)
  return f
end

-- Profession: clean icon, a gold skill bar under it, the number under that.
function K.prof(parent, size)
  local f = K.icon(parent, size)
  local barBg = S.tex(f, "BACKGROUND", { 0, 0, 0, 0.7 })
  barBg:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -1); barBg:SetSize(size, 3)
  local bar = S.tex(f, "ARTWORK", c.gold)
  bar:SetPoint("TOPLEFT", barBg, "TOPLEFT")
  local num = S.text(f, 9, c.dim, "CENTER")
  num:SetPoint("TOP", f, "BOTTOM", 0, -5)
  function f:Set(p)
    self:SetShown(p ~= nil)
    if not p then return end
    self.tex:SetTexture(PROF[p.line] and (I .. PROF[p.line]) or p.icon or (I .. "INV_Misc_QuestionMark"))
    num:SetText(p.skill or 0)
    bar:SetSize(math.max(1, size * math.min(1, (p.skill or 0) / math.max(1, p.max or 300))), 3)
  end
  return f
end

-- Cooldown, laid out like the professions beside it: the craft's icon, a bar under it that counts
-- down, the time under that. Ready = green frame and a full green bar. Never checked = dim with "?".
function K.cooldown(parent, size)
  local f = K.icon(parent, size)
  local barBg = S.tex(f, "BACKGROUND", { 0, 0, 0, 0.7 })
  barBg:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -1); barBg:SetSize(size, 3)
  local bar = S.tex(f, "ARTWORK", c.warn)
  bar:SetPoint("TOPLEFT", barBg, "TOPLEFT")
  local under = S.text(f, 9, c.warn, "CENTER")
  under:SetPoint("TOP", f, "BOTTOM", 0, -5)
  local q = S.text(f, 12, c.text, "CENTER"); q:SetPoint("CENTER")
  function f:Set(cd)
    self:SetShown(cd ~= nil)
    if not cd then return end
    self.tex:SetTexture(cd.icon or (CD[cd.slot] and (I .. CD[cd.slot])) or (I .. "INV_Misc_QuestionMark"))
    local left = cd.left
    self.tex:SetDesaturated(not left)
    local shade = (left == 0) and 1 or 0.7
    self.tex:SetVertexColor(shade, shade, shade, 1)
    self.tex:SetAlpha(left and 1 or 0.4)
    q:SetText(left and "" or "?")
    under:SetText((left and left > 0) and Calc.Countdown(left) or "")
    local frac, col = 0, c.warn
    if left == 0 then
      frac, col = 1, c.on
      self.edge:Set(c.on[1], c.on[2], c.on[3], 1)
    else
      if left then
        local total = cd.dur or USUAL[cd.slot]
        frac = total and math.min(1, left / total) or 1
      end
      self.edge:Set(0, 0, 0, 0.9)
    end
    bar:SetVertexColor(col[1], col[2], col[3], 1)
    bar:SetShown(frac > 0)
    bar:SetSize(math.max(1, size * frac), 3)
  end
  return f
end

-- Climbing Z's: they logged off somewhere rested XP builds at full speed. Moves the way the game's
-- portrait does it, at half the pace: a small Z fades in low, drifts up and grows, two follow, all
-- fade together. Positions are on a 64 square: x, y and width of where each Z comes to rest.
local Z_CYCLE = 3
local Z_REST = { { 47.5, 16.5, 27, 0 }, { 27.5, 36.5, 21, 0.22 }, { 11, 53, 16, 0.44 } } -- and when it sets off
local Z_FROM = Z_REST[3]
function K.zzz(parent, size)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(size, size)
  local zs, unit = {}, size / 64
  for i = 1, 3 do
    local t = f:CreateTexture(nil, "ARTWORK", nil, 4 - i)
    t:SetTexture(MEDIA .. "z.tga")
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end -- or it judders
    zs[i] = t
  end
  local function move()
    local p = (GetTime() % Z_CYCLE) / Z_CYCLE -- off the clock, so every row snores in step
    local fade = p > 0.85 and (1 - p) / 0.15 or 1
    for i, t in ipairs(zs) do
      local rest = Z_REST[i]
      local age = p - rest[4]
      if age <= 0 then
        t:SetAlpha(0)
      else
        local k = 1 - (1 - math.min(1, age / 0.44)) ^ 2
        local x = Z_FROM[1] + (rest[1] - Z_FROM[1]) * k
        local y = Z_FROM[2] + (rest[2] - Z_FROM[2]) * k
        local w = (Z_FROM[3] + (rest[3] - Z_FROM[3]) * k) * 64 / 50 * unit -- the art has a rim around it
        t:SetSize(w, w)
        t:ClearAllPoints(); t:SetPoint("CENTER", f, "TOPLEFT", x * unit, -y * unit)
        t:SetAlpha(math.min(1, age / 0.12) * fade)
      end
    end
  end
  f:SetScript("OnUpdate", move)
  f:SetScript("OnShow", move)
  move()
  return f
end

-- Time played: our own hourglass.
function K.hourglass(parent, size)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetTexture(MEDIA .. "hourglass.tga")
  t:SetSize(size, size)
  t:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], 0.85)
  return t
end

-- Money the way the game writes it: gold, silver and copper, each a number and its coin. Each kind
-- keeps its own sub-column, so the coins line up down the window and under the header total.
local COINS = { "Gold", "Silver", "Copper" }
local COIN_W, COIN_PAD, COIN_GAP = 11, 1, 2 -- tighter than between columns: one amount

-- how wide the whole column is, given the widest number of each kind (0 = nobody has that much)
local function moneyWidth(nums)
  local w = -COIN_GAP
  for i = 1, 3 do
    if nums[i] > 0 then w = w + nums[i] + COIN_PAD + COIN_W + COIN_GAP end
  end
  return math.max(0, w)
end

function K.purse(parent, font)
  local p, parts = {}, {}
  for i, kind in ipairs(COINS) do
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(COIN_W, COIN_W)
    icon:SetTexture(COIN .. kind .. "Icon")
    local text = S.text(parent, font, c.text, "RIGHT")
    text:SetPoint("RIGHT", icon, "LEFT", -COIN_PAD, 0)
    parts[i] = { icon = icon, text = text }
  end
  -- right = the column's right edge, measured from `point` of the parent
  function p:Place(point, right, y, nums)
    local x = right
    for i = 3, 1, -1 do
      local part = parts[i]
      part.icon:ClearAllPoints(); part.icon:SetPoint("RIGHT", parent, point, x, y)
      if nums[i] > 0 then x = x - (nums[i] + COIN_PAD + COIN_W + COIN_GAP) end
    end
    self.left = x + COIN_GAP
  end
  function p:Set(copper)
    local amounts = copper and { Calc.Split(copper) }
    for i = 1, 3 do
      local part = parts[i]
      local show = amounts and (i == 3 or copper >= (i == 1 and 10000 or 100))
      part.icon:SetShown(show and true or false)
      if not show then
        part.text:SetText((not copper and i == 3) and "-" or "")
      elseif i == 1 then
        part.text:SetText(Calc.Commas(amounts[1]))
      else -- two digits once there is something bigger to its left
        part.text:SetText(copper >= (i == 2 and 10000 or 100) and ("%02d"):format(amounts[i]) or amounts[i])
      end
    end
  end
  p.parts = parts
  return p
end

-- Undermine Reals: the game's currency icon, cut to a circle round its front coin so the black
-- square behind it goes.
function K.realIcon(parent, size)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetSize(size, size)
  t:SetTexCoord(0.07, 0.76, 0.15, 0.96)
  local mask = parent:CreateMaskTexture()
  mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  mask:SetAllPoints(t)
  t:AddMaskTexture(mask)
  return t
end

function K.setReals(text, icon, n)
  icon:SetShown(n ~= nil)
  text:SetText(n and Calc.Commas(n) or "-")
  if n then icon:SetTexture(ns.db.realIcon or (I .. "INV_Misc_Coin_16")) end
end

-- Everything a layout needs about one character.
function K.data(k)
  local rec, t = ns.db.chars[k], ns.Now()
  local online = k == ns.CurrentKey()
  local maxed = (rec.level or 0) >= ns.MaxLevel()
  local xpMax = rec.xpMax or 0
  local rested = Calc.Rested(rec, t, online)
  local r, g, b = S.classColor(rec.class)
  local d = { key = k, rec = rec, online = online, maxed = maxed, r = r, g = g, b = b,
    name = ns.ShortName(k), frac = xpMax > 0 and math.min(1, (rec.xp or 0) / xpMax) or 0,
    rested = rested or 0,
    age = (not online and rec.seen) and (Calc.Short(t - rec.seen) .. " ago") or "",
    played = rec.played and Calc.Short(rec.played) or "-", cds = {}, profs = profSlots(rec.profs) }
  local levelling = not maxed and xpMax > 0
  d.restText = levelling and (math.floor(d.rested * 100 + 0.5) .. "%") or ""
  if levelling then d.untilFull = Calc.UntilFull(rec, d.rested) end
  d.fullText = not d.untilFull and "" or (d.untilFull == 0 and "full" or Calc.DaysHours(d.untilFull))
  for slot, cd in pairs(rec.cds) do
    local item = { slot = slot, name = cd.name, left = Calc.Remaining(cd, t), dur = cd.dur, icon = cd.icon }
    if slot == "study" then d.study = item else d.cds[#d.cds + 1] = item end
  end
  table.sort(d.cds, function(a, b2)
    local x, y = ORDER[a.slot] or 9, ORDER[b2.slot] or 9
    if x ~= y then return x < y end
    return a.slot < b2.slot
  end)
  return d
end

-- Each of these parts of a row explains itself; nothing else has a tooltip. A function returns the
-- title and lines for the character it is given, or nothing when there is nothing to say.
function K.xpTip(d)
  local rec = d.rec
  if d.maxed or not (rec.xp and rec.xpMax) then return end
  return Calc.Commas(rec.xp) .. " / " .. Calc.Commas(rec.xpMax) .. " XP"
end

function K.rankTip(d)
  local rank = d.rec.pvp or 0
  if rank == 0 then return end
  if not d.rec.pvpTitle then return "Rank " .. rank end
  return d.rec.pvpTitle, { "Rank " .. rank }
end

function K.placeTip(d)
  local zone, sub = d.rec.zone, d.rec.sub or ""
  if not zone then return end
  if sub == "" or sub == zone then return zone end
  return sub .. ", " .. zone
end

function K.playedTip(d)
  if d.rec.played then return Calc.Played(d.rec.played) .. " played" end
end

-- makes `region` show what `say` returns for the row's character
function K.hover(region, row, say)
  region:EnableMouse(true)
  region:SetScript("OnEnter", function(self)
    local d = row.data
    if not d then return end
    local title, lines = say(d)
    if title then tip(self, title, lines) end
  end)
  region:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return region
end

-- Show/hide mode only: an open green eye = on the list, a struck grey one = left off it.
function K.eye(cell)
  local b = CreateFrame("Button", nil, cell)
  b:SetSize(16, 16)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints()
  local glow = b:CreateTexture(nil, "HIGHLIGHT"); glow:SetAllPoints(); glow:SetBlendMode("ADD")
  b:SetScript("OnClick", function()
    GameTooltip:Hide()
    local d = cell.data
    if d then ns.SetHidden(d.key, not d.rec.hidden) end
  end)
  b:SetScript("OnEnter", function(self)
    local d = cell.data
    if d then tip(self, d.rec.hidden and "Show this character" or "Hide this character") end
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  function b:Set(hidden)
    local art = MEDIA .. (hidden and "eye_hide.tga" or "eye_show.tga")
    self.icon:SetTexture(art); glow:SetTexture(art)
    local col = hidden and c.dim or c.on
    self.icon:SetVertexColor(col[1], col[2], col[3], 1)
  end
  return b
end

---------------------------------------------------------------- window shell
-- o = { h, gap, pad, make(row), measure(datas, width(size, text), totals) -> columns,
--       layout(row, columns) -> width, marks, fill(row, data) }
-- marks = where the row's coin ends and hourglass starts, so the header totals can sit above them
function K.shell(o)
  local UI, frame, cells, offset, meters = {}, nil, {}, 0, {}
  local managing = false -- show/hide mode: everyone listed, each with an eye. Never saved.
  -- Entering and leaving that mode slides the panel to its new size over SLIDE seconds, clipping the
  -- rows so the eye column comes out from under the edge. SLIDE = 0 turns it off.
  local SLIDE, slide, goalW, goalH = 0.18, nil, 0, 0
  local function endSlide()
    slide = nil
    frame:SetScript("OnUpdate", nil)
    frame:SetClipsChildren(false)
  end
  local TITLE_H, FOOT_H = 34, 10
  ns.UI = UI

  -- The title bar buttons and the corner they hang from are kept on whole screen pixels. Off the grid,
  -- the same button can round a pixel wider from one redraw to the next.
  local function snap()
    local px = pixel(frame)
    local function whole(v) return math.floor(v / px + 0.5) * px end
    local right, top = frame:GetRight(), frame:GetTop()
    if right and top then -- held by the top right, so resizing never moves the buttons
      frame:ClearAllPoints(); frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", whole(right), whole(top))
    end
    local size, gap = whole(22), whole(4)
    for _, b in ipairs({ frame.close, frame.mini, frame.eyeBtn }) do b:SetSize(size, size) end
    frame.close:ClearAllPoints(); frame.close:SetPoint("TOPRIGHT", -whole(8), -whole(6))
    frame.mini:ClearAllPoints(); frame.mini:SetPoint("RIGHT", frame.close, "LEFT", -gap, 0)
    frame.eyeBtn:ClearAllPoints(); frame.eyeBtn:SetPoint("RIGHT", frame.mini, "LEFT", -gap, 0)
  end

  local function refresh()
    local db = ns.db
    local list = ns.List(managing)
    local maxRows = math.max(2, math.floor((UIParent:GetHeight() - TITLE_H - FOOT_H - 60) / (o.h + o.gap)))
    offset = math.max(0, math.min(offset, #list - maxRows))
    local n = math.min(#list - offset, maxRows)

    -- every column is as wide as its widest entry, taken over the whole list so scrolling can't jiggle it
    local datas = {}
    for i, k in ipairs(list) do datas[i] = K.data(k) end
    local played, money, reals = 0, 0, 0
    for _, k in ipairs(ns.List(true)) do
      local have = db.chars[k].reals or 0
      reals = db.realShared and math.max(reals, have) or (reals + have)
      played = played + (db.chars[k].played or 0)
      money = money + (db.chars[k].money or 0)
    end
    local totals = { money = money, played = played > 0 and Calc.Short(played) or "-", reals = Calc.Commas(reals) }
    local columns = o.measure(datas, function(size, text)
      local m = meters[size]
      if not m then m = S.text(frame, size); m:Hide(); meters[size] = m end
      m:SetText(text)
      return math.ceil(m:GetStringWidth())
    end, totals)
    columns.manage = managing
    columns.eyes = managing or slide ~= nil -- still there while they slide away

    local width, marks = 0, nil
    for i = 1, n do
      if not cells[i] then
        local cell = CreateFrame("Frame", nil, frame)
        cell:SetHeight(o.h)
        cell:SetPoint("TOPLEFT", o.pad, -(TITLE_H + o.pad + (i - 1) * (o.h + o.gap)))
        o.make(cell)
        cells[i] = cell
      end
      width, marks = o.layout(cells[i], columns)
      -- scale first: the bars measure themselves in screen pixels when filled
      if i == 1 then frame:SetScale(math.min(1, math.max(0.5, (UIParent:GetWidth() - 40) / (o.pad * 2 + width)))) end
      cells[i]:SetWidth(width)
      local d = datas[i + offset]
      cells[i].data = d
      o.fill(cells[i], d)
      cells[i]:SetAlpha(d.rec.hidden and 0.5 or 1)
      cells[i]:Show()
    end
    for i = n + 1, #cells do cells[i]:Hide() end
    if not marks then width, marks = 640, { coin = 420, real = 472, glass = 490, nums = { 28, 14, 14 } } end -- everyone hidden
    frame.purse:Place("TOPLEFT", o.pad + marks.coin, -TITLE_H / 2, marks.nums)
    frame.glass:ClearAllPoints(); frame.glass:SetPoint("LEFT", frame, "TOPLEFT", o.pad + marks.glass, -TITLE_H / 2)
    frame.realIcon:ClearAllPoints(); frame.realIcon:SetPoint("RIGHT", frame, "TOPLEFT", o.pad + marks.real, -TITLE_H / 2)
    K.setReals(frame.reals, frame.realIcon, reals)
    frame.total:SetText(totals.played)
    frame.purse:Set(money)
    frame.ready:ClearAllPoints(); frame.ready:SetPoint("RIGHT", frame, "TOPLEFT", frame.purse.left - 14, -TITLE_H / 2)
    goalW, goalH = o.pad * 2 + width,
      TITLE_H + o.pad + math.max(1, n) * (o.h + o.gap) - o.gap + FOOT_H
    if not slide then frame:SetSize(goalW, goalH); snap() end

    frame.more:SetText(n < #list and ((offset + 1) .. "-" .. (offset + n) .. " / " .. #list) or "")
    local ready = ns.CooldownSummary().ready
    frame.ready:SetText(ready > 0 and (ready .. " ready") or "")
    frame.eyeBtn:SetState(managing and "on" or "off")
    local col = managing and c.on or c.text
    frame.eyeBtn.icon:SetVertexColor(col[1], col[2], col[3], 1)
  end

  function UI.Build()
    if frame then return end
    frame = CreateFrame("Frame", "SASFrame", UIParent)
    frame:SetSize(400, 200)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true); frame:SetMovable(true); frame:EnableMouse(true)
    frame:Hide()
    tinsert(UISpecialFrames, "SASFrame")
    local p = ns.db.pos
    if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else frame:SetPoint("CENTER") end
    S.tex(frame, "BACKGROUND", c.bg):SetAllPoints()
    S.outline(frame, 1, { 1, 1, 1, 0.12 })
    local rule = S.tex(frame, "ARTWORK", c.accent)
    rule:SetPoint("TOPLEFT", 0, -TITLE_H); rule:SetPoint("TOPRIGHT", 0, -TITLE_H); rule:SetHeight(1)
    S.logo(frame, 22, c.on):SetPoint("LEFT", frame, "TOPLEFT", 10, -TITLE_H / 2)
    local title = S.text(frame, 14, c.text)
    title:SetPoint("LEFT", frame, "TOPLEFT", 36, -TITLE_H / 2)
    title:SetText("Soji's Alt Solution")
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetPoint("TOPLEFT"); bar:SetPoint("TOPRIGHT", -92, 0); bar:SetHeight(TITLE_H)
    bar:EnableMouse(true); bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() frame:StartMoving() end)
    bar:SetScript("OnDragStop", function()
      frame:StopMovingOrSizing()
      local a, _, b, x, y = frame:GetPoint()
      if a then ns.db.pos = { a, b, x, y } end
    end)
    local close = S.button(frame, 22, 22, "x", 12)
    close:SetPoint("TOPRIGHT", -8, -6)
    close:SetScript("OnClick", function() frame:Hide() end)
    frame.close = close
    local mini = S.button(frame, 22, 22, "", 12)
    mini:SetPoint("RIGHT", close, "LEFT", -4, 0)
    local dash = S.tex(mini, "OVERLAY", { 1, 1, 1, 0.8 })
    dash:SetSize(10, 2); dash:SetPoint("CENTER", 0, -3)
    mini:SetScript("OnClick", function() UI.Minimize() end)
    frame.mini = mini
    local eye = S.button(frame, 22, 22, "", 12)
    eye:SetPoint("RIGHT", mini, "LEFT", -4, 0)
    eye.icon = eye:CreateTexture(nil, "OVERLAY")
    eye.icon:SetTexture(MEDIA .. "eye_show.tga")
    eye.icon:SetSize(15, 15); eye.icon:SetPoint("CENTER")
    eye:HookScript("OnEnter", function(self) tip(self, managing and "Done" or "Show / hide characters") end)
    eye:HookScript("OnLeave", function() GameTooltip:Hide() end)
    eye:SetScript("OnClick", function()
      GameTooltip:Hide()
      managing = not managing
      if SLIDE > 0 then
        slide = { w = frame:GetWidth(), h = frame:GetHeight(), t = 0 }
        frame:SetClipsChildren(true)
        frame:SetScript("OnUpdate", function(_, elapsed)
          slide.t = slide.t + elapsed
          local p = math.min(1, slide.t / SLIDE)
          local e = 1 - (1 - p) ^ 3 -- quick off the mark, soft landing
          frame:SetSize(slide.w + (goalW - slide.w) * e, slide.h + (goalH - slide.h) * e)
          if p >= 1 then endSlide(); refresh() end
        end)
      end
      refresh()
    end)
    frame.eyeBtn = eye

    -- totals sit above their own columns (placed on refresh); the rest reads leftward from the money
    frame.purse = K.purse(frame, 12)
    frame.realIcon = K.realIcon(frame, 12)
    frame.reals = S.text(frame, 12, c.text, "RIGHT")
    frame.reals:SetPoint("RIGHT", frame.realIcon, "LEFT", -3, 0)
    frame.glass = K.hourglass(frame, 11)
    frame.total = S.text(frame, 12, c.text)
    frame.total:SetPoint("LEFT", frame.glass, "RIGHT", 3, 0)
    frame.ready = S.text(frame, 11, c.on, "RIGHT")
    frame.more = S.text(frame, 11, c.dim, "RIGHT")
    frame.more:SetPoint("RIGHT", frame.ready, "LEFT", -10, 0)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta; GameTooltip:Hide(); refresh() end)
    frame:SetScript("OnShow", refresh)
    frame:SetScript("OnHide", function() managing = false; endSlide() end) -- close, minimise and Esc all end the mode
  end

  function UI.Refresh() if frame and frame:IsShown() then refresh() end end
  function UI.Minimize()
    UI.Build()
    ns.Mini.ShowBar(frame:IsShown() and frame or nil)
    ns.db.minimized = true
    frame:Hide()
  end
  function UI.Restore() ns.Mini.HideBar(); UI.Build(); frame:Show() end
  function UI.Toggle()
    UI.Build()
    if ns.Mini.BarShown() then UI.Restore()
    elseif frame:IsShown() then frame:Hide()
    else frame:Show() end
  end
end

---------------------------------------------------------------- the roster
local GAP = 18          -- between one group of things and the next
local NAME_X, NAME_MAX = 61, 108
local STEP, ICON = 30, 26 -- profession and cooldown icons
local RANK = 30         -- PvP rank column, with GAP either side of it
local function zoneName(d) return ((d.rec.zone or ""):gsub(" City$", "")) end
local function dozing(d) return not d.maxed and d.rec.resting and true or false end

K.shell({
  h = 52, gap = 2, pad = 10,
  make = function(row)
    -- an empty socket pressed into the row: a faint disc with a barely lit lower edge
    local function socket(over, size, layer, y, r, g, b, a)
      local t = row:CreateTexture(nil, layer)
      t:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
      t:SetSize(size, size); t:SetPoint("CENTER", over, "CENTER", 0, y)
      t:SetVertexColor(r, g, b, a)
      return t
    end
    row.flare = row:CreateTexture(nil, "BACKGROUND"); row.flare:SetPoint("TOPLEFT"); row.flare:SetPoint("BOTTOMLEFT"); row.flare:SetWidth(260)
    row.crest = K.crest(row, 38, 12); row.crest:SetPoint("LEFT", 9, 1)
    row.rank = row:CreateTexture(nil, "ARTWORK"); row.rank:SetSize(34, 34) -- the art has a clear margin, so it is drawn wider than its column
    -- unranked: an empty socket pressed into the row, a dark disc with a lit lower edge. Deliberately
    -- not a badge shape, so it can't be read as a rank.
    row.lip = socket(row.rank, 18, "BORDER", -1, 1, 1, 1, 0.03)
    row.pit = socket(row.rank, 18, "ARTWORK", 0, 0, 0, 0, 0.22)
    row.name = S.text(row, 13)
    row.xp = K.xpBar(row, 180, 14, 4)
    row.rest = S.text(row, 10, K.REST)
    row.rest:SetPoint("LEFT", row.xp, "RIGHT", 6, 5)
    row.full = S.text(row, 9, K.REST) -- how long until rested is full
    row.full:SetPoint("LEFT", row.xp, "RIGHT", 6, -6)
    row.full:SetAlpha(0.65)
    row.zzz = K.zzz(row, 21) -- rising off the class square, as on the game's portrait
    row.zzz:SetPoint("CENTER", row.crest, "TOPRIGHT", 2, -5)
    row.zzz:SetFrameLevel(row.crest:GetFrameLevel() + 4)
    row.profs = { K.prof(row, 26), K.prof(row, 26) }
    row.cds = {}
    for i = 1, 3 do row.cds[i] = K.cooldown(row, 26) end
    row.study = K.cooldown(row, 26)
    -- a profession slot not taken yet: the rank socket again, sized down to suit the smaller icons
    row.blanks = {}
    for i = 1, 2 do
      row.blanks[i] = { socket(row.profs[i], 15, "BORDER", -1, 1, 1, 1, 0.03), socket(row.profs[i], 15, "ARTWORK", 0, 0, 0, 0, 0.22) }
    end
    row.zone = S.text(row, 11)
    row.age = S.text(row, 10, c.dim)
    row.purse = K.purse(row, 11)
    row.reals = S.text(row, 11, c.text, "RIGHT")
    row.realIcon = K.realIcon(row, 12)
    row.played = S.text(row, 11, c.dim)
    row.glass = K.hourglass(row, 11); row.played:SetPoint("LEFT", row.glass, "RIGHT", 3, 0)
    row.eye = K.eye(row)
    K.hover(row.xp, row, K.xpTip)
    row.rankArea = K.hover(CreateFrame("Frame", nil, row), row, K.rankTip)
    row.rankArea:SetSize(RANK, 34); row.rankArea:SetPoint("CENTER", row.rank)
    row.placeArea = K.hover(CreateFrame("Frame", nil, row), row, K.placeTip)
    row.placeArea:SetPoint("TOPLEFT", row.zone); row.placeArea:SetPoint("BOTTOMRIGHT", row.age)
    row.playedArea = K.hover(CreateFrame("Frame", nil, row), row, K.playedTip)
    row.playedArea:SetPoint("LEFT", row.glass); row.playedArea:SetPoint("RIGHT", row.played); row.playedArea:SetHeight(18)
  end,
  measure = function(datas, width, totals)
    local m = { rank = 0, name = 0, rest = 0, profs = 0, cds = 0, study = 0, zone = 0, gold = 0, silver = 0, copper = 0, reals = 0, played = 0 }
    local function fit(key, v) if v > m[key] then m[key] = v end end
    for _, d in ipairs(datas) do
      if (d.rec.pvp or 0) > 0 then m.rank = RANK + GAP end -- no column until someone has a rank
      fit("name", math.min(NAME_MAX, width(13, d.name)))
      if d.restText ~= "" then fit("rest", math.max(width(10, d.restText), width(9, d.fullText))) end
      if #d.rec.profs > 0 then m.profs = 2 end -- both slots show once anyone has one
      fit("cds", math.min(3, #d.cds))
      if d.study then m.study = 1 end -- its own column, so it lines up down the rows
      fit("zone", 66) -- keeps the totals clear of the title bar buttons
      fit("zone", math.min(140, math.max(width(11, zoneName(d)), width(10, d.online and "online" or d.age))))
      local money = d.rec.money
      if money then
        local g = Calc.Split(money)
        if money >= 10000 then fit("gold", width(11, Calc.Commas(g))) end
        if money >= 100 then fit("silver", width(11, "88")) end
      end
      fit("copper", width(11, "88"))
      fit("reals", width(11, d.rec.reals and Calc.Commas(d.rec.reals) or "-"))
      fit("played", width(11, d.played))
    end
    if totals.money >= 10000 then fit("gold", width(12, Calc.Commas((Calc.Split(totals.money))))) end
    if totals.money >= 100 then fit("silver", width(12, "88")) end
    fit("copper", width(12, "88"))
    fit("reals", width(12, totals.reals))
    fit("played", width(12, totals.played))
    return m
  end,
  layout = function(row, m)
    local function at(widget, x, y)
      widget:ClearAllPoints(); widget:SetPoint("TOPLEFT", x, y)
    end
    local function right(widget, x)
      widget:ClearAllPoints(); widget:SetPoint("RIGHT", row, "LEFT", x, 0)
    end
    row.name:ClearAllPoints(); row.name:SetPoint("LEFT", NAME_X, 0)
    local x = NAME_X + m.name + GAP
    row.hasRanks = m.rank > 0 -- one column of emblems after the longest name
    row.rank:ClearAllPoints(); row.rank:SetPoint("CENTER", row, "LEFT", x + RANK / 2, 0)
    x = x + m.rank
    row.xp:ClearAllPoints(); row.xp:SetPoint("LEFT", x, 0)
    row.xp:Snap()
    x = x + row.xp:GetWidth() + (m.rest > 0 and (6 + m.rest) or 0) + GAP
    for i = 1, 2 do at(row.profs[i], x + (i - 1) * STEP, -6) end
    if m.profs > 0 then x = x + (m.profs - 1) * STEP + ICON + GAP end
    row.hasProfs = m.profs > 0
    for i = 1, 3 do at(row.cds[i], x + (i - 1) * STEP, -6) end
    -- Dedicated Study sits against the profession cooldowns as closely as the professions sit together
    if m.cds > 0 then x = x + (m.cds - 1) * STEP + ICON + (m.study > 0 and STEP - ICON or GAP) end
    at(row.study, x, -6)
    if m.study > 0 then x = x + ICON + GAP end
    row.name:SetWidth(math.min(NAME_MAX, m.name) + 1)
    local marks = {}
    local nums = { m.gold, m.silver, m.copper }
    marks.nums = nums
    x = x + moneyWidth(nums)
    marks.coin = x
    row.purse:Place("LEFT", x, 0, nums)
    x = x + GAP
    x = x + m.reals + 15
    marks.real = x
    right(row.realIcon, x)
    row.reals:ClearAllPoints(); row.reals:SetPoint("RIGHT", row.realIcon, "LEFT", -3, 0)
    x = x + GAP
    marks.glass = x
    row.glass:ClearAllPoints(); row.glass:SetPoint("LEFT", row, "LEFT", x, 0) -- one column of hourglasses
    x = x + 14 + m.played + GAP -- 14: the hourglass and its space
    at(row.zone, x, -11); at(row.age, x, -29)
    row.zone:SetWidth(m.zone + 1); row.age:SetWidth(m.zone + 1)
    x = x + m.zone
    x = x + GAP
    row.eye:ClearAllPoints(); row.eye:SetPoint("LEFT", x, 0)
    row.eye:SetShown(m.eyes)
    return m.manage and (x + 22) or (x - GAP + 6), marks
  end,
  fill = function(row, d)
    S.gradient(row.flare, d.r, d.g, d.b, 0.16, 0)
    row.crest:Set(d.rec, d.maxed)
    row.name:SetText(d.name); row.name:SetTextColor(d.r, d.g, d.b)
    local rank = d.rec.pvp or 0
    row.rank:SetShown(rank > 0); row.rankArea:SetShown(rank > 0)
    local empty = rank == 0 and row.hasRanks -- only where there is a rank column at all
    row.lip:SetShown(empty); row.pit:SetShown(empty)
    if rank > 0 then row.rank:SetAtlas("UI-Character-Info-Honor-Icon-" .. math.min(14, rank)) end
    row.xp:Set(d); row.rest:SetText(d.restText); row.full:SetText(d.fullText)
    row.zzz:SetShown(dozing(d))
    for i = 1, 2 do
      row.profs[i]:Set(d.profs[i])
      for _, t in ipairs(row.blanks[i]) do t:SetShown(row.hasProfs and not d.profs[i]) end
    end
    for i = 1, 3 do row.cds[i]:Set(d.cds[i]) end
    row.study:Set(d.study)
    row.zone:SetText(zoneName(d))
    row.age:SetText(d.online and "online" or d.age)
    local col = d.online and c.on or c.dim; row.age:SetTextColor(col[1], col[2], col[3])
    row.purse:Set(d.rec.money)
    K.setReals(row.reals, row.realIcon, d.rec.reals)
    row.played:SetText(d.played)
    row.eye:Set(d.rec.hidden)
  end,
})
