-- Bounded reader for Pokemon Stadium 1 (USA Rev 2) N64 audio.
-- Stadium 1 uses Nintendo's libnumus tracker engine over Yay0-compressed
-- archives, not Zelda/EAD AudioSeq.  No io/os: every byte comes from
-- imports:read.  Wave data follows each bank's compressed stream.

local M = {}

local IMPORT_ID = "n64_stadium1"
local CACHE_PATH = "stadium1_n64_index.lua"
local CACHE_VERSION = 1
local MAX_READ = 8 * 1024 * 1024
local MAX_ROM_SIZE = 64 * 1024 * 1024
local MAX_BLOB = 2 * 1024 * 1024
local BANK_PREFIX = "N64 PtrTablesV2"
local BANK_BASE = 10000
local MAX_EVENTS = 20000
local MAX_TICKS = 15360 * 60 * 10
-- event.rateHz is the sample rate; 32000 is musConfig.syn_output_rate.
local SAMPLE_RATE = 32000

local deps, byteOrder, parsed, attempted, currentStatus
local open
local sampleCache = {}

local function freshStatus()
  return {
    available = false, filename = nil, size = nil, fingerprint = nil,
    sequenceCount = nil, bankCount = nil, sampleBankCount = nil, error = nil,
  }
end

local function u8(blob, off)
  if type(blob) ~= "string" or off < 0 or off >= #blob then return nil end
  return blob:byte(off + 1)
end

local function u16(blob, off)
  local a, b = u8(blob, off), u8(blob, off + 1)
  if not a or not b then return nil end
  return a * 256 + b
end

local function u32(blob, off)
  local a, b = u16(blob, off), u16(blob, off + 2)
  if not a or not b then return nil end
  return a * 65536 + b
end

local function i16(blob, off)
  local v = u16(blob, off)
  if not v then return nil end
  return v >= 0x8000 and v - 0x10000 or v
end

local function i8(value)
  return value and value >= 0x80 and value - 256 or (value or 0)
end

