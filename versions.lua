-- Cross-version song equivalents.  Gen1/Gen2 music is chip bytecode, so any
-- imported Gen1/Gen2 dataset can feed the same translation pipeline.  Gen3
-- entries only identify native GBA songs; GBA audio itself is never used as a
-- source here.

local M = {}

M.VERSIONS = {
  { id = "red", generation = 1 },
  { id = "blue", generation = 1 },
  { id = "yellow", generation = 1 },
  { id = "gold", generation = 2 },
  { id = "silver", generation = 2 },
  { id = "crystal", generation = 2 },
  { id = "firered", generation = 3 },
  { id = "leafgreen", generation = 3 },
  { id = "emerald", generation = 3 },
  { id = "ruby", generation = 3 },
  { id = "sapphire", generation = 3 },
}

M.BY_ID = {}
for _, entry in ipairs(M.VERSIONS) do M.BY_ID[entry.id] = entry end

-- One group per recognisable tune.  Labels must match the dataset registries.
-- `name` is the canonical display name used by toasts and the music test menu.
M.EQUIVALENTS = {
  { gen1 = "Music_Pokecenter", gen2 = "Music_PokemonCenter", gen3 = "MUS_POKE_CENTER",
    name = "Pokemon Center" },

  { gen1 = "Music_PalletTown", gen2 = "Music_PalletTown", gen3 = "MUS_PALLET",
    name = "Pallet Town" },
  { gen1 = "Music_Cities1", gen2 = "Music_ViridianCity", gen3 = "MUS_PEWTER",
    name = "Viridian City" },
  -- Title screens are per-composition hubs (Rule 0).  G1 and G2 datasets both
  -- label their title Music_TitleScreen, but the Kanto and Johto themes are
  -- different compositions and must never cross-map.
  { gen1 = "Music_TitleScreen", gen3 = "MUS_TITLE", titleGeneration = 1,
      hosts = { "firered", "leafgreen" },
      hostSources = { firered = { "red" }, leafgreen = { "blue" } },
      name = "Title Screen" },
  { gen2 = "Music_TitleScreen", titleGeneration = 2, name = "Title Screen" },
  { gen1 = "Music_IntroBattle", gen3 = "MUS_INTRO_FIGHT", hosts = { "firered", "leafgreen" },
      hostSources = { firered = { "red" }, leafgreen = { "blue" } }, oneshot = true,
      name = "Intro Battle" },
  { gen1 = "Music_Celadon", gen2 = "Music_CeladonCity", gen3 = "MUS_CELADON",
    name = "Celadon City" },
  { gen1 = "Music_Vermilion", gen2 = "Music_VermilionCity", gen3 = "MUS_VERMILLION",
    name = "Vermilion City" },
  { gen1 = "Music_Lavender", gen2 = "Music_LavenderTown", gen3 = "MUS_LAVENDER",
    name = "Lavender Town" },
  { gen1 = "Music_Routes1", gen2 = "Music_Route1", gen3 = "MUS_ROUTE1",
    name = "Route 1" },
  { gen1 = "Music_Routes2", gen2 = "Music_Route2", gen3 = "MUS_ROUTE2",
    name = "Route 2" },
  { gen1 = "Music_Routes3", gen2 = "Music_Route3", gen3 = "MUS_ROUTE3",
    name = "Route 3" },
  -- Gen2-only songs with GSC arrangements shipped in RSE.
  { gen2 = "Music_Route37", gen3 = "MUS_ROUTE37", name = "Route 37" },
  { gen2 = "Music_LakeOfRageRocketRadio",
    gen3 = "MUS_GSC_RADIO_TOWER_TAKEOVER", name = "Rocket Radio" },
  { gen1 = "Music_Routes4", gen2 = "Music_Route12", name = "Route 12" },
  { gen1 = "Music_Gym", gen2 = "Music_Gym", gen3 = "MUS_GYM", name = "Gym" },
  { gen1 = "Music_GymLeaderBattle", gen2 = "Music_KantoGymBattle", gen3 = "MUS_VS_GYM_LEADER",
    name = "Gym Leader Battle" },
  { gen1 = "Music_TrainerBattle", gen2 = "Music_KantoTrainerBattle", gen3 = "MUS_VS_TRAINER",
    name = "Trainer Battle" },
  { gen1 = "Music_WildBattle", gen2 = "Music_KantoWildBattle", gen3 = "MUS_VS_WILD",
    name = "Wild Battle" },
  -- Blue (RBY/FRLG) and Lance (GSC/HGSS) are different compositions.
  { gen1 = "Music_FinalBattle", gen3 = "MUS_VS_CHAMPION",
    name = "Champion Battle (Blue)" },
  { gen2 = "Music_ChampionBattle", name = "Champion Battle (Lance)" },
  { gen1 = "Music_MeetRival", gen2 = "Music_LookRival", gen3 = "MUS_ENCOUNTER_RIVAL",
    name = "Rival Encounter" },
  { gen2 = "Music_RocketBattle", name = "Team Rocket Battle" },
  { gen1 = "Music_MeetEvilTrainer", gen3 = "MUS_ENCOUNTER_ROCKET", name = "Evil Trainer" },
  { gen2 = "Music_LookRocket", gen3 = "MUS_ENCOUNTER_ROCKET", name = "Rocket Encounter" },
  { gen2 = "Music_RocketTheme", name = "Rocket Theme" },
  { gen1 = "Music_VictoryRoad", gen2 = "Music_VictoryRoad", gen3 = "MUS_VICTORY_ROAD",
    name = "Victory Road" },
  { gen2 = "Music_LakeOfRage", name = "Lake of Rage" },
  { gen1 = "Music_Dungeon1", gen2 = "Music_MtMoon", gen3 = "MUS_MT_MOON",
    name = "Mt. Moon" },
  { gen1 = "Music_Dungeon2", gen2 = "Music_UnionCave", name = "Union Cave" },
  { gen1 = "Music_Dungeon3", gen2 = "Music_DarkCave", name = "Dark Cave" },
  { gen1 = "Music_IndigoPlateau", gen2 = "Music_IndigoPlateau", gen3 = "MUS_VICTORY_ROAD",
    name = "Indigo Plateau" },
  { gen1 = "Music_Surfing", gen2 = "Music_Surf", gen3 = "MUS_SURF", name = "Surfing" },
  { gen1 = "Music_BikeRiding", gen2 = "Music_Bicycle", gen3 = "MUS_CYCLING",
    name = "Bicycle" },
  { gen1 = "Music_Credits", gen2 = "Music_Credits", gen3 = "MUS_CREDITS",
    name = "Credits" },
  { gen1 = "Music_HallOfFame", gen2 = "Music_HallOfFame", gen3 = "MUS_HALL_OF_FAME",
    name = "Hall of Fame" },
  { gen1 = "Music_GameCorner", gen2 = "Music_GameCorner", gen3 = "MUS_GAME_CORNER",
    name = "Game Corner" },
  { gen1 = "Music_SSAnne", gen2 = "Music_SSAqua", gen3 = "MUS_SS_ANNE",
    name = "S.S. Anne" },
  { gen1 = "Music_PokemonTower", gen3 = "MUS_POKE_TOWER", name = "Pokemon Tower" },
  { gen2 = "Music_TinTower", name = "Tin Tower" },
  { gen1 = "Music_CinnabarMansion", gen3 = "MUS_POKE_MANSION",
    name = "Pokemon Mansion" },

  { gen1 = "Music_MeetProfOak", gen2 = "Music_ProfOak", gen3 = "MUS_OAK",
    name = "Professor Oak" },
  { gen1 = "Music_OaksLab", gen3 = "MUS_OAK_LAB", hosts = { "firered", "leafgreen" },
      hostSources = { firered = { "red", "blue", "yellow" }, leafgreen = { "red", "blue", "yellow" } },
      name = "Oak's Lab" },
  { gen1 = "Music_DefeatedGymLeader", gen2 = "Music_GymLeaderVictory", gen3 = "MUS_VICTORY_GYM_LEADER",
    name = "Gym Leader Victory" },
  { gen1 = "Music_DefeatedTrainer", gen2 = "Music_TrainerVictory", gen3 = "MUS_VICTORY_TRAINER",
    name = "Trainer Victory" },
  { gen1 = "Music_DefeatedWildMon", gen2 = "Music_WildPokemonVictory", gen3 = "MUS_VICTORY_WILD",
    name = "Wild Victory" },
  { gen1 = "Music_PkmnHealed", gen2 = "Music_HealPokemon", gen3 = "MUS_HEAL",
    name = "Pokemon Healed" },
  { gen1 = "Music_JigglypuffSong", gen2 = "Music_PokemonLullaby", gen3 = "MUS_JIGGLYPUFF",
    name = "Jigglypuff Song" },

  { gen1 = "Music_SafariZone", gen3 = "MUS_SAFARI_ZONE", name = "Safari Zone" },
  -- HGSS's park arrangement also backs Viridian Forest.
  { gen2 = "Music_NationalPark", name = "National Park" },

  -- G1 standalone merges into their composition hubs.
  { gen1 = "Music_PokeFluteChannel", gen2 = "Music_PokeFluteChannel", gen3 = "MUS_POKE_FLUTE", name = "Poke Flute" },
  { gen2 = "Music_SuccessfulCapture", gen3 = "MUS_CAUGHT", name = "Captured Mon" },
  { gen1 = "Music_ShowMeAround", gen3 = "MUS_FOLLOW_ME", name = "Follow Me" },
  { gen1 = "Music_LookYoungster", gen3 = "MUS_ENCOUNTER_BOY", name = "Look Boy" },
  { gen1 = "Music_LookLass", gen3 = "MUS_ENCOUNTER_GIRL", name = "Look Girl" },
  { gen1 = "Music_LookHiker", gen3 = "MUS_ENCOUNTER_HIKER", name = "Look Hiker" },
  { gen2 = "Music_LookPokemaniac", name = "Look Pokemaniac" },
  { gen2 = "Music_LookBeauty", name = "Look Beauty" },
  { gen2 = "Music_LookMysticalMan", name = "Look Mystical Man" },
  { gen2 = "Music_LookOfficer", name = "Look Officer" },
  { gen2 = "Music_LookKimonoGirl", name = "Look Kimono Girl" },
  { gen2 = "Music_LookSage", name = "Look Sage" },
  { gen1 = "Music_SilphCo", gen3 = "MUS_SILPH", name = "Silph Co." },
  { gen1 = "Music_Evolution", gen2 = "Music_Evolution", gen3 = "MUS_EVOLUTION", name = "Evolution" },

  -- Johto-only GSC tunes remixed in HGSS. Gen2-only so G4 Mix attaches to the
  -- native GSC id on GSC hosts instead of exposing raw G4:SEQ_* labels.
  { gen2 = "Music_NewBarkTown", name = "New Bark Town" },
  { gen2 = "Music_CherrygroveCity", name = "Cherrygrove City" },
  { gen2 = "Music_VioletCity", name = "Violet City" },
  { gen2 = "Music_AzaleaTown", name = "Azalea Town" },
  { gen2 = "Music_GoldenrodCity", name = "Goldenrod City" },
  { gen2 = "Music_EcruteakCity", name = "Ecruteak City" },
  { gen2 = "Music_Route26", name = "Route 26" },
  { gen2 = "Music_Route29", name = "Route 29" },
  { gen2 = "Music_Route30", name = "Route 30" },
  -- Johto battles are distinct from the Kanto variants above.
  { gen2 = "Music_JohtoWildBattle", name = "Johto Wild Battle" },
  { gen2 = "Music_JohtoTrainerBattle", name = "Johto Trainer Battle" },
  { gen2 = "Music_JohtoGymBattle", name = "Johto Gym Leader Battle" },
  { gen2 = "Music_RivalBattle", name = "Johto Rival Battle" },
  { gen2 = "Music_JohtoWildBattleNight", name = "Johto Wild Battle Night" },
  { gen2 = "Music_BugCatchingContest", name = "Bug Catching Contest" },
  { gen2 = "Music_AfterTheRivalFight", name = "After The Rival Fight" },
  { gen2 = "Music_ContestResults", name = "Contest Results" },
  { gen2 = "Music_DancingHall", name = "Dancing Hall" },
  { gen2 = "Music_DragonsDen", name = "Dragons Den" },
  { gen2 = "Music_Lighthouse", name = "Lighthouse" },
  { gen2 = "Music_MagnetTrain", name = "Magnet Train" },
  { gen2 = "Music_Mom", name = "Mom" },
  { gen2 = "Music_MtMoonSquare", name = "Mt. Moon Square" },
  { gen2 = "Music_PokemonChannel", name = "Pokemon Channel" },
  { gen2 = "Music_PokemonMarch", name = "Pokemon March" },
  { gen2 = "Music_ProfOaksPokemonTalk", name = "Professor Oak's Pokemon Talk" },
  { gen2 = "Music_RuinsOfAlphInterior", name = "Ruins of Alph Interior" },
  { gen2 = "Music_RuinsOfAlphRadio", name = "Ruins of Alph Radio" },
  { gen2 = "Music_SproutTower", name = "Sprout Tower" },
  { gen2 = "Music_Route36", name = "Route 36" },
  { gen2 = "Music_MainMenu", name = "Main Menu" },
  { gen2 = "Music_PostCredits", name = "Post Credits" },
  { gen2 = "Music_GoldSilverOpening", name = "Gold Silver Opening" },
  { gen2 = "Music_GoldSilverOpening2", name = "Gold Silver Opening 2" },
  { gen2 = "Music_RocketHideout", name = "Team Rocket Base" },
}

