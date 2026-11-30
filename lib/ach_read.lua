-- Praise Helix / ach_read: reads the game the same way on all three
-- generations, for lib/achievements.lua.  Read-only: nothing here writes.
--
-- Names are the engine's own upper-case ids on every generation, so a rule
-- says "PIDGEOT" or "HELIX_FOSSIL" once:
--   Gen 1 / Gen 2  species, items and types are already strings
--                  (game.data.pokemon[SPECIES].types, from the pret
--                  base_stats; PSYCHIC is "PSYCHIC_TYPE" there)
--   Gen 3          internal numbers; names come from the pret constant
--                  tables the engine ships (src/core/game3/constants), so
--                  they work without the ROM's packs, and types from
--                  src/core/game3/pokemon (which needs the ROM's packs)
--
-- Where things live (engine source, github.com/bryanthaboi/gen1recomp):
--   Gen 1  game.save: party, boxes[1..12], inventory[ITEM], pcItems[ITEM]
--   Gen 2  game.save: party, boxes[1..14], inventory[ITEM], pcItems[ITEM],
--          hallOfFame.count; a party mon's held item is mon.item
--   Gen 3  game.session: party, storage.boxes[i].mons (sparse),
--          storage.items { id, qty }, bag (src.core.game3.bag Bag.get),
--          gameStats[10] GAME_STAT_ENTERED_HOF; held item is mon.heldItem

local V = ...

local type, tostring, tonumber, pcall, require = type, tostring, tonumber, pcall, require
local pairs, next, setmetatable = pairs, next, setmetatable
local sub, upper, gsub = string.sub, string.upper, string.gsub

local R = {}
local gen = V.generation
R.gen = gen

local function warn(what, err)
  local logOnce = V.logOnce
  if type(logOnce) == "function" then
    logOnce("warn", "praise_helix/ach_read: " .. what .. ": " .. tostring(err))
  end
end

-- engine modules, required once; a missing one is remembered as missing
local mods = {}
local function engine(name)
  local hit = mods[name]
  if hit == nil then
    local ok, m = pcall(require, name)
    hit = (ok and type(m) == "table") and m or false
    mods[name] = hit
  end
  return hit or nil
end

-- pokefirered/include/constants/pokemon.h TYPE_* (0..17), the fallback
-- when src.mods.Schemas has no gen3View.TYPES
local GEN3_TYPES = { [0] = "NORMAL", "FIGHTING", "FLYING", "POISON", "GROUND", "ROCK", "BUG",
  "GHOST", "STEEL", "MYSTERY", "FIRE", "WATER", "GRASS", "ELECTRIC", "PSYCHIC", "ICE",
  "DRAGON", "DARK" }
-- pokefirered/include/constants/game_stat.h:14
local GAME_STAT_ENTERED_HOF = 10

-- ------------------------------------------------------------------ saves

-- the save the generation keeps: Gen 1 / 2 game.save, Gen 3 game.session
function R.save(game)
  if type(game) ~= "table" then return nil end
  local s
  if gen == 3 then s = game.session else s = game.save end
  return type(s) == "table" and s or nil
end

-- ------------------------------------------------------------------ names

local function strip(name, prefix)
  if type(name) ~= "string" then return nil end
  if sub(name, 1, #prefix) == prefix then return sub(name, #prefix + 1) end
  return name
end

local function constants(session)
  local C = engine("src.core.game3.constants")
  if not C then return nil end
  local ok, set = pcall(C.active, session)
  if ok and type(set) == "table" then return set end
  return nil
end

-- name <-> number, Gen 3; memoised per constants set
-- per constants set, per kind ("species", "itemsId", ...): one table each
local AUTO = { __index = function(t, k) local v = {} t[k] = v return v end }
local nameMemo = setmetatable({}, { __mode = "k" })
local function memoOf(set)
  local m = nameMemo[set]
  if not m then
    m = setmetatable({}, AUTO)
    nameMemo[set] = m
  end
  return m
end

local function gen3Name(session, kind, id, prefix)
  local set = constants(session)
  if not set then return nil end
  local memo = memoOf(set)[kind]
  local hit = memo[id]
  if hit ~= nil then return hit or nil end
  local ok, name = pcall(set.name, set, kind, id, prefix)
  if not ok then warn("constants " .. kind, name) name = nil end
  name = strip(name, prefix)
  memo[id] = name or false
  return name
end

local function gen3Id(session, kind, name, prefix)
  local set = constants(session)
  if not set then return nil end
  local memo = memoOf(set)[kind .. "Id"]
  local hit = memo[name]
  if hit ~= nil then return hit or nil end
  local ok, id = pcall(set.id, set, kind, prefix .. name)
  if not ok then warn("constants " .. kind, id) id = nil end
  memo[name] = tonumber(id) or false
  return tonumber(id)
end

-- a species reference (a name, or a Gen 3 number) as its upper-case name
function R.species(ref, session)
  if type(ref) == "string" then
    if tonumber(ref) == nil then return strip(upper(ref), "SPECIES_") end
    ref = tonumber(ref)
  end
  if type(ref) ~= "number" then return nil end
  if gen ~= 3 then return nil end
  return gen3Name(session, "species", ref, "SPECIES_")
end

function R.item(ref, session)
  if type(ref) == "string" then
    if tonumber(ref) == nil then return strip(upper(ref), "ITEM_") end
    ref = tonumber(ref)
  end
  if type(ref) ~= "number" or ref == 0 then return nil end
  if gen ~= 3 then return nil end
  return gen3Name(session, "items", ref, "ITEM_")
end

-- Gen 3: the number behind an item or species name
function R.itemId(name, session) return gen3Id(session, "items", name, "ITEM_") end
function R.speciesId(name, session) return gen3Id(session, "species", name, "SPECIES_") end

-- ------------------------------------------------------------------ Pokémon

function R.isEgg(mon)
  return type(mon) == "table" and (mon.isEgg == true or mon.egg == true)
end

-- a party / box / battle mon's species name (nil for an egg)
function R.monSpecies(mon, session)
  if type(mon) ~= "table" or R.isEgg(mon) then return nil end
  local sp = mon.species
  if sp == nil then sp = mon.speciesId end
  return R.species(sp, session)
end

function R.monLevel(mon)
  return type(mon) == "table" and tonumber(mon.level) or 0
end

function R.party(game)
  local s = R.save(game)
  local p = s and s.party
  return type(p) == "table" and p or {}
end

-- every boxed mon, fn(mon); stops when fn returns true, and says so
function R.eachBoxMon(game, fn)
  local s = R.save(game)
  if not s then return false end
  if gen == 3 then
    local st = s.storage
    local boxes = type(st) == "table" and st.boxes
    if type(boxes) ~= "table" then return false end
    for _, box in pairs(boxes) do
      local list = type(box) == "table" and box.mons
      if type(list) == "table" then
        for _, mon in pairs(list) do
          if type(mon) == "table" and fn(mon) then return true end
        end
      end
    end
    return false
  end
  local boxes = s.boxes
  if type(boxes) ~= "table" then
    boxes = type(s.box) == "table" and { s.box } or nil   -- an old Gen 1 save
    if not boxes then return false end
  end
  for _, box in pairs(boxes) do
    if type(box) == "table" then
      for i = 1, #box do
        local mon = box[i]
        if type(mon) == "table" and fn(mon) then return true end
      end
    end
  end
  return false
end

-- the species set a { NAME = true } table names, anywhere in the party
-- (or the boxes too, withBoxes)
function R.hasSpecies(game, set, withBoxes)
  local session = gen == 3 and R.save(game) or nil
  local party = R.party(game)
  for i = 1, #party do
    if set[R.monSpecies(party[i], session) or ""] then return true end
  end
  if not withBoxes then return false end
  return R.eachBoxMon(game, function(mon)
    return set[R.monSpecies(mon, session) or ""] == true
  end)
end

-- ------------------------------------------------------------------ types

local typeMemo = {}
local function normType(t)
  if type(t) == "number" then
    local S = engine("src.mods.Schemas")
    local names = S and type(S.gen3View) == "table" and S.gen3View.TYPES
    t = (type(names) == "table" and names[t]) or GEN3_TYPES[t]
  end
  if type(t) ~= "string" then return nil end
  t = upper(t)
  t = gsub(t, "^TYPE_", "")
  t = gsub(t, "_TYPE$", "")
  return t
end

-- a species' base types, as a { DRAGON = true } set (empty when unknown)
function R.types(game, species, session)
  if type(species) ~= "string" then return {} end
  local hit = typeMemo[species]
  if hit then return hit end
  local out = {}
  if gen == 3 then
    local P = engine("src.core.game3.pokemon")
    local id = R.speciesId(species, session)
    if P and id and type(P.types) == "function" then
      local ok, list = pcall(P.types, id)
      if ok and type(list) == "table" then
        for i = 1, #list do
          local n = normType(list[i])
          if n then out[n] = true end
        end
      end
    end
  else
    local data = type(game) == "table" and game.data
    local def = type(data) == "table" and type(data.pokemon) == "table" and data.pokemon[species]
    local list = type(def) == "table" and def.types
    if type(list) == "table" then
      for i = 1, #list do
        local n = normType(list[i])
        if n then out[n] = true end
      end
    end
  end
  -- a species the data does not know yet (no ROM imported) is not cached
  if next(out) ~= nil then typeMemo[species] = out end
  return out
end

-- ------------------------------------------------------------------ items

local function countIn(t, name)
  local v = type(t) == "table" and t[name]
  return tonumber(v) or (v and 1 or 0)
end

-- how many of an item the player holds: bag + PC + held by the party
function R.itemTotal(game, name)
  local s = R.save(game)
  if not s then return 0 end
  local n = 0
  local party = R.party(game)
  if gen == 3 then
    local id = R.itemId(name, s)
    if not id then return 0 end
    local Bag = engine("src.core.game3.bag")
    if Bag and type(s.bag) == "table" then
      local ok, c = pcall(Bag.get, s.bag, id)
      if ok then n = n + (tonumber(c) or 0) else warn("Bag.get", c) end
    end
    local st = s.storage
    local items = type(st) == "table" and st.items
    if type(items) == "table" then
      for _, slot in pairs(items) do
        if type(slot) == "table" and tonumber(slot.id) == id then n = n + (tonumber(slot.qty) or 0) end
      end
    end
    for i = 1, #party do
      local mon = party[i]
      if type(mon) == "table" and tonumber(mon.heldItem) == id then n = n + 1 end
    end
    return n
  end
  n = countIn(s.inventory, name) + countIn(s.pcItems, name)
  for i = 1, #party do
    local mon = party[i]
    if type(mon) == "table" and mon.item == name then n = n + 1 end
  end
  return n
end

-- ------------------------------------------------------------------ Hall of Fame

-- how many times the Hall of Fame has been entered (nil where the save
-- keeps no count: Gen 1, whose HallOfFame screen is watched instead)
function R.hofCount(game)
  local s = R.save(game)
  if not s then return nil end
  if gen == 2 then
    local h = s.hallOfFame
    return type(h) == "table" and tonumber(h.count) or nil
  elseif gen == 3 then
    local stats = s.gameStats
    return type(stats) == "table" and tonumber(stats[GAME_STAT_ENTERED_HOF]) or nil
  end
  return nil
end

-- ------------------------------------------------------------------ flags

-- a Gen 3 flag by name, live (the script engine's store, else the save)
function R.flag3(game, name)
  if gen ~= 3 then return false end
  local s = R.save(game)
  local id = s and gen3Id(s, "flags", name, "")
  if not id then return false end
  local space = engine("src.core.game3.scripting.space")
  local Flags = engine("src.core.game3.scripting.flags")
  local store = type(space) == "table" and space.store
  if store and Flags and type(Flags.getFlag) == "function" then
    local ok, v = pcall(Flags.getFlag, store, nil, id)
    if ok then return v and true or false end
    warn("Flags.getFlag", v)
  end
  local flags = s.flags
  return type(flags) == "table" and (flags[id] or flags[tostring(id)]) and true or false
end

return R
