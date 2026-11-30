local _, FMB = ...;

local gmatch = _G.gmatch;
local rawget = _G.rawget;
local sort = _G.sort;
local strfind = _G.strfind;
local strlower = _G.strlower;
local strmatch = _G.strmatch;
local tinsert = _G.tinsert;
local tremove = _G.tremove;
local hooksecurefunc = _G.hooksecurefunc;
local issecurevariable = _G.issecurevariable;
local executeAfter = _G.C_Timer.After;
local Minimap = _G.Minimap;

local ClearAllPoints = _G.UIParent.ClearAllPoints;
local SetPoint = _G.UIParent.SetPoint;
local SetScale = _G.UIParent.SetScale;

local Collector = {};
FMB.Collector = Collector;

local collectedMap = {}; -- [button] = entry
local collectedList = {}; -- array of entry tables
local hookedButtons = {}; -- [button] = true so hooks are never duplicated across release/re-collect cycles

local function doNothing () end

local function getDrawer ()
  return FMB.MainButton and FMB.MainButton.drawer;
end

local function isValidFrame (frame)
  if (type(frame) ~= "table") then
    return false;
  end

  return (type(frame.IsObjectType) == "function" and frame:IsObjectType("Frame"));
end

function Collector:IsValidFrame (frame)
  return isValidFrame(frame);
end

function Collector:IsButtonCollected (button)
  return (collectedMap[button] ~= nil);
end

function Collector:IsBlacklisted (button, id)
  if (not FMB.db or type(FMB.db.blacklist) ~= "table") then
    return false;
  end

  local frameName = FMB:GetFrameName(button);
  if (frameName and FMB.db.blacklist[frameName] == true) then
    return true;
  end

  if (id and FMB.db.blacklist[id] == true) then
    return true;
  end

  return false;
end

local function onButtonVisibilityChanged (button)
  local entry = collectedMap[button];
  if (not entry) then
    return;
  end

  local shown = button:IsShown();
  if (entry.shown ~= shown) then
    entry.shown = shown;
    if (FMB.Layout and FMB.Layout.Update) then
      FMB.Layout:Update();
    end
    if (FMB.SortManager and FMB.SortManager.Refresh) then
      FMB.SortManager:Refresh();
    end
  end
end

local function onButtonLeave (self)
  if (not self or collectedMap[self] == nil) then
    return;
  end

  if (FMB.MainButton and FMB.MainButton.CheckAutoClose) then
    FMB.MainButton:CheckAutoClose();
  end
end

local function snapshotButtonState (button)
  local points = {};
  local numPoints = (type(button.GetNumPoints) == "function") and button:GetNumPoints() or 0;
  for i = 1, numPoints do
    local point, relativeTo, relativePoint, x, y = button:GetPoint(i);
    if (point) then
      tinsert(points, { point, relativeTo, relativePoint, x, y });
    end
  end

  local onDragStart = nil;
  local onDragStop = nil;
  if (type(button.HasScript) == "function") then
    if (button:HasScript("OnDragStart") and type(button.GetScript) == "function") then
      onDragStart = button:GetScript("OnDragStart");
    end
    if (button:HasScript("OnDragStop") and type(button.GetScript) == "function") then
      onDragStop = button:GetScript("OnDragStop");
    end
  elseif (type(button.GetScript) == "function") then
    onDragStart = button:GetScript("OnDragStart");
    onDragStop = button:GetScript("OnDragStop");
  end

  return {
    parent = (type(button.GetParent) == "function") and button:GetParent() or Minimap,
    strata = (type(button.GetFrameStrata) == "function") and button:GetFrameStrata() or nil,
    frameLevel = (type(button.GetFrameLevel) == "function") and button:GetFrameLevel() or nil,
    scale = (type(button.GetScale) == "function") and button:GetScale() or 1,
    ignoreParentScale = (type(button.IsIgnoringParentScale) == "function") and button:IsIgnoringParentScale() or false,
    onDragStart = onDragStart,
    onDragStop = onDragStop,
    points = points,
    origClearAllPoints = rawget(button, "ClearAllPoints"),
    origSetPoint = rawget(button, "SetPoint"),
    origSetParent = rawget(button, "SetParent"),
    origSetScale = rawget(button, "SetScale"),
  };
end

