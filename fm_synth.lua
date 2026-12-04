-- YM2413 (OPLL) style 2-operator FM variant.
-- Pure Lua: renders 15 patch buffers plus 5 rhythm one-shots once, then maps a
-- decoded Gen1/Gen2 song onto the extra_audio PCM event pipeline.
local M = {}

M.version = "fm_v2"

M.sampleRate = 22050
M.baseNote = 60
M.baseFrequency = 440 * 2 ^ ((M.baseNote - 69) / 12)
M.ticksPerSecond = 15360

local SR = M.sampleRate
local BASE = M.baseFrequency
local TWO_PI = math.pi * 2
local LOOP_SAMPLES = math.max(16, math.floor(SR * 12 / BASE + 0.5))

-- 0 = full sine, 1 = half sine (the classic OPLL bright modulator shape).
local function wave(kind, phase)
  local p = phase - math.floor(phase)
  local s = math.sin(TWO_PI * p)
  if kind == 1 then return p < 0.5 and s or 0 end
  return s
end

local function lfsr(seed)
  return (seed * 1103515245 + 12345) % 2147483648
end

local function packInt16(samples, count)
  local out = {}
  for i = 0, count - 1 do
    local v = math.floor((samples[i] or 0) * 32767 + 0.5)
    if v > 32767 then v = 32767 elseif v < -32768 then v = -32768 end
    out[#out + 1] = string.char(v % 256, math.floor(v / 256) % 256)
  end
  return table.concat(out)
end

local function normalize(samples, count, target)
  local peak = 0
  for i = 0, count - 1 do
    local magnitude = math.abs(samples[i] or 0)
    if magnitude > peak then peak = magnitude end
  end
  local scale = peak > 0 and (target or 0.85) / peak or 0
  for i = 0, count - 1 do samples[i] = (samples[i] or 0) * scale end
end

local PATCHES = {
  violin = { multM = 1, multC = 1, modIndex = 0.45, feedback = 0.25,
    modWave = 0, carWave = 0, attack = 0.09, decay = 0.22, sustain = 0.72, duration = 0.4 },
  guitar = { multM = 3, multC = 1, modIndex = 1.1, feedback = 0.35,
    modWave = 1, carWave = 0, attack = 0.004, decay = 0.3, sustain = 0.3, pluck = true, duration = 0.55 },
  piano = { multM = 2, multC = 1, modIndex = 0.75, feedback = 0.12,
    modWave = 0, carWave = 0, attack = 0.003, decay = 0.85, sustain = 0.22, pluck = true, duration = 0.9 },
  flute = { multM = 1, multC = 1, modIndex = 0.16, feedback = 0.05,
    modWave = 0, carWave = 0, attack = 0.05, decay = 0.15, sustain = 0.85, duration = 0.3 },
  clarinet = { multM = 2, multC = 1, modIndex = 0.55, feedback = 0.1,
    modWave = 0, carWave = 0, attack = 0.03, decay = 0.15, sustain = 0.8, duration = 0.3 },
  oboe = { multM = 1, multC = 1, modIndex = 0.8, feedback = 0.2,
    modWave = 1, carWave = 0, attack = 0.02, decay = 0.12, sustain = 0.78, duration = 0.3 },
  trumpet = { multM = 1, multC = 1, modIndex = 1.0, feedback = 0.3,
    modWave = 1, carWave = 0, attack = 0.02, decay = 0.12, sustain = 0.82, duration = 0.3 },
  organ = { multM = 2, multC = 1, modIndex = 0.6, feedback = 0.15,
    modWave = 0, carWave = 0, attack = 0.005, decay = 0.05, sustain = 0.95, duration = 0.3 },
  horn = { multM = 1, multC = 1, modIndex = 0.5, feedback = 0.15,
    modWave = 0, carWave = 0, attack = 0.06, decay = 0.18, sustain = 0.8, duration = 0.3 },
  synth = { multM = 3, multC = 2, modIndex = 0.9, feedback = 0.4,
    modWave = 1, carWave = 0, attack = 0.01, decay = 0.2, sustain = 0.72, duration = 0.3 },
  harpsichord = { multM = 4, multC = 1, modIndex = 0.7, feedback = 0.3,
    modWave = 1, carWave = 0, attack = 0.002, decay = 0.5, sustain = 0.15, pluck = true, duration = 0.6 },
  vibraphone = { multM = 4, multC = 1, modIndex = 0.5, feedback = 0.2,
    modWave = 0, carWave = 0, attack = 0.01, decay = 1.1, sustain = 0.2, pluck = true, duration = 1.2 },
  synth_bass = { multM = 1, multC = 1, modIndex = 1.3, feedback = 0.45,
    modWave = 1, carWave = 0, attack = 0.004, decay = 0.28, sustain = 0.25, pluck = true, duration = 0.5 },
  acoustic_bass = { multM = 1, multC = 1, modIndex = 0.45, feedback = 0.15,
    modWave = 0, carWave = 0, attack = 0.008, decay = 0.45, sustain = 0.18, pluck = true, duration = 0.7 },
  electric_guitar = { multM = 2, multC = 1, modIndex = 1.2, feedback = 0.5,
    modWave = 1, carWave = 0, attack = 0.006, decay = 0.35, sustain = 0.35, pluck = true, duration = 0.65 },
}

local PATCH_ORDER = {
  "violin", "guitar", "piano", "flute", "clarinet", "oboe", "trumpet",
  "organ", "horn", "synth", "harpsichord", "vibraphone", "synth_bass",
  "acoustic_bass", "electric_guitar",
}

local DRUM_ORDER = { "kick", "snare", "tom", "hat", "cymbal" }

local function renderPatch(patch)
  local pluck = patch.pluck
  local frames, loopStart
  if pluck then
    frames = math.max(64, math.floor(SR * (patch.duration or 0.5) + 0.5))
    loopStart = 0
  else
    local attack = math.floor(SR * (patch.attack or 0) + 0.5)
    local decay = math.floor(SR * (patch.decay or 0) + 0.5)
    loopStart = attack + decay
    frames = loopStart + LOOP_SAMPLES
  end
  local multM = patch.multM or 1
  local multC = patch.multC or 1
  local modWave = patch.modWave or 0
  local carWave = patch.carWave or 0
  local modIndex = patch.modIndex or 0.5
  local feedback = patch.feedback or 0
  local sustain = patch.sustain or 0.7
  local attack = patch.attack or 0
  local decay = patch.decay or 0
  local invM = BASE * multM / SR
  local invC = BASE * multC / SR
  local modPhase, carPhase, previous = 0, 0, 0
  local samples = {}
  for i = 0, frames - 1 do
    local t = i / SR
    local amp
    if (not pluck) and i >= loopStart then
      amp = sustain
    elseif pluck then
      amp = math.exp(-t / ((patch.duration or 0.5) * 0.4))
    elseif attack > 0 and t < attack then
      amp = t / attack
    elseif decay > 0 and t < attack + decay then
      amp = 1 - (1 - sustain) * ((t - attack) / decay)
    else
      amp = sustain
    end
    if t < 0.004 then amp = amp * (t / 0.004) end
    local mod = amp * modIndex * wave(modWave, modPhase + previous * feedback)
    samples[i] = amp * wave(carWave, carPhase + mod)
    previous = mod
    modPhase = modPhase + invM
    carPhase = carPhase + invC
  end
  normalize(samples, frames)
  local fade = math.min(64, math.floor(frames / 8))
  for i = 0, fade - 1 do
    samples[frames - 1 - i] = samples[frames - 1 - i] * (i / fade)
  end
  return {
    data = packInt16(samples, frames),
    sampleRate = SR,
    loop = not pluck,
    loopStart = loopStart,
    loopEnd = pluck and (frames - 1) or (loopStart + LOOP_SAMPLES - 1),
  }
end

local function renderDrum(kind)
  local duration = kind == "cymbal" and 0.32 or kind == "hat" and 0.07
    or kind == "snare" and 0.16 or kind == "kick" and 0.22 or 0.2
  local frames = math.max(32, math.floor(SR * duration + 0.5))
  local samples = {}
  local phase, seed, previousNoise = 0, 2463534242, 0
  for i = 0, frames - 1 do
    local t = i / SR
    local value
    if kind == "kick" then
      local freq = 46 + 110 * math.exp(-t * 22)
      phase = phase + freq / SR
      value = math.sin(TWO_PI * phase) * math.exp(-t * 13)
    elseif kind == "tom" then
      local freq = 120 + 120 * math.exp(-t * 14)
      phase = phase + freq / SR
      value = math.sin(TWO_PI * phase) * math.exp(-t * 10)
    else
      seed = lfsr(seed)
      local noise = seed / 2147483648 * 2 - 1
      local high = noise - previousNoise * 0.92
      previousNoise = noise
      if kind == "snare" then
        local body = math.sin(TWO_PI * 190 * t) * 0.45
        value = body * math.exp(-t * 26) + high * math.exp(-t * 19) * 0.8
      elseif kind == "hat" then
        value = high * math.exp(-t * 85) * 0.8
      else
        local metal = math.sin(TWO_PI * 613 * t) + math.sin(TWO_PI * 947 * t)
          + math.sin(TWO_PI * 1481 * t)
        value = (metal * 0.18 + high * 0.55) * math.exp(-t * 9)
      end
    end
    samples[i] = value
  end
  normalize(samples, frames, 0.8)
  local fade = math.min(48, math.floor(frames / 8))
  for i = 0, fade - 1 do
    samples[frames - 1 - i] = samples[frames - 1 - i] * (i / fade)
  end
  return {
    data = packInt16(samples, frames),
    sampleRate = SR,
    loop = false,
    loopStart = 0,
    loopEnd = frames - 1,
  }
end

local sampleCache
local function samples()
  if sampleCache then return sampleCache end
  local out = {}
  for _, name in ipairs(PATCH_ORDER) do out[name] = renderPatch(PATCHES[name]) end
  for _, name in ipairs(DRUM_ORDER) do out[name] = renderDrum(name) end
  sampleCache = out
  return out
end

local BATTLE = {
  { "trumpet", "horn", "synth_bass" },
  { "electric_guitar", "synth", "synth_bass" },
}
local SPOOKY = {
  { "harpsichord", "violin", "acoustic_bass" },
  { "organ", "vibraphone", "acoustic_bass" },
}
local ROUTE = {
  { "synth", "guitar", "synth_bass" },
  { "trumpet", "violin", "synth_bass" },
}
local CITY = {
  { "flute", "vibraphone", "acoustic_bass" },
  { "clarinet", "guitar", "acoustic_bass" },
  { "oboe", "vibraphone", "acoustic_bass" },
  { "piano", "violin", "acoustic_bass" },
}

local function hash(text)
  local h = 5381
  for i = 1, #text do h = (h * 33 + text:byte(i)) % 2147483647 end
  return h
end

function M.categoryFor(label)
  local text = tostring(label or "")
  if text:match("Battle") or text:match("Versus") or text:match("Gym")
      or text:match("Champion") or text:match("Rival") or text:match("Wild")
      or text:match("Evil") or text:match("Team") then
    return "battle", BATTLE
  elseif text:match("Lavender") or text:match("Tower") or text:match("Cinnabar")
      or text:match("Mansion") or text:match("Rocket") or text:match("Dungeon")
      or text:match("MtMoon") or text:match("UnionCave") or text:match("DarkCave")
      or text:match("Spooky") or text:match("Ghost") then
    return "spooky", SPOOKY
  elseif text:match("Route") or text:match("Surf") or text:match("Bicycle")
      or text:match("Bike") or text:match("Cycling") or text:match("Ocean")
      or text:match("Sea") then
    return "route", ROUTE
  end
  return "city", CITY
end

function M.arrangementFor(label)
  local _, set = M.categoryFor(label)
  return set[hash(tostring(label or "")) % #set + 1]
end

local function drumName(id)
  local index = (tonumber(id) or 1) % #DRUM_ORDER + 1
  return DRUM_ORDER[index]
end

-- Decoded note durations are length * speed * tempo chip ticks at 15360 Hz.
-- The payload timeline below maps one tick to one chip tick, so every branch
-- also needs the tempo that was active at that point in the song.
local function collectTempo(program, baseTempo)
  local timeline = { { tick = 0, tempo = baseTempo } }
  local tick, speed, current = 0, 12, baseTempo
  for _, event in ipairs(program) do
    if event.tempo then
      current = math.max(1, event.tempo)
      if timeline[#timeline].tick == tick then
        timeline[#timeline].tempo = current
      else
        timeline[#timeline + 1] = { tick = tick, tempo = current }
      end
    elseif event.notetype then
      speed = math.max(1, event.notetype.speed or speed)
    elseif event.pitch then
      tick = tick + math.max(1, event.len or 1) * speed * current
    elseif event.rest then
      tick = tick + math.max(1, event.rest) * speed * current
    elseif event.drum or event.noiseNote then
      local source = event.drum or event.noiseNote
      local length = type(source) == "table" and (source.len or 1) or (event.len or 1)
      tick = tick + math.max(1, length) * speed * current
    elseif event.loop then
      break
    end
  end
  return timeline
end

local function tempoAt(timeline, tick)
  local value = timeline[1].tempo
  for _, entry in ipairs(timeline) do
    if entry.tick <= tick then value = entry.tempo else break end
  end
  return value
end

-- Walk the decoded program and return notes plus loop metadata in chip ticks.
local function readChannel(channel, patch, pan, events, timeline)
  local program = channel.program or {}
  local tick = 0
  local speed = 12
  local octave = 4
  local volume = 12
  local loopStart, loopEnd
  local stepTick = {}
  for index, event in ipairs(program) do
    stepTick[index] = tick
    if event.tempo then
      -- Shared timeline already accounts for the tempo change.
    elseif event.notetype then
      speed = math.max(1, event.notetype.speed or speed)
      if event.notetype.volume then
        volume = math.max(0, math.min(15, event.notetype.volume))
      end
    elseif event.octave then
      octave = event.octave
    elseif event.pitch then
      local length = math.max(1, event.len or 1) * speed * tempoAt(timeline, tick)
      events[#events + 1] = {
        tick = tick, gate = length, track = channel.hw or 1,
        key = 12 * octave + event.pitch + 12, sampleId = patch,
        pan = pan, vel = volume, volume = volume,
      }
      tick = tick + length
    elseif event.rest then
      tick = tick + math.max(1, event.rest) * speed * tempoAt(timeline, tick)
    elseif event.drum or event.noiseNote then
      local source = event.drum or event.noiseNote
      local lengthValue = event.len or 1
      local volumeValue = volume
      if type(source) == "table" then
        lengthValue = source.len or lengthValue
        volumeValue = source.volume or volume
      end
      local length = math.max(1, lengthValue) * speed * tempoAt(timeline, tick)
      events[#events + 1] = {
        tick = tick, gate = length, track = 4,
        key = M.baseNote, sampleId = drumName(event.drum or source.parameter),
        pan = 0, vel = volumeValue, volume = volumeValue,
      }
      tick = tick + length
    elseif event.loop then
      loopEnd = tick
      local target = math.max(1, math.min(#program, event.loop.to or 1))
      loopStart = stepTick[target] or 0
      break
    end
  end
  return loopStart, loopEnd, tick
end

function M.convert(src, opts)
  opts = opts or {}
  local tempo = tonumber(src.tempo) or 0x100
  if tempo <= 0 then tempo = 0x100 end
  local label = opts.label or ""
  local arrangement = M.arrangementFor(label)
  local events, channels = {}, {}
  local maxP, maxStart, lastTick, hasLoop = 1, 0, 0, false
  -- Decoded durations are chip ticks (15360/s), so the PCM timeline uses a
  -- fixed tempo that maps one payload tick to one chip tick regardless of the
  -- song's tempo byte.
  local pcmTempo = 38400
  local tempoTimeline = nil
  for _, channel in ipairs(src.channels or {}) do
    if (channel.hw or 1) == 1 then
      tempoTimeline = collectTempo(channel.program or {}, tempo)
      break
    end
  end
  tempoTimeline = tempoTimeline or collectTempo({}, tempo)
  for _, channel in ipairs(src.channels or {}) do
    local hw = channel.hw or 1
    local patch
    if hw >= 4 then
      patch = "kick"
    else
      patch = arrangement[math.min(3, math.max(1, hw))] or "piano"
    end
    local pan = hw == 1 and -0.35 or hw == 2 and 0.45 or 0
    local startTick, endTick = readChannel(channel, patch, pan, events, tempoTimeline)
    channels[#channels + 1] = { hw = hw, startTick = startTick, endTick = endTick }
    if startTick and endTick and endTick > startTick then
      hasLoop = true
      if startTick > maxStart then maxStart = startTick end
      local period = endTick - startTick
      if period > maxP then maxP = period end
    end
    if endTick and endTick > lastTick then lastTick = endTick end
    if channel.hw and channel.hw >= 4 and #events > 0 then
      -- drums exist; auto pattern is skipped below
    end
  end
  local lcm = 1
  local loopCap = 16384 * math.max(1, tempo)
  for _, channel in ipairs(channels) do
    if channel.startTick and channel.endTick and channel.endTick > channel.startTick then
      local period = channel.endTick - channel.startTick
      local a, b = lcm, period
      while b ~= 0 do a, b = b, a % b end
      lcm = lcm / a * period
      if lcm > loopCap then lcm = maxP break end
    end
  end
  if not hasLoop then lcm = 0 end
  if lastTick < 1 then lastTick = 1 end

  -- Drumless battle songs get a light OPLL rhythm track.
  local hasDrums = false
  for _, event in ipairs(events) do
    if event.track == 4 then hasDrums = true break end
  end
  local category = M.categoryFor(label)
  local battle = category == "battle"
  if battle and not hasDrums then
    local fromTick = hasLoop and maxStart or 0
    local toTick = hasLoop and (maxStart + lcm) or lastTick
    -- One speed-12 note of the default tempo is the 16th-note grid.
    local beat = 12 * math.max(1, tempo)
    local gate = math.max(1, math.floor(beat / 2))
    for tick = fromTick, toTick - 1, beat do
      local step = (tick - fromTick) / beat
      if step % 4 == 0 then
        events[#events + 1] = { tick = tick, gate = gate, track = 4,
          key = M.baseNote, sampleId = "kick", pan = 0, vel = 13, volume = 13 }
      end
      if step % 4 == 2 then
        events[#events + 1] = { tick = tick, gate = gate, track = 4,
          key = M.baseNote, sampleId = "snare", pan = 0, vel = 12, volume = 12 }
      end
      if step % 2 == 1 then
        events[#events + 1] = { tick = tick, gate = gate, track = 4,
          key = M.baseNote, sampleId = "hat", pan = 0, vel = 9, volume = 9 }
      end
    end
  end

  local placed = {}
  local loopStartTick = hasLoop and maxStart or 0
  local loopEndTick = hasLoop and (maxStart + lcm) or 0
  -- Rebuild per-channel placement using the collected event tracks.
  local trackLoop = {}
  for index, channel in ipairs(src.channels or {}) do
    local hw = channel.hw or 1
    trackLoop[hw] = trackLoop[hw] or {}
    trackLoop[hw].startTick = channels[index] and channels[index].startTick
    trackLoop[hw].endTick = channels[index] and channels[index].endTick
  end
  for _, event in ipairs(events) do
    local info = trackLoop[event.track] or {}
    local startTick, endTick = info.startTick, info.endTick
    local period = (startTick and endTick) and (endTick - startTick) or nil
    if not (hasLoop and startTick and period and period > 0) then
      placed[#placed + 1] = event
    else
      -- A channel's loop body starts at its own resolved loop start; the
      -- global loopStartTick is only the cross-channel PCM loop window.
      if event.tick < startTick then
        placed[#placed + 1] = event
      end
      if event.tick >= startTick then
        local localTick = (event.tick - startTick) % period
        local repetitions = math.max(1, math.floor(lcm / period + 0.5))
        for k = 0, repetitions - 1 do
          placed[#placed + 1] = {
            tick = startTick + localTick + period * k,
            gate = event.gate, track = event.track,
            key = event.key, sampleId = event.sampleId,
            pan = event.pan, vel = event.vel, volume = event.volume,
          }
        end
      end
    end
  end

  -- Velocity 0-15 -> PCM 1-127.
  local pcmEvents = {}
  for _, event in ipairs(placed) do
    local velocity = math.max(1, math.min(127,
      math.floor((event.vel or 12) / 15 * 127 + 0.5)))
    pcmEvents[#pcmEvents + 1] = {
      tick = event.tick, gate = math.max(1, event.gate or 1),
      track = event.track, sampleId = event.sampleId,
      key = event.key, pitch = M.baseNote,
      vel = velocity, volume = velocity,
      pan = math.floor(0x40 + (event.pan or 0) * 0x3F),
      source = "fm",
      attack = 0, decay = 0,
      sustain = 255,
      release = samples()[event.sampleId] and samples()[event.sampleId].loop
        and 200 or 230,
    }
  end
  table.sort(pcmEvents, function(a, b)
    if a.tick ~= b.tick then return a.tick < b.tick end
    return (a.track or 0) < (b.track or 0)
  end)

  local allSamples = samples()
  local usedSamples, used = {}, {}
  for _, event in ipairs(pcmEvents) do
    if not used[event.sampleId] then
      used[event.sampleId] = true
      usedSamples[event.sampleId] = allSamples[event.sampleId]
    end
  end
  local payload = {
    events = pcmEvents,
    samples = usedSamples,
    tempoTimeline = { { tick = 0, tempo = pcmTempo } },
    loopStartTick = loopStartTick,
    loopEndTick = loopEndTick,
    loopTick = loopEndTick,
  }
  local def = {
    tempo = tempo,
    channels = {
      { hw = 1, program = {
        { tempo = tempo },
        { notetype = { speed = 1, volume = 1 } },
        { rest = hasLoop and 8 or 16 },
      } },
    },
    waves = {},
  }
  if hasLoop then
    def.channels[1].program[#def.channels[1].program + 1] =
      { loop = { count = 0, to = 1 } }
  end
  return {
    def = def,
    extra = { fm = { pcm = payload, gain = 1, pan = 0, pcmOnly = true } },
    arrangement = arrangement,
    loopStartTick = loopStartTick,
    loopEndTick = loopEndTick,
  }
end

-- One canonical rendered bank shared by every cached FM song.  Cache files
-- store only the marker, not the sample bytes.
function M.bank()
  return samples()
end

function M.cachePayload(payload)
  local copy = {}
  for k, v in pairs(payload or {}) do copy[k] = v end
  copy.samples = nil
  copy.samplesBank = "fm"
  return copy
end

function M.cacheDefinition(def)
  local extra = type(def) == "table" and def.extra
  local fm = type(extra) == "table" and extra.fm
  local pcm = type(fm) == "table" and fm.pcm
  if type(pcm) ~= "table" or type(pcm.samples) ~= "table" then return def end
  local extraCopy = {}
  for k, v in pairs(extra) do extraCopy[k] = v end
  local fmCopy = {}
  for k, v in pairs(fm) do fmCopy[k] = v end
  fmCopy.pcm = M.cachePayload(pcm)
  extraCopy.fm = fmCopy
  local defCopy = {}
  for k, v in pairs(def) do defCopy[k] = v end
  defCopy.extra = extraCopy
  return defCopy
end

function M.hydratePayload(payload)
  if type(payload) == "table" and payload.samplesBank == "fm"
      and type(payload.samples) ~= "table" then
    payload.samples = samples()
  end
  return payload
end

return M
