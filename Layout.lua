local _, FMB = ...;

local ceil = _G.ceil;
local floor = _G.floor or math.floor;
local max = _G.max;
local min = _G.min;
local strlower = _G.strlower;
local tinsert = _G.tinsert;

local Layout = {};
FMB.Layout = Layout;

Layout.currentSlots = {};

local edgeOffsets = {
  inner = 4,
  outer = -2,
};

local DIRECTIONS = {
  leftdown = {
    isVertical = false,
    drawerPoint = "TOPRIGHT",
    drawerRelPoint = "TOPLEFT",
    drawerXSign = -1,
    drawerYSign = 0,
    btnRelPoint = "TOPRIGHT",
    xSign = -1,
    ySign = -1,
  },
  leftup = {
    isVertical = false,
    drawerPoint = "BOTTOMRIGHT",
    drawerRelPoint = "BOTTOMLEFT",
    drawerXSign = -1,
    drawerYSign = 0,
    btnRelPoint = "BOTTOMRIGHT",
    xSign = -1,
    ySign = 1,
  },
  rightdown = {
    isVertical = false,
    drawerPoint = "TOPLEFT",
    drawerRelPoint = "TOPRIGHT",
    drawerXSign = 1,
    drawerYSign = 0,
    btnRelPoint = "TOPLEFT",
    xSign = 1,
    ySign = -1,
  },
  rightup = {
    isVertical = false,
    drawerPoint = "BOTTOMLEFT",
    drawerRelPoint = "BOTTOMRIGHT",
    drawerXSign = 1,
    drawerYSign = 0,
    btnRelPoint = "BOTTOMLEFT",
    xSign = 1,
    ySign = 1,
  },
  upleft = {
    isVertical = true,
    drawerPoint = "BOTTOMRIGHT",
    drawerRelPoint = "TOPRIGHT",
    drawerXSign = 0,
    drawerYSign = 1,
    btnRelPoint = "BOTTOMRIGHT",
    xSign = -1,
    ySign = 1,
  },
  upright = {
    isVertical = true,
    drawerPoint = "BOTTOMLEFT",
    drawerRelPoint = "TOPLEFT",
    drawerXSign = 0,
    drawerYSign = 1,
    btnRelPoint = "BOTTOMLEFT",
    xSign = 1,
    ySign = 1,
  },
  downleft = {
    isVertical = true,
    drawerPoint = "TOPRIGHT",
    drawerRelPoint = "BOTTOMRIGHT",
    drawerXSign = 0,
    drawerYSign = -1,
    btnRelPoint = "TOPRIGHT",
    xSign = -1,
    ySign = -1,
  },
  downright = {
    isVertical = true,
    drawerPoint = "TOPLEFT",
    drawerRelPoint = "BOTTOMLEFT",
    drawerXSign = 0,
    drawerYSign = -1,
    btnRelPoint = "TOPLEFT",
    xSign = 1,
    ySign = -1,
  },
};

function Layout:SetEdgeOffsets (innerOffset, outerOffset)
  innerOffset = innerOffset or 0;
  outerOffset = outerOffset or 0;

  if (edgeOffsets.inner ~= innerOffset or edgeOffsets.outer ~= outerOffset) then
    edgeOffsets.inner = innerOffset;
    edgeOffsets.outer = outerOffset;
    self:Update();
  end
end

function Layout:IsValidDirection (dir)
  if (type(dir) ~= "string") then
    return false;
  end

  return (DIRECTIONS[strlower(dir)] ~= nil);
end

function Layout:SetDirection (dir)
  if (not FMB.db or not self:IsValidDirection(dir)) then
    return false;
  end

  FMB.db.direction = strlower(dir);
  self:Update();
  return true;
end

local function getEffectiveWidth (frame)
  local w = frame:GetWidth() or 0;
  local s = frame:GetScale() or 1;
  return max(w * s, 1);
end

local function getEffectiveHeight (frame)
  local h = frame:GetHeight() or 0;
  local s = frame:GetScale() or 1;
  return max(h * s, 1);
end

local function enforceMainButtonBounds (dimension)
  if (dimension < FMB.MAINBUTTON_MIN_SIZE or dimension > FMB.MAINBUTTON_MAX_SIZE) then
    return FMB.MAINBUTTON_DEFAULT_SIZE;
  end

  return dimension;
end

local function calculateAreaDimension (cellSize, count, spacing)
  local area = edgeOffsets.inner * 2 + cellSize;

  if (count > 1) then
    area = area + (count - 1) * (cellSize + spacing);
  end

  return area;
