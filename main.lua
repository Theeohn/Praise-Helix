-- Praise Helix: Twitch Plays Pokemon chaos, on top of your own buttons.
--
-- With PRAISE HELIX on, a virtual Twitch chat plays along with you: a button
-- -- UP, DOWN, LEFT, RIGHT, A, B, START or SELECT -- is pressed for you every
-- so often, by a crowd that is mostly trying to do what you are doing.
--
--   BRDJESUS  a press about every 0.5 seconds; your own buttons go straight
--             through as always
--   HELIX     a wilder crowd, a press about every 0.22 seconds, AND your own
--             buttons go into the queue like a TPP viewer's: one of your
--             inputs reaches the game every 0.6 seconds, fed in among the
--             chaos
--
-- Who is in the crowd (per speed, see SPEEDS):
--   followers  copy one of your own inputs, a little late (in HELIX they
--              pull from the same queue your 0.6 s commands come from)
--   noise      any button the screen allows; the mix of directions to the
--              rest swings every 10 s between 8:2, 7:3 and 6:4, and among
--              the rest SELECT is weighted about 15% under A, B and START
--   herders    repeat the last button the crowd sent
--   trolls     START, or the griefer's favourite direction of the moment
--
-- Every 10 s the crowd's size re-rolls too (busier, normal, quieter), and
-- with EVENTS on, now and then something happens: a START riot, a lull, or
-- a streak of one direction (a 1 in 4 chance every 15 s on BRDJESUS, 1 in 3
-- every 10 s on HELIX).  None of the gaps are exact; they average out.
--
-- What the followers remember of you: every press, in order, except that
-- mashing one button only counts twice in a row, and never your START+
-- SELECT off switch.  Each remembered input is used once.  It carries over
-- from screen to screen, but is forgotten when you open a settings screen
-- or turn the mod off.
--
-- A direction is held for 12 frames, so it takes a real step in the
-- overworld; A, B, START and SELECT for 2, long enough to register.
-- Never two of its own presses at once: the next one waits for the last to
-- finish (your own START+SELECT, below, is read apart from all of this).
--
-- It is always OFF when the game starts, whatever was saved last time: it
-- only runs once you turn it on in its OPTIONS, and only once you are back
-- in the overworld with the menus closed -- turning it on in a menu never
-- sends chaos into that menu.  From there it keeps going until you hold
-- START+SELECT.
--
-- While it is on, the recomp's TILT and COLORS shortcuts are switched off:
-- the 2 / 3 hotkeys do nothing, and on a gamepad SELECT+A / SELECT+B are
-- just A and B.  (The OPTIONS menu's own TILT / COLORS rows still work.)  lib/context.lua has the short list of
-- where it never presses, the one button it never presses on RELEASE (A),
-- and the two it never presses on SAVE or the save screen's YES (A and
-- START).  Every crowd press, followers' included, goes through those rules.
--
-- HOLD START+SELECT together for a quarter of a second to stop it, at any
-- speed, HELIX included: read from your raw buttons, ahead of HELIX's queue.
-- PRAISE HELIX goes back to OFF (saved).  The mod's own presses never count.
--
-- Presses go through mod.input, the engine's tool-input API: each one is
-- this mod's own input source ("mod:praise_helix:N"), which is how a press
-- of yours and a press of the mod's are always told apart.
--
-- Structure.  A mod has no love.load / love.update / love.draw of its own:
--   load    this file's top level (options, constants, pools)
--   update  the "input.step" hook, once per fixed logic tick
--   draw    nothing -- the mod renders nothing and keeps all logic in update
-- Every timing constant is written in seconds and converted once, below, to
-- logic ticks at the engine's fixed rate (ticks = seconds / dt, dt = 1/60):
-- the engine steps input exactly once per logic tick, so counting ticks *is*
-- the dt-scaled time, with no float drift between beats.
--
-- Performance (LuaJIT 2.1 / Lua 5.1 profile): no closures, tables or string
-- concatenation are created per tick; press and event records are pooled;
-- weighted draws walk precomputed cumulative arrays with numeric loops.

local mod = ...
do -- (why: see lib/native.lua)
  local source = assert(mod:read("lib/native.lua"), "praise_helix: lib/native.lua is missing -- reinstall the mod")
  mod = assert((loadstring or load)(source, "=praise_helix/lib/native.lua"))(mod)
end

-- ------- cached globals (locals are register-allocated under LuaJIT)

local type, tostring, tonumber = type, tostring, tonumber
local pcall, xpcall, error = pcall, xpcall, error
local setmetatable, require = setmetatable, require
local rawget, rawset = rawget, rawset
local pairs, next = pairs, next
local floor, max = math.floor, math.max
local tremove = table.remove
local find = string.find
local traceback = (type(debug) == "table" and debug.traceback) or nil
local loadChunk = loadstring or load            -- Lua 5.1 / LuaJIT first

local okClear, tclear = pcall(require, "table.clear")      -- LuaJIT 2.1
if not okClear or type(tclear) ~= "function" then
  tclear = function(t) for k in pairs(t) do t[k] = nil end end
end

local random = (love and love.math and love.math.random) or math.random

local V = { mod = mod }

-- ------- logging: nothing is swallowed silently

local function log(level, msg)
  local l = mod.log
  if type(l) == "table" and type(l[level]) == "function" then
    pcall(l[level], l, "%s", msg)
  end
end
V.log = log

-- each distinct message once, so a fault that repeats every tick is
-- reported, not spammed
local logged = {}
local function logOnce(level, msg)
  msg = tostring(msg)
  if logged[msg] then return end
  logged[msg] = true
  log(level, msg)
end
V.logOnce = logOnce

-- structured errors: error({ code = ..., message = ... }), readable by
-- anything that tostring()s them
local ErrorMT = { __tostring = function(e)
  return "praise_helix [" .. tostring(e.code) .. "] " .. tostring(e.message)
end }
local function fail(code, message)
  error(setmetatable({ code = code, message = message }, ErrorMT), 0)