M.byLabel = {}
for _, group in ipairs(M.EQUIVALENTS) do
  for generation, label in pairs(group) do
    if (generation == "gen1" or generation == "gen2" or generation == "gen3")
        and not M.byLabel[label] then
      M.byLabel[label] = group
    end
  end
end

-- Title-screen hubs only apply to their own host generations (Rule 0): Kanto
-- on RBY/FRLG (Gen1/Gen3 hosts), Johto on GSC (Gen2 host).  Never cross-link.
local TITLE_HOSTS = { [1] = { [1] = true, [3] = true }, [2] = { [2] = true } }
local function hostGenerationsFor(group)
  if type(group) ~= "table" or not group.titleGeneration then return nil end
  return TITLE_HOSTS[group.titleGeneration]
end

-- Emerald embeds the whole FRLG score as MUS_RG_*; RSE also ship two GSC
-- bonus tracks as MUS_GSC_*.  Normalise those back to the canonical FRLG
-- label so every source files under the same native song.
local GEN3_ALIAS_TO = {
  MUS_GSC_PEWTER = "MUS_PEWTER",
  MUS_GSC_ROUTE38 = "MUS_ROUTE37",
}
local GEN3_ALIAS_FROM = {}
for alias, canonical in pairs(GEN3_ALIAS_TO) do
  local list = GEN3_ALIAS_FROM[canonical]
  if not list then list = {}; GEN3_ALIAS_FROM[canonical] = list end
  list[#list + 1] = alias
end

function M.canonicalGen3Label(label)
  if type(label) ~= "string" then return label end
  local direct = GEN3_ALIAS_TO[label]
  if direct then return direct end
  local suffix = label:match("^MUS_RG_(.+)$")
  if suffix then
    local canonical = "MUS_" .. suffix
    if M.byLabel[canonical] then return canonical end
  end
  return label
end

-- Ordered labels to try when looking for a G3 Mix source on `version`.
-- Same bytes across versions dedupe by content hash; distinct arrangements
-- stay as distinct variants.
function M.mixLabelsFor(label, version)
  label = M.canonicalGen3Label(label)
  local out = {}
  if type(label) ~= "string" then return out end
  local suffix = label:match("^MUS_(.+)$")
  if version == "emerald" and suffix then
    out[#out + 1] = "MUS_RG_" .. suffix
  end
  out[#out + 1] = label
  for _, alias in ipairs(GEN3_ALIAS_FROM[label] or {}) do
    out[#out + 1] = alias
  end
  return out
end

function M.groupFor(label)
  return M.byLabel[M.canonicalGen3Label(label)]
end

-- Resolve a native label to the group valid on a host generation.  Only the
-- shared-label title screens differ per generation (Rule 0); every other
-- label keeps its single canonical group.
function M.groupForHost(label, hostGeneration)
  local group = M.byLabel[M.canonicalGen3Label(label)]
  local allowed = hostGenerationsFor(group)
  if not allowed then return group end
  if allowed[tonumber(hostGeneration)] then return group end
  for _, candidate in ipairs(M.EQUIVALENTS) do
    local candidateAllowed = hostGenerationsFor(candidate)
    if candidateAllowed and candidateAllowed[tonumber(hostGeneration)] then
      return candidate
    end
  end
  return group
end

function M.labelFor(group, generation)
  return group and group[generation] or nil
end

-- Music Test row identity: one row per canonical group per host generation.
-- Groups whose sources do not include the host generation (Johto-origin
-- groups on a Gen1 host) fall back to their lowest available source so all
-- cross-game variants stay grouped under a single row instead of splitting
-- into standalone unmapped entries.
function M.rowLabel(group, hostGeneration)
  if type(group) ~= "table" then return nil end
  local allowed = hostGenerationsFor(group)
  if allowed and not allowed[tonumber(hostGeneration)] then return nil end
  local label = group["gen" .. tostring(hostGeneration)]
  if label then return label end
  if tonumber(hostGeneration) > 2 then return nil end
  for _, generation in ipairs({ "gen2", "gen3" }) do
    local fallback = group[generation]
    if fallback then return fallback end
  end
  return nil
end

function M.pretty(label)
  label = tostring(label or "")
  label = label:gsub("^N64:", ""):gsub("^G4:", "")
  label = label:gsub("^Music_", ""):gsub("^MUS_", "")
  label = label:gsub("_", " "):gsub("(%l)(%u)", "%1 %2")
  return label
end

-- Canonical name for a dataset label.  Falls back to the pretty-printed id.
function M.nameFor(label)
  local group = M.byLabel[M.canonicalGen3Label(label)]
  if group then return group.name end
  label = tostring(label or "")
  if label:match("^MUS_") then
    local ok, Song = pcall(require, "src.core.game3.song_ids")
    if ok and type(Song) == "table" and Song.select and Song.nameOf then
      local previous = Song.current
      local name
      for _, version in ipairs({ "firered", "leafgreen", "emerald", "ruby", "sapphire" }) do
        if pcall(Song.select, version) then
          local id = Song.resolve(label)
          if id then
            name = Song.nameOf(id, version)
            if name then break end
          end
        end
      end
      if previous then pcall(Song.select, previous) end
      if name then return name end
    end
  end
  return M.pretty(label)
end

-- Describe a song id for the toast: { generation, name, kind }.
-- kind is "Improved"/"Stock" for chip variants, nil for base songs.
function M.describe(id, hostGeneration)
  local raw = tostring(id or "")
  local generation = hostGeneration or 1
  local kind, base, version = raw:match("^Music_(Improved)(.-)_([%w]+)$")
  if not kind then
    kind, base, version = raw:match("^Music_(Stock)(.-)_([%w]+)$")
  end
  if not kind then
    kind, base, version = raw:match("^Music_(G1FM)(.-)_([%w]+)$")
  end
  if not kind then
    kind, base, version = raw:match("^Music_(G2FM)(.-)_([%w]+)$")
  end
  if not kind then
    kind, base, version = raw:match("^Music_(FM)(.-)_([%w]+)$")
  end
  if not kind then
    kind, base, version = raw:match("^Music_(Mix)(.-)_([%w]+)$")
  end
  -- Host-native improved songs have no source-version suffix; their
  -- generation comes from the loaded game, not the legacy "native" label.
  if not kind then
    kind, base = raw:match("^Music_(Improved)(.-)$")
  end
  if not kind then
    kind, base = raw:match("^Music_(Stock)(.-)$")
  end
  if kind then
    local source = M.BY_ID[version]
    if source then generation = source.generation end
    local label = (kind == "Mix" and "MUS_" or "Music_") .. base
    local variant = kind == "Mix" and "g3_mix"
      or kind == "G1FM" and "g1_fm"
      or kind == "G2FM" and "g2_fm"
      or kind == "FM" and (generation == 2 and "g2_fm" or "g1_fm")
      or ("g" .. tostring(generation) .. (kind == "Improved" and "_improved" or ""))
    local fm = kind == "G1FM" or kind == "G2FM" or kind == "FM"
    return {
      generation = generation,
      name = M.nameFor(label),
      kind = kind == "Improved" and "Improved"
        or kind == "Stock" and "Stock"
        or (kind == "G1FM" or kind == "G2FM" or kind == "FM") and "FM" or "Mix",
      mix = kind == "Mix",
      fm = fm,
      fmGeneration = fm and (kind == "G2FM" and 2
        or kind == "G1FM" and 1
        or (generation == 2 and 2 or 1)) or nil,
      variant = variant,
      label = M.variantLabel(variant),
    }
  end
  local group = M.byLabel[raw]
  if group then
    return {
      generation = generation, name = group.name or M.pretty(raw),
      variant = "g" .. tostring(generation),
      label = M.variantLabel("g" .. tostring(generation)),
    }
  end
  return {
    generation = generation, name = M.pretty(raw),
    variant = "native", label = M.variantLabel("native"),
  }
end

-- `available(version, label)` filters to imported datasets that actually carry
-- the song.  Host version is excluded so "shuffle" never picks itself.
function M.candidates(label, hostGeneration, hostVersion, available, includeGen3)
  local group = M.groupForHost(label, hostGeneration)
  if not group then return {} end
  local out = {}
  local allowedSources = nil
  if group.hostSources and group.hostSources[hostVersion] then
    allowedSources = {}
    for _, v in ipairs(group.hostSources[hostVersion]) do allowedSources[v] = true end
  elseif group.sources then
    allowedSources = {}
    for _, v in ipairs(group.sources) do allowedSources[v] = true end
  end
  -- hosts restriction: group only applies on certain host versions
  if group.hosts then
    local ok = false
    for _, h in ipairs(group.hosts) do if h == hostVersion then ok = true break end end
    if not ok then return out end
  end
  for _, version in ipairs(M.VERSIONS) do
    local generation = "gen" .. tostring(version.generation)
    local candidateLabel = group[generation]
    if candidateLabel and version.id ~= hostVersion
        and (includeGen3 or generation == "gen1" or generation == "gen2") then
      if allowedSources and not allowedSources[version.id] then
        -- skip
      elseif not available or available(version.id, candidateLabel) then
        out[#out + 1] = {
          version = version.id,
          generation = version.generation,
          label = candidateLabel,
        }
      end
    end
  end
  return out
end

-- G3 Mix on Gen1/Gen2 only when group has native equivalent for that host.
-- Title screens are strict per-composition hubs (Rule 0), so a Kanto/Johto
-- title group never allows Mix on the other generation's hosts.
function M.mixAllowed(group, hostGeneration)
  local allowed = hostGenerationsFor(group)
  if allowed and not allowed[tonumber(hostGeneration)] then return false end
  if hostGeneration == 3 then return true end
  return group ~= nil and group["gen" .. hostGeneration] ~= nil
end

-- Keep only records matching the shuffle mode's variant kind.  Other modes
-- (shuffle_all, gen1, gen2, ...) pass everything through.
function M.eligible(mode, records)
  local out = {}
  for _, rec in ipairs(records or {}) do
    local id = tostring(rec.id or "")
    local keep = true
    if mode == "shuffle_improved" then
      keep = id:match("^Music_Improved") ~= nil
    elseif mode == "shuffle_stock" then
      keep = id:match("^Music_Stock") ~= nil
    elseif mode == "shuffle_mix" then
      keep = id:match("^Music_Mix") ~= nil
    end
    if keep then out[#out + 1] = rec end
  end
  return out
end

function M.generationForMode(mode)
  if mode == "gen1" then return 1 end
  if mode == "gen2" then return 2 end
  return nil
end

-- Deterministic when `rng` is supplied (tests); otherwise avoid repeating the
-- previous pick for this native song when more than one candidate exists.
-- Variant taxonomy shared by menu, toast and settings.  IDs stay unchanged;
-- "guided" is the existing Music_Improved translation using song profiles.
M.VARIANT_KINDS = {
  { key = "g1", label = "G1" },
  { key = "g1_improved", label = "G1E" },
  { key = "g1_fm", label = "G1FM" },
  { key = "g2", label = "G2" },
  { key = "g2_improved", label = "G2E" },
  { key = "g2_fm", label = "G2FM" },
  { key = "g3", label = "G3" },
  { key = "g3_mix", label = "G3 Mix" },
  { key = "g4_mix", label = "G4 Mix" },
  { key = "g4_gb", label = "G4 (GB)" },
  { key = "n64_mix", label = "N64 Mix" },
}
M.MENU_KINDS = M.VARIANT_KINDS
M.ALTERNATIVE_KINDS = { "g1", "g1_improved", "g1_fm", "g2", "g2_improved", "g2_fm", "g3_mix", "g4_mix", "g4_gb", "n64_mix" }

local VARIANT_LABELS = {}
for _, item in ipairs(M.VARIANT_KINDS) do VARIANT_LABELS[item.key] = item.label end
-- Legacy names from the previous taxonomy; keep old saves/options readable.
for key, label in pairs({
  native = "G1", g1_stock = "G1", g1_guided = "G1E",
  g2_stock = "G2", g2_guided = "G2E",
}) do VARIANT_LABELS[key] = label end

function M.variantKind(value, hostGeneration)
  if type(value) == "string" then
    if VARIANT_LABELS[value] and not tostring(value):match("^Music_") then
      return value
    end
    value = { id = value }
  end
  if type(value) ~= "table" then return "g1" end
  local id = tostring(value.id or "")
  if value.fm or (value.candidate and value.candidate.fm)
      or id:match("^Music_G[12]FM") then
    local fmGeneration = value.fmGeneration
      or (value.candidate and value.candidate.fmGeneration)
      or tonumber(id:match("^Music_G(%d)FM"))
    if not fmGeneration then
      local version = id:match("_([%w]+)$")
      local byVersion = version and M.BY_ID[version]
      fmGeneration = byVersion and byVersion.generation
        or (value.generation and tonumber(value.generation))
        or (value.candidate and tonumber(value.candidate.generation))
    end
    return tonumber(fmGeneration) == 2 and "g2_fm" or "g1_fm"
  end
  if value.n64Mix or (value.candidate and value.candidate.n64Mix)
      or id:match("^Music_N64Mix") then
    return "n64_mix"
  end
  if value.g4Gb or (value.candidate and value.candidate.g4Gb)
      or id:match("^Music_G4GB") then
    return "g4_gb"
  end
  if value.g4Mix or (value.candidate and value.candidate.g4Mix)
      or id:match("^Music_G4Mix") then
    return "g4_mix"
  end
  if value.mix or (value.candidate and value.candidate.mix)
      or id:match("^Music_Mix") then
    return "g3_mix"
  end
  -- Variant IDs end in their source version.  Trust that over the host
  -- generation stored on the record: a Gold track heard in Red is still G2.
  local generation
  local version = id:match("_([%w]+)$")
  local source = version and M.BY_ID[version]
  if source then
    generation = source.generation
  elseif (id:match("^Music_Improved") or id:match("^Music_Stock"))
      and not (value.version or (value.candidate and value.candidate.version)) then
    -- Host-native songs have no source suffix.  Use the record's generation
    -- when present, otherwise the loaded game's generation passed by the UI.
    generation = value.generation
      or (value.candidate and value.candidate.generation)
      or tonumber(hostGeneration)
  end
  if not generation then
    version = value.version or (value.candidate and value.candidate.version)
    source = version and M.BY_ID[version]
    generation = source and source.generation
  end
  if not generation then generation = value.generation
      or (value.candidate and value.candidate.generation) end
  generation = tonumber(generation) or 1
  if generation > 3 then generation = 3 end
  local improved = value.improved
  if improved == nil then improved = id:match("^Music_Improved") ~= nil end
  return "g" .. generation .. (improved and "_improved" or "")
end

function M.variantLabel(value)
  local key = type(value) == "string" and value or M.variantKind(value)
  if VARIANT_LABELS[key] then return VARIANT_LABELS[key] end
  return VARIANT_LABELS[M.variantKind(value)] or string.upper(tostring(key))
end

-- Lower rank is higher perceived quality; host generation wins ties.
-- Menu order stays origin-first; shuffle-off preference still puts mixes first.
function M.qualityRank(kind, hostGeneration)
  local canonical = M.variantKind(kind)
  -- Native G3 is the real arrangement; G3 Mix is the backport approximation.
  if canonical == "g3" then return 0, tonumber(hostGeneration) == 3 and 0 or 1 end
  if canonical == "g3_mix" then return 1, 0 end
  -- G4 Mix is a new NDS-derived alternative; rank below G3 Mix but above
  -- generic improved/stock variants.
  if canonical == "g4_mix" then return 2, 0 end
  if canonical == "g4_gb" then return 2, 1 end
  if canonical == "n64_mix" then return 2, 2 end
  if canonical == "g1_fm" then return 2, tonumber(hostGeneration) == 1 and 0 or 3 end
  if canonical == "g2_fm" then return 2, tonumber(hostGeneration) == 2 and 0 or 4 end
  local generation = tonumber(tostring(canonical):match("^g(%d)")) or 1
  local tier = tostring(canonical):match("improved") and 2 or 3
  return tier, generation == tonumber(hostGeneration) and 0 or 1
end

function M.sortByQuality(records, hostGeneration)
  local out = {}
  for _, record in ipairs(records or {}) do out[#out + 1] = record end
  local function fmKind(kind)
    return tostring(kind):match("_fm$") ~= nil
  end
  table.sort(out, function(a, b)
    local ak, bk = M.variantKind(a), M.variantKind(b)
    local at, ah = M.qualityRank(ak, hostGeneration)
    local bt, bh = M.qualityRank(bk, hostGeneration)
    if at ~= bt then return at < bt end
    if ah ~= bh then return ah < bh end
    if fmKind(ak) ~= fmKind(bk) then return not fmKind(ak) end
    return ak < bk
  end)
  return out
end

function M.filterEnabled(records, enabled)
  local out = {}
  for _, record in ipairs(records or {}) do
    local kind = M.variantKind(record)
    if not enabled or enabled[kind] ~= false then out[#out + 1] = record end
  end
  return out
end

function M.pick(mode, candidates, lastKey, rng)
  if mode == "native" or mode == "gen3" then return nil end
  local generation = M.generationForMode(mode)
  local usable = {}
  for _, candidate in ipairs(candidates or {}) do
    if not generation or candidate.generation == generation then
      usable[#usable + 1] = candidate
    end
  end
  if #usable == 0 then return nil end
  local index
  if #usable == 1 then
    index = 1
  else
    local random = rng or math.random
    index = random(#usable)
    if lastKey then
      for attempt = 1, 4 do
        local key = usable[index].key
          or (usable[index].version .. ":" .. usable[index].label)
        if key ~= lastKey then break end
        index = random(#usable)
      end
    end
  end
  return usable[index]
end

return M
