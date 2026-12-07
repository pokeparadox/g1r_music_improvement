-- Plain Lua asserts for version equivalence/candidate selection.
-- Run: cd <mod> && luajit tests/versions_test.lua
package.path = "./?.lua;" .. package.path
local V = dofile("versions.lua")

local recs = {
  { id = "Music_ImprovedCities1_red" },
  { id = "Music_ImprovedCities1_gold" },
  { id = "Music_StockCities1_red" },
  { id = nil },
}
assert(#V.eligible("shuffle_improved", recs) == 2)
assert(V.eligible("shuffle_improved", recs)[1].id == "Music_ImprovedCities1_red")
assert(#V.eligible("shuffle_stock", recs) == 1)
assert(V.eligible("shuffle_stock", recs)[1].id == "Music_StockCities1_red")
assert(#V.eligible("shuffle_all", recs) == 4)
assert(#V.eligible("gen1", recs) == 4)
assert(#V.eligible("shuffle_improved", nil) == 0)

-- Canonical kinds and labels for toasts/menu/settings.
assert(V.variantKind({ id = "Music_ImprovedCities1_gold", generation = 2 }) == "g2_improved")
-- Source comes from the ID suffix, never from the host generation.
assert(V.variantKind({ id = "Music_ImprovedCities1_gold", generation = 1 }) == "g2_improved")
assert(V.variantKind({ generation = 1, version = "gold" }) == "g2")
assert(V.variantKind({ generation = 1, candidate = { version = "firered" }, mix = true }) == "g3_mix")
assert(V.variantKind({ id = "Music_StockCities1_red", generation = 1 }) == "g1")
assert(V.variantKind({ id = "MUS_CITIES1", generation = 3, native = true }) == "g3")
assert(V.variantKind("Music_MixCities1_firered") == "g3_mix")
assert(V.variantLabel("g1") == "G1")
assert(V.variantLabel("g2_improved") == "G2E")
assert(V.variantLabel({ id = "Music_MixCities1_firered" }) == "G3 Mix")
assert(V.variantLabel({ native = true, generation = 3 }) == "G3")
assert(V.variantKind("Music_G4MixPalletTown_soulsilver") == "g4_mix")
assert(V.variantKind("Music_G4GBPalletTown_soulsilver") == "g4_gb")
assert(V.variantKind({ candidate = { g4Gb = true }, generation = 2 }) == "g4_gb")
assert(V.variantLabel("g4_mix") == "G4 Mix")
assert(V.variantLabel("g4_gb") == "G4 (GB)")
assert(V.variantKind("Music_G1FMPalletTown_red") == "g1_fm")
assert(V.variantKind("Music_G2FMPalletTown_soulsilver") == "g2_fm")
assert(V.variantKind({ candidate = { fm = true, fmGeneration = 2 }, generation = 2 }) == "g2_fm")
assert(V.variantLabel("g1_fm") == "G1FM")
assert(V.variantLabel("g2_fm") == "G2FM")
assert(V.variantKind({ id = "Music_G2FMPalletTown_soulsilver", generation = 1 }) == "g2_fm")
assert(V.describe("Music_G2FMPalletTown_soulsilver").label == "G2FM")
assert(V.describe("Music_G2FMPalletTown_soulsilver").kind == "FM")
assert(V.describe("Music_G1FMPalletTown_red").label == "G1FM")
assert(V.describe("Music_G1FMPalletTown_red").kind == "FM")
local fmRank, hostRank = V.qualityRank("g2_fm", 2)
local g3Rank = V.qualityRank("g3", 2)
assert(fmRank > g3Rank, "FM should rank below native G3")
assert(hostRank == 0)

-- Host-native improved IDs have no source suffix; label from loaded game.
assert(V.variantKind("Music_ImprovedTitleScreen", 2) == "g2_improved")
assert(V.describe("Music_ImprovedTitleScreen", 2).label == "G2E")
assert(V.describe("Music_ImprovedTitleScreen", 1).label == "G1E")
assert(V.describe("Music_TitleScreen", 2).label == "G2")

-- RSE aliases normalise to the canonical FRLG label before mix lookup.
assert(V.canonicalGen3Label("MUS_RG_PALLET") == "MUS_PALLET")
assert(V.canonicalGen3Label("MUS_GSC_PEWTER") == "MUS_PEWTER")
assert(V.canonicalGen3Label("MUS_GSC_ROUTE38") == "MUS_ROUTE37")
assert(V.canonicalGen3Label("MUS_RG_NOPE") == "MUS_RG_NOPE")
assert(V.nameFor("MUS_RG_PALLET") == "Pallet Town")
assert(V.groupFor("MUS_GSC_PEWTER") == V.byLabel.MUS_PEWTER)
assert(table.concat(V.mixLabelsFor("MUS_PALLET", "firered"), ",") == "MUS_PALLET")
assert(table.concat(V.mixLabelsFor("MUS_PALLET", "emerald"), ",")
  == "MUS_RG_PALLET,MUS_PALLET")
assert(table.concat(V.mixLabelsFor("MUS_PEWTER", "ruby"), ",")
  == "MUS_PEWTER,MUS_GSC_PEWTER")
assert(table.concat(V.mixLabelsFor("MUS_GSC_ROUTE38", "emerald"), ",")
  == "MUS_RG_ROUTE37,MUS_ROUTE37,MUS_GSC_ROUTE38")
assert(V.byLabel.MUS_ROUTE37 and V.byLabel.MUS_ROUTE37.gen2 == "Music_Route37")
assert(V.byLabel.MUS_GSC_RADIO_TOWER_TAKEOVER
  and V.byLabel.MUS_GSC_RADIO_TOWER_TAKEOVER.gen2 == "Music_LakeOfRageRocketRadio")
assert(table.concat(V.mixLabelsFor("MUS_GSC_RADIO_TOWER_TAKEOVER", "ruby"), ",")
  == "MUS_GSC_RADIO_TOWER_TAKEOVER")
assert(V.mixAllowed(V.byLabel.MUS_GSC_RADIO_TOWER_TAKEOVER, 2)
  and not V.mixAllowed(V.byLabel.MUS_GSC_RADIO_TOWER_TAKEOVER, 1))

-- G3 Mix title exists on RBY but clashes with GSC title screen.
assert(not V.mixAllowed(nil, 2), "GBA-only labels skip Mix on Gen2")
assert(V.mixAllowed(V.byLabel.Music_TitleScreen, 1), "RBY keeps Mix title")
assert(not V.mixAllowed(V.byLabel.Music_TitleScreen, 2), "GSC skips Mix title")
assert(V.mixAllowed(V.byLabel.Music_PalletTown, 2), "mapped GSC songs keep Mix")
assert(V.mixAllowed(V.byLabel.Music_KantoGymBattle, 2), "GSC Kanto tracks keep Mix")

-- Rule 0: Kanto and Johto title screens are separate composition hubs even
-- though both datasets label them Music_TitleScreen; never cross-link.
local kantoTitle = V.byLabel.Music_TitleScreen
local johtoTitle = V.groupForHost("Music_TitleScreen", 2)
assert(johtoTitle and johtoTitle ~= kantoTitle, "title hubs must split per composition")
assert(johtoTitle.gen2 == "Music_TitleScreen" and not johtoTitle.gen1,
  "Johto title hub is GSC-only")
assert(V.groupForHost("Music_TitleScreen", 1) == kantoTitle)
assert(V.groupForHost("Music_TitleScreen", 3) == kantoTitle)
assert(V.rowLabel(kantoTitle, 2) == nil, "Kanto title must not emit a GSC row")
assert(V.rowLabel(johtoTitle, 1) == nil, "Johto title must not emit an RBY row")
assert(V.rowLabel(johtoTitle, 2) == "Music_TitleScreen")
assert(not V.mixAllowed(johtoTitle, 1))
local gscTitles = V.candidates("Music_TitleScreen", 2, "gold", nil, true)
assert(#gscTitles > 0, "GSC host must keep its own title candidates")
for _, candidate in ipairs(gscTitles) do
  assert(candidate.generation == 2, "GSC title must not offer Kanto variants")
end

local d = V.describe("Music_MixCities1_firered", 1)
assert(d.generation == 3 and d.kind == "Mix" and d.mix)
assert(d.variant == "g3_mix" and d.label == "G3 Mix")
assert(d.name == V.nameFor("MUS_Cities1"))

d = V.describe("MUS_OAK_LAB", 3)
assert(d.variant == "g3" and d.label == "G3")

-- Shuffle OFF quality order: G3 Mix, improved (host first), stock (host first).
local pool = {
  { id = "Music_StockCities1_red", generation = 1, improved = false },
  { id = "Music_StockCities1_gold", generation = 2, improved = false },
  { id = "Music_ImprovedCities1_red", generation = 1, improved = true },
  { id = "Music_ImprovedCities1_gold", generation = 2, improved = true },
  { id = "Music_MixCities1_firered", mix = true },
}
local ranked = V.sortByQuality(pool, 1)
assert(ranked[1].id == "Music_MixCities1_firered")
-- Native G3 is the real arrangement; Mix is the backported approximation.
assert(V.sortByQuality({
  { id = "Music_MixCities1_firered", mix = true },
  { id = "MUS_CITIES1", native = true, generation = 3 },
}, 3)[1].id == "MUS_CITIES1")
assert(ranked[2].id == "Music_ImprovedCities1_red")
assert(ranked[3].id == "Music_ImprovedCities1_gold")
assert(ranked[4].id == "Music_StockCities1_red")
assert(ranked[5].id == "Music_StockCities1_gold")

local enabled = V.filterEnabled(pool, {
  g1 = false, g1_improved = false, g3_mix = false,
  g2_improved = true, g2 = true,
})
assert(#enabled == 2)
assert(V.sortByQuality(enabled, 1)[1].id == "Music_ImprovedCities1_gold")

-- Music Test rows: one canonical row per cross-game group, never duplicates.
local function emittedRows(hostGeneration)
  local labels, seen = {}, {}
  for _, group in ipairs(V.EQUIVALENTS) do
    local label = V.rowLabel(group, hostGeneration)
    if label and not seen[label] then
      seen[label] = true
      labels[#labels + 1] = label
    end
  end
  return labels
end
local function assertUniqueRows(hostGeneration)
  local labels = emittedRows(hostGeneration)
  local seen = {}
  for _, label in ipairs(labels) do
    if seen[label] then
      error("duplicate Music Test row for host generation "
        .. hostGeneration .. ": " .. tostring(label))
    end
    seen[label] = true
  end
  return labels
end
for _, hostGeneration in ipairs({ 1, 2, 3 }) do
  assert(#assertUniqueRows(hostGeneration) > 0,
    "host generation " .. hostGeneration .. " must emit Music Test rows")
end

-- Cross-game equivalents live in one canonical group and emit a single row.
local function groupForValue(value)
  for _, group in ipairs(V.EQUIVALENTS) do
    for generation, label in pairs(group) do
      if generation == "gen1" or generation == "gen2" or generation == "gen3" then
        if label == value then return group end
      end
    end
  end
  return nil
end
local route1 = groupForValue("Music_Routes1")
assert(route1, "Route 1 group must exist")
assert(route1.gen1 and route1.gen2 and route1.gen3,
  "Route 1 must unify G1/G2/G3 into one canonical group")
local blueChampion = groupForValue("Music_FinalBattle")
assert(blueChampion, "Blue champion group must exist")
assert(blueChampion.gen1 and blueChampion.gen3 and not blueChampion.gen2,
  "Blue champion must stay separate from the Lance composition")
local lanceChampion = groupForValue("Music_ChampionBattle")
assert(lanceChampion, "Lance champion group must exist")
assert(lanceChampion.gen2 and not lanceChampion.gen1 and not lanceChampion.gen3,
  "Lance champion must stay separate from the Blue composition")

-- Region-specific areas and battles are distinct compositions, not remixes.
local safari = groupForValue("Music_SafariZone")
local park = groupForValue("Music_NationalPark")
assert(safari and safari.gen1 and safari.gen3 and not safari.gen2)
assert(park and park.gen2 and not park.gen1 and not park.gen3)
local tower = groupForValue("Music_PokemonTower")
local tinTower = groupForValue("Music_TinTower")
assert(tower and tower.gen1 and tower.gen3 and not tower.gen2)
assert(tinTower and tinTower.gen2 and not tinTower.gen1 and not tinTower.gen3)
local rocket = groupForValue("Music_RocketBattle")
local trainer = groupForValue("Music_TrainerBattle")
assert(rocket and rocket.gen2 and not rocket.gen1 and not rocket.gen3)
assert(trainer and trainer.gen1 and trainer.gen3
  and trainer.gen2 == "Music_KantoTrainerBattle",
  "Trainer Battle keeps the Kanto arrangement")
for _, label in ipairs({ "Music_JohtoWildBattle", "Music_JohtoTrainerBattle",
    "Music_JohtoGymBattle", "Music_RivalBattle", "Music_JohtoWildBattleNight",
    "Music_BugCatchingContest", "Music_LakeOfRage", "Music_RocketTheme" }) do
  local group = groupForValue(label)
  assert(group and group.gen2, label .. " must be a G2-only hub")
end

local victoryRoad = groupForValue("Music_VictoryRoad")
assert(victoryRoad, "Victory Road group must exist")
assert(victoryRoad.gen1 and victoryRoad.gen2 and victoryRoad.gen3,
  "Victory Road must unify G1/G2/G3 into one canonical group")

-- Johto-origin songs keep one unified Music Test row on Gen1 hosts through
-- the lowest-source fallback instead of splitting into standalone entries.
local newBark = V.byLabel["Music_NewBarkTown"]
assert(newBark, "New Bark Town group must exist")
assert(V.rowLabel(newBark, 1) == "Music_NewBarkTown",
  "Johto group must fall back to its unified row on Gen1 hosts")
assert(V.rowLabel(newBark, 2) == "Music_NewBarkTown")

print("versions ok")
