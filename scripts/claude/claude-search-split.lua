-- 앱 기본 Search에서 결과를 하이라이트한 채로
--   ⌘⏎ → 분할 보기, ⇧⏎ → 새 창
-- (⌥⏎는 앱이 Search 행의 작업 메뉴에 써서 쓰지 않음)
-- 결과를 못 찾거나 Search 밖이면 키를 앱에 그대로 넘긴다.
-- ⌃⌘9 → 진단: 포커스/선택 요소와 사이드바 매칭 결과를 콘솔에 출력 (클릭하지 않음)

local open = require("claude-open")
local attr = open.attr

local ROW_ID = "command-palette-item-" -- 결과 행의 DOM id: "command-palette-item-<세션 ID>"

-- 포커스가 들어 있는 Search 창(AXApplicationDialog). Search 밖이면 nil
local function searchDialog(ax)
  local p = attr(ax, "AXFocusedUIElement")
  for _ = 1, 12 do
    if not p then return nil end
    if attr(p, "AXSubrole") == "AXApplicationDialog" then return p end
    p = attr(p, "AXParent")
  end
end

-- Search에서 하이라이트된 결과 행(DOM id가 ROW_ID로 시작하고 AXSelected).
-- 포커스가 검색창(AXTextArea)에 있든 결과 행에 있든 같은 방법으로 찾는다. 못 찾으면 nil, 이유
local function selectedResult(ax)
  local dialog = searchDialog(ax)
  if not dialog then return nil, "포커스가 Search 안이 아님" end
  local found
  open.walk(dialog, function(el)
    local id = attr(el, "AXDOMIdentifier")
    if type(id) == "string" and id:sub(1, #ROW_ID) == ROW_ID then
      if attr(el, "AXSelected") == true then found = el return true end
      return "skip"
    end
  end, { maxNodes = 3000 })
  if found then return found end
  return nil, "하이라이트된 결과 행 없음"
end

-- Search는 안의 Close 버튼을 AX로 눌러 닫는다(실측 0.12초). Esc를 보내지 않으니 한글 조합 중이어도 안전하다:
-- 조합 중인 Esc는 Search를 닫지 않고 포커스된 분할의 세션을 중지시킨다(실제로 확인함).
-- Close 버튼이 없으면(앱이 바뀌면) → 키로 조합을 확정한 뒤 Esc를 한 번만 보낸다. → 와 Esc는 같은 키 입력 줄이라 순서가 지켜진다.
local function closeSearch(ax)
  local dialog = searchDialog(ax)
  if not dialog then return true end
  local close
  open.walk(dialog, function(el)
    if attr(el, "AXRole") == "AXButton" and open.labelOf(el) == "Close" then close = el return true end
  end, { maxDepth = 12, maxNodes = 500 })
  if close then
    close:performAction("AXPress")
  else
    if hs.keycodes.currentSourceID():find("inputmethod", 1, true) then hs.eventtap.keyStroke({}, "right", 0) end
    hs.eventtap.keyStroke({}, "escape", 0)
  end
  return open.waitFor(function() return not searchDialog(ax) end, 0.5)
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
