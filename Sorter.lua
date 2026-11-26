local _, FMB = ...;

local sort = _G.sort;
local strlower = _G.strlower;
local tinsert = _G.tinsert;
local tremove = _G.tremove;

local Sorter = {};
FMB.Sorter = Sorter;

local VALID_MODES = {
  manual = true,
  alpha = true,
  alpha_desc = true,
};

local function buildOrderMap ()
  local map = {};
  local order = FMB.db and FMB.db.customOrder;
  if (type(order) ~= "table") then
    return map;
  end

  for idx, id in ipairs(order) do
    if (type(id) == "string" and map[id] == nil) then
      map[id] = idx;
    end
  end

  return map;
end

--- Ensures a button ID exists in the persistent customOrder array without duplicates.
function Sorter:EnsureInCustomOrder (id)
  if (not FMB.db or type(id) ~= "string" or id == "") then
    return;
  end

  if (type(FMB.db.customOrder) ~= "table") then
    FMB.db.customOrder = {};
  end

  for _, existing in ipairs(FMB.db.customOrder) do
    if (existing == id) then
      return;
    end
  end

  tinsert(FMB.db.customOrder, id);
end

function Sorter:GetSortMode ()
  return (FMB.db and FMB.db.sortMode) or "manual";
end

local function notifySortChanged ()
  if (FMB.Layout and FMB.Layout.Update) then
    FMB.Layout:Update();
  end

  if (FMB.SortManager and FMB.SortManager.Refresh) then
    FMB.SortManager:Refresh();
  end

  if (FMB.Settings and FMB.Settings.RefreshUI) then
    FMB.Settings:RefreshUI();
  end
end

function Sorter:SetSortMode (mode)
  if (not FMB.db or not VALID_MODES[mode]) then
    return false;
  end

  FMB.db.sortMode = mode;
  notifySortChanged();
  return true;
end

local function sortEntriesCopy (entries, mode, orderMap)
  local ordered = {};
  for _, entry in ipairs(entries) do
    tinsert(ordered, entry);
  end

  if (mode == "alpha") then
    sort(ordered, function (a, b)
      local an = strlower(a.name or a.id or "");
      local bn = strlower(b.name or b.id or "");
      if (an ~= bn) then
        return an < bn;
      end
      return (a.id or "") < (b.id or "");
    end);
  elseif (mode == "alpha_desc") then
    sort(ordered, function (a, b)
      local an = strlower(a.name or a.id or "");
      local bn = strlower(b.name or b.id or "");
      if (an ~= bn) then
        return an > bn;
      end
      return (a.id or "") < (b.id or "");
    end);
  else
    sort(ordered, function (a, b)
      local ai = orderMap[a.id];
      local bi = orderMap[b.id];
      if (ai and bi and ai ~= bi) then
        return ai < bi;
      elseif (ai and not bi) then
        return true;
      elseif (bi and not ai) then
        return false;
      end
      return (a.id or "") < (b.id or "");
    end);
  end

  return ordered;
end

--- Returns a newly ordered array of entries according to the active sort mode.
function Sorter:GetOrderedEntries (entries)
  if (type(entries) ~= "table") then
    return {};
  end

  for _, entry in ipairs(entries) do
    self:EnsureInCustomOrder(entry.id);
  end

  local mode = self:GetSortMode();
  local orderMap = buildOrderMap();
  return sortEntriesCopy(entries, mode, orderMap);
end

--- Writes an ordered array of collected entries into customOrder while keeping
--- any IDs from currently unloaded addons preserved at the end.
local function writeCustomOrderPreservingUnloaded (orderedEntries)
  local seen = {};
  local newOrder = {};

  for _, entry in ipairs(orderedEntries) do
    if (entry.id and not seen[entry.id]) then
      seen[entry.id] = true;
      tinsert(newOrder, entry.id);
    end
  end

  if (FMB.db and type(FMB.db.customOrder) == "table") then
    for _, oldId in ipairs(FMB.db.customOrder) do
      if (type(oldId) == "string" and not seen[oldId]) then
        seen[oldId] = true;
        tinsert(newOrder, oldId);
      end
    end
  end

  FMB.db.customOrder = newOrder;
end

--- Snapshots current visual order into customOrder and activates manual mode.
function Sorter:SyncManualOrderFromCurrent (entries)
  if (not FMB.db) then
    return;
  end

  local ordered = self:GetOrderedEntries(entries);
  writeCustomOrderPreservingUnloaded(ordered);
  FMB.db.sortMode = "manual";
end

local function findIndexInOrder (order, id)
  for idx, value in ipairs(order) do
    if (value == id) then
      return idx;
    end
  end

  return nil;
end

--- Moves a collected button ID one visible slot up (delta = -1) or down (delta = +1).
function Sorter:MoveById (id, delta)
  if (not FMB.db or not FMB.Collector or not id) then
    return false;
  end

  local entries = FMB.Collector:GetEntries();
  if (self:GetSortMode() ~= "manual") then
    self:SyncManualOrderFromCurrent(entries);
  end

  local collectedSet = {};
  for _, entry in ipairs(entries) do
    self:EnsureInCustomOrder(entry.id);
    collectedSet[entry.id] = true;
  end

  local order = FMB.db.customOrder;
  local currentIdx = findIndexInOrder(order, id);
  if (not currentIdx) then
    return false;
  end

  local step = (delta < 0) and -1 or 1;
  local neighborIdx = currentIdx + step;

  -- Skip over IDs belonging to addons that are not currently loaded
  while (neighborIdx >= 1 and neighborIdx <= #order and not collectedSet[order[neighborIdx]]) do
    neighborIdx = neighborIdx + step;
  end

  if (neighborIdx < 1 or neighborIdx > #order) then
    return false;
  end

  order[currentIdx], order[neighborIdx] = order[neighborIdx], order[currentIdx];
  FMB.db.sortMode = "manual";
  notifySortChanged();
  return true;
end

--- Moves sourceId into targetId's slot position in manual order.
function Sorter:MoveToSlot (sourceId, targetId)
  if (not FMB.db or not FMB.Collector or not sourceId or not targetId or sourceId == targetId) then
    return false;
  end

  local entries = FMB.Collector:GetEntries();
  if (self:GetSortMode() ~= "manual") then
    self:SyncManualOrderFromCurrent(entries);
  end

  self:EnsureInCustomOrder(sourceId);
  self:EnsureInCustomOrder(targetId);

  local order = FMB.db.customOrder;
  local srcIdx = findIndexInOrder(order, sourceId);
  local tgtIdx = findIndexInOrder(order, targetId);

  if (not srcIdx or not tgtIdx or srcIdx == tgtIdx) then
    return false;
  end

  tremove(order, srcIdx);
  if (tgtIdx > #order + 1) then
    tgtIdx = #order + 1;
  end
  tinsert(order, tgtIdx, sourceId);

  FMB.db.sortMode = "manual";
  notifySortChanged();
  return true;
end

--- Seeds manual customOrder with an A-Z or Z-A sort of all currently collected buttons.
function Sorter:ApplyAutoSortToCustomOrder (descending)
  if (not FMB.db or not FMB.Collector) then
    return;
  end

  local entries = FMB.Collector:GetEntries();
  local mode = descending and "alpha_desc" or "alpha";
  local ordered = sortEntriesCopy(entries, mode, {});

  writeCustomOrderPreservingUnloaded(ordered);
  FMB.db.sortMode = "manual";
  notifySortChanged();
end
