-- 앱 기본 Search에서 결과를 하이라이트한 채로
--   ⌘⏎ → 분할 보기, ⇧⏎ → 새 창
-- (⌥⏎는 앱이 Search 행의 작업 메뉴에 써서 쓰지 않음)
-- 결과를 못 찾으면 키를 앱에 그대로 넘긴다.
-- ⌃⌘9 → 진단: 포커스/선택 요소와 사이드바 매칭 결과를 콘솔에 출력 (클릭하지 않음)

local open = require("claude-open")
local attr = open.attr

local SINGLE_LINE = { AXTextField = true, AXComboBox = true, AXSearchField = true }

-- Search 입력창 근처에서 AXSelected인 결과를 찾는다. 못 찾으면 nil, 이유
local function selectedResult(ax)
  local focused = attr(ax, "AXFocusedUIElement")
  if not focused then return nil, "포커스된 요소 없음" end
  local role = attr(focused, "AXRole")
  if not SINGLE_LINE[role] then
    -- Chromium은 aria-activedescendant 항목을 포커스로 보고하기도 한다
    if role ~= "AXTextArea" and attr(focused, "AXSelected") == true then return focused end
    -- 대화 입력창(AXTextArea) 등에서는 손대지 않음: Esc가 실행 중인 작업을 멈출 수 있다
    return nil, "포커스가 한 줄 입력창이 아님: " .. tostring(role)
  end
  local inF = open.frame(focused)
  if not inF then return nil, "입력창 위치를 모름" end
  local node, found = focused, nil
  for _ = 1, 6 do
    node = attr(node, "AXParent")
    if not node or attr(node, "AXRole") == "AXWindow" then break end
    open.walk(node, function(el)
      if el == focused then return "skip" end
      if attr(el, "AXSelected") ~= true then return end
      local f = open.frame(el)
      -- 입력창 아래에 있고 가로로 겹치는 것만: 사이드바의 현재 세션(역시 selected)을 거른다
      if f and f.y >= inF.y and f.x < inF.x + inF.w and f.x + f.w > inF.x then
        found = el
        return true
      end
    end, { maxDepth = 12, maxNodes = 1500 })
    if found then return found end
  end
  return nil, "입력창 근처에 AXSelected 결과 없음"
end

local function inSearch(ax)
  local p = attr(ax, "AXFocusedUIElement")
  for _ = 1, 12 do
    if not p then return false end
    if attr(p, "AXSubrole") == "AXApplicationDialog" then return true end
    p = attr(p, "AXParent")
  end
  return false
end

-- 한글 조합 중에 Esc를 보내면 Search는 닫히지 않고 포커스된 분할의 세션이 중지된다(실제로 확인함).
-- 입력 소스를 잠깐 영문 자판으로 바꿨다 되돌리면 조합 중인 글자가 확정된다.
local function commitComposition()
  local src = hs.keycodes.currentSourceID()
  local layout = hs.keycodes.layouts(true)[1]
  if not src:find("inputmethod", 1, true) or not layout then return end
  hs.keycodes.currentSourceID(layout)
  hs.timer.usleep(50000)
  hs.keycodes.currentSourceID(src)
  hs.timer.usleep(50000)
end

-- Esc는 한 번만 보낸다. 포커스가 Search 밖이면 보내지 않는다: 대화 입력창의 Esc도 실행 중인 작업을 멈춘다.
local function closeSearch(ax)
  if not inSearch(ax) then return true end
  commitComposition()
  hs.eventtap.keyStroke({}, "escape", 0)
  return open.waitFor(function() return not inSearch(ax) end, 0.5)
end

local function openSelected(mode, pass)
  local _, ax = open.app()
  local result = ax and selectedResult(ax)
  local name = result and open.labelOf(result, true)
  if not name then return pass() end
  local texts = open.texts(result)
  if not closeSearch(ax) then
    hs.alert.show("Claude: Search가 닫히지 않아 중단")
    return
  end
  open.byName(name, mode, texts)
end

local function diagnose()
  local _, ax = open.app()
  if not ax then return print("[claude] 앱이 실행 중이 아님") end
  local focused = attr(ax, "AXFocusedUIElement")
  print("[claude] focused: " .. open.describe(focused))
  local p = focused and attr(focused, "AXParent")
  for i = 1, 10 do
    if not p then break end
    print(string.format("[claude]   parent %d: %s", i, open.describe(p)))
    p = attr(p, "AXParent")
  end
  local result, why = selectedResult(ax)
  print("[claude] result: " .. (result and open.describe(result) or ("없음 - " .. why)))
  if result then
    local name = open.labelOf(result, true)
    print("[claude]   texts: " .. table.concat(open.texts(result), " | "))
    local match = open.findInSidebar(ax, name, open.texts(result))
    print("[claude]   sidebar match (Search가 열려 있으면 사이드바가 AX에서 숨을 수 있음): " .. open.describe(match))
  end
  print("[claude] 창 안의 AXSelected 요소:")
  open.walk(open.window(ax) or ax, function(el)
    if attr(el, "AXSelected") == true then print("[claude]   " .. open.describe(el)) end
  end, { maxNodes = 8000 })
  hs.alert.show("Claude 진단: Hammerspoon 콘솔 확인")
end

open.bindWhenFront({ "cmd" }, "return", function(pass) openSelected("split", pass) end)
open.bindWhenFront({ "shift" }, "return", function(pass) openSelected("window", pass) end)
open.bindWhenFront({ "ctrl", "cmd" }, "9", diagnose)