end

function Layout:Update ()
  if (not FMB.db or not FMB.MainButton or not FMB.MainButton.frame or not FMB.MainButton.drawer) then
    return;
  end

  local dirKey = strlower(FMB.db.direction or "leftdown");
  local dir = DIRECTIONS[dirKey] or DIRECTIONS.leftdown;
  local buttonsPerRow = max(1, FMB.db.buttonsPerRow or 5);
  local spacing = max(0, FMB.db.spacing or 0);
  local preserveEmptySlots = (FMB.db.preserveEmptySlots ~= false);

  local rawEntries = FMB.Collector and FMB.Collector:GetEntries() or {};
  local orderedEntries = FMB.Sorter and FMB.Sorter:GetOrderedEntries(rawEntries) or rawEntries;

  local slotEntries = {};
  local maxWidth = 0;
  local maxHeight = 0;

  for _, entry in ipairs(orderedEntries) do
    local isShown = entry.button:IsShown();
    if (preserveEmptySlots or isShown) then
      tinsert(slotEntries, {
        entry = entry,
        shown = isShown,
      });
      maxWidth = max(maxWidth, getEffectiveWidth(entry.button));
      maxHeight = max(maxHeight, getEffectiveHeight(entry.button));
    end
  end

  if (maxWidth == 0) then
    maxWidth = FMB.MAINBUTTON_MIN_SIZE;
  end
  if (maxHeight == 0) then
    maxHeight = FMB.MAINBUTTON_MIN_SIZE;
  end

  -- Resize main button as a prominent square matching icon row/column thickness
  local mainBtn = FMB.MainButton.frame;
  local baseDim = dir.isVertical and maxWidth or maxHeight;
  local mainSize = max(enforceMainButtonBounds(calculateAreaDimension(baseDim, 1, spacing)), FMB.MAINBUTTON_DEFAULT_SIZE);
  mainBtn:SetSize(mainSize, mainSize);

  if (FMB.MainButton.logo) then
    local logoSize = floor(mainSize * 0.64);
    FMB.MainButton.logo:SetSize(logoSize, logoSize);
  end

  local slotCount = #slotEntries;
  local columns, rows;
  if (slotCount == 0) then
    columns = 1;
    rows = 1;
  elseif (dir.isVertical) then
    columns = ceil(slotCount / buttonsPerRow);
    rows = min(slotCount, buttonsPerRow);
  else
    columns = min(slotCount, buttonsPerRow);
    rows = ceil(slotCount / buttonsPerRow);
  end

  local drawer = FMB.MainButton.drawer;
  drawer:SetSize(
    calculateAreaDimension(maxWidth, columns, spacing),
    calculateAreaDimension(maxHeight, rows, spacing)
  );
  drawer:ClearAllPoints();
  drawer:SetPoint(
    dir.drawerPoint,
    mainBtn,
    dir.drawerRelPoint,
    dir.drawerXSign * edgeOffsets.outer,
    dir.drawerYSign * edgeOffsets.outer
  );

  local slots = {};
  local primaryIdx = 0;
  local secondaryIdx = 0;

  for slotIdx, item in ipairs(slotEntries) do
    if (primaryIdx >= buttonsPerRow) then
      primaryIdx = primaryIdx - buttonsPerRow;
      secondaryIdx = secondaryIdx + 1;
    end

    local col = dir.isVertical and secondaryIdx or primaryIdx;
    local row = dir.isVertical and primaryIdx or secondaryIdx;

    local centerX = edgeOffsets.inner + (maxWidth + spacing) * col + maxWidth / 2;
    local centerY = edgeOffsets.inner + (maxHeight + spacing) * row + maxHeight / 2;
    local offsetX = dir.xSign * centerX;
    local offsetY = dir.ySign * centerY;

    if (item.shown) then
      FMB.Collector:SetFrameAnchor(
        item.entry.button,
        "CENTER",
        drawer,
        dir.btnRelPoint,
        offsetX,
        offsetY
      );
    end

    tinsert(slots, {
      slotIndex = slotIdx,
      entry = item.entry,
      shown = item.shown,
      relPoint = dir.btnRelPoint,
      offsetX = offsetX,
      offsetY = offsetY,
      width = maxWidth,
      height = maxHeight,
    });

    primaryIdx = primaryIdx + 1;
  end

  self.currentSlots = slots;

  if (FMB.SortManager and FMB.SortManager.RefreshOverlays) then
    FMB.SortManager:RefreshOverlays();
  end
end
