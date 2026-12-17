-- User-editable canonical song hub model. Runtime owns persistence and playback.
local M = {}

M.userHubs = {}

M.SOURCES = {
  { key = "g1", label = "G1 RBY" },
  { key = "g2", label = "G2 GSC" },
  { key = "g3", label = "G3 FRLG/RSE" },
  { key = "g4", label = "G4 HGSS" },
  { key = "g4gb", label = "G4 HGSS (GB)" },
  { key = "n64", label = "N64 STADIUM" },
}

local function copy(value)
  if type(value) ~= "table" then return value end
  local out = {}
  for k, v in pairs(value) do out[k] = copy(v) end
  return out
end

local function hubKey(group, index)
  return group.key or group.gen1 or group.gen2 or group.gen3
    or ("custom:" .. tostring(index))
end

local function addPool(pool, source, id, name)
  if not id then return end
  local list = pool[source]
  for _, item in ipairs(list) do if item.id == id then return end end
  list[#list + 1] = { id = id, name = name or id }
end

function M.build(equivalents, g4, n64, g3ids, extras)
  local model = { hubs = {}, byKey = {}, pool = { g1 = {}, g2 = {}, g3 = {}, g4 = {}, g4gb = {}, n64 = {} } }
  for index, group in ipairs(equivalents or {}) do
    local key = hubKey(group, index)
    local hub = { key = key, name = group.name or key, bindings = {} }
    local fields = { g1 = "gen1", g2 = "gen2", g3 = "gen3" }
    for _, source in ipairs(M.SOURCES) do
      local id = group[fields[source.key] or source.key]
      if id then hub.bindings[source.key] = { id = id, name = id } end
      addPool(model.pool, source.key, id, id)
    end
    model.hubs[#model.hubs + 1] = hub
    model.byKey[key] = hub
  end
  for key, names in pairs((g4 and g4.BY_KEY) or {}) do
    for _, id in ipairs(names) do
      addPool(model.pool, "g4", id, id)
      addPool(model.pool, "g4gb", id, id)
    end
    local hub = model.byKey[key]
    if hub then
      local mixNames = (g4 and g4.namesFor and g4.namesFor(key, "pcm")) or names
      local gbNames = (g4 and g4.namesFor and g4.namesFor(key, "chip")) or names
      local mixId = mixNames[1] or names[1]
      local gbId = gbNames[1] or names[1]
      if mixId then hub.bindings.g4 = { id = mixId, name = mixId } end
      if gbId then hub.bindings.g4gb = { id = gbId, name = gbId } end
    end
  end
  for index = 0, ((n64 and n64.COUNT) or 0) - 1 do
    local id = string.format("SEQ_N64_%02d", index)
    addPool(model.pool, "n64", id, n64.NAMES[index] or id)
    for _, alias in ipairs((n64.ALIASES[index] or {})) do
      local hub = model.byKey[alias]
      if hub and not hub.bindings.n64 then hub.bindings.n64 = { id = id, name = n64.NAMES[index] or id } end
    end
  end
  for _, songs in pairs(g3ids or {}) do
    for id in pairs(songs) do addPool(model.pool, "g3", id, id) end
  end
  for source, ids in pairs(extras or {}) do
    for _, id in ipairs(ids) do addPool(model.pool, source, id, id) end
  end
  local hubNumber = 0
  for idx, name in pairs(M.userHubs) do
    hubNumber = math.max(hubNumber, tonumber(idx) or 0)
    local key = "custom:" .. tostring(idx)
    local hub = { key = key, name = name, bindings = {} }
    model.hubs[#model.hubs + 1] = hub
    model.byKey[key] = hub
  end
  for _, list in pairs(model.pool) do
    table.sort(list, function(a, b) return a.name < b.name end)
  end
  return model
end

function M.resolvePoolName(model, source, raw)
  for _, item in ipairs(((model and model.pool and model.pool[source]) or {})) do
    if item.id == raw then return item.name or raw end
  end
  return raw
end

function M.apply(model, overrides)
  for _, hub in ipairs(model.hubs) do hub.bindings = copy(hub.bindings) end
  for source, bindings in pairs(overrides or {}) do
    if model.pool[source] and type(bindings) == "table" then
      for raw, key in pairs(bindings) do
        for _, hub in ipairs(model.hubs) do
          if hub.bindings[source] and hub.bindings[source].id == raw then hub.bindings[source] = nil end
        end
        local hub = model.byKey[key]
        if hub then hub.bindings[source] = { id = raw, name = M.resolvePoolName(model, source, raw) } end
      end
    end
  end
  return model
end

function M.bind(model, hub, source, raw)
  if not (hub and source and raw) then return false end
  for _, other in ipairs(model.hubs) do
    if other.bindings[source] and other.bindings[source].id == raw then other.bindings[source] = nil end
  end
  hub.bindings[source] = { id = raw, name = M.resolvePoolName(model, source, raw) }
  return true
end

function M.clear(hub, source)
  if hub then hub.bindings[source] = nil end
end

function M.createHub(name)
  local highest = M.userHubs.highest or 0
  highest = highest + 1
  M.userHubs[tostring(highest)] = name or ("Custom Hub " .. highest)
  M.userHubs.highest = highest
  local key = "custom:" .. tostring(highest)
  local hub = { key = key, name = M.userHubs[tostring(highest)], bindings = {} }
  M.persistCustom()
  return hub
end
M.persistCustom = function() end

function M.save()
  return { userHubs = M.userHubs }
end

function M.load(value)
  if type(value) ~= "table" or type(value.userHubs) ~= "table" then return end
  M.userHubs = value.userHubs
  M.userHubs.highest = 0
  for idx, name in pairs(M.userHubs) do
    local n = tonumber(idx)
    if n and n > M.userHubs.highest then M.userHubs.highest = n end
    if type(name) ~= "string" then M.userHubs[tostring(n)] = "Custom Hub " .. tostring(n) end
  end
end

function M.friendly(name)
  if type(name) ~= "string" or name == "" then return name end
  if name:match("^[A-Z0-9_:%-]+$") then return name end
  local cleaned = name:gsub("^Music_", ""):gsub("^Music", "")
  local spaced = cleaned:gsub("([a-z0-9])([A-Z])", "%1 %2"):gsub("_", " "):gsub("%s+", " ")
  local words = {}
  for word in spaced:gmatch("%S+") do
    words[#words + 1] = word:sub(1, 1):upper() .. word:sub(2):lower()
  end
  local out = table.concat(words, " ")
  if out == "" then return name end
  return out
end

function M.coverage(hub)
  local out = {}
  if not (hub and hub.bindings) then return "" end
  for _, source in ipairs(M.SOURCES) do
    out[#out + 1] = hub.bindings[source.key] and source.key:upper() or "--"
  end
  return table.concat(out, " · ")
end

return M
