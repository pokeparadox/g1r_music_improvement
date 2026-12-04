-- Plain Lua asserts for the YM2413 FM variant.
-- Run: cd <mod> && luajit tests/fm_synth_test.lua
package.path = "./?.lua;" .. package.path
local F = dofile("fm_synth.lua")

local function channel(hw, program)
  return { hw = hw, program = program }
end

local src = {
  tempo = 256,
  channels = {
    channel(1, {
      { tempo = 256 },
      { notetype = { speed = 12, volume = 13 } },
      { octave = 4 },
      { pitch = 0, len = 4 }, { pitch = 4, len = 4 },
      { rest = 4 }, { pitch = 7, len = 4 },
      { loop = { count = 0, to = 2 } },
    }),
    channel(2, {
      { notetype = { speed = 12, volume = 9 } },
      { octave = 3 },
      { pitch = 2, len = 4 }, { pitch = 5, len = 4 },
      { loop = { count = 0, to = 1 } },
    }),
    channel(3, {
      { notetype = { speed = 12, volume = 11 } },
      { octave = 2 },
      { pitch = 0, len = 8 },
      { loop = { count = 0, to = 1 } },
    }),
  },
}

local battle = F.convert(src, { label = "Music_TrainerBattle" })
assert(type(battle.def) == "table")
assert(type(battle.extra.fm) == "table" and battle.extra.fm.pcmOnly)
local pcm = battle.extra.fm.pcm
assert(type(pcm.events) == "table" and #pcm.events > 0)
assert(pcm.loopEndTick > pcm.loopStartTick)
assert(type(pcm.samples) == "table")

local sustained = { violin = true, flute = true, clarinet = true, oboe = true,
  trumpet = true, organ = true, horn = true, synth = true }
local plucks = { piano = true, guitar = true, harpsichord = true,
  vibraphone = true, synth_bass = true, acoustic_bass = true, electric_guitar = true }
local seenPatches, seenDrums = {}, {}
for _, event in ipairs(pcm.events) do
  local sample = pcm.samples[event.sampleId]
  assert(sample, "missing sample " .. tostring(event.sampleId))
  assert(type(sample.data) == "string" and #sample.data >= 4)
  assert(#sample.data % 2 == 0)
  assert(event.tick >= 0)
  assert(event.gate >= 1)
  if sustained[sample and event.sampleId] then
    assert(sample.loop == true, event.sampleId .. " should loop")
    assert(sample.loopStart > 0 and sample.loopEnd > sample.loopStart)
    seenPatches[event.sampleId] = true
  elseif plucks[event.sampleId] then
    assert(sample.loop == false, event.sampleId .. " should be one-shot")
  else
    seenDrums[event.sampleId] = true
  end
  -- Deterministic check that int16 LE bytes decode inside range.
  local lo = sample.data:byte(1)
  local hi = sample.data:byte(2)
  local value = lo + hi * 256
  if value >= 32768 then value = value - 65536 end
  assert(value >= -32768 and value <= 32767)
end
assert(next(seenDrums) ~= nil, "battle song should get an auto drum track")
assert(seenDrums.kick and seenDrums.snare and seenDrums.hat)

-- Patch cache is stable and non-silent.
local any = pcm.samples[battle.arrangement[1]]
assert(any and #any.data > 16)
local nonzero = false
for i = 1, math.min(#any.data, 400), 2 do
  if any.data:byte(i) ~= 0 then nonzero = true break end
end
assert(nonzero, "rendered patch is silent")

-- Noise channel drums map to rhythm one-shots.
local withDrums = F.convert({
  tempo = 256,
  channels = {
    channel(1, {
      { notetype = { speed = 12, volume = 12 } }, { octave = 4 },
      { pitch = 0, len = 4 }, { loop = { count = 0, to = 1 } },
    }),
    channel(4, {
      { notetype = { speed = 12 } },
      { drum = 1, len = 2 }, { rest = 2 },
      { noiseNote = { len = 2, volume = 8 } },
      { loop = { count = 0, to = 1 } },
    }),
  },
}, { label = "Music_Route1" })
local drumEvents = 0
for _, event in ipairs(withDrums.extra.fm.pcm.events) do
  if event.track == 4 then drumEvents = drumEvents + 1 end
end
assert(drumEvents > 0, "noise channel should emit drum events")

-- One-shot songs do not create a loop window.
local once = F.convert({
  tempo = 256,
  channels = {
    channel(1, {
      { notetype = { speed = 12, volume = 12 } }, { octave = 4 },
      { pitch = 0, len = 4 }, { rest = 4 },
    }),
  },
}, { label = "Music_TitleScreen" })
assert(once.extra.fm.pcm.loopEndTick == 0)

-- Note durations must stay in chip ticks: len * speed * tempo at 15360 Hz.
local timed = F.convert({
  tempo = 200,
  channels = {
    channel(1, {
      { notetype = { speed = 6, volume = 12 } }, { octave = 4 },
      { pitch = 0, len = 2 }, { loop = { count = 0, to = 1 } },
    }),
  },
}, { label = "Music_Route1" })
local tpcm = timed.extra.fm.pcm
assert(tpcm.loopEndTick == 2 * 6 * 200, "note length drift")
assert(tpcm.tempoTimeline[1].tempo == 38400, "PCM tick rate changed")

-- Cached payloads share one bank instead of embedding sample bytes per song.
local bank = F.bank()
assert(type(bank) == "table" and bank == F.bank(), "bank must be memoized")
local cachedPcm = F.cachePayload(pcm)
assert(cachedPcm.samples == nil and cachedPcm.samplesBank == "fm")
assert(cachedPcm.events == pcm.events)
local cachedDef = F.cacheDefinition(battle)
assert(cachedDef ~= battle and cachedDef.extra.fm.pcm.samples == nil)
assert(cachedDef.extra.fm.pcm.samplesBank == "fm")
assert(battle.extra.fm.pcm.samples[battle.arrangement[1]]
  == bank[battle.arrangement[1]], "runtime def must keep its samples")
local serialize = dofile("serialize.lua")
assert(#serialize(cachedDef) < #serialize(battle), "cache definition must shrink")
F.hydratePayload(cachedPcm)
assert(cachedPcm.samples == bank, "hydrate must reuse the canonical bank")

-- An earlier channel's loop body must not be placed twice when a later-starting
-- channel pushes the global loop window past it (the G2FM AfterTheRivalFight
-- repetition at the intro/loop boundary).
local twoc = F.convert({
  tempo = 256,
  channels = {
    channel(1, {
      { notetype = { speed = 12, volume = 12 } }, { octave = 4 },
      { pitch = 0, len = 4 }, { pitch = 4, len = 4 },
      { loop = { count = 0, to = 5 } },
    }),
    channel(2, {
      { notetype = { speed = 12, volume = 12 } }, { octave = 4 },
      { pitch = 2, len = 8 }, { pitch = 5, len = 8 },
      { loop = { count = 0, to = 5 } },
    }),
  },
}, { label = "Music_Route1" })
local twocTicks = {}
for _, event in ipairs(twoc.extra.fm.pcm.events) do
  if event.track == 1 then twocTicks[#twocTicks + 1] = event.tick end
end
table.sort(twocTicks)
assert(#twocTicks == 2 and twocTicks[1] == 0 and twocTicks[2]
  == 4 * 12 * 256, "loop body must not be duplicated by the global loop window")

print("fm_synth ok")