end

local function describe(err)
  if type(err) == "table" then return tostring(err.message or err) end
  return tostring(err)
end

-- ------- numbers

-- multipliers and scaling factors are kept to two decimal places
local function round2(x) return floor(x * 100 + 0.5) / 100 end

-- the game runs a fixed 60 logic ticks a second
local TICK_RATE = 60
local function ticks(seconds) return floor(seconds * TICK_RATE + 0.5) end

-- ------- which generation is this boot?

local function generation()
  local n = tonumber(mod.generation)
  if n == 1 or n == 2 or n == 3 or n == 4 or n == 5 then return n end
  local ok, GameVersion = pcall(require, "src.core.GameVersion")
  if ok and type(GameVersion) == "table" and type(GameVersion.generation) == "function" then
    local okG, g = pcall(GameVersion.generation)
    if okG and (g == 2 or g == 3 or g == 4 or g == 5) then return g end
    if not okG then logOnce("warn", "praise_helix: GameVersion.generation failed: " .. describe(g)) end
  end
  return 1
end
V.generation = generation()

-- ------- options

-- the first row only holds text: how to stop it (START+SELECT)
local hintRow = { key = "stop_hint", label = "STRTSLCT", type = "choice", default = "",
  choices = { { "", "" } } }

mod.options:define({
  hintRow,
  { key = "speed", label = "PRAISE HELIX", type = "choice", default = "off",
    choices = { { "OFF", "off" }, { "BRDJESUS", "brdjesus" }, { "HELIX", "helix" } } },
  { key = "events", label = "EVENTS", type = "choice", default = "on",
    choices = { { "ON", "on" }, { "OFF", "off" } } },
  { key = "battles", label = "BATTLES", type = "choice", default = "trainers",
    choices = { { "OFF", "off" }, { "TRAINERS", "trainers" }, { "ALL", "all" } } },
})

function V.option(key, default)
  local ok, v = pcall(mod.options.get, mod.options, key)
  if not ok then
    logOnce("warn", "praise_helix: reading option " .. tostring(key) .. " failed: " .. describe(v))
    return default
  end
  if v ~= nil then return v end
  return default
end