local function captureButton (button, id, libDBIconName)
  local drawer = getDrawer();
  if (not drawer or collectedMap[button] ~= nil) then
    return false;
  end

  local original = snapshotButtonState(button);
  local scale = (FMB.db and FMB.db.buttonScale) or 1.0;

  button:SetParent(drawer);
  button:SetFrameStrata(FMB.FRAME_STRATA);
  if (type(button.HasScript) == "function") then
    if (button:HasScript("OnDragStart")) then
      button:SetScript("OnDragStart", nil);
    end
    if (button:HasScript("OnDragStop")) then
      button:SetScript("OnDragStop", nil);
    end
  elseif (type(button.SetScript) == "function") then
    button:SetScript("OnDragStart", nil);
    button:SetScript("OnDragStop", nil);
  end
  button:SetIgnoreParentScale(false);
  SetScale(button, scale);

  if (not hookedButtons[button]) then
    hookedButtons[button] = true;
    if (type(button.Show) == "function") then
      hooksecurefunc(button, "Show", onButtonVisibilityChanged);
    end
    if (type(button.Hide) == "function") then
      hooksecurefunc(button, "Hide", onButtonVisibilityChanged);
    end
    if (type(button.SetShown) == "function") then
      hooksecurefunc(button, "SetShown", onButtonVisibilityChanged);
    end
    if (type(button.HookScript) == "function") then
      button:HookScript("OnLeave", onButtonLeave);
    end
  end

  -- Prevent addons from moving or reparenting their minimap buttons on OnUpdate
  button.ClearAllPoints = doNothing;
  button.SetPoint = doNothing;
  button.SetParent = doNothing;
  button.SetScale = doNothing;

  local texture, texCoords = FMB:GetButtonTexture(button);
  local entry = {
    id = id,
    button = button,
    name = FMB:GetFriendlyName(button, id),
    shown = button:IsShown(),
    texture = texture,
    texCoords = texCoords,
    original = original,
    libDBIconName = libDBIconName,
  };

  collectedMap[button] = entry;
  tinsert(collectedList, entry);

  if (FMB.Sorter and FMB.Sorter.EnsureInCustomOrder) then
    FMB.Sorter:EnsureInCustomOrder(id);
  end

  return true;
end

local function getLibDBIcon ()
  return _G.LibStub and _G.LibStub:GetLibrary("LibDBIcon-1.0", true);
end

local function collectLibButton (button, fallbackId, libDBIconName)
  if (not isValidFrame(button) or collectedMap[button] ~= nil) then
    return false;
  end

  local id = FMB:GetFrameName(button) or fallbackId;
  if (not id or Collector:IsBlacklisted(button, id)) then
    return false;
  end

  return captureButton(button, id, libDBIconName);
end

local function collectLibDBIconButtons ()
  local LibDBIcon = getLibDBIcon();
  if (not LibDBIcon or type(LibDBIcon.GetButtonList) ~= "function") then
    return 0;
  end

  local added = 0;
  for _, buttonName in ipairs(LibDBIcon:GetButtonList()) do
    local button = LibDBIcon:GetMinimapButton(buttonName);
    if (collectLibButton(button, "LDBI:" .. tostring(buttonName), buttonName)) then
      added = added + 1;
    end
  end

  return added;
end

local function collectLibMapButtonButtons ()
  local LibMapButton = _G.LibStub and _G.LibStub:GetLibrary("LibMapButton-1.1", true);
  if (not LibMapButton or type(LibMapButton.buttons) ~= "table") then
    return 0;
  end

  local added = 0;
  for key, button in pairs(LibMapButton.buttons) do
    if (collectLibButton(button, "LMB:" .. tostring(key))) then
      added = added + 1;
    end
  end

  return added;
end

local function getButtonByPath (buttonPath)
  local parent = _G;

  for segment in gmatch(buttonPath, "[^.]+") do
    parent = parent[segment];
    if (type(parent) ~= "table") then
      return nil;
    end
  end

  return parent;
end

local function collectWhitelistedButtons ()
  if (not FMB.db or type(FMB.db.whitelist) ~= "table") then
    return 0;
  end

  local added = 0;
  for buttonPath, enabled in pairs(FMB.db.whitelist) do
    if (enabled == true) then
      local button = getButtonByPath(buttonPath);
      if (isValidFrame(button) and collectedMap[button] == nil) then
        local id = FMB:GetFrameName(button) or buttonPath;
        if (id ~= "ForeverMinimapButtonFrame" and id ~= "ForeverMinimapButtonDrawer" and
            not Collector:IsBlacklisted(button, id)) then
          if (captureButton(button, id)) then
            added = added + 1;
          end
        end
      end
    end
  end

  return added;
end

local BUTTON_PATTERNS = {
  "^LibDBIcon10_",
  "MinimapButton",
  "MinimapFrame",
  "MinimapIcon",
  "[-_]Minimap[-_]",
  "Minimap$",
};

