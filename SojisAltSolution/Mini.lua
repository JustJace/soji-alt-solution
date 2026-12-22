-- The minimap button and the compact bar. A cooldown being ready shows as a gold dot on the button
-- and in the bar's own text.
local _, ns = ...
local S, Calc = ns.Skin, ns.Calc
local c = S.c
local Mini = {}
ns.Mini = Mini

local READY = { 1.00, 0.82, 0.35 } -- the family's "ready" gold
local atan2 = math.atan2 or math.atan
local btn, bar

local function fillTooltip(owner, anchor, hints)
  local sum = ns.CooldownSummary()
  GameTooltip:SetOwner(owner, anchor)
  GameTooltip:AddLine("Soji's Alt Solution", 1, 1, 1)
  for i, e in ipairs(sum.list) do
    if i > 8 then break end
    local r, g, b = S.classColor(e.class)
    local v = e.left == 0 and c.on or c.warn
    GameTooltip:AddDoubleLine(ns.ShortName(e.who) .. "  " .. e.name,
      e.left == 0 and "ready" or Calc.Duration(e.left), r, g, b, v[1], v[2], v[3])
  end
  for _, h in ipairs(hints) do GameTooltip:AddLine(h, c.dim[1], c.dim[2], c.dim[3]) end
  GameTooltip:Show()
end

---------------------------------------------------------------- minimap button
local function place()
  local angle = math.rad(ns.db.minimap.angle or 200)
  local x, y = math.cos(angle), math.sin(angle)
  local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
  if shape ~= "ROUND" then
    local m = math.max(math.abs(x), math.abs(y))
    x, y = x / m, y / m
  end
  local r = Minimap:GetWidth() / 2 + 5
  btn:ClearAllPoints()
  btn:SetPoint("CENTER", Minimap, "CENTER", x * r, y * r)
end

local function dragging()
  local mx, my = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale()
  local cx, cy = Minimap:GetCenter()
  ns.db.minimap.angle = math.deg(atan2(my / scale - cy, mx / scale - cx))
  place()
end

local function buildButton()
  if btn or not Minimap then return end
  btn = CreateFrame("Button", "SASMinimapButton", Minimap)
  btn:SetSize(31, 31); btn:SetFrameStrata("MEDIUM"); btn:SetFrameLevel(8)
  btn:RegisterForClicks("LeftButtonUp", "RightButtonUp"); btn:RegisterForDrag("LeftButton")
  local bg = btn:CreateTexture(nil, "BACKGROUND")
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background"); bg:SetSize(20, 20); bg:SetPoint("TOPLEFT", 7, -5)
  btn.icon = btn:CreateTexture(nil, "ARTWORK")
  btn.icon:SetTexture(S.GLYPH); btn.icon:SetSize(20, 20); btn.icon:SetPoint("CENTER", 0, 1)
  btn.icon:SetVertexColor(c.on[1], c.on[2], c.on[3], 1)
  -- something is ready: a gold dot, bottom right
  btn.dot = {}
  for i, spec in ipairs({ { 9, 0.04, 0.05, 0.07 }, { 7, READY[1], READY[2], READY[3] } }) do
    local t = btn:CreateTexture(nil, "OVERLAY", nil, i)
    t:SetSize(spec[1], spec[1]); t:SetPoint("CENTER", btn.icon, "BOTTOMRIGHT", -2, 2)
    t:SetColorTexture(spec[2], spec[3], spec[4], 1)
    local mask = btn:CreateMaskTexture()
    mask:SetAllPoints(t)
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    t:AddMaskTexture(mask)
    btn.dot[i] = t
  end
  local ring = btn:CreateTexture(nil, "OVERLAY")
  ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder"); ring:SetSize(53, 53); ring:SetPoint("TOPLEFT")
  btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  btn:SetScript("OnClick", function(_, which)
    if which == "RightButton" then Mini.ToggleBar() else ns.UI.Toggle() end
  end)
  btn:SetScript("OnDragStart", function(self) GameTooltip:Hide(); self:SetScript("OnUpdate", dragging) end)
  btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  btn:SetScript("OnEnter", function(self)
    fillTooltip(self, "ANCHOR_LEFT", { " ", "Left-click: open or close the window", "Right-click: compact bar", "Drag: move this button" })
  end)
  btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  place()
