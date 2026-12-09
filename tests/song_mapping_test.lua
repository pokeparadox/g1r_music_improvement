-- Standalone: luajit tests/song_mapping_test.lua
package.path = "./?.lua;" .. package.path
local M = require("song_mapping")
local model = M.build({
  { gen1 = "Music_A", gen2 = "Music_B", gen3 = "MUS_C", name = "Hub" },
  { gen1 = "Music_D", name = "Other" },
}, { BY_KEY = { Music_A = { "SEQ_A" } } },
  { COUNT = 2, NAMES = { [0] = "Zero" }, ALIASES = { [0] = { "Music_A" } } },
  { firered = { MUS_C = 1, MUS_X = 2 } })
assert(model.byKey.Music_A.bindings.g1.id == "Music_A")
assert(model.byKey.Music_A.bindings.g4.id == "SEQ_A")
assert(model.byKey.Music_A.bindings.n64.id == "SEQ_N64_00")
M.bind(model, model.byKey.Music_D, "g1", "Music_A")
assert(not model.byKey.Music_A.bindings.g1)
assert(model.byKey.Music_D.bindings.g1.id == "Music_A")
M.clear(model.byKey.Music_D, "g1")
assert(not model.byKey.Music_D.bindings.g1)
local custom = M.createHub("Custom Test")
assert(type(custom.key) == "string" and custom.key:sub(1, 7) == "custom:")
M.load({ userHubs = { ["1"] = "Restored Hub" } })
assert(M.userHubs["1"] == "Restored Hub")
M.save()
print("song_mapping_test: ok")
