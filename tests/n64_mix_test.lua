-- PCM conversion checks for the Stadium 2 EAD sequence parser.
-- Run: cd <mod> && luajit tests/n64_mix_test.lua
package.path = "./?.lua;./tests/?.lua;" .. package.path
-- LÖVE hosts on Lua 5.1 do not accept >> / << / goto; LuaJIT tests do.
local sourceFile = assert(io.open("n64_mix.lua", "rb"))
local source = sourceFile:read("*a")
sourceFile:close()
assert(not source:find(">>") and not source:find("<<")
  and not source:find("goto%s"),
  "n64_mix.lua must stay Lua 5.1 compatible")
local fixture = dofile("tests/n64_fixture.lua")
local g3 = dofile("g3_mix.lua")
local map = dofile("n64_song_map.lua")
local n64 = dofile("n64_import.lua")
local n64Mix = dofile("n64_mix.lua")

n64.install({ imports = fixture.imports(), cache = fixture.cache() })

local capturedSong, capturedOptions
local fakeG3 = {
  buildSpecs = function(song, options)
    capturedSong, capturedOptions = song, options
    return { { tempo = 240, channels = { { hw = 1, program = {} } } } }
  end,
}
n64Mix.install({ g3Mix = fakeG3, n64 = n64, songMap = map })

assert(n64Mix.available() == true)
assert(n64Mix.has("red", "SEQ_N64_00") == true)
assert(n64Mix.has("red", "SEQ_N64_41") == false)
assert(n64Mix.has("red", "not-a-song") == false)

local converted, err = n64Mix.convert("red", "SEQ_N64_00", "pcm")
assert(converted, err)
assert(converted.def.n64Mix == true)
assert(converted.def.converter == "n64_v4_pcm_pcm")
assert(converted.def.key == "SEQ_N64_00" and converted.def.version == "red")
assert(converted.tempo == 120)
assert(capturedSong and capturedSong.tracks == 1)
assert(capturedOptions and capturedOptions.voicegroupId == 1)

local spec = converted.specs[#converted.specs]
assert(spec.pcm and #spec.pcm.events == 1)
assert(converted.def == spec and converted.def.pcm == spec.pcm)
assert(converted.extra and converted.extra.n64
  and converted.extra.n64.pcm == spec.pcm,
  "PCM must ride record.extra so Gen3 starts gbaExtraAudio")
assert(spec.pcm.tempoTimeline[1].tempo == 240,
  "120 BPM must map to legacy grid tempo 240")
local event = spec.pcm.events[1]
assert(event.tick == 0 and event.gate == 48,
  "EAD note starts at its command; gate spans the full delay")
assert(event.key == 66 and event.pitch == 60)
assert(event.bank == "n64:0" and event.wave == 0)
assert(event.vel == 0x7F)
assert(event.attack == 127 and event.release == 127)

-- EAD tuning is (rate / 32000) * 2^((60 - baseNoteMidi) / 12).
-- Tuning 2.0 is one octave below middle C.
local realReadBank = n64Mix.deps.n64.readBank
n64Mix.deps.n64.readBank = function(index)
  local bank = realReadBank(index)
  if type(bank) ~= "table" then return bank end
  local copy = {}
  for i, def in ipairs(bank) do
    local clone = {}
    for k, v in pairs(def) do clone[k] = v end
    if i == 1 then clone.keyBase = 2.0 end
    copy[i] = clone
  end
  return copy
end
local tuned = assert(n64Mix.convert("red", "SEQ_N64_00", "pcm"))
assert(tuned.specs[#tuned.specs].pcm.events[1].pitch == 48)
n64Mix.deps.n64.readBank = realReadBank

-- Layers run in parallel; one layer's length must not push later layers to
-- the end of the song.  Channel starts at offset 6, layers at 14 and 19.
local layered = string.char(
  0xDD, 0x78, 0x90, 0x00, 0x06, 0xFF,
  0xC4, 0x88, 0x00, 0x0E, 0x89, 0x00, 0x13, 0xFF,
  0x00, 0x30, 0x7F, 0xFF, 0xFF,
  0x01, 0x60, 0x7F, 0xFF, 0xFF)
local realReadSequence = n64.readSequence
n64.readSequence = function(index)
  if index == 0 then return { data = layered, size = #layered, index = 0 } end
  return realReadSequence(index)
end
local layeredConverted = assert(n64Mix.convert("red", "SEQ_N64_00", "pcm"))
n64.readSequence = realReadSequence
local layeredPcm = layeredConverted.specs[#layeredConverted.specs].pcm
assert(#layeredPcm.events == 2, "expected one note per layer")
local layerGates = {}
for _, note in ipairs(layeredPcm.events) do
  assert(note.tick == 0, "both layers must start at channel tick 0")
  layerGates[#layerGates + 1] = note.gate
end
table.sort(layerGates)
assert(layerGates[1] == 48 and layerGates[2] == 96,
  "layer clocks must stay independent")
assert(layeredPcm.loopEndTick == 97,
  "loop must cover the longest parallel layer")

-- A later LDCHAN start must keep the channel's large-note mode and
-- instrument state.  Channel A sets C4; channel B omits it but still uses
-- large-note note bytes.  Without reuse, channel B desyncs into extra notes.
local reused = string.char(
  0xDD, 0x78, 0x90, 0x00, 0x0B, 0xFD, 0x48, 0x90, 0x00, 0x10, 0xFF,
  0xC4, 0x88, 0x00, 0x1A, 0xFF,
  0x88, 0x00, 0x1F, 0xFF,
  0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
  0x00, 0x30, 0x7F, 0xFF, 0xFF,
  0x01, 0x30, 0x7F, 0xFF, 0xFF)
n64.readSequence = function(index)
  if index == 0 then return { data = reused, size = #reused, index = 0 } end
  return realReadSequence(index)
end
local reusedConverted = assert(n64Mix.convert("red", "SEQ_N64_00", "pcm"))
n64.readSequence = realReadSequence
local reusedPcm = reusedConverted.specs[#reusedConverted.specs].pcm
assert(#reusedPcm.events == 2,
  "LDCHAN must preserve large-note mode across channel restarts")
local reusedTicks = {}
for _, note in ipairs(reusedPcm.events) do
  reusedTicks[#reusedTicks + 1] = note.tick
end
table.sort(reusedTicks)
assert(reusedTicks[1] == 0 and reusedTicks[2] == 72,
  "second channel start must resume at its own master tick")

assert(n64Mix.convert("red", "SEQ_N64_41", "pcm") == nil,
  "unmapped sequences must not silently convert sequence 0")
assert(g3.buildSpecs ~= nil, "real g3_mix must stay loadable alongside fake")

local oldDeps = n64Mix.deps
n64Mix.install({
  available = function() return true end,
  n64 = { available = function() return false end },
})
assert(n64Mix.available() == true,
  "injected status callback wins over stale n64.available")
n64Mix.deps = oldDeps

print("n64_mix_test: ok")
