-- Minimal Gen3 (FRLG) modal list.  Gen3 has no game.stack, so mod.ui.push
-- (the Gen1/2 screen stack) cannot be used there; this rides the game3
-- stack instead.

local M = {}

local VISIBLE = 8
local VIEW_W, VIEW_H = 240, 160
local LAYER = "music_improvement_menu"

local function font()
  local ok, FrlgFont = pcall(require, "src.ui.game3.frlg_font")
  if ok and type(FrlgFont) == "table" and FrlgFont.draw then return FrlgFont end
  return nil
end

function M.openList(game, opts)
  local ok, Stack = pcall(require, "src.ui.game3.stack")
  if not ok or type(Stack) ~= "table" then return false end
  opts = opts or {}
  local menu = {
    isMenu = true,
    g1rMusicScreen = opts.screenKind,
    title = opts.title or "",
    items = opts.items or {},
    visible = opts.visible or VISIBLE,
    index = 1,
    scroll = 0,
    onChoose = opts.onChoose,
    onCancel = opts.onCancel,
    onCycle = opts.onCycle,
    onSelect = opts.onSelect,
    stayOpen = opts.stayOpen,
    hint = opts.hint,
  }
  local F = font()

  local function visibleRows()
    local base = menu.visible or VISIBLE
    if type(menu.previewStatus) == "string" and menu.previewStatus ~= "" then
      return math.min(base, 6)
    end
    return base
  end

  local function clamp()
    local n = #menu.items
    if n < 1 then menu.index, menu.scroll = 1, 0; return end
    if menu.index < 1 then menu.index = 1 end
    if menu.index > n then menu.index = n end
    if menu.index - 1 < menu.scroll then menu.scroll = menu.index - 1 end
    local visible = visibleRows()
    if menu.index > menu.scroll + visible then menu.scroll = menu.index - visible end
    menu.scroll = math.max(0, math.min(menu.scroll, math.max(0, n - visible)))
  end

  local function drawText(text, x, y, colors)
    text = tostring(text or "")
    if F then
      local ok = pcall(F.draw, text, x, y, { colors = colors or F.COLOR.WHITE })
      if ok then return end
    end
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.print(text, x, y)
  end

  local function textWidth(text)
    if F and F.measure then
      local ok, width = pcall(F.measure, text)
      if ok and tonumber(width) then return tonumber(width) end
    end
    return #tostring(text or "") * 6
  end

  function menu.draw()
    local G = love.graphics
    G.push("all")
    G.setColor(0, 0, 0, 0.85)
    G.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    drawText(menu.title, 8, 6)
    local rows = visibleRows()
    for row = 1, rows do
      local i = menu.scroll + row
      local item = menu.items[i]
      if not item then break end
      local selected = i == menu.index
      local colors = F and (selected and F.COLOR.RED or F.COLOR.WHITE) or nil
      local y = 22 + (row - 1) * 14
      local leftText = (selected and "> " or "  ") .. tostring(item.label or item)
      drawText(leftText, 8, y, colors)
      if item.right then
        local leftEnd = 8 + textWidth(leftText) + 8
        local maxRightW = math.max(40, (VIEW_W - 8) - math.max(76, leftEnd))
        local rightText = tostring(item.right)
        while #rightText > 4 and textWidth(rightText) > maxRightW do
          rightText = rightText:sub(1, math.max(1, #rightText - 4)) .. "..."
        end
        if textWidth(rightText) > maxRightW and #rightText > 4 then
          rightText = rightText:sub(1, #rightText - 1)
        end
        drawText(rightText, VIEW_W - 8 - textWidth(rightText), y, colors)
      end
    end
    local hintLines = nil
    if menu.hint then
      hintLines = type(menu.hint) == "table" and menu.hint or { menu.hint }
    end
    local pitch = F and F.linePitch and F.linePitch() or 12
    local glyphHeight = F and F.GLYPH_HEIGHT or 12
    local hintCount = hintLines and #hintLines or 0
    local hintY = VIEW_H - 4 - glyphHeight - math.max(0, hintCount - 1) * pitch
    if type(menu.previewStatus) == "string" and menu.previewStatus ~= "" then
      local statusY = hintY - pitch
      local status = tostring(menu.previewStatus)
      local maxW = VIEW_W - 16
      while #status > 4 and textWidth(status) > maxW do
        status = status:sub(1, math.max(1, #status - 4)) .. "..."
      end
      drawText(status, 8, statusY)
    end
    if hintLines then
      local y = hintY
      for _, line in ipairs(hintLines) do
        drawText(line, 8, y)
        y = y + pitch
      end
    end
    G.pop()
  end

  local function close(cancelled)
    Stack.pop(LAYER)
    if cancelled and menu.onCancel then pcall(menu.onCancel) end
  end

  function menu.handleInput(input)
    if not input then return end
    if input:wasPressed("up") then
      menu.index = menu.index - 1
      clamp()
    elseif input:wasPressed("down") then
      menu.index = menu.index + 1
      clamp()
    elseif input:wasPressed("left") or input:wasPressed("l")
        or input:wasPressed("right") or input:wasPressed("r") then
      local item = menu.items[menu.index]
      local dir = (input:wasPressed("left") or input:wasPressed("l")) and -1 or 1
      if item and menu.onCycle then pcall(menu.onCycle, item, dir) end
    elseif input:wasPressed("select") then
      local item = menu.items[menu.index]
      if item and menu.onSelect then pcall(menu.onSelect, item) end
    elseif input:wasPressed("a") then
      local item = menu.items[menu.index]
      if item then
        if not menu.stayOpen then close(false) end
        if menu.onChoose then pcall(menu.onChoose, item) end
      end
    elseif input:wasPressed("b") then
      close(true)
    end
  end

  clamp()
  Stack.push(LAYER, menu, { hideBelow = true, fullscreen = true })
  return menu
end

-- Non-interactive modal used while the startup cache is being generated.
-- Gen3 has no game.stack, so the normal MusicImprovementProgress screen
-- cannot be pushed; this rides the game3 stack instead.
function M.openProgress(game, textFn)
  local ok, Stack = pcall(require, "src.ui.game3.stack")
  if not ok or type(Stack) ~= "table" then return nil end
  local menu = {
    isMenu = true,
    g1rMusicScreen = "progress",
    title = "PREPARING MUSIC",
    progress = 0,
    total = 0,
  }
  function menu.draw()
    local G = love.graphics
    G.push("all")
    G.setColor(0, 0, 0, 0.9)
    G.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    G.setColor(1, 1, 1, 1)
    G.print(menu.title, 8, 8)
    local text = textFn and textFn(menu) or string.format("%d / %d",
      menu.progress or 0, menu.total or 0)
    G.print(tostring(text), 8, 24)
    G.pop()
  end
  function menu.handleInput() end
  Stack.push(LAYER, menu, { hideBelow = true, fullscreen = true })
  return menu
end

function M.close()
  local ok, Stack = pcall(require, "src.ui.game3.stack")
  if ok and type(Stack) == "table" and type(Stack.pop) == "function" then
    pcall(Stack.pop, LAYER)
  end
end

return M