local PIN_PATTERNS = {
  "^HandyNotes",
  "^TomTom",
  "^HereBeDragons",
  "^Questie",
  "^GatherMate",
  "^pin",
  "^Pin",
  "^EasyFind",
};

local function matchesAnyPattern (text, patterns)
  for _, pattern in ipairs(patterns) do
    if (strmatch(text, pattern) ~= nil) then
      return true;
    end
  end

  return false;
end

local function isMinimapButton (frame)
  local frameName = FMB:GetFrameName(frame);
  if (not frameName) then
    return false;
  end

  if (frameName == "ForeverMinimapButtonFrame" or frameName == "ForeverMinimapButtonDrawer") then
    return false;
  end

  if (issecurevariable(_G, frameName)) then
    return false;
  end

  -- TomCats buttons end in year numbers, so allow before trailing-digit check
  if (strmatch(frameName, "^TomCats%-") ~= nil) then
    return true;
  end

  if (strmatch(frameName, "%d$") ~= nil) then
    return false;
  end

  return matchesAnyPattern(frameName, BUTTON_PATTERNS) and not matchesAnyPattern(frameName, PIN_PATTERNS);
end

local function scanMinimapChildren ()
  if (not Minimap or type(Minimap.GetChildren) ~= "function") then
    return 0;
  end

  local added = 0;
  for _, child in ipairs({ Minimap:GetChildren() }) do
    if (isValidFrame(child) and
        collectedMap[child] == nil and
        not child:IsForbidden() and
        not child:IsProtected() and
        isMinimapButton(child)) then
      local id = FMB:GetFrameName(child);
      if (id and not Collector:IsBlacklisted(child, id)) then
        if (captureButton(child, id)) then
          added = added + 1;
        end
      end
    end
  end

  return added;
end

function Collector:Scan ()
  if (not FMB.db or not getDrawer()) then
    return 0;
  end

  local added = 0;
  added = added + collectLibDBIconButtons();
  added = added + collectLibMapButtonButtons();
  added = added + collectWhitelistedButtons();
  added = added + scanMinimapChildren();

  if (added > 0) then
    if (FMB.Layout and FMB.Layout.Update) then
      FMB.Layout:Update();
    end
    if (FMB.SortManager and FMB.SortManager.Refresh) then
      FMB.SortManager:Refresh();
    end
  end

  return added;
end

function Collector:GetEntries ()
  -- Refresh cached friendly names/textures lazily if missing
  for _, entry in ipairs(collectedList) do
    if (not entry.texture or entry.texture == "Interface\\Icons\\INV_Misc_QuestionMark") then
      entry.texture, entry.texCoords = FMB:GetButtonTexture(entry.button);
    end
    entry.shown = entry.button:IsShown();
  end

  return collectedList;
end

function Collector:ApplyButtonScale ()
  if (not FMB.db) then
    return;
  end

  local scale = FMB.db.buttonScale or 1.0;
  for _, entry in ipairs(collectedList) do
    SetScale(entry.button, scale);
  end

  if (FMB.Layout and FMB.Layout.Update) then
    FMB.Layout:Update();
  end
end

function Collector:SetFrameAnchor (frame, anchor, parent, parentAnchor, x, y)
  local scale = frame:GetScale() or 1;
  if (scale <= 0) then
    scale = 1;
  end

  ClearAllPoints(frame);
  SetPoint(frame, anchor, parent, parentAnchor, x / scale, y / scale);
end

--##############################################################################
-- Whitelist / Blacklist & Frame Search Helpers
--##############################################################################

local function findFrameInParent (parent, name)
  if (parent[name] ~= nil and type(parent[name]) == "table") then
    return { parent[name] }, { name };
  end

  local matches = {};
  local keys = {};
  local lowerName = strlower(name);

  for key, child in pairs(parent) do
    if (type(key) == "string" and type(child) == "table" and strfind(strlower(key), lowerName, 1, true)) then
      tinsert(matches, child);
      tinsert(keys, key);
    end
  end

  return matches, keys;
end