-- ------- internal modules (lib/*.lua), loaded once and cached
--
-- A mod's files live in its own folder (or zip), out of package.path's
-- reach, so they are read through mod:read and cached here the way
-- require caches into package.loaded.

local modules = {}

-- nil, message on failure
local function loadLib(name)
  local path = "lib/" .. name .. ".lua"
  local okRead, source = pcall(mod.read, mod, path)
  if not okRead then return nil, "could not read " .. path .. ": " .. describe(source) end
  if type(source) ~= "string" then return nil, path .. " is missing -- reinstall the mod" end
  local chunk, err = loadChunk(source, "=praise_helix/" .. path)
  if not chunk then return nil, path .. " did not compile: " .. tostring(err) end
  local okRun, value = pcall(chunk, V)
  if not okRun then return nil, path .. " failed to load: " .. describe(value) end
  return value
end

function V.require(name)
  local hit = modules[name]
  if hit ~= nil then return hit end
  local value, err = loadLib(name)
  if value == nil then fail("LIB_LOAD", err) end
  modules[name] = value
  return value
end

local Context = V.require("context")

-- ------- timing and shape of the crowd (all times in seconds)

-- Per speed:
--   gap         the average time between crowd presses
--   wander      how far the crowd's size swings each 10 s (rate x 1-w, 1, 1+w)
--   roles       who the crowd is, by share: followers / noise / herders / trolls
--   event       the chance that an event starts (EVENTS on), rolled every
--   eventEvery  ... this often
--   queue       HELIX: your own buttons go through the 0.6 s queue
local SPEEDS = {
  brdjesus = { gap = ticks(0.5), wander = 0.5, event = 0.25, eventEvery = ticks(15),
    roles = { follow = 45, noise = 35, herd = 13, troll = 7 } },
  -- HELIX's gap is 0.18 s so that, with every button in play, presses land
  -- about 0.22 s apart: a direction's 12-frame hold stretches the busiest
  -- moments, and this makes up for it
  helix = { gap = ticks(0.18), wander = 0.6, event = 1 / 3, eventEvery = ticks(10), queue = true,
    roles = { follow = 40, noise = 40, herd = 11, troll = 9 } },
}
local ROLE_ORDER = { "follow", "noise", "herd", "troll" }
local NROLES = #ROLE_ORDER

-- HELIX: one of the player's own inputs gets through every 0.6 s
local PLAYER_EVERY = ticks(0.6)
-- a direction is held this long (12 frames): it takes one step in the
-- overworld (a one-tick tap only turns the player on the Game Boy games),
-- short of the fastest interval
local HOLD = ticks(0.2)
-- A, B, START and SELECT are held this long instead (2 frames): long enough
-- to register, short enough that it still reads as one press
local HOLD_FACE = ticks(0.033)
-- START+SELECT must be held together this long to stop it
local STOP_HOLD = ticks(0.25)
-- every 10 s: the direction mix swings, the crowd re-sizes
local BEAT = ticks(10)
local MIX_EVERY = BEAT
local MIXES = { 0.8, 0.7, 0.6 }
local MIX_WEIGHTS = { 3, 4, 4 }          -- 8:2 a little less often
local SPEED_RECHECK = ticks(1)           -- the option is re-read once a second
-- what the followers remember of you
local MEMORY_SIZE = 8                    -- the last 8 inputs, oldest dropped
local RUN_CAP = 2                        -- mashing one button counts twice
-- events
local RIOT_PRESSES = { 3, 6 }            -- START, START, START...
local RIOT_GAP = ticks(0.17)             -- 10 ticks between riot presses
local STREAK_PRESSES = { 3, 5 }          -- one direction, again and again
local LULL_STEPS = ticks(4)              -- 4 s ...
local LULL_FACTOR = 3                    -- ... at a third of the rate

local BUTTONS = { "up", "down", "left", "right", "a", "b", "start", "select" }
local NBUTTONS = #BUTTONS
local MOVES = { "up", "down", "left", "right" }

-- How often the noise picks each non-direction button, relative to A.
-- SELECT sits about 15% under A, B and START; START is pushed further
-- ahead of it by the trolls and riots.
local BUTTON_WEIGHTS = { a = 1, b = 1, start = 1, select = 0.85 }

local MIX_TOTAL = 0
for i = 1, #MIX_WEIGHTS do MIX_TOTAL = MIX_TOTAL + MIX_WEIGHTS[i] end

-- On a gamepad, holding SELECT and pressing A or B is the recomp's own
-- shortcut for COLORS / TILT (src/core/Game.lua's padPressedBody): it reads
-- Input:isDown("select") the instant a REAL A/B press arrives, and that
-- can't tell your hold from a press this mod made.
local okGamepadMap, GamepadMap = pcall(require, "src.core.GamepadMap")
if not okGamepadMap then
  logOnce("info", "praise_helix: GamepadMap unavailable, guarding every pad press: " .. describe(GamepadMap))
end

-- ------- turning it off (START+SELECT)

-- The value the Mod Manager's own options page would write, the same four
-- places: the loader's live table (what mod.options:get reads), the save's
-- options (the next boot), the options file, and mod.options_changed.
local function setSpeed(game, v)
  local id = mod.id
  local loader = game and game.mods
  if type(loader) ~= "table" then return false end
  loader.modOptions = loader.modOptions or {}
  loader.modOptions[id] = loader.modOptions[id] or {}
  loader.modOptions[id].speed = v
  -- (the DS games keep their options on the game, not in the save)
  local save = game.save
  local options = type(save) == "table" and save.options or V.generation == 4 and game.options
    or V.generation == 5 and game.host
  if type(options) == "table" then
    options.modOptions = options.modOptions or {}
    options.modOptions[id] = options.modOptions[id] or {}
    options.modOptions[id].speed = v
  end
  if type(game.writeOptions) == "function" then
    local ok, err = pcall(game.writeOptions, game)
    if not ok then log("warn", "praise_helix: could not write the options file: " .. describe(err)) end
  end
  local events = loader.events
  if type(events) == "table" and type(events.emit) == "function" then
    local ok, err = pcall(events.emit, events, "mod.options_changed", { mod = id, key = "speed", value = v })
    if not ok then log("warn", "praise_helix: mod.options_changed failed: " .. describe(err)) end
  end
  return true
end

-- ------- the driver's state

local state = {
  speed = "off", cfg = nil, recheck = 0, tick = 0,
  armed = false,            -- false until the player is back in the overworld
  top = nil,                -- what was on top at the last step
  timer = 0, gap = 0, held = nil, heldFor = 0,
  playerTimer = 0, playerHeld = nil, playerHeldFor = 0,
  stopFor = 0, forcedOff = false,
  mix = 0.7, beat = 0, eventBeat = 0, crowd = 1, griefer = "down", owed = 0,
  event = nil, lullLeft = 0, lastSent = nil,
  memory = {}, runBtn = nil, runLen = 0,
  ourEdge = {}, oursHeld = {}, lastQueued = {}, queued = {},
  view = false, hookTicked = false, missed = 0,
  presses = 0,              -- every press this mod has started, numbered
  crowdPresses = 0,         -- only the crowd's, never your queued ones
  booted = false,           -- the boot-time OFF has been applied
  forcedValue = nil,        -- the stale speed a failed OFF left behind
}

-- pooled records: one per press slot, one for the running event
local SLOTS = { "held", "playerHeld" }
local FOR_KEY = { held = "heldFor", playerHeld = "playerHeldFor" }
local SLOT_REC = { held = { btn = nil, token = nil, serial = 0 },
  playerHeld = { btn = nil, token = nil, serial = 0 } }
local EVENT_REC = { kind = nil, left = 0, btn = nil }

local PREFIX = "mod:" .. tostring(mod.id) .. ":"

-- is anything but this mod holding `btn`?  (keyboard, pad, touch, another mod)
-- input.sources[btn] is a set keyed by source name, so it is walked with
-- next(); it holds a source or two, and find() makes no new strings.
local function physical(input, btn)
  local src = input.sources
  src = src and src[btn]
  if not src then return false end
  local source = next(src)
  while source ~= nil do
    if type(source) ~= "string" or find(source, PREFIX, 1, true) ~= 1 then return true end
    source = next(src, source)
  end
  return false
end

-- Is SELECT (or START) really held?  HeartGold and SoulSilver keep a pad's
-- SELECT back in the field until it is let go, and only note it on the game.
local function holding(game, input, btn)
  local st = input.state
  if st and st[btn] and physical(input, btn) then return true end
  return btn == "select" and V.generation == 4 and not not game.selectHeld
end

local function dropOurs(btn)
  local held = state.oursHeld
  local n = (held[btn] or 1) - 1
  held[btn] = n > 0 and n or nil
end

local function releaseToken(token)
  local ok, err = pcall(mod.input.release, mod.input, token)
  if not ok then logOnce("warn", "praise_helix: mod.input.release failed: " .. describe(err)) end
end

local function let(slot)
  local h = state[slot]
  if h then
    releaseToken(h.token)
    dropOurs(h.btn)
    h.token = nil
    state[slot] = nil
  end
  state[FOR_KEY[slot]] = 0
end

local function release()
  let("held")
  let("playerHeld")
end

local function pressInto(slot, game, btn)
  local ok, token = pcall(mod.input.press, mod.input, game, btn)
  if not ok then
    logOnce("warn", "praise_helix: mod.input.press failed: " .. describe(token))
    return false
  end
  if not token then return false end
  local rec = SLOT_REC[slot]
  state.presses = state.presses + 1
  rec.btn, rec.token, rec.serial = btn, token, state.presses
  state[slot] = rec
  state[FOR_KEY[slot]] = 0
  state.ourEdge[btn] = state.tick
  state.oursHeld[btn] = (state.oursHeld[btn] or 0) + 1
  return true
end

-- The d-pad is held for HOLD (so a direction takes a real step in the
-- overworld); A, B, START and SELECT for the shorter HOLD_FACE instead.
local HOLD_BUTTONS = { up = true, down = true, left = true, right = true }
local function holdFor(btn) return HOLD_BUTTONS[btn] and HOLD or HOLD_FACE end

-- The soft-reset chord is A+B+START+SELECT.  A random press must never be
-- the button that completes it (you holding three of them while the mod
-- happens to press the fourth would reset the game).
local CHORD = { a = true, b = true, start = true, select = true }
local CHORD_LIST = { "a", "b", "start", "select" }
local function completesChord(input, btn)
  if not CHORD[btn] then return false end
  local st = input.state
  if type(st) ~= "table" then return false end
  for i = 1, #CHORD_LIST do
    local b = CHORD_LIST[i]
    if b ~= btn and not st[b] then return false end
  end
  return true
end

-- ------- weighted draws, prepared once per table

-- per allowed-set: its directions, its other buttons and their cumulative
-- weights (allowed-sets are fixed tables from lib/context.lua)
local groups = setmetatable({}, { __mode = "k" })
local function groupsOf(allowed)
  local g = groups[allowed]
  if not g then
    local moves, others, cum, total = {}, {}, {}, 0
    for i = 1, NBUTTONS do
      local b = BUTTONS[i]
      if allowed[b] then
        if HOLD_BUTTONS[b] then
          moves[#moves + 1] = b
        else
          others[#others + 1] = b
          total = round2(total + (BUTTON_WEIGHTS[b] or 1))
          cum[#cum + 1] = total
        end
      end
    end
    g = { moves = moves, others = others, cum = cum, total = total }
    groups[allowed] = g
  end
  return g
end

local function pickOther(g)
  local others, cum = g.others, g.cum
  local n = #others
  if n == 0 then return nil end
  local r = random() * g.total
  for i = 1, n do
    if r < cum[i] then return others[i] end
  end
  return others[n]
end

local function pickMove(g)
  local moves = g.moves
  local n = #moves
  if n == 0 then return nil end
  return moves[random(1, n)]
end

local function pick(allowed, share)
  local g = groupsOf(allowed)
  if #g.moves > 0 and #g.others > 0 then
    if random() < (share or state.mix) then return pickMove(g) end
    return pickOther(g)
  end
  if #g.moves > 0 then return pickMove(g) end
  return pickOther(g)
end

local function newMix()
  local r = random() * MIX_TOTAL
  for i = 1, #MIXES do
    r = r - MIX_WEIGHTS[i]
    if r < 0 then return MIXES[i] end
  end
  return MIXES[#MIXES]
end

-- per roles table: cumulative shares, with and without the followers
-- (roles tables are treated as immutable: replace one to change it)
local roleCum = setmetatable({}, { __mode = "k" })
local function rolesOf(roles)
  local c = roleCum[roles]
  if not c then
    local all, rest, tAll, tRest = {}, {}, 0, 0
    for i = 1, NROLES do
      local k = ROLE_ORDER[i]
      local w = roles[k] or 0
      tAll = tAll + w
      if k ~= "follow" then tRest = tRest + w end
      all[i], rest[i] = tAll, tRest
    end
    c = { all = all, rest = rest, totalAll = tAll, totalRest = tRest }
    roleCum[roles] = c
  end
  return c
end

-- ------- the crowd

-- who presses next: a role drawn by share; skipFollow leaves the followers
-- out (nothing of yours to copy) and shares the rest out by weight
local function pickRole(cfg, skipFollow)
  local c = rolesOf(cfg.roles)
  local cum = skipFollow and c.rest or c.all
  local r = random() * (skipFollow and c.totalRest or c.totalAll)
  for i = 1, NROLES do
    if r < cum[i] then return ROLE_ORDER[i] end
  end
  return "noise"
end

-- the crowd's size for the next 10 s: busier, normal or quieter
local function newCrowd(cfg)
  local w = cfg.wander
  local k = random(1, 3)
  if k == 1 then return round2(1 - w) end
  if k == 2 then return 1 end
  return round2(1 + w)
end

local function startEvent(kind)
  if kind == "lull" then
    state.lullLeft = LULL_STEPS
    return
  end
  local range = (kind == "riot" and RIOT_PRESSES) or (kind == "streak" and STREAK_PRESSES) or nil
  if not range then
    logOnce("warn", "praise_helix: unknown event kind " .. tostring(kind))
    return
  end
  local ev = EVENT_REC
  ev.kind, ev.left, ev.btn = kind, random(range[1], range[2]), nil
  state.event = ev
end

local EVENT_KINDS = { "riot", "lull", "streak" }

-- the 10-second beat: the mix, the crowd's size, the griefer
local function onBeat(cfg)
  state.owed = 0
  state.mix = newMix()
  state.crowd = newCrowd(cfg)
  state.griefer = MOVES[random(1, 4)]
end

-- the event roll, on its own beat (15 s on BRDJESUS, 10 s on HELIX)
local function onEventBeat(cfg)
  if not state.event and state.lullLeft <= 0 and V.option("events", "on") == "on"
      and random() < cfg.event then
    startEvent(EVENT_KINDS[random(1, #EVENT_KINDS)])
  end
end

-- ticks until the next crowd press (after one of `btn`, or none)
-- A press can't start until the last one is let go, so a gap is never
-- shorter than the last press's hold (13 ticks after a direction).  At
-- HELIX's 0.18 s that floor is above the average itself; the ticks lost to
-- it are owed and taken off the next gaps (down to their own floor), so
-- short gaps after A/B/START/SELECT win it back and the rate still averages
-- out.  What's owed is wiped every 10 s, so a busy stretch never borrows
-- from a quiet one.
local function nextGap(cfg, btn)
  local min = (btn and holdFor(btn) or 0) + 1
  local ev = state.event
  if ev and ev.kind == "riot" then return max(RIOT_GAP, min) end
  -- the crowd's size scales the rate, so the gaps average out to the speed
  local g = cfg.gap / state.crowd * (0.5 + random())
  if state.lullLeft > 0 then g = g * LULL_FACTOR end
  g = g - state.owed
  local rounded = floor(g + 0.5)
  if rounded < min then
    state.owed = min - g
    return min
  end
  state.owed = 0
  return rounded
end

-- the followers' memory of you
local function forget()
  tclear(state.memory)
  state.runBtn, state.runLen = nil, 0
end

local function remember(input, b)
  -- never your START+SELECT off switch
  if (b == "start" and physical(input, "select")) or (b == "select" and physical(input, "start")) then
    return
  end
  -- mashing one button counts twice, no more
  if b == state.runBtn then
    if state.runLen >= RUN_CAP then return end
    state.runLen = state.runLen + 1
  else
    state.runBtn, state.runLen = b, 1
  end
  local m = state.memory
  if #m >= MEMORY_SIZE then tremove(m, 1) end
  m[#m + 1] = b
end

-- the oldest remembered input the screen allows (it is used up); entries
-- the screen does not allow stay for a screen that does
local function takeMemory(allowed, input)
  local m = state.memory
  for i = 1, #m do
    local b = m[i]
    if allowed[b] and not completesChord(input, b) then
      tremove(m, i)
      return b
    end
  end
  return nil
end

-- the button a crowd member presses here
local function crowdButton(cfg, allowed, input)
  local role = pickRole(cfg)
  if role == "follow" then
    local b = takeMemory(allowed, input)
    if b then return b end
    role = pickRole(cfg, true)        -- nothing of yours to copy here
  end
  if role == "herd" then
    local b = state.lastSent
    if b and allowed[b] then return b end
  elseif role == "troll" then
    if random() < 0.5 and allowed.start then return "start" end
    if allowed[state.griefer] then return state.griefer end
  end
  return pick(allowed)
end

-- ------- HELIX: the game sees only this mod's presses
--
-- While HELIX runs, the input's readers -- isDown and wasPressed, which
-- every screen of every generation reads buttons through -- answer
-- from this mod's own presses only.  The player's buttons are collected
-- raw and one is fed back in every 0.6 seconds.  The view is only in place
-- while HELIX is running, and it takes itself out if this mod stops
-- stepping for any reason: Input:step notices two steps with no tick from
-- the hook below.  (The view's functions are built once per install, never
-- per tick.)

-- the buttons that go through the queue; a DS has others, which stay yours
local QUEUED = {}
for i = 1, NBUTTONS do QUEUED[BUTTONS[i]] = true end
local function yours(btn) return V.generation >= 4 and not QUEUED[btn] end

local saved = nil   -- { input, isDown, wasPressed, isTouchDown, step, my* }

local function removeView()
  state.view = false
  local s = saved
  if not s then return end
  saved = nil
  local input = s.input
  if input.isDown == s.myDown then input.isDown = s.isDown end
  if input.wasPressed == s.myPressed then input.wasPressed = s.wasPressed end
  if s.myTouch and input.isTouchDown == s.myTouch then input.isTouchDown = s.isTouchDown end
  if input.step == s.myStep then input.step = s.step end
end

local function installView(input)
  if saved then
    if saved.input == input then state.view = true return end
    removeView()
  end
  local realDown, realPressed, realTouch, realStep =
    input.isDown, input.wasPressed, input.isTouchDown, input.step
  if type(realDown) ~= "function" or type(realPressed) ~= "function"
      or type(realStep) ~= "function" then
    logOnce("warn", "praise_helix: this engine's Input has no isDown/wasPressed/step to wrap; HELIX's queue is off")
    return
  end
  local oursHeld, ourEdge = state.oursHeld, state.ourEdge
  local s = { input = input, isDown = realDown, wasPressed = realPressed,
    isTouchDown = realTouch, step = realStep }
  s.myDown = function(self, btn)
    if state.view and not yours(btn) then return oursHeld[btn] ~= nil end
    return realDown(self, btn)
  end
  s.myPressed = function(self, btn)
    -- an edge this mod made this step -- even on a button you hold, which
    -- the real input would not count as new
    if state.view and not yours(btn) then return ourEdge[btn] == state.tick end
    return realPressed(self, btn)
  end
  if type(realTouch) == "function" then
    s.myTouch = function(self, btn)
      if state.view then return false end
      return realTouch(self, btn)
    end
  end
  s.myStep = function(self, ...)
    if state.hookTicked then
      state.hookTicked, state.missed = false, 0
    else
      state.missed = state.missed + 1
      if state.missed >= 2 then removeView() end
    end
    return realStep(self, ...)
  end
  input.isDown, input.wasPressed, input.step = s.myDown, s.myPressed, s.myStep
  if s.myTouch then input.isTouchDown = s.myTouch end
  saved = s
  state.view, state.missed = true, 0
end

-- ------- the player's own presses, for the followers (and HELIX's queue)
--
-- Read raw, never through the view: the queue holds this step's keyboard
-- and touch presses (also a tap pressed and let go inside one step); the
-- last step's `pressed` adds the gamepad's, which Input:step polls itself.
-- This mod's own presses are left out by their edge ledger.
local function recordPlayer(input)
  local queued, last = state.queued, state.lastQueued
  for i = 1, NBUTTONS do queued[BUTTONS[i]] = nil end
  local q = input.pressQueue
  if q then
    for i = 1, #q do
      local b = q[i]
      queued[b] = true
      remember(input, b)
    end
  end
  local pressed = input.pressed
  if pressed then
    local prev = state.tick - 1
    local ourEdge = state.ourEdge
    for i = 1, NBUTTONS do
      local b = BUTTONS[i]
      if pressed[b] and not last[b] and ourEdge[b] ~= prev then remember(input, b) end
    end
  end
  state.queued, state.lastQueued = last, queued
end

-- ------- arming, pausing, stopping

local function disarm()
  release()
  removeView()
  forget()
  state.armed = false
  state.timer, state.playerTimer = 0, 0
  state.event, state.lullLeft = nil, 0
end

local function stop(game)
  disarm()
  state.stopFor = 0
  if not setSpeed(game, "off") then state.forcedOff, state.forcedValue = true, state.speed end
  state.speed, state.cfg = "off", nil
  log("info", "START+SELECT held: Praise Helix turned OFF")
end

-- Always OFF at boot: a speed saved from last time is set back to OFF
-- before the first tick can use it, so it only ever runs after you turn it
-- on in OPTIONS this session.
local function bootOff(game)
  state.booted = true
  local v = V.option("speed", "off")
  state.speed, state.cfg = "off", nil
  state.recheck = SPEED_RECHECK
  if v == "off" then return end
  if setSpeed(game, "off") then
    log("info", "Praise Helix starts OFF; turn it on in its OPTIONS")
  else
    -- the option could not be written: hold it OFF until it is changed
    state.forcedOff, state.forcedValue = true, v
    logOnce("warn", "praise_helix: could not reset the saved speed to OFF; holding it OFF")
  end
end

local function readSpeed()
  local v = V.option("speed", "off")
  -- a held OFF lifts once the option really changes
  if state.forcedOff and v ~= state.forcedValue then state.forcedOff, state.forcedValue = false, nil end
  if v ~= state.speed then
    state.speed = v
    disarm()          -- any change waits for the overworld again
  end
  -- (an old DIGRAT setting, or anything unknown, reads as OFF)
  state.cfg = (not state.forcedOff) and SPEEDS[v] or nil
end

-- the oldest of your queued inputs, or the button you are holding
local function nextCommand(input)
  local cmd = tremove(state.memory, 1)
  if cmd then return cmd end
  for i = 1, NBUTTONS do
    local b = BUTTONS[i]
    if physical(input, b) then return b end
  end
  return nil
end

-- HELIX: the player's own queue
local function stepQueue(game, input)
  if not state.view then installView(input) end
  local ph = state.playerHeld
  if ph then
    state.playerHeldFor = state.playerHeldFor + 1
    if state.playerHeldFor >= holdFor(ph.btn) then let("playerHeld") end
  end
  state.playerTimer = state.playerTimer + 1
  -- never a second press while one is still going: our own presses never
  -- overlap each other, the crowd's included
  if state.playerTimer < PLAYER_EVERY or state.playerHeld or state.held or state.stopFor ~= 0 then
    return
  end
  state.playerTimer = 0
  local cmd = nextCommand(input)
  -- the player's own command: theirs to steer, so it is not limited
  if cmd and not completesChord(input, cmd) then pressInto("playerHeld", game, cmd) end
end

-- the button an event presses now (nil: nothing allowed); counts it down
local function eventButton(ev, allowed)
  ev.left = ev.left - 1
  if ev.left <= 0 then state.event = nil end
  if not allowed then return nil end
  if ev.kind == "riot" then
    return allowed.start and "start" or nil
  end
  if not ev.btn then ev.btn = pickMove(groupsOf(allowed)) end
  local b = ev.btn
  return (b and allowed[b]) and b or nil
end

local function stepCrowd(game, input, cfg)
  local held = state.held
  if held then
    state.heldFor = state.heldFor + 1
    if state.heldFor >= holdFor(held.btn) or completesChord(input, held.btn) then let("held") end
  end
  state.timer = state.timer + 1
  -- never a second press while one is still going (yours in HELIX's queue
  -- included)
  if state.timer < state.gap or state.held or state.playerHeld then return end
  state.timer = 0
  -- while you are holding the off switch, nothing new is pressed
  if state.stopFor > 0 then
    state.gap = nextGap(cfg, nil)
    return
  end
  local allowed = Context.allowed(game)
  local btn
  local ev = state.event
  if ev then
    btn = eventButton(ev, allowed)
  elseif allowed then
    btn = crowdButton(cfg, allowed, input)
  end
  if btn and allowed and not completesChord(input, btn)
      and pressInto("held", game, Context.sent(allowed, btn)) then
    state.lastSent = btn
    state.crowdPresses = state.crowdPresses + 1
  end
  -- (an event's riot gaps run from here too)
  state.gap = nextGap(cfg, btn)
end

local function step(game)
  local input = game and game.input
  if type(input) ~= "table" then return end
  if not state.booted then bootOff(game) return end

  -- OFF: count down to the once-a-second option check, nothing else
  state.recheck = state.recheck - 1
  if state.recheck <= 0 then
    state.recheck = SPEED_RECHECK
    readSpeed()
  end
  local cfg = state.cfg
  if not cfg then
    if state.held or state.playerHeld or saved then disarm() end
    return
  end

  state.tick = state.tick + 1
  state.hookTicked = true

  -- START+SELECT held together: the off switch, ahead of everything
  if holding(game, input, "start") and holding(game, input, "select") then
    state.stopFor = state.stopFor + 1
    if state.stopFor == 1 then
      -- the START (or SELECT) that began it is not something to copy
      local m = state.memory
      while m[#m] == "start" or m[#m] == "select" do m[#m] = nil end
    end
    if state.stopFor >= STOP_HOLD then stop(game) return end
  else
    state.stopFor = 0
  end

  -- what is on top; the screens are only looked at when this changes
  local top = Context.top(game)
  if top ~= state.top then
    local prev = state.top
    state.top = top
    if state.armed and Context.locks(game, prev, top) then
      disarm()
    elseif state.held then
      local allowed = Context.allowed(game)
      if not (allowed and (allowed[state.held.btn] or state.held.btn == "y")) then let("held") end
    end
  end

  if not state.armed then
    -- waits for the plain overworld: turning it on in a menu, or a pause
    -- for a screen it stays out of, never sends chaos into the menus
    if not Context.overworld(game, top) then return end
    state.armed = true
    state.timer, state.playerTimer, state.beat, state.eventBeat = 0, 0, 0, 0
    state.mix, state.crowd, state.griefer = newMix(), newCrowd(cfg), MOVES[random(1, 4)]
    state.owed = 0
    state.gap = nextGap(cfg, nil)
  end

  -- the 10-second beat, and the event roll on its own beat
  state.beat = state.beat + 1
  if state.beat >= BEAT then state.beat = 0; onBeat(cfg) end
  state.eventBeat = state.eventBeat + 1
  if state.eventBeat >= cfg.eventEvery then state.eventBeat = 0; onEventBeat(cfg) end
  if state.lullLeft > 0 then state.lullLeft = state.lullLeft - 1 end

  -- your own presses, for the followers
  recordPlayer(input)

  if cfg.queue then
    stepQueue(game, input)
  elseif saved then
    removeView()
    let("playerHeld")
    state.playerTimer = 0
  end

  stepCrowd(game, input, cfg)
end

-- ------- TPP achievements (only when Recomp Achievements is installed)

V.physical, V.BUTTONS, V.state = physical, BUTTONS, state
-- (it does not know the DS games yet)
local okAch, Ach = true, nil
if V.generation < 4 then okAch, Ach = pcall(V.require, "achievements") end
if not okAch then
  log("warn", "praise_helix: achievements disabled: " .. describe(Ach))
  Ach = nil
elseif type(Ach) ~= "table" or not Ach.active then
  Ach = nil
end

-- ------- hooks

-- the stack trace goes with the message, so a fault can be found
local function onError(err)
  local msg = describe(err)
  if traceback then return traceback(msg, 2) end
  return msg
end

-- xpcall takes no extra arguments in Lua 5.1, so the game is handed over
-- through an upvalue rather than a fresh closure every tick
local stepGame = nil
local function runStep() return step(stepGame) end
local function runObserve() return Ach.observe(stepGame) end

mod.hooks:wrap("input.step", function(nextStep, game, dt)
  stepGame = game
  -- the achievements look first: before this tick's presses, so the A the
  -- game just acted on is still the one wasPressed reports
  if Ach then
    local okO, errO = xpcall(runObserve, onError)
    if not okO then logOnce("warn", "praise_helix: achievements: " .. tostring(errO)) end
  end
  local ok, err = xpcall(runStep, onError)
  stepGame = nil
  if not ok then
    logOnce("warn", "praise_helix: step failed, chaos paused: " .. tostring(err))
    local okD, errD = pcall(disarm)
    if not okD then logOnce("error", "praise_helix: could not disarm: " .. describe(errD)) end
  end
  return nextStep(game, dt)
end)

-- Never let our own held SELECT -- the chaos, or your own command echoed
-- back in HELIX -- complete the recomp's SELECT+A (COLORS) or SELECT+B
-- (TILT) shortcut on a button you pressed for an ordinary reason.  Our
-- SELECT steps aside for just that one real press and comes straight back
-- after, so your own SELECT, genuinely held, still works as it always did.
-- SELECT is genuinely held for HOLD_FACE ticks, so this is load-bearing:
-- that short window is exactly when a real press could land on ours.
local LIFTED = {}                    -- pooled: the slots lifted this press

local function liftOurSelect()
  local n = 0
  for i = 1, #SLOTS do
    local slot = SLOTS[i]
    local h = state[slot]
    if h and h.btn == "select" then
      releaseToken(h.token)
      n = n + 1
      LIFTED[n] = slot
    end
  end
  return n
end

local function restoreOurSelect(game, n)
  for i = 1, n do
    local slot = LIFTED[i]
    LIFTED[i] = nil
    local rec = state[slot]
    local ok, token = pcall(mod.input.press, mod.input, game, "select")
    if ok and token and rec then
      rec.token = token
    else
      if not ok then logOnce("warn", "praise_helix: could not restore SELECT: " .. describe(token)) end
      -- it could not come back: let it go for good, ledger included
      if rec then
        dropOurs("select")
        rec.token = nil
      end
      state[slot] = nil
      state[FOR_KEY[slot]] = 0
    end
  end
end

-- Only a real A/B/X/Y/leftshoulder press can complete that chord (see
-- GamepadMap.displayChordDigit); if GamepadMap can't be read, guard every
-- press rather than none.
local function chordCapable(button)
  if not okGamepadMap then return true end
  local ok, digit = pcall(GamepadMap.displayChordDigit, button)
  if not ok then
    logOnce("warn", "praise_helix: GamepadMap.displayChordDigit failed: " .. describe(digit))
    return true
  end
  return digit ~= nil
end

-- ------- TILT and COLORS are off while it runs
--
-- The recomp's display ladder: "2" cycles COLORS (Gen 1) / COLOR (Gen 2),
-- "3" cycles TILT (all four; Gen 3 and 4 have no COLORS key).  On a gamepad,
-- SELECT+A / SELECT+B send that same "2" / "3" (GamepadMap.displayChordDigit).
-- While PRAISE HELIX is on:
--   keyboard  the 2 / 3 hotkey is swallowed, only where the game would have
--             read it as the hotkey (a screen that owns the keyboard, a key
--             capture or a bound key still gets it)
--   gamepad   the chord is skipped and the A / B press goes on to the game
--             as the plain button it is, exactly as with SELECT up

local DISPLAY_DIGIT = { ["2"] = true, ["3"] = true }
local okInputMod, InputMod = pcall(require, "src.core.Input")
if not okInputMod or type(InputMod) ~= "table" then InputMod = nil end

local function hotkeyOf(key)
  local hk = InputMod and InputMod.hotkeyKey
  if type(hk) ~= "function" then return key end
  local ok, v = pcall(hk, key)
  if not ok then
    logOnce("warn", "praise_helix: Input.hotkeyKey failed: " .. describe(v))
    return key
  end
  return v
end

-- would this key press reach the game's TILT / COLORS hotkey?
local function isDisplayHotkey(game, key)
  local hk = hotkeyOf(key)
  local gen = V.generation
  if gen >= 3 then
    if hk ~= "3" then return false end
    local input = game.input
    if type(input) == "table" and (input.captureArmed
        or (type(input.keyBindings) == "table" and input.keyBindings[key] ~= nil)) then
      return false
    end
    return true
  end
  if not DISPLAY_DIGIT[hk] then return false end
  if gen == 1 then
    -- Red/Blue/Yellow hand the key to the screen on top first
    local stack = game.stack
    local top = type(stack) == "table" and type(stack.top) == "function" and stack:top()
    if type(top) == "table" and top.onKeyPressed then return false end
  end
  return true
end

mod.hooks:wrap("input.key", function(nextKey, game, ctx)
  if state.cfg and type(ctx) == "table" and ctx.phase == "pressed" and type(game) == "table"
      and isDisplayHotkey(game, ctx.key) then
    return                           -- TILT / COLORS: off while it runs
  end
  return nextKey(game, ctx)
end)

-- The gamepad chord.  Gen 1 and 2 turn it into self:keypressed(digit),
-- Gen 3 into self:_hotkey(digit), Gen 4 and 5 into self:tiltStep(); for the one pad press, that method is
-- stood in for on the game object, and put back straight after.
local CHORD_METHOD = (V.generation >= 4) and "tiltStep" or (V.generation == 3) and "_hotkey" or "keypressed"
local padCtx, padReal = nil, nil

local function bypassChord(self, key)
  if CHORD_METHOD == "tiltStep" then return false end    -- Gen 4 and 5 go on to the button
  if DISPLAY_DIGIT[key] and padCtx then
    if CHORD_METHOD == "_hotkey" then return false end   -- Gen 3 goes on to the button
    -- Gen 1/2: the one thing padPressedBody does after the chord
    local input = InputMod or self.input
    if type(input) == "table" and type(input.gamepadpressed) == "function" then
      input:gamepadpressed(padCtx.joystick, padCtx.button)
    end
    return
  end
  return padReal(self, key)
end

local function displayChordButton(button)
  if not okGamepadMap then return false end
  local ok, digit = pcall(GamepadMap.displayChordDigit, button)
  return ok and DISPLAY_DIGIT[digit] == true
end

-- nextPad with the chord stood in for when it could fire
local function padThrough(nextPad, game, ctx)
  if not (state.cfg and type(game) == "table" and displayChordButton(ctx.button)) then
    return pcall(nextPad, game, ctx)
  end
  local real = game[CHORD_METHOD]
  if type(real) ~= "function" then return pcall(nextPad, game, ctx) end
  local own = rawget(game, CHORD_METHOD)
  padCtx, padReal = ctx, real
  rawset(game, CHORD_METHOD, bypassChord)
  local ok, a, b, c = pcall(nextPad, game, ctx)
  rawset(game, CHORD_METHOD, own)
  padCtx, padReal = nil, nil
  return ok, a, b, c
end

mod.hooks:wrap("input.gamepad", function(nextPad, game, ctx)
  if type(ctx) == "table" and ctx.phase == "pressed" and chordCapable(ctx.button) then
    local n = liftOurSelect()
    local ok, a, b, c = padThrough(nextPad, game, ctx)
    restoreOurSelect(game, n)
    if not ok then error(a, 0) end
    return a, b, c
  end
  return nextPad(game, ctx)
end)

mod.events:on("mod.options_changed", function(ev)
  if type(ev) == "table" and ev.mod == mod.id and ev.key == "speed" then
    if ev.value ~= "off" then state.forcedOff, state.forcedValue = false, nil end
    state.recheck = 0          -- read on the next step
  end
end)

mod.exports.version = "2.0.0"
mod.exports._internal = { V = V, context = Context, state = state, step = step,
  setSpeed = setSpeed, SPEEDS = SPEEDS, HOLD = HOLD, PLAYER_EVERY = PLAYER_EVERY,
  STOP_HOLD = STOP_HOLD, MIX_EVERY = MIX_EVERY, BEAT = BEAT, MIXES = MIXES,
  MIX_WEIGHTS = MIX_WEIGHTS, MEMORY_SIZE = MEMORY_SIZE, RUN_CAP = RUN_CAP,
  RIOT_PRESSES = RIOT_PRESSES, RIOT_GAP = RIOT_GAP, STREAK_PRESSES = STREAK_PRESSES,
  LULL_STEPS = LULL_STEPS, LULL_FACTOR = LULL_FACTOR, BUTTON_WEIGHTS = BUTTON_WEIGHTS,
  TICK_RATE = TICK_RATE, ticks = ticks, round2 = round2,
  pick = pick, newMix = newMix, pickRole = pickRole, newCrowd = newCrowd,
  startEvent = startEvent, onBeat = onBeat, onEventBeat = onEventBeat, nextGap = nextGap,
  crowdButton = crowdButton, hintRow = hintRow, HOLD_BUTTONS = HOLD_BUTTONS,
  HOLD_FACE = HOLD_FACE, holdFor = holdFor, pressInto = pressInto, let = let,
  isDisplayHotkey = isDisplayHotkey, bootOff = bootOff, achievements = Ach,
  viewInstalled = function() return saved ~= nil end }
