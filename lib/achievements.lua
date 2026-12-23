-- Praise Helix / achievements: TPP lore achievements, through Recomp
-- Achievements (github.com/ElvieBlooms/recomp_achievements, provider API 1.x).
--
-- When that mod is not installed (or speaks another major API), this does
-- nothing at all: no hooks, no events, no per-tick work.  When it is, the
-- list in lib/ach_list.lua is registered under Praise Helix's own tab, and
-- this file watches the game for each one.  The framework keeps the records
-- (in the save, so they rewind and travel with it); progress counters such
-- as Bloody Sunday's 12 releases are its progress too.
--
-- Whether PRAISE HELIX's crowd is on makes no difference: a Helix Fossil
-- the crowd selected was still consulted.  The one exception is
-- Conscientious Objector: 10 minutes of watching the crowd play without a
-- press of YOURS.  Its time only runs from one crowd press to the next, so
-- standing around with PRAISE HELIX off, or paused, earns nothing.
--
-- How each is seen (engine source, github.com/bryanthaboi/gen1recomp):
--   evolutions        pokemon.evolved { fromSpecies, toSpecies }
--   Togepi hatching   egg.hatched (Gen 2 / Gen 3)
--   battles           battle.started / fainted / ball_thrown /
--                     damage_dealt (crit) / ended; each generation's
--                     battle object is read through its own fields
--   blackouts         world.blacked_out
--   fossil revival    pokemon.before_give (FireRed / LeafGreen)
--   Hall of Fame      the HallOfFame / Gen2HallOfFame screen being pushed
--                     (Gen 1 / 2), GAME_STAT_ENTERED_HOF going up (Gen 3)
--   PC releases       Gen 1  the box shrinking under the release list
--                     Gen 2  src.core.gen2.Boxes release / releaseFromParty
--                     Gen 3  src.ui.game3.release_seq reaching "released"
--   bag selections    A on a bag row (read the tick before, so the row is
--                     the one the press landed on): the Helix Fossil, and
--                     key items in battle
--   tosses            a Nugget / Revive gone from bag + PC + party while the
--                     bag is open outside a battle or shop, and not used
--   START9            the START menu opening and closing straight back to
--                     the overworld, nine times with no step between
--   floor tiles       world.stepped's metatile behavior (Gen 3) inside a
--                     Gym or hideout
--   party / items     polled once a second (boxes every five seconds),
--                     and never again once earned

local V = ...

local type, tostring, tonumber, pcall, require = type, tostring, tonumber, pcall, require
local pairs, ipairs = pairs, ipairs
local find, sub = string.find, string.sub

local mod = V.mod
local A = { active = false }

local function info(msg) local l = V.log if type(l) == "function" then l("info", msg) end end
local function warn(msg) local l = V.logOnce if type(l) == "function" then l("warn", msg) end end

-- ------------------------------------------------------------------ connect

local found = type(mod.find) == "function" and mod.find("recomp_achievements") or nil
local ach = type(found) == "table" and found.exports or nil
if type(ach) ~= "table" then
  info("praise_helix: Recomp Achievements not installed; TPP achievements stay off")
  return A
end
local major = tonumber(tostring(ach.apiVersion or ""):match("^(%d+)"))
if major ~= 1 or type(ach.connect) ~= "function" then
  warn("praise_helix: Recomp Achievements API " .. tostring(ach.apiVersion)
    .. " is not 1.x; TPP achievements stay off")
  return A
end

local List = V.require("ach_list")
local R = V.require("ach_read")
local Context = V.require("context")
local gen = R.gen

local handle, code, message = ach.connect(mod, { tab = List.TAB })
if not handle then
  warn("praise_helix: could not connect to Recomp Achievements: " .. tostring(code) .. " " .. tostring(message))
  return A
end
local okCount, errors = handle:registerMany(List.LIST)
for i, err in pairs(errors or {}) do
  local def = List.LIST[i]
  warn("praise_helix: achievement " .. tostring(def and def.id) .. " rejected: "
    .. tostring(err[1]) .. " " .. tostring(err[2]))
