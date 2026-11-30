-- Praise Helix achievements suite: the real engine loader with the real
-- Recomp Achievements (github.com/ElvieBlooms/recomp_achievements) beside
-- this mod, on each generation.  Only the game is faked: a save / session,
-- a screen stack and the engine's own Input.
--
--   cp -r . <engine>/mods/praise_helix
--   cp -r <recomp_achievements>/recomp_achievements <engine>/mods/
--   cd <engine> && luajit mods/praise_helix/tests/achievements.lua

package.path = "./?.lua;./?/init.lua;" .. package.path
love = love or require("tests.love_stub")
require("src.core.Logger").warn = function() end

local Sdk = require("tests.modkit.sdk")
local Input = require("src.core.Input")

local passed, failed = 0, 0
local function check(cond, label)
  if cond then passed = passed + 1 else
    failed = failed + 1
    print("FAIL  " .. label)
  end
end
local function eq(a, b, label)
  check(a == b, label .. "  (got " .. tostring(a) .. ", want " .. tostring(b) .. ")")
end

local FRAMEWORK, MOD = "mods/recomp_achievements", "mods/praise_helix"

-- ------------------------------------------------------------ without it

do
  local r = Sdk.loadMods({ MOD }, { generation = 1 })
  local ex = r.loader.exports.praise_helix
  check(ex ~= nil, "loads without Recomp Achievements")
  check(ex and ex._internal.achievements == nil, "and its achievements stay off, no hooks")
  r.release()
end

-- ------------------------------------------------------------ helpers

local function boot(gen, data)
  local r = Sdk.loadMods({ FRAMEWORK, MOD }, { generation = gen, data = data })
  for _, e in ipairs(r.errors or {}) do print("LOAD ERROR", gen, e) end
  local ex = r.loader.exports.praise_helix
  local A = ex and ex._internal.achievements
  return r, A, ex and ex._internal
end