local function normalize(raw)
  if type(raw) ~= "string" then return nil end
  if byteOrder == "le32" then
    local out = {}
    for i = 1, #raw - 3, 4 do
      out[#out + 1] = raw:sub(i + 3, i + 3) .. raw:sub(i + 2, i + 2)
        .. raw:sub(i + 1, i + 1) .. raw:sub(i, i)
    end
    return table.concat(out)
  elseif byteOrder == "swap16" then
    local out = {}
    for i = 1, #raw - 1, 2 do out[#out + 1] = raw:sub(i + 1, i + 1) .. raw:sub(i, i) end
    return table.concat(out)
  end
  return raw
end

local function readRange(off, length)
  if not deps or not deps.imports then return nil end
  off, length = math.floor(tonumber(off) or -1), math.floor(tonumber(length) or 0)
  if off < 0 or length < 0 then return nil end
  if length == 0 then return "" end
  local parts, got = {}, 0
  while got < length do
    local want = math.min(MAX_READ, length - got)
    local ok, chunk = pcall(function() return deps.imports:read(IMPORT_ID, off + got, want) end)
    if not ok or type(chunk) ~= "string" or #chunk ~= want then return nil end
    parts[#parts + 1] = normalize(chunk)
    got = got + want
  end
  return table.concat(parts)
end

local function importInfo()
  if not deps or not deps.imports then return nil end
  local ok, info = pcall(function() return deps.imports:info(IMPORT_ID) end)
  if not ok then return nil end
  if type(info) == "string" then info = { filename = info } end
  if type(info) ~= "table" then return nil end
  local filename = info.filename or info.name or info.path or info.file
  if type(filename) == "string" then filename = filename:match("([^/\\]+)$") or filename end
  local size = tonumber(info.size or info.length or info.bytes)
  if not size or size < 0x1000 or size > MAX_ROM_SIZE then return nil end
  return {
    filename = filename, size = math.floor(size),
    fingerprint = info.fingerprint or info.md5 or info.hash or info.sha1,
  }
end

local function detectOrder()
  local raw = readRange(0, 4)
  if not raw or #raw < 4 then return nil end
  local a, b, c, d = raw:byte(1, 4)
  if a == 0x80 and b == 0x37 and c == 0x12 and d == 0x40 then return "be" end
  if a == 0x37 and b == 0x80 and c == 0x40 and d == 0x12 then return "swap16" end
  if a == 0x40 and b == 0x12 and c == 0x37 and d == 0x80 then return "le32" end
  return nil
end

-- Yay0: magic at `start`, then uncompressed size, link-table offset and
-- chunk offset.  Mask words are MSB first; 1 = literal, 0 = back-reference.
-- Output is built as a byte array because back-references look backwards.
local function yay0Decompress(start, rom, limit)
  if rom:sub(start + 1, start + 4) ~= "Yay0" then return nil end
  local size, linkOff, chunkOff = u32(rom, start + 4), u32(rom, start + 8), u32(rom, start + 12)
  if not size or size < 1 or size > MAX_BLOB then return nil end
  if not linkOff or not chunkOff then return nil end
  local maskPos, linkPos, chunkPos = start + 16, start + linkOff, start + chunkOff
  if maskPos >= limit or linkPos > limit or chunkPos > limit then return nil end
  local out, outLen, mask, bits = {}, 0, 0, 0
  while outLen < size do
    if bits == 0 then
      mask = u32(rom, maskPos)
      if not mask then return nil end
      maskPos, bits = maskPos + 4, 32
    end
    if mask >= 0x80000000 then
      local b = rom:byte(chunkPos + 1)
      if not b or chunkPos >= limit then return nil end
      chunkPos = chunkPos + 1
      outLen = outLen + 1
      out[outLen] = b
    else
      local pair = u16(rom, linkPos)
      if not pair or linkPos + 2 > limit then return nil end
      linkPos = linkPos + 2
      local dist = pair % 0x1000 + 1
      local length = math.floor(pair / 0x1000)
      if length == 0 then
        local b = rom:byte(chunkPos + 1)
        if not b then return nil end
        chunkPos = chunkPos + 1
        length = b + 18
      else
        length = length + 2
      end
      if dist > outLen then return nil end
      for _ = 1, length do
        if outLen >= size then break end
        outLen = outLen + 1
        out[outLen] = out[outLen - dist]
      end
    end
    mask = (mask * 2) % 0x100000000
    bits = bits - 1
  end
  local parts = {}
  for i = 1, outLen, 4096 do
    parts[#parts + 1] = string.char(unpack(out, i, math.min(i + 4095, outLen)))
  end
  return table.concat(parts), math.max(maskPos, linkPos, chunkPos) - start
end

-- Read one Yay0 blob starting at a ROM offset.
local function readBlob(offset)
  local data = open()
  if not data then return nil end
  local length = math.min(MAX_BLOB, data.info.size - offset)
  local raw = readRange(offset, length)
  if not raw then return nil end
  -- Yay0 magic sits 16 bytes into the wrapper, so shift the slice to magic 0.
  return yay0Decompress(16, raw, #raw)
end

local function bankHeader(blob)
  if type(blob) ~= "string" or #blob < 0x30 then return nil end
  if blob:sub(1, #BANK_PREFIX) ~= BANK_PREFIX then return nil end
  local count = u32(blob, 32)
  local baseNotes, detunes, waves = u32(blob, 36), u32(blob, 40), u32(blob, 44)
  if not count or count < 1 or count > 256 then return nil end
  if not baseNotes or baseNotes >= #blob or not detunes or detunes >= #blob then return nil end
  if not waves or waves >= #blob then return nil end
  return {
    name = (blob:sub(21, 32):gsub("%z", "")), count = count,
    baseNotes = baseNotes, detunes = detunes, waves = waves,
  }
end

local function waveEntry(blob, header, index)
  local rel = u32(blob, header.waves + index * 4)
  local dbg = (index == 0)
  if dbg then
    print(string.format("waveEntry i=%s blob=%s len=%s waves=%s rel=%s base=%s len2=%s kind=%s order=%s npred=%s #blob=%s",
      tostring(index), tostring(#blob), tostring(#blob), tostring(header.waves), tostring(rel),
      tostring(rel and u32(blob, rel)), tostring(rel and u32(blob, rel + 4)),
      tostring(rel and u32(blob, rel + 8)), tostring(rel and u32(blob, rel + 0x1C)),
      tostring(rel and u32(blob, rel + 0x20)), tostring(#blob)))
  end
  if not rel or rel + 0x30 > #blob then return nil end
  local base, length, kind = u32(blob, rel), u32(blob, rel + 4), u32(blob, rel + 8)
  local order, npred = u32(blob, rel + 0x1C), u32(blob, rel + 0x20)
  if not base or not length or length < 2 or length > MAX_BLOB then return nil end
  if not kind or kind ~= 0 then return nil end
  if not order or order < 1 or order > 8 then return nil end
  if not npred or npred < 1 or npred > 8 then return nil end
  if rel + 0x24 + order * npred * 16 > #blob then return nil end
  local book = {}
  for i = 0, order * npred * 8 - 1 do book[i + 1] = i16(blob, rel + 0x24 + i * 2) end
  -- Loop fields could not be proven from the ROM; play the whole sample.
  return {
    type = "vadpcm", base = base, length = length,
    sourceSize = math.floor(length / 9) * 9, sampleRate = SAMPLE_RATE,
    order = order, npred = npred, book = book,
    loopStart = 0, loopEnd = math.floor(length / 9) * 16,
  }
end

local function songHeader(blob)
  if type(blob) ~= "string" or #blob < 0x40 then return nil end
  for _, base in ipairs({ 0, 8 }) do
    local count = u32(blob, base)
    if count and count >= 1 and count <= 0x20 then
      local pointers = {}
      local ok = true
      for i = 0, 4 do
        local rel = u32(blob, base + 4 + i * 4)
        if not rel or rel >= #blob then ok = false break end
        pointers[i + 1] = rel
      end
      if ok then
        local channelOff = pointers[1]
        if channelOff + count * 4 <= #blob then
          local streams, playable = {}, 0
          local valid = true
          for i = 0, count - 1 do
            local rel = u32(blob, channelOff + i * 4)
            if rel and rel > 0 and rel < #blob and blob:byte(rel + 1) >= 0x80 then
              streams[#streams + 1] = rel
              playable = playable + 1
            else
              valid = false
            end
          end
          if #streams >= 2 and playable * 2 >= #streams then
            return { count = count, pointers = pointers, streams = streams }
          end
        end
      end
    end
  end
  return nil
end

local function pack16(v)
  local n = math.floor(v or 0) % 65536
  return string.char(n % 256, math.floor(n / 256) % 256)
end

local function expandBook(book, order, npred)
  local pages = {}
  local index = 1
  for _ = 1, npred do
    local rows = {}
    for k = 1, 8 do
      rows[k] = {}
      for i = 1, order do
        rows[k][i] = book[index] or 0
        index = index + 1
      end
    end
    for k = 1, 7 do rows[k][order + 1] = rows[k + 1][order] end
    rows[1][order + 1] = 2048
    for j = 1, 7 do
      for k = j, 7 do rows[j + 1][k + order + 1] = rows[k - j + 1][order + 1] end
    end
    pages[#pages + 1] = rows
  end
  return pages
end

local function innerProduct(row, input, length)
  local sum = 0
  for i = 1, length do sum = sum + (row[i] or 0) * input[i] end
  return math.floor(sum / 2048)
end

local function decodeVadpcm(blob, book, order, npred, outCount)
  if type(blob) ~= "string" or #blob < 9 then return nil end
  local pages = expandBook(book, order, npred)
  local frames = math.min(math.floor(#blob / 9), math.ceil((outCount or 0) / 16))
  if frames < 1 then return nil end
  local state = {}
  local out = {}
  for frame = 1, frames do
    local h = blob:byte((frame - 1) * 9 + 1)
    if not h then break end
    local scale = 2 ^ (math.floor(h / 16) % 16)
    local predictor = h % 16 + 1
    if predictor > npred then predictor = 1 end
    local page = pages[predictor] or pages[1]
    local nibbles = {}
    for i = 1, 8 do
      local b = blob:byte((_ - 1) * 9 + 1 + i)
      if not b then return nil end
      local hi, lo = math.floor(b / 16), b % 16
      if hi >= 8 then hi = hi - 16 end
      if lo >= 8 then lo = lo - 16 end
      nibbles[i * 2 - 1], nibbles[i * 2] = hi * scale, lo * scale
    end
    for half = 0, 1 do
      local input = {}
      for i = 1, order do
        input[i] = state[(2 - half) * 8 - order + i] or 0
      end
      for i = 1, 8 do
        local ix = nibbles[half * 8 + i]
        input[order + i] = ix
        local v = innerProduct(page[i], input, order + i) + ix
        state[half * 8 + i] = v
        if v > 32767 then v = 32767 elseif v < -32768 then v = -32768 end
        out[#out + 1] = pack16(v)
        if outCount and #out >= outCount then break end
      end
      if outCount and #out >= outCount then break end
    end
    if outCount and #out >= outCount then break end
  end
  return table.concat(out)
end

local function scanRom(rom, info)
  local banks, songs = {}, {}
  local pos = 1
  while true do
    local found = rom:find("Yay0", pos, true)
    if not found then break end
    pos = found + 4
    local start = found - 1
    if start % 4 == 0 then
      local ok, blob = pcall(yay0Decompress, start, rom, #rom)
      if ok and blob then
        local header = bankHeader(blob)
        if header then
          banks[#banks + 1] = { offset = start, size = #blob, header = header }
        else
          local song = songHeader(blob)
          if song then songs[#songs + 1] = { offset = start, size = #blob, header = song } end
        end
      end
    end
  end
  table.sort(banks, function(a, b) return a.offset < b.offset end)
  table.sort(songs, function(a, b) return a.offset < b.offset end)
  -- Main music bank is BGM.WBK; it owns every song used by this mod.
  local musicBank
  for _, bank in ipairs(banks) do
    if bank.header.name:find("BGM", 1, true) then musicBank = bank break end
  end
  musicBank = musicBank or banks[1]
  if musicBank then
    -- Wave samples start right after the bank's Yay0 stream.
    local ok, _, consumed = pcall(yay0Decompress, musicBank.offset, rom, #rom)
    if ok and consumed then
      local base = musicBank.offset + consumed
      -- Align to 4 and keep inside the ROM.
      base = base + (4 - base % 4) % 4
      if base < #rom then musicBank.waveBase = base end
    end
  end
  return banks, songs, musicBank, info
end

local function writeCache(info, data)
  if not deps or not deps.cache then return end
  local parts = {
    "return { version=", CACHE_VERSION, ", filename=", string.format("%q", info.filename or ""),
    ", size=", info.size, ", fingerprint=", string.format("%q", tostring(info.fingerprint or "")),
    ", songs=", #data.songs, ", banks=", #data.banks, "}\n",
  }
  pcall(function() deps.cache:write(CACHE_PATH, table.concat(parts)) end)
end

local function buildOpen()
  local info = importInfo()
  if not info then return nil, "Stadium 1 ROM import not available" end
  byteOrder = detectOrder()
  if not byteOrder then return nil, "Stadium 1 ROM is not a supported N64 image" end
  local rom = readRange(0, info.size)
  if not rom then return nil, "Stadium 1 ROM read failed" end
  local banks, songs, musicBank = scanRom(rom, info)
  if not musicBank then return nil, "Stadium 1 audio bank not found" end
  if #songs == 0 then return nil, "Stadium 1 songs not found" end
  local out = {
    info = info, banks = banks, songs = songs, musicBank = musicBank,
  }
  writeCache(info, out)
  currentStatus = {
    available = true, filename = info.filename, size = info.size,
    fingerprint = info.fingerprint, sequenceCount = #songs,
    bankCount = #banks, sampleBankCount = 1, error = nil,
  }
  return out
end

function M.install(ctx)
  deps = ctx or {}
  parsed, attempted, currentStatus, byteOrder = nil, false, nil, nil
  sampleCache = {}
end

open = function()
  if parsed then return parsed end
  if attempted then return nil, currentStatus and currentStatus.error or "unavailable" end
  attempted = true
  local ok, result, err = pcall(buildOpen)
  if ok and result then parsed = result else
    currentStatus = freshStatus()
    currentStatus.error = tostring(err or result or "unavailable")
  end
  return parsed, currentStatus and currentStatus.error
end

function M.status()
  open()
  local st = currentStatus or freshStatus()
  if parsed then
    st.available = true
    st.songCount = st.sequenceCount
  end
  return st
end

function M.available()
  return open() ~= nil
end

function M.listSongs()
  local data = open()
  if not data then return {} end
  local out = {}
  for i, song in ipairs(data.songs) do
    out[i] = {
      index = BANK_BASE + i - 1, name = string.format("SEQ_S1_%02d", i - 1),
      game = "s1", source = "s1", bank = BANK_BASE,
    }
  end
  return out
end

function M.bankForSequence(index)
  index = tonumber(index)
  if not index or index < BANK_BASE then return nil end
  return BANK_BASE
end

function M.readSequence(index)
  local data = open()
  index = tonumber(index)
  if not data or not index then return nil end
  local song = data.songs[index - BANK_BASE + 1]
  if not song then return nil end
  local blob = readBlob(song.offset)
  if not blob then return nil end
  return { kind = "s1", data = blob, base = 0, start = 0, size = #blob,
    index = index, bank = BANK_BASE }
end

local bankBlobCache

local function musicBankBlob()
  local data = open()
  if not data then return nil end
  if not bankBlobCache then bankBlobCache = readBlob(data.musicBank.offset) end
  return bankBlobCache
end

function M.readBank(index)
  local data = open()
  local blob = data and musicBankBlob()
  if not blob then return {} end
  local header = data.musicBank.header
  local defs = {}
  for i = 0, header.count - 1 do
    local wave = waveEntry(blob, header, i)
    if wave then
      local baseNote = i8(blob:byte(header.baseNotes + i + 1))
      local detune = i8(blob:byte(header.detunes + i + 1))
      local semitones = (baseNote - 0x30) + detune / 100
      defs[i + 1] = {
        type = "vadpcm", bank = math.max(1, (tonumber(index) or BANK_BASE) - BANK_BASE + 1),
        waveID = i, waveArchiveID = 1, keyBase = 2 ^ (semitones / 12),
        pitch = 60 - semitones, pan = 0x40, gain = 0x7F, wave = wave,
        adsr = { 0, 65535, 65535, 65535, 65535, 65535, 65535, 65535 },
      }
    end
  end
  defs.drums = defs
  return defs
end

function M.readSample(index, def)
  local data = open()
  if not data or type(def) ~= "table" or not def.wave then return nil end
  local wave = def.wave
  local bank = data.musicBank
  if not bank.waveBase then return nil end
  local key = table.concat({ "s1", tostring(wave.base), tostring(wave.length) }, ":")
  local cached = sampleCache[key]
  if cached then return cached end
  local blob = readRange(bank.waveBase + wave.base, wave.sourceSize)
  if not blob or #blob < 9 then return nil end
  local pcm = decodeVadpcm(blob, wave.book, wave.order, wave.npred, wave.loopEnd)
  if not pcm then return nil end
  local sample = {
    data = pcm, sampleRate = wave.sampleRate or SAMPLE_RATE,
    loop = wave.loopStart < wave.loopEnd, loopStart = wave.loopStart,
    loopEnd = wave.loopEnd, bank = def.bank, archiveID = def.waveArchiveID,
    waveID = def.waveID, format = "vadpcm", sourceSize = #blob,
  }
  sampleCache[key] = sample
  return sample
end

-- libnumus channel bytecode.  Notes are 0x00..0x7F (0x60 = rest), then an
-- optional velocity byte (Fvelon), then a duration.  Commands are 0x80..0xAF.
-- Each channel keeps its own clock; ticks are fixed 15360/s.
local SKIP = {
  [0x83] = 0, [0x86] = 2, [0x87] = 1, [0x88] = 3, [0x89] = 3, [0x8A] = 0,
  [0x8C] = 0, [0x8D] = 1, [0x8E] = 0, [0x8F] = 1, [0x90] = 1, [0x91] = 0,
  [0x92] = 0, [0x93] = 0, [0x94] = 0, [0x97] = 3, [0x98] = 0, [0x99] = 0,
  [0x9A] = 0, [0x9B] = 1, [0x9C] = 1, [0x9D] = 2, [0x9E] = 1, [0x9F] = 0,
  [0xA0] = 1, [0xA2] = 1, [0xA3] = 2, [0xA4] = 2, [0xA5] = 2, [0xA6] = 1,
  [0xA7] = 1, [0xA8] = 1, [0xA9] = 2,
}

local function channelTempo(value)
  return math.max(1, math.floor((value or 120) * 0x6000 / (120 * 60)))
end

local function readDuration(data, pos)
  local d = data:byte(pos)
  if not d then return nil, pos end
  if d >= 0x80 then
    local lo = data:byte(pos + 1)
    if not lo then return nil, pos end
    return (d - 0x80) * 256 + lo, pos + 2
  end
  return d, pos + 1
end

local function runChannel(ctx, data, startRel)
  local pos, limit = startRel + 1, #data + 1
  local tick = 0
  local tempo, wave, drum = 120, 0, false
  local volume, pan, transpose, velocity = 100, 64, 0, 100
  local velOn, fixed, stack = false, 0, {}
  while pos < limit do
    if ctx.stopped or #ctx.events >= MAX_EVENTS or tick > MAX_TICKS then return end
    local b = data:byte(pos)
    if b == 0x60 then
      pos = pos + 1
      if velOn then pos = pos + 1 end
      local duration
      if fixed > 0 then duration = fixed else duration, pos = readDuration(data, pos) end
      if not duration then return end
      tick = tick + math.max(1, math.floor(duration * 65536 / channelTempo(tempo) + 0.5))
    elseif b <= 0x7F then
      pos = pos + 1
      local vel = velocity
      if velOn then
        vel = data:byte(pos)
        pos = pos + 1
        if not vel then return end
      end
      local duration
      if fixed > 0 then duration = fixed else duration, pos = readDuration(data, pos) end
      if not duration then return end
      local gate = math.max(1, math.floor(duration * 65536 / channelTempo(tempo) + 0.5))
      local note = b + transpose
      ctx.events[#ctx.events + 1] = {
        tick = tick, gate = gate, channel = ctx.track,
        note = math.max(0, math.min(127, b + transpose)),
        vel = vel or velocity, volume = volume, pan = pan,
        instrument = drum and 0x7F or wave, drum = wave,
      }
      tick = tick + gate
    else
      if b == 0x81 then
        local high = data:byte(pos)
        if not high then return end
        if high >= 0x80 then
          wave = (high - 0x80) * 256 + (data:byte(pos + 1) or 0)
          pos = pos + 3
        else
          wave = high
          pos = pos + 2
        end
      elseif b == 0x82 or b == 0x85 then
        if b == 0x85 then tempo = data:byte(pos) or tempo end
        pos = pos + 2
      elseif b == 0x84 then
        pos = pos + 8
      elseif b == 0x8B then
        local d = data:byte(pos)
        if not d then return end
        if d >= 0x80 then
          fixed = (d - 0x80) * 256 + (data:byte(pos + 1) or 0)
          pos = pos + 3
        else
          fixed = d
          pos = pos + 2
        end
      elseif b == 0x95 then
        local count = data:byte(pos) or 1
        stack[#stack + 1] = { pos = pos + 2, count = count }
        if count == 0xFF and not ctx.loopStart then ctx.loopStart = tick end
        pos = pos + 2
      elseif b == 0x96 then
        local frame = stack[#stack]
        if not frame then return end
        if frame.count == 0xFF then
          if not ctx.loopEnd or tick > ctx.loopEnd then ctx.loopEnd = tick end
          return
        end
        frame.count = frame.count - 1
        if frame.count > 0 then pos = frame.pos else stack[#stack] = nil end
      elseif b == 0xA1 then
        local target = u16(data, pos - 1)
        if not target then return end
        pos = target + 1
      else
        if b >= 0xAA then return end
        pos = pos + 1 + (SKIP[b] or 0)
      end
    end
  end
end

function M.decode(sequence)  local data = sequence and sequence.data
  local header = data and songHeader(data)
  if not header then return nil end
  local ctx = { events = {}, track = 0 }
  for _, rel in ipairs(header.streams) do
    ctx.track = ctx.track + 1
    runChannel(ctx, data, rel)
  end
  if #ctx.events == 0 then return nil end
  table.sort(ctx.events, function(a, b)
    if a.tick == b.tick then return a.channel < b.channel end
    return a.tick < b.tick
  end)
  local ticks = 0
  for _, note in ipairs(ctx.events) do
    if note.tick + note.gate > ticks then ticks = note.tick + note.gate end
  end
  local loopStart = ctx.loopStart or 0
  local loopEnd = ctx.loopEnd
  if not loopEnd or loopEnd <= loopStart then
    loopStart, loopEnd = 0, ticks + 1
  end
  return {
    events = ctx.events, ticks = ticks, tempo = 19200,
    loopStart = loopStart, loopEnd = loopEnd,
  }
end

function M._yay0(offset, length)
  local raw = readRange(offset, length)
  if not raw then return nil, "read" end
  return yay0Decompress(0, raw, #raw)
end

return M
