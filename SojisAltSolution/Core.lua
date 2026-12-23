-- Core: saved data, capturing the character you're on, slash command.
local ADDON, ns = ...
local Calc = ns.Calc
_G.SojisAltSolution = ns

local LONG = 3600 -- a craft with a wait longer than this is worth tracking

-- Profession skill lines.
local ALCHEMY, LEATHERWORKING, TAILORING = 171, 165, 197
ns.COOLDOWN_PROFESSIONS = { [ALCHEMY] = true, [LEATHERWORKING] = true, [TAILORING] = true }

-- Crafts with a cooldown: spell id -> the timer it belongs to. Transmutes that share a timer share
-- a slot.
local CRAFTS = {}
local function craft(id, slot, name, line) CRAFTS[id] = { slot = slot, name = name, line = line } end
craft(18560, "mooncloth", "Mooncloth", TAILORING)
for _, id in ipairs({ 17187, 11479, 11480, 1317279 }) do craft(id, "transmute", "Transmute", ALCHEMY) end
for id = 17559, 17566 do craft(id, "essence", "Essence", ALCHEMY) end
ns.CRAFTS = CRAFTS
local SALT = 15846 -- Salt Shaker: an item cooldown, not a recipe
local STUDY = 1225469 -- Dedicated Study: a spell from the Professions legacy tree, 23h cooldown
ns.STUDY = STUDY

local db, key
local played       -- { total, at } from the last /played answer this session
local REAL = 3469 -- Tarnished Undermine Real
local PVP_FACTION = 2800 -- rank points; its renown level is the PvP rank (0 = unranked)
local leaving -- logging out or loading: the game may no longer answer truthfully
local skillsSettled -- professions can read empty for a moment after login

local function print_(msg) print("|cffa88cffSAS|r " .. msg) end

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

local function now() return GetServerTime() end
ns.Now = now

local function fullName()
  local name, realm = UnitFullName("player")
  realm = realm or (GetNormalizedRealmName and GetNormalizedRealmName()) or ""
  if realm ~= "" then return name .. "-" .. realm end
  return name
end

-- Forever characters have a first and last name; the API hands the last one back as the "realm".
function ns.ShortName(full) return ((full or "?"):gsub("-", " ")) end

function ns.CurrentKey() return key end

function ns.MaxLevel()
  local m = GetMaxPlayerLevel and GetMaxPlayerLevel()
  return (type(m) == "number" and m > 0) and m or 60
end

local function rec() return db and key and db.chars[key] end

---------------------------------------------------------------------- capture
local function snapshot()
  local c = rec()
  if not c then return end
  local _, class = UnitClass("player")
  c.class = class or c.class
  local level = UnitLevel("player")
  if level and level > 0 then c.level = math.max(level, c.level or 0) end
  local xpMax = UnitXPMax("player")
  if xpMax and xpMax > 0 then
    c.xp, c.xpMax = UnitXP("player") or 0, xpMax
    c.rested = GetXPExhaustion() or 0
  end
  if not leaving then
    c.resting = IsResting() and true or false
    local money = GetMoney and GetMoney()
    if type(money) == "number" then c.money = money end
    local got, pvp = pcall(function() return C_MajorFactions.GetMajorFactionProgressionInfo(PVP_FACTION) end)
    if got and type(pvp) == "table" and type(pvp.renownLevel) == "number" then
      c.pvp = pvp.renownLevel
      c.pvpTitle = nil
      if c.pvp > 0 then -- worded now: the title depends on this character's faction and sex
        local named, title = pcall(function()
          local alliance = UnitFactionGroup("player") == "Alliance" and 1 or 0
          return GetText("PVP_RANK_" .. (Enum.PvPRanks.Rank_1 + c.pvp - 1) .. "_" .. alliance, UnitSex("player"))
        end)
        if named and type(title) == "string" and title ~= "" then c.pvpTitle = title end
      end
    end
    local ok, info = pcall(function() return C_CurrencyInfo.GetCurrencyInfo(REAL) end)
    if ok and type(info) == "table" and type(info.quantity) == "number" then
      c.reals = info.quantity
      if info.iconFileID and info.iconFileID ~= 0 then db.realIcon = info.iconFileID end
      db.realShared = info.isAccountWide or nil -- one pot for the account: don't add it up per character
    end
  end
  local zone = GetRealZoneText()
  if zone and zone ~= "" then c.zone, c.sub = zone, GetSubZoneText() or "" end
  if played then c.played = math.floor(played.total + (GetTime() - played.at)) end
  c.seen = now()