local function stackOf(...)
  local states = { ... }
  return { states = states, top = function() return states[#states] end }
end

-- the input.step hook, the way every Game runs it: the hook, then Input:step
local Runtime = require("src.mods.Runtime")
local function tick(game, n)
  for _ = 1, n or 1 do
    Runtime.hooks:call("input.step", function() end, game, 1 / 60)
    Input:step()
  end
end
local function pressA(game)
  Input:sourcePress("a", "key:z"); tick(game)
  Input:sourceRelease("a", "key:z"); tick(game)
end
local function emit(r, name, payload) r.loader.events:emit(name, payload or {}) end
local function got(A, id) return A.handle:isUnlocked(id) end
local function progress(A, id) return (A.handle:getProgress(id)) end

local function attach(r, game, save)
  r.loader.game = game
  emit(r, "save.loaded", { save = save })
end

-- ============================================================ Gen 1: TPP Red
do
  local r, A = boot(1)
  check(A and A.active, "gen1: connected to Recomp Achievements")
  if A then
    if Input.reset then Input:reset() end
    local data = r.data
    data.pokemon = data.pokemon or {}
    data.pokemon.DRAGONITE = { types = { "DRAGON", "FLYING" } }
    data.pokemon.VENOMOTH = { types = { "BUG", "POISON" } }
    data.pokemon.CHARMANDER = { types = { "FIRE" } }
    data.items = data.items or {}
    data.items.HELIX_FOSSIL = { keyItem = true, name = "HELIX FOSSIL" }
    data.items.BICYCLE = { keyItem = true, name = "BICYCLE" }
    data.items.POTION = { name = "POTION" }
    local over = { isOverworld = true }
    local box = {}
    local save = { version = "red", party = {}, inventory = {}, pcItems = {}, boxes = { box },
      currentBox = 1, flags = {}, player = { name = "RED" },
      pokedex = { owned = {}, seen = {} }, options = {} }
    local game = { save = save, stack = stackOf(over), input = Input, data = data }
    attach(r, game, save)
    check(A.state.ready, "gen1: ready once a save is attached")
    local rows = A.handle:list()
    eq(#rows, 24, "gen1: Red's 6 and the 18 universal achievements are listed")
    local ids = {}
    for _, row in ipairs(rows) do ids[row.id] = true end
    check(ids.tpp_red_helix_consult and ids.tpp_global_bloody_sunday and ids.tpp_global_pc_demands_blood
      and not ids.tpp_fr_chairman_meow and not ids.tpp_crystal_lazorgator,
      "gen1: no other game's set shows up")

    -- evolutions
    emit(r, "pokemon.evolved", { fromSpecies = "PIDGEOTTO", toSpecies = "PIDGEOT" })
    check(got(A, "tpp_red_bird_jesus"), "gen1: Pidgeotto -> Pidgeot is Bird Jesus")
    emit(r, "pokemon.evolved", { fromSpecies = "EEVEE", toSpecies = "VAPOREON" })
    check(not got(A, "tpp_red_false_prophet"), "gen1: Vaporeon is not the False Prophet")
    emit(r, "pokemon.evolved", { fromSpecies = "EEVEE", toSpecies = "FLAREON" })
    check(got(A, "tpp_red_false_prophet"), "gen1: Eevee -> Flareon is the False Prophet")
    emit(r, "pokemon.evolved", { fromSpecies = "OMANYTE", toSpecies = "OMASTAR" })
    check(got(A, "tpp_global_lord_helix_ascends"), "gen1: Omanyte -> Omastar: Lord Helix Ascends")

    -- Mr. Giovanni's Wild Ride: the hideout's spinner cells, from field.spinners
    data.field = data.field or {}
    data.field.spinners = { ROCKET_HIDEOUT_B2F = { { x = 4, y = 7, moves = {} } },
      VIRIDIAN_GYM = { { x = 2, y = 2, moves = {} } } }
    for _ = 1, 5 do emit(r, "world.stepped", { mapId = "VIRIDIAN_GYM", x = 2, y = 2 }) end
    emit(r, "world.stepped", { mapId = "ROCKET_HIDEOUT_B2F", x = 5, y = 7 })
    eq(progress(A, "tpp_red_giovanni_wild_ride") or 0, 0,
      "gen1: Viridian Gym's spinners and a plain hideout floor are no ride")
    for _ = 1, 49 do emit(r, "world.stepped", { mapId = "ROCKET_HIDEOUT_B2F", x = 4, y = 7 }) end
    eq(progress(A, "tpp_red_giovanni_wild_ride"), 49, "gen1: each hideout spinner landed on counts")
    emit(r, "world.stepped", { mapId = "ROCKET_HIDEOUT_B2F", x = 4, y = 7 })
    check(got(A, "tpp_red_giovanni_wild_ride"), "gen1: 50 spins: Mr. Giovanni's Wild Ride")

    -- the bag: A on the Helix Fossil, in the field
    local bag = { screenId = "BagMenu", kind = "bag", index = 1,
      items = { { value = "POTION" }, { value = "HELIX_FOSSIL" }, { cancel = true } } }
    game.stack = stackOf(over, bag)
    tick(game, 3)
    pressA(game)
    check(not got(A, "tpp_red_helix_consult"), "gen1: A on a POTION consults nothing")
    bag.index = 3
    tick(game); pressA(game)
    check(not got(A, "tpp_red_helix_consult"), "gen1: nor A on CANCEL")
    bag.index = 2
    tick(game); pressA(game)
    check(got(A, "tpp_red_helix_consult"), "gen1: A on the HELIX FOSSIL consults the Helix")
    -- key items in battle
    game.stack = stackOf(over, { screenId = "BattleState" }, bag)
    bag.items[2] = { value = "BICYCLE" }
    for _ = 1, 9 do pressA(game) end
    eq(progress(A, "tpp_global_key_item_spam"), 9, "gen1: nine key-item tries in battle counted")
    game.stack = stackOf(over, bag)
    pressA(game)
    eq(progress(A, "tpp_global_key_item_spam"), 9, "gen1: a key item in the field does not count")
    game.stack = stackOf(over, { screenId = "BattleState" }, bag)
    pressA(game)
    check(got(A, "tpp_global_key_item_spam"), "gen1: the tenth earns Seek Guidance")
    game.stack = stackOf(over)

    -- releases: the box shrinking under the release list
    for i = 1, 30 do box[i] = { species = (i == 2) and "RATTATA" or "PIDGEY", level = 5 } end
    local list = { kind = "pc_box_release", items = {}, index = 1 }
    game.stack = stackOf(over, { screenId = "BoxMenu" }, list)
    tick(game)
    table.remove(box, 1)
    tick(game)
    eq(progress(A, "tpp_global_bloody_sunday"), 1, "gen1: a release is counted")
    check(not got(A, "tpp_red_goodbye_jay_leno"), "gen1: a Pidgey is not Jay Leno")
    table.remove(box, 1)                       -- the Rattata
    tick(game)
    check(got(A, "tpp_red_goodbye_jay_leno"), "gen1: releasing a Rattata says goodbye to Jay Leno")
    for _ = 1, 10 do table.remove(box, 1); tick(game) end
    check(got(A, "tpp_global_bloody_sunday"), "gen1: the twelfth release is Bloody Sunday")
    eq(progress(A, "tpp_global_pc_demands_blood"), 12, "gen1: and The PC Demands Blood is at 12")
    for _ = 1, 13 do table.remove(box, 1); tick(game) end
    check(got(A, "tpp_global_pc_demands_blood"), "gen1: 25 releases and the PC has its blood")
    game.stack = stackOf(over, { screenId = "BoxMenu" })
    tick(game)
    local before = progress(A, "tpp_global_pc_demands_blood")
    table.remove(box, 1); tick(game)
    eq(progress(A, "tpp_global_pc_demands_blood"), before, "gen1: a box changing outside a release is no release")
    game.stack = stackOf(over)

    -- tossing: a used Revive is not a toss, a tossed Nugget is
    save.inventory.REVIVE, save.inventory.NUGGET = 2, 1
    game.stack = stackOf(over, { screenId = "BagMenu", kind = "bag", items = {}, index = 1 })
    tick(game, 10)
    Runtime.hooks:call("item.use", function() end, game, nil, "REVIVE", {})
    save.inventory.REVIVE = 1
    tick(game, 10)
    check(not got(A, "tpp_global_nugget_toss"), "gen1: using a Revive is not tossing it")
    save.inventory.NUGGET = nil
    tick(game, 10)
    check(got(A, "tpp_global_nugget_toss"), "gen1: a Nugget gone from the open bag was tossed")
    game.stack = stackOf(over)

    -- START9
    local start = { screenId = "StartMenu" }
    for i = 1, 8 do
      game.stack = stackOf(over, start); tick(game)
      game.stack = stackOf(over); tick(game)
      if i == 4 then emit(r, "world.stepped", { mapId = "PALLET_TOWN" }) end
    end
    check(not got(A, "tpp_global_start_spam"), "gen1: a step in between starts the count over")
    for _ = 1, 4 do
      game.stack = stackOf(over, start); tick(game)
      game.stack = stackOf(over); tick(game)
    end
    check(not got(A, "tpp_global_start_spam"), "gen1: (eight in a row so far)")
    game.stack = stackOf(over, start); tick(game)
    game.stack = stackOf(over); tick(game)
    check(got(A, "tpp_global_start_spam"), "gen1: the ninth START in a row is Start9")

    -- Conscientious Objector: your inputs reset it, the mod's never do
    local I = A._internal
    Input:sourcePress("b", "key:x"); tick(game); Input:sourceRelease("b", "key:x")
    tick(game, I.IDLE_TICKS - 10)
    Input:sourcePress("up", "key:up"); tick(game); Input:sourceRelease("up", "key:up")
    tick(game, 20)
    check(not got(A, "tpp_global_conscientious_objector"), "gen1: a press of yours starts the 10 minutes over")
    Input:sourcePress("a", "mod:praise_helix:1")
    tick(game, I.IDLE_TICKS)
    Input:sourceRelease("a", "mod:praise_helix:1")
    check(got(A, "tpp_global_conscientious_objector"), "gen1: 10 minutes of only the crowd's presses earns it")

    -- party and items, polled
    save.party = { { species = "PIDGEOT", level = 49 }, { species = "FLAREON", level = 30 } }
    tick(game, 70)
    check(got(A, "tpp_global_false_prophet_global"), "gen1: a Flareon in the party: the False Prophet lives")
    check(not got(A, "tpp_global_messiah_bird"), "gen1: a level 49 Pidgeot is not yet the Messiah")
    save.party[1].level = 50
    tick(game, 70)
    check(got(A, "tpp_global_messiah_bird"), "gen1: level 50 is")
    save.inventory.HELIX_FOSSIL = 1
    save.pcItems.OLD_AMBER = 1
    tick(game, 70)
    check(got(A, "tpp_global_helix_holder"), "gen1: a Helix Fossil in the bag: Praise Helix!")
    check(got(A, "tpp_global_old_amber"), "gen1: Old Amber in the PC counts too")
    box[#box + 1] = { species = "KABUTO", level = 20 }
    tick(game, 310)
    check(got(A, "tpp_global_dome_holder"), "gen1: a boxed Kabuto: Temptation of the Dome")

    -- battles
    emit(r, "battle.started", { kind = "wild", species = "DRAGONITE", level = 55 })
    local battle = { player = { isPlayer = true, mon = { species = "VENOMOTH" } } }
    emit(r, "battle.fainted", { battle = battle, battler = battle.player })
    check(not got(A, "tpp_red_atv_dragonite"), "gen1: your own faint defeats nothing")
    emit(r, "battle.fainted", { battle = battle, battler = { isPlayer = false, mon = { species = "DRAGONITE" } } })
    check(got(A, "tpp_red_atv_dragonite"), "gen1: Dragonite down to Venomoth is the All-Terrain Venomoth")
    check(got(A, "tpp_global_all_terrain"), "gen1: and a Dragon to a Bug is All-Terrain Spirit")
    emit(r, "battle.fainted", { battle = battle, battler = { isPlayer = false, mon = { species = "OMASTAR" } } })
    check(got(A, "tpp_global_godslayer"), "gen1: an Omastar defeated: No Gods, No Kings")
    emit(r, "battle.ended", { result = "win" })
    -- a Master Ball at a level 20: not a waste; at a level 10: yes
    emit(r, "battle.started", { kind = "wild", species = "PIDGEY", level = 20 })
    emit(r, "battle.ball_thrown", { battle = { enemy = { mon = { level = 20 } } }, ball = "MASTER_BALL" })
    check(not got(A, "tpp_global_masterball_waste"), "gen1: a Master Ball on a level 20 is not Anarchy Aim")
    emit(r, "battle.ended", { result = "caught" })
    emit(r, "battle.started", { kind = "wild", species = "PIDGEY", level = 3 })
    emit(r, "battle.ball_thrown", { battle = { enemy = { mon = { level = 3 } } }, ball = "ULTRA_BALL" })
    check(not got(A, "tpp_global_masterball_waste"), "gen1: an Ultra Ball is no Master Ball")
    emit(r, "battle.ball_thrown", { battle = { enemy = { mon = { level = 3 } } }, ball = "MASTER_BALL" })
    check(got(A, "tpp_global_masterball_waste"), "gen1: a Master Ball on a level 3 Pidgey is Anarchy Aim")
    emit(r, "battle.ended", { result = "caught" })
    for _ = 1, 3 do emit(r, "world.blacked_out", {}) end
    check(got(A, "tpp_global_whiteout_streak"), "gen1: three blackouts: the voices are distracted")

    -- the Hall of Fame
    save.party = { { species = "PIDGEOT", level = 60 }, { species = "RATICATE", level = 25 } }
    emit(r, "screen.pushed", { state = { screenId = "HallOfFame" } })
    check(got(A, "tpp_global_top_percentage_global"), "gen1: a Raticate in the Hall of Fame: Top Percentage")
    check(got(A, "tpp_global_underleveled_carry"), "gen1: a level 25 in it: Democracy Wasn't Needed")

    -- another game's achievement is never earned here
    emit(r, "pokemon.evolved", { fromSpecies = "MEOWTH", toSpecies = "PERSIAN" })
    check(not got(A, "tpp_fr_chairman_meow"), "gen1: Chairman Meow stays FireRed's")
  end
  r.release()
end

-- a Master Ball the trainer blocks
do
  local r, A = boot(1)
  if A then
    if Input.reset then Input:reset() end
    local save = { version = "blue", party = {}, inventory = { MASTER_BALL = 1 }, boxes = { {} },
      currentBox = 1, flags = {}, player = { name = "BLUE" }, pokedex = { owned = {}, seen = {} }, options = {} }
    local game = { save = save, stack = stackOf({ isOverworld = true }), input = Input, data = r.data }
    attach(r, game, save)
    emit(r, "battle.started", { kind = "trainer", trainerId = "OPP_BROCK" })
    save.inventory.MASTER_BALL = nil
    emit(r, "battle.ended", { result = "win" })
    check(got(A, "tpp_global_masterball_waste"), "gen1: a Master Ball spent on a trainer's Pokemon is Anarchy Aim")
  end
  r.release()
end

-- ============================================================ Gen 2: TPP Crystal
do
  local r, A = boot(2)
  check(A and A.active, "gen2: connected")
  if A then
    if Input.reset then Input:reset() end
    local box = { { species = "TOGEPI", level = 9 }, { species = "PIDGEY", level = 3 } }
    local save = { version = "crystal", party = { { species = "FERALIGATR", level = 40 } },
      inventory = {}, pcItems = {}, boxes = { box }, currentBox = 1,
      player = { name = "AJDNNW", badges = {} }, pokedex = { caught = {}, seen = {} },
      hallOfFame = { count = 0, teams = {} }, options = {} }
    local game = { save = save, phase = "play", world = {}, stack = stackOf(), input = Input, data = r.data }
    attach(r, game, save)
    eq(#A.handle:list(), 23, "gen2: Crystal's 5 and the 18 universal achievements are listed")
    emit(r, "pokemon.evolved", { fromSpecies = "CROCONAW", toSpecies = "FERALIGATR" })
    check(got(A, "tpp_crystal_lazorgator"), "gen2: Croconaw -> Feraligatr: Lazorgator's Wrath")
    emit(r, "pokemon.evolved", { fromSpecies = "EEVEE", toSpecies = "ESPEON", via = "EVOLVE_HAPPINESS" })
    check(got(A, "tpp_crystal_burrito_espeon"), "gen2: Eevee -> Espeon: Burrito's Friendship")
    emit(r, "pokemon.caught", { species = "GEODUDE", mon = { species = "GEODUDE" } })
    check(not got(A, "tpp_crystal_wooper_goldberg"), "gen2: a Geodude is no Wooper Goldberg")
    emit(r, "pokemon.caught", { species = "WOOPER", mon = { species = "WOOPER", level = 4 } })
    check(got(A, "tpp_crystal_wooper_goldberg"), "gen2: catching a Wooper: Wooper Goldberg")
    emit(r, "egg.hatched", { species = "PICHU", mon = { species = "PICHU" } })
    check(not got(A, "tpp_crystal_prince_omelette"), "gen2: a Pichu is no Prince")
    emit(r, "egg.hatched", { species = "TOGEPI", mon = { species = "TOGEPI" } })
    check(got(A, "tpp_crystal_prince_omelette"), "gen2: a Togepi hatching: Prince Omelette")
    -- Red: reported twice, as Gen 2 does, and won
    emit(r, "battle.started", { kind = "trainer", trainerId = "RED" })
    emit(r, "battle.started", { kind = "trainer", trainerId = 1 })
    emit(r, "battle.ended", { result = "lose" })
    check(not got(A, "tpp_crystal_red_rematch"), "gen2: losing to Red makes nothing")
    emit(r, "battle.started", { kind = "trainer", trainer = { class = "RED" } })
    emit(r, "battle.ended", { result = "win" })
    check(got(A, "tpp_crystal_red_rematch"), "gen2: beating Red: Meet Your Maker")
    -- releases go through src.core.gen2.Boxes
    local Boxes = require("src.core.gen2.Boxes")
    local ok, mon = Boxes.release(save, 1, 1)
    check(ok and mon and mon.species == "TOGEPI", "gen2: (Boxes.release still returns what it did)")
    eq(progress(A, "tpp_global_bloody_sunday"), 1, "gen2: a box release is counted")
    Boxes.releaseFromParty(save, 1)
    eq(progress(A, "tpp_global_bloody_sunday"), 2, "gen2: and a release off the party")
    local bad = Boxes.release(save, 1, 9)
    check(bad == false, "gen2: (an empty slot still fails)")
    eq(progress(A, "tpp_global_bloody_sunday"), 2, "gen2: and is not counted")
    -- a key item in the battle PACK
    local pack = { screenId = "Gen2PackMenu", index = 1, rows = { { id = "BICYCLE" } },
      pocket = function() return { id = "KEY_ITEM" } end, inBattle = function() return true end }
    game.stack = stackOf(pack)
    for _ = 1, 10 do pressA(game) end
    check(got(A, "tpp_global_key_item_spam"), "gen2: ten key-item tries in the battle PACK")
    pack.submenu = {}
    local p = progress(A, "tpp_global_key_item_spam")
    pressA(game)
    eq(progress(A, "tpp_global_key_item_spam"), p, "gen2: (A inside the PACK's submenu is not a row)")
    game.stack = stackOf()
    -- the Hall of Fame screen
    save.party = { { species = "RATTATA", level = 12 } }
    emit(r, "screen.pushed", { state = { screenId = "Gen2HallOfFame" } })
    check(got(A, "tpp_global_top_percentage_global"), "gen2: Rattata in the Hall of Fame")
    emit(r, "pokemon.evolved", { fromSpecies = "PIDGEOTTO", toSpecies = "PIDGEOT" })
    check(not got(A, "tpp_red_bird_jesus"), "gen2: Bird Jesus stays Red's")
  end
  r.release()
end

-- ============================================================ Gen 3
local function gen3Game(r, version, party)
  local C = require("src.core.game3.constants").of(version)
  local function sp(name) return C:id("species", "SPECIES_" .. name) end
  local session = { version = version, party = party(sp), storage = { boxes = {}, items = {} },
    bag = { pockets = {} }, flags = {}, gameStats = {} }
  local game = { phase = "field", session = session, save = { version = version }, input = Input, data = r.data }
  return game, session, sp, C
end

-- Gen 3 types come from the ROM's species pack, so the suite stands one in
local Pokemon3 = require("src.core.game3.pokemon")
local realTypes = Pokemon3.types
local function standInTypes(C)
  local FIRE, BUG, DRAGON, NORMAL = 10, 6, 16, 0
  local byName = {
    CHARMANDER = { FIRE, FIRE }, TORCHIC = { FIRE, FIRE }, SHEDINJA = { BUG, 7 },
    SALAMENCE = { DRAGON, 2 }, NINJASK = { BUG, 2 },
  }
  Pokemon3.types = function(id)
    for name, t in pairs(byName) do
      if C:id("species", "SPECIES_" .. name) == id then return t end
    end
    return { NORMAL, NORMAL }
  end
end

-- ---------------------------------------------- Ruby / Sapphire / Emerald
do
  local r, A = boot(3, Sdk.gen3Data())
  check(A and A.active, "gen3: connected")
  if A then
    if Input.reset then Input:reset() end
    local game, session, sp, C = gen3Game(r, "emerald", function(sp)
      return { { species = sp("SHEDINJA"), level = 30 } }
    end)
    standInTypes(C)
    attach(r, game, game.save)
    eq(#A.handle:list(), 24, "emerald: Emerald's 6 and the 18 universal achievements are listed")
    emit(r, "pokemon.evolved", { fromSpecies = "MARILL", toSpecies = "AZUMARILL",
      fromSpeciesId = sp("MARILL"), toSpeciesId = sp("AZUMARILL") })
    check(got(A, "tpp_emerald_m4_azumarill"), "emerald: Marill -> Azumarill: M4 the Tank")
    -- Zexinja: a Fire-type released while Shedinja is in the party
    local Seq = require("src.ui.game3.release_seq")
    local function release(mon, returns)
      Seq.active, Seq.mon, Seq.state, Seq.returns = true, mon, "confirm", false
      tick(game)
      Seq.state = "anim"; tick(game)
      Seq.returns = returns or false
      Seq.state = "released"; tick(game)
      Seq.state = "bye"; tick(game)
      Seq.active, Seq.state = false, "idle"; tick(game)
    end
    release({ species = sp("ZIGZAGOON"), level = 3 })
    eq(progress(A, "tpp_global_bloody_sunday"), 1, "emerald: a release through ReleaseSeq is counted once")
    check(not got(A, "tpp_emerald_zexinja"), "emerald: a Zigzagoon is not Zexinja's")
    release({ species = sp("TORCHIC"), level = 3 }, true)
    eq(progress(A, "tpp_global_bloody_sunday"), 1, "emerald: a Pokemon that came back was not released")
    release({ species = sp("TORCHIC"), level = 3 })
    check(got(A, "tpp_emerald_zexinja"), "emerald: a Torchic released beside Shedinja: Zexinja's Departure")
    -- Dodrio in the party
    session.party[2] = { species = sp("DODRIO"), level = 30 }
    tick(game, 70)
    check(got(A, "tpp_emerald_5555_dodrio"), "emerald: a Dodrio in the party: 5555")
    -- M4 reaches 100
    session.party[3] = { species = sp("AZUMARILL"), level = 99 }
    tick(game, 70)
    check(not got(A, "tpp_emerald_m4_level_100"), "emerald: a level 99 Azumarill is not yet M4")
    session.party[3].level = 100
    tick(game, 70)
    check(got(A, "tpp_emerald_m4_level_100"), "emerald: a level 100 Azumarill: M4 Reaches 100")
    -- 103 Attempts: losses in the Elite Four's rooms only
    local function fight(map, result, kind)
      session.map = map
      emit(r, "battle.started", { kind = kind or "trainer" })
      emit(r, "battle.ended", { result = result })
    end
    fight("MAP_ROUTE119", "lose")
    fight("MAP_EVER_GRANDE_CITY_SIDNEYS_ROOM", "win")
    fight("MAP_EVER_GRANDE_CITY_POKEMON_LEAGUE_1F", "lose")
    eq(progress(A, "tpp_emerald_103_attempts") or 0, 0,
      "emerald: losses outside the Elite Four, and wins, do not count")
    local rooms = { "SIDNEYS_ROOM", "PHOEBES_ROOM", "GLACIAS_ROOM", "DRAKES_ROOM", "CHAMPIONS_ROOM" }
    for i = 1, 9 do fight("MAP_EVER_GRANDE_CITY_" .. rooms[(i % 5) + 1], i % 2 == 0 and "blackout" or "lose") end
    eq(progress(A, "tpp_emerald_103_attempts"), 9, "emerald: nine losses to the Elite Four and Champion")
    fight("MAP_EVER_GRANDE_CITY_CHAMPIONS_ROOM", "lose")
    check(got(A, "tpp_emerald_103_attempts"), "emerald: the tenth: 103 Attempts")
    session.map = nil
    -- floor tiles inside a gym
    local walk = C.metatile_behaviors.byName.MB_WALK_EAST
    local plain = C.metatile_behaviors.byName.MB_NORMAL or 0
    for _ = 1, 30 do emit(r, "world.stepped", { mapId = "MAP_MOSSDEEP_CITY_GYM", tile = walk }) end
    emit(r, "world.stepped", { mapId = "MAP_MOSSDEEP_CITY", tile = plain })
    for _ = 1, 30 do emit(r, "world.stepped", { mapId = "MAP_MOSSDEEP_CITY_GYM", tile = walk }) end
    check(not got(A, "tpp_emerald_spin_tile_hell"), "emerald: leaving the gym starts the tile count over")
    for _ = 1, 20 do emit(r, "world.stepped", { mapId = "MAP_MOSSDEEP_CITY_GYM", tile = plain }) end
    check(not got(A, "tpp_emerald_spin_tile_hell"), "emerald: plain floor does not count")
    local MB = C.metatile_behaviors.byName
    for _, name in ipairs({ "MB_ICE", "MB_THIN_ICE", "MB_CRACKED_ICE", "MB_CRACKED_FLOOR",
        "MB_SECRET_BASE_SPIN_MAT" }) do
      for _ = 1, 30 do emit(r, "world.stepped", { mapId = "MAP_MOSSDEEP_CITY_GYM", tile = MB[name] }) end
    end
    check(not got(A, "tpp_emerald_spin_tile_hell"), "emerald: ice, cracked floor and spin mats do not count")
    eq(A.state.floor, 30, "emerald: (the count is still the 30 arrow tiles)")
    for _ = 1, 20 do emit(r, "world.stepped", { mapId = "MAP_MOSSDEEP_CITY_GYM", tile = walk }) end
    check(got(A, "tpp_emerald_spin_tile_hell"), "emerald: 50 arrow tiles in one gym: Floor Tile Madness")
    -- a Dragon brought down by a Bug, in a double battle
    local State = require("src.core.game3.battle.state")
    local realPresent, realBattler = State.isPresent, State.battler
    local me = { side = "player", mon = { species = sp("NINJASK") } }
    State.isPresent = function(_, i) return i == 0 end
    State.battler = function(_, i) return i == 0 and me or nil end
    emit(r, "battle.fainted", { battle = {}, battler = me, sideName = "player" })
    check(not got(A, "tpp_global_all_terrain"), "emerald: your own faint defeats nothing")
    emit(r, "battle.fainted", { battle = {}, sideName = "enemy",
      battler = { side = "enemy", mon = { species = sp("SALAMENCE") } } })
    check(got(A, "tpp_global_all_terrain"), "emerald: Salamence down to Ninjask: All-Terrain Spirit")
    State.isPresent, State.battler = realPresent, realBattler
    -- a Master Ball, by its Gen 3 number
    emit(r, "battle.started", { kind = "wild", level = 4 })
    emit(r, "battle.ball_thrown", { ball = "MASTER_BALL", ballId = 1, mon = { level = 4 } })
    check(got(A, "tpp_global_masterball_waste"), "emerald: a Master Ball on a level 4: Anarchy Aim")
    emit(r, "battle.ended", { result = "caught" })
    -- the bag cursor, Gen 3: A on the Helix Fossil in KEY ITEMS is Red's, not here
    emit(r, "pokemon.evolved", { fromSpecies = "SANDSHREW", toSpecies = "SANDSLASH" })
    check(not got(A, "tpp_fr_s_tank"), "emerald: S Tank stays FireRed's")
  end
  Pokemon3.types = realTypes
  r.release()
end

-- ---------------------------------------------- FireRed / LeafGreen
do
  local r, A = boot(3, Sdk.gen3Data())
  if A then
    if Input.reset then Input:reset() end
    local game, session, sp, C = gen3Game(r, "firered", function(sp)
      return { { species = sp("RATICATE"), level = 22 }, { species = sp("PIDGEOT"), level = 60 } }
    end)
    standInTypes(C)
    attach(r, game, game.save)
    eq(#A.handle:list(), 24, "firered: FireRed's 5, the Rocket Hideout and the 18 universal are listed")
    emit(r, "pokemon.evolved", { fromSpecies = "MEOWTH", toSpecies = "PERSIAN" })
    check(got(A, "tpp_fr_chairman_meow"), "firered: Meowth -> Persian: Chairman Meow")
    emit(r, "pokemon.evolved", { fromSpeciesId = sp("SANDSHREW"), toSpeciesId = sp("SANDSLASH"),
      fromSpecies = sp("SANDSHREW"), toSpecies = sp("SANDSLASH") })
    check(got(A, "tpp_fr_s_tank"), "firered: Sandshrew -> Sandslash by number: S Tank Rollout")
    -- crits: only yours
    for _ = 1, 30 do emit(r, "battle.damage_dealt", { crit = true, user = { side = "enemy" } }) end
    eq(progress(A, "tpp_fr_slash_frenzy") or 0, 0, "firered: the enemy's crits are not yours")
    for _ = 1, 24 do emit(r, "battle.damage_dealt", { crit = true, user = { side = "player" } }) end
    emit(r, "battle.damage_dealt", { crit = false, user = { side = "player" } })
    eq(progress(A, "tpp_fr_slash_frenzy"), 24, "firered: 24 crits, and a plain hit is not one")
    emit(r, "battle.damage_dealt", { crit = true, user = { side = "player" } })
    check(got(A, "tpp_fr_slash_frenzy"), "firered: 25 crits: Slash's Rampage")
    -- Mr. Giovanni's Wild Ride, FireRed: MB_SPIN_* inside the hideout
    local MB = C.metatile_behaviors.byName
    for _ = 1, 10 do emit(r, "world.stepped", { mapId = "MAP_VIRIDIAN_CITY_GYM", tile = MB.MB_SPIN_UP }) end
    for _ = 1, 10 do emit(r, "world.stepped", { mapId = "MAP_ROCKET_HIDEOUT_B2F", tile = MB.MB_STOP_SPINNING }) end
    eq(progress(A, "tpp_red_giovanni_wild_ride") or 0, 0, "firered: the gym's spinners and the stop tile are no ride")
    for i = 1, 50 do
      local tiles = { MB.MB_SPIN_RIGHT, MB.MB_SPIN_LEFT, MB.MB_SPIN_UP, MB.MB_SPIN_DOWN }
      emit(r, "world.stepped", { mapId = "MAP_ROCKET_HIDEOUT_B3F", tile = tiles[(i % 4) + 1] })
    end
    check(got(A, "tpp_red_giovanni_wild_ride"), "firered: 50 hideout spinners: Mr. Giovanni's Wild Ride")
    -- the Cinnabar lab
    emit(r, "pokemon.before_give", { species = "AERODACTYL", speciesId = sp("AERODACTYL") })
    check(not got(A, "tpp_fr_fossil_revival"), "firered: Aerodactyl is not a Helix or Dome revival")
    emit(r, "pokemon.before_give", { species = "KABUTO", speciesId = sp("KABUTO") })
    check(got(A, "tpp_fr_fossil_revival"), "firered: a Kabuto given: Fossil Resurrected")
    -- items by their Gen 3 number, in the bag
    local Bag = require("src.core.game3.bag")
    local realGet = Bag.get
    local helix = C:id("items", "ITEM_HELIX_FOSSIL")
    Bag.get = function(_, id) return id == helix and 1 or 0 end
    tick(game, 70)
    check(got(A, "tpp_global_helix_holder"), "firered: a Helix Fossil in the bag: Praise Helix!")
    Bag.get = realGet
    -- the Hall of Fame: GAME_STAT_ENTERED_HOF going up, with the Sevii flag
    session.gameStats[10] = 0
    tick(game, 70)
    session.flags[C:id("flags", "FLAG_SYS_CAN_LINK_WITH_RS")] = true
    session.gameStats[10] = 1
    tick(game, 70)
    check(got(A, "tpp_fr_sevii_finish"), "firered: the Hall of Fame after the Sevii Islands: Sevii Chaos")
    check(got(A, "tpp_global_top_percentage_global"), "firered: with a Raticate in it: Top Percentage")
    check(got(A, "tpp_global_underleveled_carry"), "firered: and a level 22: Democracy Wasn't Needed")
    -- the Gen 3 bag cursor in battle
    local BagMenu = require("src.ui.game3.bag_menu")
    local saved = { BagMenu.open, BagMenu.mode, BagMenu.cursor, BagMenu.list, BagMenu.currentPocket, BagMenu._battle }
    BagMenu.open, BagMenu.mode, BagMenu.cursor, BagMenu._battle = true, "list", 1, true
    BagMenu.list = function() return { { id = C:id("items", "ITEM_BICYCLE") } } end
    BagMenu.currentPocket = function() return "KEY_ITEMS" end
    for _ = 1, 10 do pressA(game) end
    check(got(A, "tpp_global_key_item_spam"), "firered: ten key-item tries in the battle bag")
    BagMenu.open, BagMenu.mode, BagMenu.cursor, BagMenu.list, BagMenu.currentPocket, BagMenu._battle =
      saved[1], saved[2], saved[3], saved[4], saved[5], saved[6]
  end
  Pokemon3.types = realTypes
  r.release()
end

-- ============================================================ all 11 games
-- every version shows its own family's set and the universal one, nothing else
do
  local List = dofile(MOD .. "/lib/ach_list.lua")
  local FAMILY = {
    red = "TPP RED", blue = "TPP RED", yellow = "TPP RED",
    gold = "TPP CRYSTAL", silver = "TPP CRYSTAL", crystal = "TPP CRYSTAL",
    ruby = "TPP EMERALD", sapphire = "TPP EMERALD", emerald = "TPP EMERALD",
    firered = "TPP FIRERED", leafgreen = "TPP FIRERED",
  }
  local KANTO = { red = true, blue = true, yellow = true, firered = true, leafgreen = true }
  local WANT = { red = 24, blue = 24, yellow = 24, gold = 23, silver = 23, crystal = 23,
    ruby = 24, sapphire = 24, emerald = 24, firered = 24, leafgreen = 24 }
  local GENS = { { 1, { "red", "blue", "yellow" } }, { 2, { "gold", "silver", "crystal" } },
    { 3, { "ruby", "sapphire", "emerald", "firered", "leafgreen" } } }
  local universal = 0
  for _, def in ipairs(List.LIST) do if def.games == nil then universal = universal + 1 end end
  eq(universal, 18, "18 universal achievements")
  eq(#List.LIST, 40, "40 achievements in all")
  for _, g in ipairs(GENS) do
    local r, A = boot(g[1], g[1] == 3 and Sdk.gen3Data() or nil)
    if A then
      for _, version in ipairs(g[2]) do
        local save = { version = version, party = {}, inventory = {}, boxes = {}, flags = {},
          player = { name = "A" }, pokedex = { owned = {}, seen = {}, caught = {} },
          hallOfFame = { count = 0, teams = {} }, options = {} }
        local game = g[1] == 3 and { phase = "field", session = { version = version, party = {} },
          save = { version = version }, input = Input } or { save = save, input = Input, stack = stackOf() }
        attach(r, game, game.save)
        eq(r.loader.exports.recomp_achievements.currentGame(), version, version .. ": the framework sees " .. version)
        local rows = A.handle:list()
        eq(#rows, WANT[version], version .. ": " .. WANT[version] .. " achievements listed")
        local ok = true
        for _, row in ipairs(rows) do
          local def
          for _, d in ipairs(List.LIST) do if d.id == row.id then def = d end end
          local fits = def and (def.games == nil or def.category == FAMILY[version]
            or (def.id == "tpp_red_giovanni_wild_ride" and KANTO[version]))
          if not fits then ok = false print("  stray on " .. version .. ": " .. tostring(row.id)) end
        end
        check(ok, version .. ": only its own set and the universal one")
      end
    end
    r.release()
  end
end

print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