end
info("praise_helix: registered " .. tostring(okCount) .. " TPP achievements")
A.active = true
A.handle = handle

-- ------------------------------------------------------------------ awarding

-- earned (or not on this game) ids, so nothing is asked for twice
local done = {}
local QUIET = { already_unlocked = true, wrong_game = true }

local function award(id)
  if done[id] then return end
  local ok, why = handle:unlock(id)
  if ok or QUIET[why] then
    done[id] = true
  elseif why ~= "no_save" and why ~= "rate_limited" then
    warn("praise_helix: unlock " .. id .. ": " .. tostring(why))
  end
end

local function bump(id, by)
  if done[id] then return end
  local ok, why = handle:addProgress(id, by or 1)
  if ok then
    if handle:isUnlocked(id) then done[id] = true end
  elseif QUIET[why] then
    done[id] = true
  elseif why ~= "no_save" and why ~= "rate_limited" then
    warn("praise_helix: progress " .. id .. ": " .. tostring(why))
  end
end
A.award, A.bump = award, bump

-- ------------------------------------------------------------------ state

local TICKS = 60                         -- the engine's fixed logic rate
local IDLE_TICKS = 10 * 60 * TICKS       -- Conscientious Objector: 10 minutes
local CROWD_GAP = 6 * TICKS              -- a longer wait than this between crowd
                                         -- presses is a pause (a lull's is 4.5 s)
local POLL = TICKS                       -- party / items once a second
local BOX_POLL = 5 * TICKS               -- the boxes every five seconds
local TOSS_POLL = 6                      -- the bag's counts while it is open
local USE_WINDOW = 2 * TICKS             -- an item.use this recent is no toss
local START9 = 9
local FLOOR_GOAL = 50

local S = {
  ready = false, game = nil, tick = 0,
  cursor = nil, cursorKey = false, cursorBattle = false,
  idle = 0, idleGap = 0, crowdSeen = nil,
  inStart = false, starts = 0,
  relList = nil, relSnap = {}, relCount = 0,
  seqActive = false, seqDone = false, seqMon = nil,
  tossOpen = false, tossBase = {}, tossTimer = 0, used = {},
  battle = nil,
  floorKey = nil, floor = 0,
  poll = 0, boxPoll = 0, hof = nil, hofTick = -1e9,
}
A.state = S

local function reset()
  for k in pairs(done) do done[k] = nil end
  S.cursor, S.cursorKey, S.cursorBattle = nil, false, false
  S.idle, S.idleGap, S.crowdSeen = 0, 0, nil
  S.inStart, S.starts = false, 0
  S.relList, S.relCount = nil, 0
  S.seqActive, S.seqDone, S.seqMon = false, false, nil
  S.tossOpen, S.tossTimer = false, 0
  for k in pairs(S.tossBase) do S.tossBase[k] = nil end
  for k in pairs(S.used) do S.used[k] = nil end
  S.battle, S.floorKey, S.floor = nil, nil, 0
  S.poll, S.boxPoll, S.hof = 0, 0, nil
  for _, def in ipairs(List.LIST) do
    if handle:isUnlocked(def.id) then done[def.id] = true end
  end
end

-- the live game: the one the input.step hook last saw, else mod.game
local function gameNow()
  if S.game then return S.game end
  local ok, g = pcall(function() return mod.game end)
  return ok and type(g) == "table" and g or nil
end

local function session()
  return gen == 3 and R.save(gameNow()) or nil
end

-- engine modules (the sandbox's package.loaded is not the engine's, so
-- they are reached through require, once each)
local engineMods = {}
local function engine(name)
  local hit = engineMods[name]
  if hit == nil then
    local ok, m = pcall(require, name)
    hit = (ok and type(m) == "table") and m or false
    engineMods[name] = hit
  end
  return hit or nil
end

-- ------------------------------------------------------------------ sets

local function set(...)
  local s = {}
  for _, v in ipairs({ ... }) do s[v] = true end
  return s
end

local EVOLUTIONS = {
  ["EEVEE>FLAREON"] = "tpp_red_false_prophet",
  ["PIDGEOTTO>PIDGEOT"] = "tpp_red_bird_jesus",
  ["CROCONAW>FERALIGATR"] = "tpp_crystal_lazorgator",
  ["EEVEE>ESPEON"] = "tpp_crystal_burrito_espeon",
  ["MARILL>AZUMARILL"] = "tpp_emerald_m4_azumarill",
  ["MEOWTH>PERSIAN"] = "tpp_fr_chairman_meow",
  ["SANDSHREW>SANDSLASH"] = "tpp_fr_s_tank",
  ["OMANYTE>OMASTAR"] = "tpp_global_lord_helix_ascends",
}
local FOSSIL_MONS = set("OMANYTE", "OMASTAR", "KABUTO", "KABUTOPS", "AERODACTYL")
local REVIVED = set("OMANYTE", "KABUTO")
local RATTATAS = set("RATTATA", "RATICATE")
local SHEDINJA = set("SHEDINJA")
local TOSSABLE = { "NUGGET", "REVIVE" }
-- each fossil holder: its item, and the species that also counts
local HOLDERS = {
  { id = "tpp_global_helix_holder", item = "HELIX_FOSSIL", species = set("OMANYTE") },
  { id = "tpp_global_dome_holder", item = "DOME_FOSSIL", species = set("KABUTO") },
  { id = "tpp_global_old_amber", item = "OLD_AMBER", species = set("AERODACTYL") },
}

-- ------------------------------------------------------------------ releases

local function onRelease(mon)
  local sp = R.monSpecies(mon, session())
  bump("tpp_global_bloody_sunday")
  bump("tpp_global_pc_demands_blood")
  if not sp then return end
  if sp == "RATTATA" then award("tpp_red_goodbye_jay_leno") end
  if not done.tpp_emerald_zexinja and R.types(gameNow(), sp, session()).FIRE
      and R.hasSpecies(gameNow(), SHEDINJA, false) then
    award("tpp_emerald_zexinja")
  end
end
A.onRelease = onRelease

-- Gen 2: the two module functions every release goes through
if gen == 2 then
  local okB, Boxes = pcall(require, "src.core.gen2.Boxes")
  if okB and type(Boxes) == "table" and not Boxes.__praiseHelix then
    Boxes.__praiseHelix = true
    for _, name in ipairs({ "release", "releaseFromParty" }) do
      local orig = Boxes[name]
      if type(orig) == "function" then
        Boxes[name] = function(...)
          local ok, mon = orig(...)
          if ok and type(mon) == "table" and S.ready then
            local okR, err = pcall(onRelease, mon)
            if not okR then warn("praise_helix: release watch: " .. tostring(err)) end
          end
          return ok, mon
        end
      end
    end
  elseif not okB then
    warn("praise_helix: src.core.gen2.Boxes unavailable; releases are not counted")
  end
end

-- Gen 1: the release list on the stack, and the box it lists
local function inStack(game, state)
  local st = type(game.stack) == "table" and game.stack.states
  if type(st) ~= "table" then return false end
  for i = 1, #st do if st[i] == state then return true end end
  return false
end

local function activeBox1(game)
  local s = R.save(game)
  local boxes = s and s.boxes
  return type(boxes) == "table" and boxes[s.currentBox or 1] or nil
end

local function snapBox(box)
  local snap = S.relSnap
  for i = #snap, 1, -1 do snap[i] = nil end
  for i = 1, #box do snap[i] = box[i] end
  S.relCount = #box
end

local function watchRelease1(game, top)
  if type(top) == "table" and top.kind == "pc_box_release" and S.relList ~= top then
    S.relList = top
    local box = activeBox1(game)
    if box then snapBox(box) end
  end
  local list = S.relList
  if not list then return end
  local box = activeBox1(game)
  if box and #box < S.relCount then
    -- the first slot that changed is the one released (table.remove)
    local snap = S.relSnap
    for i = 1, S.relCount do
      if box[i] ~= snap[i] then onRelease(snap[i]) break end
    end
    snapBox(box)
  end
  if not inStack(game, list) then S.relList = nil end
end

-- Gen 3: ReleaseSeq, party and box alike
local function watchRelease3()
  local seq = engine("src.ui.game3.release_seq")
  if type(seq) ~= "table" or not seq.active then
    S.seqActive, S.seqDone, S.seqMon = false, false, nil
    return
  end
  if not S.seqActive then
    S.seqActive, S.seqDone, S.seqMon = true, false, seq.mon
  end
  local st = seq.state
  if not S.seqDone and not seq.returns and (st == "released" or st == "bye" or st == "done") then
    S.seqDone = true
    if type(S.seqMon) == "table" then onRelease(S.seqMon) end
  end
end

-- ------------------------------------------------------------------ the bag

-- the row the bag cursor is on: item name, is it a key item, in battle?
local function bagCursor(game, top)
  if gen == 3 then
    local Bag = engine("src.ui.game3.bag_menu")
    if type(Bag) ~= "table" or not Bag.open or Bag.mode ~= "list" or type(Bag.list) ~= "function" then
      return nil
    end
    local ok, rows = pcall(Bag.list)
    local row = ok and type(rows) == "table" and rows[Bag.cursor or 1]
    if type(row) ~= "table" then return nil end
    local pocket = type(Bag.currentPocket) == "function" and Bag.currentPocket() or nil
    return R.item(row.id, R.save(game)), pocket == "KEY_ITEMS", Bag._battle == true
  end
  if type(top) ~= "table" then return nil end
  if gen == 2 then
    if top.screenId ~= "Gen2PackMenu" or top.submenu or top.give then return nil end
    local row = type(top.rows) == "table" and top.rows[top.index or 1]
    if type(row) ~= "table" then return nil end
    local pocket = type(top.pocket) == "function" and top:pocket()
    local battle = type(top.inBattle) == "function" and top:inBattle() or false
    return R.item(row.id), type(pocket) == "table" and pocket.id == "KEY_ITEM", battle and true or false
  end
  if top.kind ~= "bag" or type(top.items) ~= "table" then return nil end
  local row = top.items[top.index or 1]
  if type(row) ~= "table" or row.cancel then return nil end
  local id = R.item(row.value)
  local data = type(game.data) == "table" and game.data.items
  local def = type(data) == "table" and id and data[id]
  local battle = false
  local st = type(game.stack) == "table" and game.stack.states
  if type(st) == "table" then
    for i = 1, #st do
      local s = st[i]
      if type(s) == "table" and s.screenId == "BattleState" then battle = true break end
    end
  end
  return id, type(def) == "table" and def.keyItem == true, battle
end

local function onBagSelect(item, isKey, inBattle)
  if item == "HELIX_FOSSIL" then award("tpp_red_helix_consult") end
  if inBattle and isKey then bump("tpp_global_key_item_spam") end
end
A.onBagSelect = onBagSelect

-- is the plain bag open, outside a battle, shop or chooser?
local function bagOpen(game, top)
  if gen == 3 then
    local Bag = engine("src.ui.game3.bag_menu")
    return type(Bag) == "table" and Bag.open == true and not Bag._battle
      and Bag._onChoose == nil and Bag._location == nil
  end
  local st = type(game.stack) == "table" and game.stack.states
  if type(st) ~= "table" then return false end
  local bag = false
  for i = 1, #st do
    local s = st[i]
    if type(s) == "table" then
      local id = s.screenId
      if id == "BattleState" or id == "Gen2BattleState" then return false end
      if (gen == 1 and id == "BagMenu") or (gen == 2 and id == "Gen2PackMenu" and not s.give) then
        bag = true
      end
    end
  end
  return bag and top ~= false
end

local function watchToss(game, top)
  if not bagOpen(game, top) then
    S.tossOpen = false
    return
  end
  S.tossTimer = S.tossTimer - 1
  if S.tossOpen and S.tossTimer > 0 then return end
  S.tossTimer = TOSS_POLL
  local base = S.tossBase
  for _, item in ipairs(TOSSABLE) do
    local n = R.itemTotal(game, item)
    local before = base[item]
    if S.tossOpen and before and n < before
        and S.tick - (S.used[item] or -1e9) > USE_WINDOW then
      award("tpp_global_nugget_toss")
    end
    base[item] = n
  end
  S.tossOpen = true
end

-- ------------------------------------------------------------------ START9

local function isStartMenu(top)
  if type(top) ~= "table" then return false end
  if gen == 3 then return top.id == "start" end
  return top.screenId == "StartMenu" or top.screenId == "Gen2StartMenu"
end

local function watchStart(game, top)
  local open = isStartMenu(top)
  if S.inStart and not open then
    -- closed: straight back to the field counts, anywhere else breaks it
    if Context.overworld(game, top) then
      S.starts = S.starts + 1
      if S.starts >= START9 then award("tpp_global_start_spam") end
    else
      S.starts = 0
    end
  end
  S.inStart = open
end

-- ------------------------------------------------------------------ idle

local function anyPhysical(input)
  local physical = V.physical
  if type(physical) ~= "function" then return false end
  local buttons = V.BUTTONS
  for i = 1, #buttons do
    if physical(input, buttons[i]) then return true end
  end
  return false
end

-- Conscientious Objector.  The ticks between two crowd presses are added
-- when the second one lands, so the clock can't move unless the crowd is
-- really pressing buttons.  A press of yours, or PRAISE HELIX going OFF,
-- starts it over; a pause (a screen or battle the crowd stays out of) only
-- stops it, and the time paused is not counted.
local function watchIdle(input)
  local crowd = V.state
  if not crowd or not crowd.cfg or anyPhysical(input) then
    S.idle, S.idleGap, S.crowdSeen = 0, 0, nil
    return
  end
  S.idleGap = S.idleGap + 1
  local n = crowd.crowdPresses
  if n == S.crowdSeen then return end
  if S.crowdSeen and S.idleGap <= CROWD_GAP then S.idle = S.idle + S.idleGap end
  S.crowdSeen, S.idleGap = n, 0
  if S.idle >= IDLE_TICKS then award("tpp_global_conscientious_objector") end
end

-- ------------------------------------------------------------------ Hall of Fame

local function onHallOfFame(game)
  if S.tick - S.hofTick < 10 * TICKS then return end
  S.hofTick = S.tick
  local party = R.party(game)
  local s = session()
  for i = 1, #party do
    local mon = party[i]
    local sp = R.monSpecies(mon, s)
    if sp then
      if RATTATAS[sp] then award("tpp_global_top_percentage_global") end
      if R.monLevel(mon) < 30 then award("tpp_global_underleveled_carry") end
    end
  end
  if gen == 3 and R.flag3(game, "FLAG_SYS_CAN_LINK_WITH_RS") then award("tpp_fr_sevii_finish") end
end
A.onHallOfFame = onHallOfFame

-- ------------------------------------------------------------------ polls

local function pollParty(game)
  local party = R.party(game)
  local s = session()
  for i = 1, #party do
    local mon = party[i]
    local sp = R.monSpecies(mon, s)
    if sp == "PIDGEOT" and R.monLevel(mon) >= 50 then award("tpp_global_messiah_bird") end
    if sp == "FLAREON" then award("tpp_global_false_prophet_global") end
    if sp == "DODRIO" then award("tpp_emerald_5555_dodrio") end
    if sp == "AZUMARILL" and R.monLevel(mon) >= 100 then award("tpp_emerald_m4_level_100") end
  end
  for _, h in ipairs(HOLDERS) do
    if not done[h.id] and (R.itemTotal(game, h.item) > 0 or R.hasSpecies(game, h.species, false)) then
      award(h.id)
    end
  end
  if gen == 3 then
    local n = R.hofCount(game)
    if n then
      if S.hof and n > S.hof then onHallOfFame(game) end
      S.hof = n
    end
  end
end

local function pollBoxes(game)
  for _, h in ipairs(HOLDERS) do
    if not done[h.id] and R.hasSpecies(game, h.species, true) then award(h.id) end
  end
end

-- ------------------------------------------------------------------ the tick

-- called from the input.step hook, every logic tick, BEFORE Input:step:
-- wasPressed still answers for the tick just played, and the cached cursor
-- is the row that press landed on
function A.observe(game)
  if type(game) ~= "table" then return end
  S.game = game
  if not S.ready then return end
  S.tick = S.tick + 1
  local input = game.input
  local top = Context.top(game)

  if type(input) == "table" and type(input.wasPressed) == "function" then
    if S.cursor and input:wasPressed("a") then onBagSelect(S.cursor, S.cursorKey, S.cursorBattle) end
  end
  S.cursor, S.cursorKey, S.cursorBattle = bagCursor(game, top)

  if not done.tpp_global_conscientious_objector and type(input) == "table" then
    watchIdle(input)
  end

  watchStart(game, top)
  if gen == 1 then watchRelease1(game, top) elseif gen == 3 then watchRelease3() end
  if not done.tpp_global_nugget_toss then watchToss(game, top) end

  S.poll = S.poll - 1
  if S.poll <= 0 then
    S.poll = POLL
    pollParty(game)
  end
  S.boxPoll = S.boxPoll - 1
  if S.boxPoll <= 0 then
    S.boxPoll = BOX_POLL
    pollBoxes(game)
  end
end

-- ------------------------------------------------------------------ battles

-- the enemy and the player's active mons in a battle.fainted / damage
-- payload, per generation
local function sides(ev)
  local battle, battler = ev.battle, ev.battler
  if type(battle) ~= "table" or type(battler) ~= "table" then return nil end
  local s = session()
  if gen == 1 then
    if battler.isPlayer then return nil end
    local p = type(battle.player) == "table" and battle.player.mon
    return R.monSpecies(battler.mon, s), { R.monSpecies(p, s) }
  elseif gen == 2 then
    if battler == battle.player then return nil end
    return R.monSpecies(battler, s), { R.monSpecies(battle.player, s) }
  end
  if battler.side ~= "enemy" and ev.sideName ~= "enemy" then return nil end
  local mine = {}
  local State = engine("src.core.game3.battle.state")
  if type(State) == "table" and type(State.battler) == "function" then
    for i = 0, 2, 2 do
      local okP, present = pcall(State.isPresent, battle, i)
      if okP and present then
        local okB, b = pcall(State.battler, battle, i)
        if okB and type(b) == "table" then mine[#mine + 1] = R.monSpecies(b.mon or b, s) end
      end
    end
  end
  return R.monSpecies(battler.mon or battler, s), mine
end

local function playerHit(ev)
  local user, battle = ev.user, ev.battle
  if type(user) ~= "table" then return false end
  if gen == 1 then return user.isPlayer == true end
  if gen == 2 then return type(battle) == "table" and user == battle.player end
  return user.side == "player"
end

local function enemyLevel(ev)
  local mon = ev.mon or (type(ev.target) == "table" and ev.target.mon)
  if type(mon) ~= "table" and type(ev.battle) == "table" and type(ev.battle.enemy) == "table" then
    mon = ev.battle.enemy.mon or ev.battle.enemy
  end
  local lv = type(mon) == "table" and tonumber(mon.level)
  return lv or (S.battle and S.battle.level)
end

local function isRed(ev)
  if ev.trainerId == "RED" or ev.trainerClass == "RED" then return true end
  local t = ev.trainer or (type(ev.battle) == "table" and ev.battle.trainer)
  return type(t) == "table" and (t.class == "RED" or t.classId == "RED")
end

-- ------------------------------------------------------------------ events

local events = mod.events
local function on(name, fn)
  events:on(name, function(ev)
    if not S.ready then return end
    local ok, err = pcall(fn, type(ev) == "table" and ev or {})
    if not ok then warn("praise_helix: " .. name .. ": " .. tostring(err)) end
  end)
end

events:on(ach.events.ready, function()
  S.ready = true
  local ok, err = pcall(reset)
  if not ok then warn("praise_helix: achievements reset: " .. tostring(err)) end
end)
events:on("save.loading", function() S.ready = false end)

on("pokemon.evolved", function(ev)
  local s = session()
  local from, to = R.species(ev.fromSpecies, s), R.species(ev.toSpecies, s)
  local id = from and to and EVOLUTIONS[from .. ">" .. to]
  if id then award(id) end
end)

on("egg.hatched", function(ev)
  local s = session()
  local sp = R.monSpecies(ev.mon, s) or R.species(ev.species, s)
  if sp == "TOGEPI" then award("tpp_crystal_prince_omelette") end
end)

on("world.blacked_out", function() bump("tpp_global_whiteout_streak") end)

on("pokemon.before_give", function(ev)
  if ev.isEgg then return end
  local sp = R.species(ev.species, session()) or R.species(ev.speciesId, session())
  if sp and REVIVED[sp] then award("tpp_fr_fossil_revival") end
end)

on("screen.pushed", function(ev)
  local st = ev.state
  local id = type(st) == "table" and st.screenId
  if id == "HallOfFame" or id == "Gen2HallOfFame" then onHallOfFame(gameNow()) end
end)

-- Gen 3: the floor behaviors that count, from the pret constants.
-- Spinners (MB_SPIN_*) and arrow tiles (MB_WALK_* push you a way,
-- MB_SLIDE_* slide you); not ice, cracked floor, the stop tile or a Secret
-- Base's spin mat (src/core/game3/forced_movement.lua's own table).
local FLOOR, SPIN = nil, nil
local FLOOR_PATTERNS = { "^MB_WALK_[NSEW]", "^MB_SLIDE_[NSEW]", "^MB_SPIN_[LRUD]" }
local SPIN_PATTERN = "^MB_SPIN_[LRUD]"
local function floorSet()
  if FLOOR then return FLOOR, SPIN end
  FLOOR, SPIN = {}, {}
  local C = engine("src.core.game3.constants")
  local okS, cset = false, nil
  if type(C) == "table" then okS, cset = pcall(C.active, session()) end
  local mb = okS and type(cset) == "table" and cset.metatile_behaviors
  if type(mb) == "table" and type(mb.byName) == "table" then
    for name, n in pairs(mb.byName) do
      for _, p in ipairs(FLOOR_PATTERNS) do
        if find(name, p) then FLOOR[n] = true break end
      end
      if find(name, SPIN_PATTERN) then SPIN[n] = true end
    end
  end
  return FLOOR, SPIN
end

-- Gen 1: the spinner cells of a map, from game.data.field.spinners
-- (scripts/RocketHideoutB2F/B3F, ViridianGym), as [y][x] = true
local spinCells = {}
local function spinnerAt1(mapId, x, y)
  local cells = spinCells[mapId]
  if cells == nil then
    cells = false
    local g = gameNow()
    local field = g and type(g.data) == "table" and g.data.field
    local list = type(field) == "table" and type(field.spinners) == "table" and field.spinners[mapId]
    if type(list) == "table" then
      cells = {}
      for _, sp in ipairs(list) do
        if type(sp) == "table" and sp.x and sp.y then
          cells[sp.y] = cells[sp.y] or {}
          cells[sp.y][sp.x] = true
        end
      end
    end
    spinCells[mapId] = cells
  end
  return cells and cells[y] and cells[y][x] == true or false
end

local function inRocketHideout(mapId)
  return type(mapId) == "string" and find(mapId, "ROCKET_HIDEOUT", 1, true) ~= nil
end

-- the Gym or hideout a map belongs to ("MAP_AQUA_HIDEOUT_B1F" -> ..._HIDEOUT)
local function placeOf(mapId)
  if type(mapId) ~= "string" then return nil end
  local _, e = find(mapId, "GYM", 1, true)
  if not e then _, e = find(mapId, "HIDEOUT", 1, true) end
  return e and sub(mapId, 1, e) or nil
end

on("world.stepped", function(ev)
  S.starts = 0
  local mapId = ev.mapId
  -- Mr. Giovanni's Wild Ride: a spinner landed on in the Rocket Hideout
  if not done.tpp_red_giovanni_wild_ride and inRocketHideout(mapId) then
    local spun
    if gen == 1 then
      spun = spinnerAt1(mapId, ev.x, ev.y)
    elseif gen == 3 then
      local _, spin = floorSet()
      spun = spin[tonumber(ev.tile) or -1] == true
    end
    if spun then bump("tpp_red_giovanni_wild_ride") end
  end
  if gen ~= 3 or done.tpp_emerald_spin_tile_hell then return end
  local place = placeOf(mapId)
  if place ~= S.floorKey then S.floorKey, S.floor = place, 0 end
  if place and floorSet()[tonumber(ev.tile) or -1] then
    S.floor = S.floor + 1
    if S.floor >= FLOOR_GOAL then award("tpp_emerald_spin_tile_hell") end
  end
end)

on("pokemon.caught", function(ev)
  local s = session()
  local sp = R.monSpecies(ev.mon, s) or R.species(ev.species, s) or R.species(ev.speciesId, s)
  if sp == "WOOPER" then award("tpp_crystal_wooper_goldberg") end
end)

-- 103 Attempts: the Elite Four's and the Champion's rooms in Ever Grande
local LEAGUE_ROOMS = { "SIDNEYS_ROOM", "PHOEBES_ROOM", "GLACIAS_ROOM", "DRAKES_ROOM", "CHAMPIONS_ROOM" }
local LOST = { lose = true, blackout = true, whiteout = true }
local function inLeague(mapId)
  if type(mapId) ~= "string" or not find(mapId, "EVER_GRANDE_CITY_", 1, true) then return false end
  for _, room in ipairs(LEAGUE_ROOMS) do
    if find(mapId, room, 1, true) then return true end
  end
  return false
end

on("battle.started", function(ev)
  local b = S.battle
  if b and gen == 2 and S.tick - b.at < TICKS then
    -- Gen 2 reports a battle twice: keep the first, take the trainer from either
    b.red = b.red or isRed(ev)
    return
  end
  local s = session()
  S.battle = {
    at = S.tick, kind = ev.kind, red = isRed(ev), level = tonumber(ev.level),
    master = R.itemTotal(gameNow(), "MASTER_BALL"),
    map = s and s.map or nil,
  }
end)

on("battle.fainted", function(ev)
  local enemy, mine = sides(ev)
  if not enemy then return end
  if FOSSIL_MONS[enemy] then award("tpp_global_godslayer") end
  local dragon = R.types(gameNow(), enemy, session()).DRAGON
  for _, sp in ipairs(mine or {}) do
    if enemy == "DRAGONITE" and sp == "VENOMOTH" then award("tpp_red_atv_dragonite") end
    if dragon and R.types(gameNow(), sp, session()).BUG then award("tpp_global_all_terrain") end
  end
end)

on("battle.ball_thrown", function(ev)
  if R.item(ev.ball, session()) ~= "MASTER_BALL" then return end
  local b = S.battle
  local wild = (b and b.kind == "wild") or (not b)
  local lv = enemyLevel(ev)
  if wild and lv and lv < 15 then award("tpp_global_masterball_waste") end
end)

on("battle.damage_dealt", function(ev)
  if ev.crit and playerHit(ev) then bump("tpp_fr_slash_frenzy") end
end)

on("battle.ended", function(ev)
  local b = S.battle
  if not b then return end
  S.battle = nil
  if b.red and ev.result == "win" then award("tpp_crystal_red_rematch") end
  if gen == 3 and LOST[ev.result] and b.kind == "trainer" and inLeague(b.map) then
    bump("tpp_emerald_103_attempts")
  end
  -- a trainer blocks the ball, and the Master Ball is gone all the same
  if b.kind == "trainer" and R.itemTotal(gameNow(), "MASTER_BALL") < (b.master or 0) then
    award("tpp_global_masterball_waste")
  end
end)

-- item.use: what the player used, so a used Revive is not a tossed one
mod.hooks:wrap("item.use", function(nextUse, game, battle, id, ...)
  if S.ready then
    local name = R.item(id, session())
    if name then S.used[name] = S.tick end
  end
  return nextUse(game, battle, id, ...)
end)

A._internal = { S = S, done = done, sides = sides, bagCursor = bagCursor, placeOf = placeOf,
  floorSet = floorSet, inLeague = inLeague, EVOLUTIONS = EVOLUTIONS, IDLE_TICKS = IDLE_TICKS, START9 = START9,
  FLOOR_GOAL = FLOOR_GOAL, reset = reset }

return A