end

---------------------------------------------------------------- compact bar
local function buildBar()
  if bar then return end
  bar = CreateFrame("Button", "SASCompactBar", UIParent)
  bar:SetHeight(30)
  bar:SetFrameStrata("HIGH")
  bar:SetMovable(true); bar:SetClampedToScreen(true)
  bar:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  bar:RegisterForDrag("LeftButton")
  bar:Hide()
  S.tex(bar, "BACKGROUND", c.bg):SetAllPoints()
  S.outline(bar, 1, { 1, 1, 1, 0.10 })
  S.tex(bar, "HIGHLIGHT", { 1, 1, 1, 0.04 }):SetAllPoints()
  bar.logo = S.logo(bar, 20, c.on)
  bar.logo:SetPoint("LEFT", 8, 0)
  bar.text = S.text(bar, 12, c.text)
  bar.text:SetPoint("LEFT", 34, 0)
  bar:SetScript("OnDragStart", function(self) GameTooltip:Hide(); self:StartMoving() end)
  bar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local a, _, b, x, y = self:GetPoint()
    if a then ns.db.barPos = { a, b, x, y } end
  end)
  bar:SetScript("OnClick", function(_, which)
    GameTooltip:Hide()
    if which == "RightButton" then Mini.HideBar() else ns.UI.Restore() end
  end)
  bar:SetScript("OnEnter", function(self)
    fillTooltip(self, "ANCHOR_BOTTOM", { " ", "Click: expand the window", "Right-click: hide this bar", "Drag: move" })
  end)
  bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function refreshBar()
  if not bar or not bar:IsShown() then return end
  local sum = ns.CooldownSummary()
  local text
  local nextUp
  for _, e in ipairs(sum.list) do
    if e.left > 0 then nextUp = e break end
  end
  if sum.ready > 0 then
    text = "|cff4dd980" .. sum.ready .. (sum.ready == 1 and " cooldown ready|r" or " cooldowns ready|r")
  end
  if nextUp then
    local s = "next: " .. ns.ShortName(nextUp.who) .. " " .. nextUp.name .. " " .. Calc.Duration(nextUp.left)
    text = text and (text .. "    " .. s) or s
  end
  bar.text:SetText(text or "no cooldowns tracked")
  bar:SetWidth(34 + bar.text:GetStringWidth() + 12)
end

-- The bar keeps its own saved spot; the first time it lands where the window's corner was.
function Mini.ShowBar(fromFrame)
  buildBar()
  local db = ns.db
  bar:ClearAllPoints()
  local left, top = fromFrame and fromFrame:GetLeft(), fromFrame and fromFrame:GetTop()
  if db.barPos then
    local p = db.barPos
    bar:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  elseif left and top then
    local sc = fromFrame:GetScale()
    db.barPos = { "TOPLEFT", "BOTTOMLEFT", left * sc, top * sc }
    bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * sc, top * sc)
  else
    bar:SetPoint("TOP", UIParent, "TOP", 0, -120)
  end
  bar:Show()
  refreshBar()
end

function Mini.HideBar()
  if bar then bar:Hide() end
  if ns.db then ns.db.minimized = nil end
end

function Mini.BarShown() return bar ~= nil and bar:IsShown() end

function Mini.ToggleBar()
  if Mini.BarShown() then Mini.HideBar() else ns.UI.Minimize() end
end

---------------------------------------------------------------- lifecycle
function Mini.Refresh()
  if not ns.db then return end
  if btn then
    btn:SetShown(not ns.db.minimap.hide)
    local ready = ns.CooldownSummary().ready > 0
    for _, t in ipairs(btn.dot) do t:SetShown(ready) end
  end
  refreshBar()
end

function Mini.Init()
  if not ns.db.minimap.hide then buildButton() end
  if ns.db.minimized and not Mini.BarShown() then Mini.ShowBar(nil) end
  Mini.Refresh()
end
