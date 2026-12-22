-- Pure logic: time formatting, rested projection, cooldown maths. No WoW API in here.
local _, ns = ...
local Calc = {}
ns.Calc = Calc

-- Rested XP builds at 5% of a level per 8 hours in an inn or city, a quarter of that elsewhere,
-- up to 150% of a level. The Well Rested legacy talent adds 4% per rank to both.
Calc.REST_PER_SEC = 0.05 / (8 * 3600)
Calc.REST_AWAY = 0.25
Calc.REST_CAP = 1.5
Calc.WELL_RESTED_PER_RANK = 0.04

-- Some cooldown APIs report a start time that has wrapped around (a long cooldown that spans a
-- reboot). This is the size of that wrap, in seconds.
local WRAP = 4294967.296

-- Seconds left on a cooldown given the API's start/duration and the current GetTime().
-- Returns 0 when not on cooldown, nil when the numbers make no sense.
function Calc.CooldownLeft(start, duration, uptime)
  if type(start) ~= "number" or type(duration) ~= "number" then return nil end
  if start <= 0 or duration <= 0 then return 0 end
  local left = start + duration - uptime
  local n = 0
  while left > duration + 1 and n < 4 do
    left = left - WRAP
    n = n + 1
  end
  if left > duration + 1 then return nil end
  return math.max(0, left)
end

-- "3d 4h", "5h 12m", "12m", "<1m"
function Calc.Duration(sec)
  sec = math.max(0, math.floor(sec or 0))
  local d, h, m = math.floor(sec / 86400), math.floor(sec % 86400 / 3600), math.floor(sec % 3600 / 60)
  if d > 0 then return d .. "d " .. h .. "h" end
  if h > 0 then return h .. "h " .. m .. "m" end
  if m > 0 then return m .. "m" end
  return "<1m"
end

-- days and hours: "8d 6h", then "5h", then "<1h"
function Calc.DaysHours(sec)
  if sec >= 86400 then return math.floor(sec / 86400) .. "d " .. math.floor(sec % 86400 / 3600) .. "h" end
  if sec >= 3600 then return math.floor(sec / 3600) .. "h" end
  return "<1h"
end

-- time played in full: "13d 4h 22m", leaving off the units it hasn't reached
function Calc.Played(sec)
  local d, h, m = math.floor(sec / 86400), math.floor(sec % 86400 / 3600), math.floor(sec % 3600 / 60)
  if d > 0 then return d .. "d " .. h .. "h " .. m .. "m" end
  if h > 0 then return h .. "h " .. m .. "m" end
  return m .. "m"
end

-- the biggest unit only: "13d", "18h", "2m"
function Calc.Short(sec)
  sec = math.max(0, math.floor(sec or 0))
  if sec >= 86400 then return math.floor(sec / 86400) .. "d" end
  if sec >= 3600 then return math.floor(sec / 3600) .. "h" end
  return math.max(1, math.floor(sec / 60)) .. "m"
end

-- a cooldown, short enough to sit on its icon: hours up to 99, then days
function Calc.Countdown(sec)
  if sec >= 360000 then return math.floor(sec / 86400) .. "d" end
  if sec >= 3600 then return math.floor(sec / 3600) .. "h" end
  return math.max(1, math.ceil(sec / 60)) .. "m"
end

-- 1234567 copper -> 123 gold, 45 silver, 67 copper
function Calc.Split(copper)
  return math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
end

-- "123g 45s 67c"
function Calc.Coins(copper)
  return math.floor(copper / 10000) .. "g " .. math.floor(copper / 100) % 100 .. "s " .. copper % 100 .. "c"
end

-- 1234567 -> "1,234,567"
function Calc.Commas(n)
  local s = tostring(math.floor(n or 0))
  local k
  repeat s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2") until k == 0
  return s
end

-- Rested as a fraction of the current level. An offline character's saved amount is projected
-- forward from when they were last seen; the second return says it is an estimate.
function Calc.Rested(rec, now, online)
  local max = rec.xpMax
  if not max or max <= 0 then return nil end
  local saved = (rec.rested or 0) / max
  if online or not rec.seen then return saved, false end
  local talent = 1 + Calc.WELL_RESTED_PER_RANK * (rec.wellRested or 0)
  local rate = Calc.REST_PER_SEC * talent * (rec.resting and 1 or Calc.REST_AWAY)
  local cap = Calc.REST_CAP * talent
  -- A saved value already at or above the cap is left alone.
  if saved >= cap then return saved, false end
  local value = math.min(cap, saved + math.max(0, now - rec.seen) * rate)
  return value, value - saved >= 0.005
end

-- Seconds until rested reaches its cap, building as it does while logged off where they are now.
-- `rested` is the fraction of a level they have (from Calc.Rested); 0 = already full.
function Calc.UntilFull(rec, rested)
  local talent = 1 + Calc.WELL_RESTED_PER_RANK * (rec.wellRested or 0)
  local short = Calc.REST_CAP * talent - rested
  if short <= 0.0001 then return 0 end
  return short / (Calc.REST_PER_SEC * talent * (rec.resting and 1 or Calc.REST_AWAY))
end

-- Seconds until a saved cooldown is up: 0 = ready, nil = never been told.
function Calc.Remaining(cd, now)
  return cd.ready and math.max(0, cd.ready - now)
end
