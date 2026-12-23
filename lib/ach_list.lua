-- Praise Helix / ach_list: the achievement definitions, as plain data.
--
-- Registered with Recomp Achievements (github.com/ElvieBlooms/recomp_achievements)
-- when it is installed; see lib/achievements.lua for how each one is earned.
-- Ids are permanent (they key the player's records in their save): never
-- rename one, add a new one instead.
--
-- Four game sets, one per run of the stream, plus the universal set that
-- every game gets:
--   RED_SET      Red, Blue, Yellow                 TPP Red lore
--   CRYSTAL_SET  Gold, Silver, Crystal             TPP Crystal lore
--   EMERALD_SET  Ruby, Sapphire, Emerald           TPP Emerald lore
--   FIRERED_SET  FireRed, LeafGreen                TPP FireRed lore
--   KANTO        Red, Blue, Yellow, FireRed, LeafGreen (the Rocket Hideout)
--   UNIVERSAL    every game
-- A set's `games` lists every version of its family, so each of the
-- recomp's 11 games shows its own run's set and the universal one.

local M = {}

M.RED_GAMES = { "red", "blue", "yellow" }
M.CRYSTAL_GAMES = { "gold", "silver", "crystal" }
M.EMERALD_GAMES = { "ruby", "sapphire", "emerald" }
M.FIRERED_GAMES = { "firered", "leafgreen" }
-- Kanto, both generations: Red / Blue / Yellow and FireRed / LeafGreen
M.KANTO_GAMES = { "red", "blue", "yellow", "firered", "leafgreen" }

-- the tab in the TROPHIES menu (max 12 characters)
M.TAB = "PRAISE HELIX"

M.LIST = {
  -- ------------------------------------------------ TPP Red (Red / Blue / Yellow)
  { id = "tpp_red_helix_consult", title = "Consult the Helix", points = 10,
    category = "TPP RED", games = M.RED_GAMES,
    description = "Attempt to use the Helix Fossil in battle or the overworld." },
  { id = "tpp_red_false_prophet", title = "The False Prophet", points = 20,
    category = "TPP RED", games = M.RED_GAMES,
    description = "Evolve Eevee into Flareon using a Fire Stone." },
  { id = "tpp_red_goodbye_jay_leno", title = "Goodbye, Jay Leno", points = 10,
    category = "TPP RED", games = M.RED_GAMES,
    description = "Release a Rattata at the PC." },
  { id = "tpp_red_bird_jesus", title = "Bird Jesus", points = 25,
    category = "TPP RED", games = M.RED_GAMES,
    description = "Evolve Pidgeotto into Pidgeot." },
  { id = "tpp_red_atv_dragonite", title = "All-Terrain Venomoth", points = 50,
    category = "TPP RED", games = M.RED_GAMES,
    description = "Defeat a Dragonite while Venomoth is your active Pokemon." },
  { id = "tpp_red_giovanni_wild_ride", title = "Mr. Giovanni's Wild Ride", points = 25,
    category = "TPP RED", games = M.KANTO_GAMES, goal = 50, unit = "SPINS",
    description = "Ride 50 spinner tiles in Team Rocket's Hideout. Democracy was born here." },

  -- ------------------------------------------- TPP Crystal (Gold / Silver / Crystal)
  { id = "tpp_crystal_lazorgator", title = "Lazorgator's Wrath", points = 25,
    category = "TPP CRYSTAL", games = M.CRYSTAL_GAMES,
    description = "Evolve Croconaw into Feraligatr." },
  { id = "tpp_crystal_prince_omelette", title = "Prince Omelette", points = 15,
    category = "TPP CRYSTAL", games = M.CRYSTAL_GAMES,
    description = "Hatch a Togepi from an Egg. Long live the Prince." },
  { id = "tpp_crystal_burrito_espeon", title = "Burrito's Friendship", points = 20,
    category = "TPP CRYSTAL", games = M.CRYSTAL_GAMES,
    description = "Evolve Eevee into Espeon via high friendship." },
  { id = "tpp_crystal_red_rematch", title = "Meet Your Maker", points = 50,
    category = "TPP CRYSTAL", games = M.CRYSTAL_GAMES,
    description = "Defeat Red atop Mt. Silver." },
  { id = "tpp_crystal_wooper_goldberg", title = "Wooper Goldberg", points = 10,
    category = "TPP CRYSTAL", games = M.CRYSTAL_GAMES,
    description = "Catch a Wooper." },

  -- -------------------------------------- TPP Emerald (Ruby / Sapphire / Emerald)
  { id = "tpp_emerald_m4_azumarill", title = "M4 the Tank", points = 25,
    category = "TPP EMERALD", games = M.EMERALD_GAMES,
    description = "Evolve Marill into Azumarill." },
  { id = "tpp_emerald_m4_level_100", title = "M4 Reaches 100", points = 50,
    category = "TPP EMERALD", games = M.EMERALD_GAMES,
    description = "Get an Azumarill to Level 100." },
  { id = "tpp_emerald_103_attempts", title = "103 Attempts", points = 20,
    category = "TPP EMERALD", games = M.EMERALD_GAMES, goal = 10, unit = "LOSSES",
    description = "Lose to the Elite Four or the Champion 10 times." },
  { id = "tpp_emerald_zexinja", title = "Zexinja's Departure", points = 20,
    category = "TPP EMERALD", games = M.EMERALD_GAMES,
    description = "Release a Fire-type Pokemon from the PC while Shedinja is in your party." },
  { id = "tpp_emerald_5555_dodrio", title = "5555 (Five-Seven)", points = 15,
    category = "TPP EMERALD", games = M.EMERALD_GAMES,
    description = "Catch or evolve a Dodrio and put it in your party." },
  { id = "tpp_emerald_spin_tile_hell", title = "Floor Tile Madness", points = 15,
    category = "TPP EMERALD", games = M.EMERALD_GAMES,
    description = "Step on 50 spinner or arrow floor tiles inside a single Gym or hideout." },

  -- ------------------------------------------- TPP FireRed (FireRed / LeafGreen)
  { id = "tpp_fr_chairman_meow", title = "Chairman Meow", points = 20,
    category = "TPP FIRERED", games = M.FIRERED_GAMES,
    description = "Evolve Meowth into Persian." },
  { id = "tpp_fr_s_tank", title = "S Tank Rollout", points = 20,
    category = "TPP FIRERED", games = M.FIRERED_GAMES,
    description = "Evolve Sandshrew into Sandslash." },
  { id = "tpp_fr_slash_frenzy", title = "Slash's Rampage", points = 25,
    category = "TPP FIRERED", games = M.FIRERED_GAMES, goal = 25, unit = "CRITS",
    description = "Land 25 critical hits in battle across a playthrough." },
  { id = "tpp_fr_fossil_revival", title = "Fossil Resurrected", points = 25,
    category = "TPP FIRERED", games = M.FIRERED_GAMES,
    description = "Revive a Helix or Dome Fossil on Cinnabar Island." },
  { id = "tpp_fr_sevii_finish", title = "Sevii Chaos", points = 40,
    category = "TPP FIRERED", games = M.FIRERED_GAMES,
    description = "Enter the Hall of Fame after completing the Sevii Islands storyline." },

  -- --------------------------------------------- universal: items and fossils
  { id = "tpp_global_helix_holder", title = "Praise Helix!", points = 15,
    category = "TPP ITEMS",
    description = "Obtain a Helix Fossil or Omanyte in any playthrough." },
  { id = "tpp_global_lord_helix_ascends", title = "Lord Helix Ascends", points = 25,
    category = "TPP ITEMS",
    description = "Evolve Omanyte into Omastar. All hail Lord Helix." },
  { id = "tpp_global_dome_holder", title = "Temptation of the Dome", points = 15,
    category = "TPP ITEMS",
    description = "Obtain a Dome Fossil or Kabuto in any playthrough." },
  { id = "tpp_global_old_amber", title = "Balance of Amber", points = 15,
    category = "TPP ITEMS",
    description = "Obtain Old Amber or Aerodactyl in any playthrough." },
  { id = "tpp_global_key_item_spam", title = "Seek Guidance", points = 10,
    category = "TPP ITEMS", goal = 10, unit = "TRIES",
    description = "Attempt to use a Key Item 10 times in battle." },
  { id = "tpp_global_nugget_toss", title = "Who Needs Money?", points = 15,
    category = "TPP ITEMS",
    description = "Toss a Nugget or a Revive from your Bag." },

  -- ------------------------------------- universal: party and species easter eggs
  { id = "tpp_global_messiah_bird", title = "Feathered Messiah", points = 25,
    category = "TPP PARTY",
    description = "Have a Pidgeot at Level 50 or higher in your active party." },
  { id = "tpp_global_false_prophet_global", title = "The False Prophet Lives", points = 15,
    category = "TPP PARTY",
    description = "Have a Flareon in your active party in any game." },
  { id = "tpp_global_godslayer", title = "No Gods, No Kings", points = 20,
    category = "TPP PARTY",
    description = "Defeat any fossil Pokemon (Omanyte, Omastar, Kabuto, Kabutops, or Aerodactyl) in battle." },
  { id = "tpp_global_all_terrain", title = "All-Terrain Spirit", points = 30,
    category = "TPP PARTY",
    description = "Defeat any Dragon-type Pokemon using a Bug-type Pokemon." },
  { id = "tpp_global_top_percentage_global", title = "Top Percentage", points = 35,
    category = "TPP PARTY",
    description = "Have a Rattata or Raticate in your Hall of Fame party." },

  -- ----------------------------------------------- universal: PC and input chaos
  { id = "tpp_global_bloody_sunday", title = "Bloody Sunday", points = 30,
    category = "TPP CHAOS", goal = 12, unit = "RELEASED",
    description = "Release 12 Pokemon at the PC in a single run." },
  { id = "tpp_global_pc_demands_blood", title = "The PC Demands Blood", points = 40,
    category = "TPP CHAOS", goal = 25, unit = "RELEASED",
    description = "Release 25 Pokemon at the PC in a single run." },
  { id = "tpp_global_masterball_waste", title = "Anarchy Aim", points = 20,
    category = "TPP CHAOS",
    description = "Use a Master Ball on a wild Pokemon below Level 15 "
      .. "(or fail to catch a trainer's Pokemon with it)." },
  { id = "tpp_global_start_spam", title = "Start9", points = 10,
    category = "TPP CHAOS",
    description = "Open and close the pause/Start menu 9 times in a row without moving." },
  { id = "tpp_global_conscientious_objector", title = "Conscientious Objector", points = 25,
    category = "TPP CHAOS",
    description = "With PRAISE HELIX on, watch chat play for 10 minutes without any inputs of your own." },
  { id = "tpp_global_whiteout_streak", title = "Voices Are Distracted", points = 15,
    category = "TPP CHAOS", goal = 3, unit = "BLACKOUTS",
    description = "Black out / white out 3 times in a single save file." },
  { id = "tpp_global_underleveled_carry", title = "Democracy Wasn't Needed", points = 40,
    category = "TPP CHAOS",
    description = "Enter the Hall of Fame with a Pokemon under Level 30 in your party." },
}

return M