end

local function scanProfessions()
  local c = rec()
  if not (c and GetProfessions and GetProfessionInfo) then return end
  local first, second = GetProfessions()
  local list = {}
  for _, index in ipairs({ first or false, second or false }) do
    if index then
      local name, icon, skill, max, _, _, line = GetProfessionInfo(index)
      if name then list[#list + 1] = { name = name, icon = icon, skill = skill, max = max, line = line } end
    end
  end
  if #list == 0 and not skillsSettled then return end
  c.profs = list
  -- Forget cooldowns belonging to a profession that has been dropped.
  if not skillsSettled then return end
  local has = {}
  for _, p in ipairs(list) do has[p.line or 0] = true end
  for slot, cd in pairs(c.cds) do
    if slot ~= "study" and not has[cd.line or 0] then c.cds[slot] = nil end
  end
end

-- Record a craft as known. `left` > 0 sets the timer. left == 0 only means "ready" when the source
-- can be trusted to know (the open profession window, or an item in the bags); otherwise a new
-- record stays unknown and an existing timer is kept.
local function setCooldown(slot, name, line, left, trusted, duration, icon)
  local c = rec()
  if not c then return end
  local cd = c.cds[slot]
  if not cd then cd = {}; c.cds[slot] = cd end
  cd.name, cd.line = name, line
  if icon and icon ~= 0 and icon ~= 134400 then cd.icon = icon end -- 134400: the "?" icon
  if duration and duration > 60 then cd.dur = math.floor(duration + 0.5) end
  if left and left > 0 then
    cd.ready = now() + math.floor(left + 0.5)
  elseif left == 0 and trusted and (not cd.ready or cd.ready > now()) then
    cd.ready = now()
  end
end

local function knows(id)
  if IsPlayerSpell and IsPlayerSpell(id) then return true end
  if IsSpellKnown and IsSpellKnown(id) then return true end
  return false
end

local function spellLeft(id)
  local start, duration
  if C_Spell and C_Spell.GetSpellCooldown then
    local info = C_Spell.GetSpellCooldown(id)
    if info then start, duration = info.startTime, info.duration end
  elseif GetSpellCooldown then
    start, duration = GetSpellCooldown(id)
  end
  if secret(start) or secret(duration) then return nil end
  -- Short durations are the global cooldown, not the craft's.
  if type(duration) == "number" and duration > 0 and duration <= 60 then return nil end
  return Calc.CooldownLeft(start, duration, GetTime()), duration
end

-- What the game can tell without a profession window open.
local function scanSpells()
  if not rec() or InCombatLockdown() then return end
  local lines = {}
  for _, p in ipairs(rec().profs or {}) do lines[p.line or 0] = true end
  for id, info in pairs(CRAFTS) do
    if lines[info.line] and knows(id) then
      local left, duration = spellLeft(id)
      setCooldown(info.slot, info.name, info.line, left, false, duration)
    end
  end
end

local function scanSalt()
  local c = rec()
  if not c or InCombatLockdown() then return end
  local count = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not count then return end
  local carried, owned = count(SALT) or 0, count(SALT, true) or 0
  if owned <= 0 then
    -- Only trust "gone" once the bags have loaded.
    if skillsSettled then c.cds.salt = nil end
    return
  end
  local hasLW
  for _, p in ipairs(c.profs or {}) do hasLW = hasLW or p.line == LEATHERWORKING end
  if not hasLW then return end
  local get = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  local left, total
  if get then
    local start, duration = get(SALT)
    if not secret(start) and not secret(duration) then
      if type(duration) ~= "number" or duration == 0 or duration > 60 then
        left, total = Calc.CooldownLeft(start, duration, GetTime()), duration
      end
    end
  end
  local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(SALT)
  setCooldown("salt", "Salt Shaker", LEATHERWORKING, left, carried > 0, total, icon)
end

-- With your own profession window open, the game knows every recipe's cooldown.
local function scanWindow()
  local c, T = rec(), C_TradeSkillUI
  if not c or InCombatLockdown() or not (T and T.GetAllRecipeIDs and T.GetRecipeCooldown) then return end
  if (T.IsTradeSkillLinked and T.IsTradeSkillLinked()) or (T.IsTradeSkillGuild and T.IsTradeSkillGuild())
    or (T.IsNPCCrafting and T.IsNPCCrafting()) then return end
  local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
  local line = base and base.professionID
  if line then
    c.scanned = c.scanned or {}
    c.scanned[line] = true
  end
  local best = {} -- slot -> { name, line, left }
  for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
    local info = T.GetRecipeInfo(id)
    if info and info.learned then
      local left = T.GetRecipeCooldown(id)
      if not secret(left) then
        left = left or 0
        local k = CRAFTS[id]
        if not k and left > LONG and line and not secret(info.name) then
          k = { slot = "r" .. id, name = info.name, line = line, icon = info.icon }
        end
        if k and (not best[k.slot] or left > best[k.slot].left) then
          local _, duration = spellLeft(id)
          best[k.slot] = { name = k.name, line = k.line, left = left, duration = duration, icon = k.icon }
        end
      end
    end
  end
  for slot, b in pairs(best) do setCooldown(slot, b.name, b.line, b.left, true, b.duration, b.icon) end
end

---------------------------------------------------------------------- legacy talents
-- Legacy talents are trait trees, bought per character.
local function talentName(definitionID)
  local def = definitionID and C_Traits.GetDefinitionInfo(definitionID)
  if not def then return end
  if def.overrideName and def.overrideName ~= "" then return def.overrideName, def.spellID end
  return def.spellID and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(def.spellID), def.spellID
end

-- The rank bought of the node `match(name, spellID)` picks out. nil = the tree can't be read (not
-- loaded, or no Legacy trees yet) or has no such node: keep what we had.
local function talentRank(treeKey, match)
  local T = C_Traits
  if not (T and T.GetConfigIDByTreeID and T.GetTreeNodes) then return end
  local tree = Constants and Constants.LegacyConsts and Constants.LegacyConsts[treeKey]
  local config = tree and T.GetConfigIDByTreeID(tree)
  if not config then return end
  for _, nodeID in ipairs(T.GetTreeNodes(tree) or {}) do
    local node = T.GetNodeInfo(config, nodeID)
    for _, entryID in ipairs(node and node.entryIDs or {}) do
      local entry = T.GetEntryInfo(config, entryID)
      if entry and match(talentName(entry.definitionID)) then return node.activeRank or 0 end
    end
  end