function Collector:SearchButtonByName (name)
  local parent = _G;
  local matches = {};
  local keys = {};
  local path = nil;

  for segment in gmatch(name, "[^.]+") do
    matches, keys = findFrameInParent(parent, segment);

    if (#matches == 0 or #matches > 1) then
      return matches, path, keys;
    end

    parent = matches[1];
    path = path and (path .. "." .. keys[1]) or keys[1];
  end

  return matches, path, keys;
end

function Collector:GetFoundButtonPaths (path, keys)
  local results = {};

  for _, key in ipairs(keys) do
    tinsert(results, path and (path .. "." .. key) or key);
  end

  return results;
end

function Collector:AddToWhitelist (buttonPath)
  if (not FMB.db or not buttonPath or buttonPath == "") then
    return false;
  end

  FMB.db.whitelist[buttonPath] = true;
  FMB.db.blacklist[buttonPath] = nil;
  self:Scan();
  return true;
end

function Collector:RemoveFromWhitelist (buttonPath)
  if (not FMB.db or not buttonPath) then
    return false;
  end

  if (FMB.db.whitelist[buttonPath]) then
    FMB.db.whitelist[buttonPath] = nil;
    return true;
  end

  return false;
end

local function findCollectedEntry (target)
  if (not target or target == "") then
    return nil, nil;
  end

  local lowerTarget = strlower(target);
  for index, entry in ipairs(collectedList) do
    if (entry.id == target) then
      return entry, index;
    end
  end

  for index, entry in ipairs(collectedList) do
    if (strlower(entry.id or "") == lowerTarget or strlower(entry.name or "") == lowerTarget) then
      return entry, index;
    end
  end

  return nil, nil;
end

local function resolveButtonById (id)
  if (type(id) ~= "string" or id == "") then
    return nil;
  end

  local direct = getButtonByPath(id);
  if (isValidFrame(direct)) then
    return direct;
  end

  local ldbiName = strmatch(id, "^LDBI:(.+)$") or strmatch(id, "^LibDBIcon10_(.+)$");
  if (ldbiName) then
    local LibDBIcon = getLibDBIcon();
    if (LibDBIcon and type(LibDBIcon.GetMinimapButton) == "function") then
      local btn = LibDBIcon:GetMinimapButton(ldbiName);
      if (isValidFrame(btn)) then
        return btn;
      end
    end
  end

  local lmbKey = strmatch(id, "^LMB:(.+)$");
  if (lmbKey) then
    local LibMapButton = _G.LibStub and _G.LibStub:GetLibrary("LibMapButton-1.1", true);
    if (LibMapButton and type(LibMapButton.buttons) == "table") then
      local btn = LibMapButton.buttons[lmbKey] or LibMapButton.buttons[tonumber(lmbKey)];
      if (isValidFrame(btn)) then
        return btn;
      end
    end
  end

  return nil;
end

function Collector:ReleaseButton (target)
  local entry, listIdx = findCollectedEntry(target);
  if (not entry) then
    return false, nil;
  end

  local button = entry.button;
  local orig = entry.original or {};
  local drawer = getDrawer();

  if (FMB.db) then
    FMB.db.blacklist[entry.id] = true;
    FMB.db.whitelist[entry.id] = nil;
  end

  collectedMap[button] = nil;
  tremove(collectedList, listIdx);

  -- Restore overridden widget methods before touching parent/points/scale
  button.ClearAllPoints = orig.origClearAllPoints;
  button.SetPoint = orig.origSetPoint;
  button.SetParent = orig.origSetParent;
  button.SetScale = orig.origSetScale;

  local restoreParent = orig.parent;
  if (not isValidFrame(restoreParent) or restoreParent == drawer) then
    restoreParent = Minimap;
  end
  if (restoreParent and type(button.SetParent) == "function") then
    button:SetParent(restoreParent);
  end

  if (orig.strata and type(button.SetFrameStrata) == "function") then
    button:SetFrameStrata(orig.strata);
  end
  if (orig.frameLevel and type(button.SetFrameLevel) == "function") then
    button:SetFrameLevel(orig.frameLevel);
  end
  if (type(button.SetIgnoreParentScale) == "function") then
    button:SetIgnoreParentScale(orig.ignoreParentScale == true);
  end
  if (orig.scale and orig.scale > 0 and type(button.SetScale) == "function") then
    button:SetScale(orig.scale);
  end

  if (type(button.HasScript) == "function") then
    if (button:HasScript("OnDragStart")) then
      button:SetScript("OnDragStart", orig.onDragStart);
    end
    if (button:HasScript("OnDragStop")) then
      button:SetScript("OnDragStop", orig.onDragStop);
    end
  elseif (type(button.SetScript) == "function") then
    button:SetScript("OnDragStart", orig.onDragStart);
    button:SetScript("OnDragStop", orig.onDragStop);
  end

  if (type(button.ClearAllPoints) == "function" and type(button.SetPoint) == "function") then
    button:ClearAllPoints();
    if (orig.points and #orig.points > 0) then
      for _, pt in ipairs(orig.points) do
        button:SetPoint(pt[1], pt[2], pt[3], pt[4], pt[5]);
      end
    elseif (Minimap) then
      button:SetPoint("TOPLEFT", Minimap, "TOPLEFT", 0, 0);
    end
  end

  local ldbiName = entry.libDBIconName or strmatch(entry.id, "^LDBI:(.+)$") or strmatch(entry.id, "^LibDBIcon10_(.+)$");
  if (ldbiName) then
    local LibDBIcon = getLibDBIcon();
    if (LibDBIcon and type(LibDBIcon.Refresh) == "function") then
      pcall(LibDBIcon.Refresh, LibDBIcon, ldbiName);
    end
  end

  if (FMB.Layout and FMB.Layout.Update) then
    FMB.Layout:Update();
  end
  if (FMB.SortManager and FMB.SortManager.Refresh) then
    FMB.SortManager:Refresh();
  end

  return true, entry;
end

function Collector:AddToBlacklist (buttonPath)
  if (not FMB.db or not buttonPath or buttonPath == "") then
    return false, false, nil;
  end

  local ok, entry = self:ReleaseButton(buttonPath);
  if (ok and entry) then
    return true, true, entry.name;
  end

  FMB.db.blacklist[buttonPath] = true;
  FMB.db.whitelist[buttonPath] = nil;
  if (FMB.SortManager and FMB.SortManager.Refresh) then
    FMB.SortManager:Refresh();
  end
  return true, false, buttonPath;
end

function Collector:RemoveFromBlacklist (buttonPath)
  if (not FMB.db or type(FMB.db.blacklist) ~= "table" or not buttonPath or buttonPath == "") then
    return false, nil;
  end

  local matchedKey = nil;
  if (FMB.db.blacklist[buttonPath]) then
    matchedKey = buttonPath;
  else
    local lowerTarget = strlower(buttonPath);
    for key, enabled in pairs(FMB.db.blacklist) do
      if (enabled == true) then
        if (strlower(key) == lowerTarget) then
          matchedKey = key;
          break;
        end
        local btn = resolveButtonById(key);
        if (strlower(FMB:GetFriendlyName(btn, key)) == lowerTarget) then
          matchedKey = key;
          break;
        end
      end
    end
  end

  if (not matchedKey) then
    return false, nil;
  end

  FMB.db.blacklist[matchedKey] = nil;
  self:Scan();

  local btn = resolveButtonById(matchedKey);
  if (btn and not self:IsButtonCollected(btn)) then
    self:AddToWhitelist(matchedKey);
  end

  if (FMB.Layout and FMB.Layout.Update) then
    FMB.Layout:Update();
  end
  if (FMB.SortManager and FMB.SortManager.Refresh) then
    FMB.SortManager:Refresh();
  end

  return true, matchedKey;
end

function Collector:GetRemovedEntries ()
  local results = {};
  if (not FMB.db or type(FMB.db.blacklist) ~= "table") then
    return results;
  end

  for id, enabled in pairs(FMB.db.blacklist) do
    if (enabled == true) then
      local btn = resolveButtonById(id);
      local texture, texCoords = FMB:GetButtonTexture(btn);
      tinsert(results, {
        id = id,
        name = FMB:GetFriendlyName(btn, id),
        texture = texture,
        texCoords = texCoords,
        loaded = (btn ~= nil),
      });
    end
  end

  sort(results, function (a, b)
    local an = strlower(a.name or a.id or "");
    local bn = strlower(b.name or b.id or "");
    if (an ~= bn) then
      return an < bn;
    end
    return (a.id or "") < (b.id or "");
  end);

  return results;
end

--##############################################################################
-- Late-loading LibDBIcon Hook & Startup Scans
--##############################################################################

local function hookLibDBIcon ()
  local LibDBIcon = getLibDBIcon();
  if (not LibDBIcon or type(LibDBIcon.RegisterCallback) ~= "function") then
    return;
  end

  LibDBIcon.RegisterCallback(FMB.ADDON_NAME, "LibDBIcon_IconCreated", function (_, button, buttonName)
    local fallbackId = buttonName and ("LDBI:" .. tostring(buttonName)) or nil;
    if (collectLibButton(button, fallbackId, buttonName)) then
      if (FMB.Layout and FMB.Layout.Update) then
        FMB.Layout:Update();
      end
      if (FMB.SortManager and FMB.SortManager.Refresh) then
        FMB.SortManager:Refresh();
      end
    end
  end);
end

FMB:RegisterEvent("PLAYER_LOGIN", function ()
  hookLibDBIcon();

  -- Scan on next frame and after 1s for addons that create minimap buttons lazily
  executeAfter(0, function () Collector:Scan(); end);
  executeAfter(1, function () Collector:Scan(); end);

  return true;
end);