end

local function scanWellRested()
  local c = rec()
  if not c or InCombatLockdown() then return end
  local rank = talentRank("LEGACY_TREE_ADVENTURE_ID", function(name) return name == "Well Rested" end)
  if rank then c.wellRested = rank end
end

local function scanStudy()
  local c = rec()
  if not c or InCombatLockdown() then return end
  local rank = talentRank("LEGACY_TREE_PROFESSIONS_ID", function(name, spell)
    return spell == STUDY or name == "Dedicated Study"
  end)
  if not (knows(STUDY) or (rank or 0) > 0) then
    if rank == 0 and skillsSettled then c.cds.study = nil end -- the point was taken back
    return
  end
  local left, duration = spellLeft(STUDY)
  local icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(STUDY)
  setCooldown("study", "Dedicated Study", nil, left, skillsSettled, duration, icon)
end

---------------------------------------------------------------------- /played
-- Asked once per login, with the chat printout muted so only a /played you type shows up.
local muted
local function unmute()
  if not muted then return end
  for _, f in ipairs(muted) do f:RegisterEvent("TIME_PLAYED_MSG") end
  muted = nil
end

local function requestPlayed()
  if not RequestTimePlayed or muted or played then return end -- another addon may have asked
  muted = {}
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local f = _G["ChatFrame" .. i]
    if f and f.IsEventRegistered and f:IsEventRegistered("TIME_PLAYED_MSG") then
      f:UnregisterEvent("TIME_PLAYED_MSG")
      muted[#muted + 1] = f
    end
  end
  RequestTimePlayed()
  C_Timer.After(10, unmute) -- in case no answer comes
end

---------------------------------------------------------------------- queries
function ns.List(includeHidden)
  local out = {}
  for k, c in pairs(db.chars) do
    if includeHidden or not c.hidden then out[#out + 1] = k end
  end
  table.sort(out, function(a, b)
    local la, lb = db.chars[a].level or 0, db.chars[b].level or 0
    if la ~= lb then return la > lb end
    return a < b
  end)
  return out
end

function ns.SetHidden(k, hide)
  local c = db.chars[k]
  if not c then return end
  c.hidden = hide or nil
  ns.Refresh()
end

-- { ready = n, nextLeft, nextName, nextWho } over every character that isn't hidden.
function ns.CooldownSummary()
  local out, t = { ready = 0, list = {} }, now()
  if not db then return out end
  for _, k in ipairs(ns.List(false)) do
    for _, cd in pairs(db.chars[k].cds) do
      local left = Calc.Remaining(cd, t)
      if left then
        out.list[#out.list + 1] = { who = k, name = cd.name, left = left, class = db.chars[k].class }
        if left == 0 then out.ready = out.ready + 1 end
      end
    end
  end
  table.sort(out.list, function(a, b)
    if a.left ~= b.left then return a.left < b.left end
    if a.who ~= b.who then return a.who < b.who end
    return a.name < b.name
  end)
  return out
end

function ns.Refresh()
  if ns.UI then ns.UI.Refresh() end
  if ns.Mini then ns.Mini.Refresh() end
end

---------------------------------------------------------------------- key binding
-- Bindings.xml lists the action under Options > Keybindings. Shift-K is handed to it once per
-- binding set, and only if nothing else has that key and the action has none of its own.
local ACTION = "SOJISALT_TOGGLE"
_G.BINDING_NAME_SOJISALT_TOGGLE = "Open or close the window"

local function offerKey()
  local c = rec()
  if not (c and SetBinding and GetBindingAction and GetBindingKey and SaveBindings and GetCurrentBindingSet) then return end
  if InCombatLockdown() then return end -- PLAYER_REGEN_ENABLED tries again
  local set = GetCurrentBindingSet()
  if set ~= 1 and set ~= 2 then return end
  local store = set == 2 and c or db -- character-specific bindings are offered per character
  if store.keyOffered then return end
  store.keyOffered = true
  local taken = GetBindingAction("SHIFT-K")
  if not GetBindingKey(ACTION) and (taken == nil or taken == "") and SetBinding("SHIFT-K", ACTION) then
    SaveBindings(set)
  end
end

---------------------------------------------------------------------- events
local queued
local function queueRefresh()
  if queued then return end
  queued = true
  C_Timer.After(0.3, function() queued = false; ns.Refresh() end)
end

local function capture()
  snapshot()
  scanProfessions()
  scanSpells()
  scanSalt()
  scanWellRested()
  scanStudy()
  queueRefresh()
end

local handlers = {}
function handlers.ADDON_LOADED(name)
  if name ~= ADDON then return end
  SASDB = SASDB or {}
  db = SASDB
  db.chars = db.chars or {}
  db.minimap = db.minimap or { angle = 200 }
  for _, c in pairs(db.chars) do
    c.cds = c.cds or {}
    c.profs = c.profs or {}
  end
  ns.db = db
end

function handlers.PLAYER_LOGIN()
  key = fullName()
  db.chars[key] = db.chars[key] or {}
  local c = db.chars[key]
  c.cds, c.profs = c.cds or {}, c.profs or {}
  capture()
  ns.UI.Build()
  ns.Mini.Init()
  C_Timer.After(5, function()
    skillsSettled = true
    requestPlayed()
    capture()
    offerKey()
  end)
  -- countdowns move on the clock
  C_Timer.NewTicker(30, function()
    if InCombatLockdown() then return end
    snapshot()
    ns.Refresh()
  end)
end

function handlers.TIME_PLAYED_MSG(total)
  if type(total) == "number" and not secret(total) then
    played = { total = total, at = GetTime() }
    snapshot()
    queueRefresh()
  end
  C_Timer.After(0, unmute)
end

function handlers.PLAYER_LEVEL_UP(level)
  local c = rec()
  if c and type(level) == "number" then c.level = level end
  C_Timer.After(1, capture)
end

function handlers.PLAYER_LOGOUT()
  leaving = true
  snapshot()
end

local function position() snapshot(); queueRefresh() end
for _, e in ipairs({ "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_UPDATE_RESTING", "ZONE_CHANGED",
  "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS", "PLAYER_MONEY", "CURRENCY_DISPLAY_UPDATE",
  "PLAYER_PVP_RANK_CHANGED", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED" }) do
  handlers[e] = position
end
handlers.PLAYER_LEAVING_WORLD = function() leaving = true end
handlers.PLAYER_ENTERING_WORLD = function() leaving = false; position() end
handlers.SKILL_LINES_CHANGED = capture
handlers.TRAIT_CONFIG_UPDATED = function() scanWellRested(); scanStudy(); queueRefresh() end
handlers.TRAIT_TREE_CURRENCY_INFO_UPDATED = handlers.TRAIT_CONFIG_UPDATED
handlers.PLAYER_REGEN_ENABLED = function()
  capture()
  if skillsSettled then offerKey() end
end
handlers.BAG_UPDATE_DELAYED = function() scanSalt(); queueRefresh() end
handlers.BAG_UPDATE_COOLDOWN = handlers.BAG_UPDATE_DELAYED
handlers.TRADE_SKILL_SHOW = function() C_Timer.After(0.5, function() scanWindow(); queueRefresh() end) end
handlers.TRADE_SKILL_LIST_UPDATE = function() scanWindow(); queueRefresh() end
handlers.UNIT_SPELLCAST_SUCCEEDED = function(unit, _, spell)
  if unit ~= "player" or secret(spell) or not (CRAFTS[spell] or spell == STUDY) then return end
  C_Timer.After(1, function() scanSpells(); scanStudy(); scanWindow(); queueRefresh() end)
end

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, ...)
  if event ~= "ADDON_LOADED" and not db then return end
  handlers[event](...)
end)
for event in pairs(handlers) do pcall(frame.RegisterEvent, frame, event) end

---------------------------------------------------------------------- slash cmd
SLASH_SOJISALT1 = "/sas"
SLASH_SOJISALT2 = "/altsolution"
SLASH_SOJISALT3 = "/alts"
SlashCmdList.SOJISALT = function(msg)
  local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
  cmd = cmd:lower()
  if cmd == "" then
    ns.UI.Toggle()
  elseif cmd == "bar" or cmd == "min" then
    ns.Mini.ToggleBar()
  elseif cmd == "minimap" then
    db.minimap.hide = not db.minimap.hide or nil
    ns.Mini.Init()
    print_("Minimap button " .. (db.minimap.hide and "hidden. /sas minimap brings it back." or "shown."))
  elseif cmd == "forget" and rest ~= "" then
    for k in pairs(db.chars) do
      if k ~= key and (k:lower() == rest:lower() or ns.ShortName(k):lower() == rest:lower()) then
        db.chars[k] = nil
        print_("Forgot " .. ns.ShortName(k) .. ".")
        ns.Refresh()
        return
      end
    end
    print_("No other character called '" .. rest .. "'.")
  else
    print_("/sas or /alts (open window), /sas bar, /sas minimap, /sas forget <character>")
  end
end
