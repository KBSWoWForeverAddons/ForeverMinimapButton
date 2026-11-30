local _, FMB = ...;

local CreateFrame = _G.CreateFrame;
local UIParent = _G.UIParent;
local GameTooltip = _G.GameTooltip;
local GetCursorPosition = _G.GetCursorPosition;
local IsShiftKeyDown = _G.IsShiftKeyDown;
local max = _G.max or math.max;
local tinsert = _G.tinsert;

local SortManager = {};
FMB.SortManager = SortManager;

local backdropTemplate = _G.BackdropTemplateMixin and "BackdropTemplate" or nil;

--##############################################################################
-- In-Place Reorder Mode (Drag & Drop directly on the drawer)
--##############################################################################

local reorderMode = false;
local overlayTiles = {};
local draggingSourceId = nil;
local dragTargetId = nil;

local dragGhost = CreateFrame("Frame", nil, UIParent, backdropTemplate);
dragGhost:SetFrameStrata("TOOLTIP");
dragGhost:SetSize(32, 32);
dragGhost:Hide();
dragGhost:SetBackdrop({
  bgFile = "Interface/Buttons/WHITE8x8",
  edgeFile = "Interface/Buttons/WHITE8x8",
  edgeSize = 1,
});
dragGhost:SetBackdropColor(0.15, 0.35, 0.65, 0.55);
dragGhost:SetBackdropBorderColor(1.0, 0.85, 0.2, 1.0);

local dragGhostIcon = dragGhost:CreateTexture(nil, "ARTWORK");
dragGhostIcon:SetPoint("TOPLEFT", 3, -3);
dragGhostIcon:SetPoint("BOTTOMRIGHT", -3, 3);

local reorderBanner = CreateFrame("Frame", nil, UIParent, backdropTemplate);
reorderBanner:SetFrameStrata("DIALOG");
reorderBanner:SetSize(280, 26);
reorderBanner:Hide();
reorderBanner:SetBackdrop({
  bgFile = "Interface/Tooltips/UI-Tooltip-Background",
  edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
  edgeSize = 10,
  insets = { left = 2, right = 2, top = 2, bottom = 2 },
});
reorderBanner:SetBackdropColor(0.10, 0.12, 0.16, 0.96);
reorderBanner:SetBackdropBorderColor(1.0, 0.78, 0.15, 1.0);

local bannerText = reorderBanner:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall");
bannerText:SetPoint("LEFT", reorderBanner, "LEFT", 8, 0);
bannerText:SetText("|cffffcc00Reorder Mode:|r Drag icons to swap");

local bannerDoneBtn = CreateFrame("Button", nil, reorderBanner, "UIPanelButtonTemplate");
bannerDoneBtn:SetSize(52, 18);
bannerDoneBtn:SetPoint("RIGHT", reorderBanner, "RIGHT", -5, 0);
bannerDoneBtn:SetText("Done");
bannerDoneBtn:SetScript("OnClick", function ()
  SortManager:SetReorderMode(false);
end);

local dragController = CreateFrame("Frame", nil, UIParent);
dragController:Hide();

local function positionBanner ()
  local drawer = FMB.MainButton and FMB.MainButton.drawer;
  if (not drawer) then
    return;
  end

  reorderBanner:ClearAllPoints();
  local dir = (FMB.db and FMB.db.direction) or "leftdown";
  if (dir == "upleft" or dir == "upright") then
    reorderBanner:SetPoint("TOP", drawer, "BOTTOM", 0, -4);
  else
    reorderBanner:SetPoint("BOTTOM", drawer, "TOP", 0, 4);
  end
end

local function isCursorOverFrame (frame)
  if (not frame or not frame:IsShown()) then
    return false;
  end

  local left, bottom, width, height = frame:GetRect();
  if (not left or not bottom or not width or not height) then
    return false;
  end

  local scale = frame:GetEffectiveScale() or 1;
  local cx, cy = GetCursorPosition();
  cx = cx / scale;
  cy = cy / scale;

  return (cx >= left and cx <= (left + width) and cy >= bottom and cy <= (bottom + height));
end

local function updateDragTargetHighlight ()
  dragTargetId = nil;

  for _, tile in ipairs(overlayTiles) do
    if (tile:IsShown() and tile.slotEntry) then
      if (isCursorOverFrame(tile)) then
        dragTargetId = tile.slotEntry.id;
        if (dragTargetId == draggingSourceId) then
          tile:SetBackdropBorderColor(0.35, 0.85, 1.0, 1.0);
          tile:SetBackdropColor(0.20, 0.45, 0.70, 0.35);
        else
          tile:SetBackdropBorderColor(0.25, 1.0, 0.35, 1.0);
          tile:SetBackdropColor(0.20, 0.75, 0.30, 0.40);
        end
      elseif (tile.slotEntry.id == draggingSourceId) then
        tile:SetBackdropBorderColor(1.0, 0.82, 0.20, 1.0);
        tile:SetBackdropColor(0.75, 0.55, 0.10, 0.25);
      else
        tile:SetBackdropBorderColor(0.55, 0.65, 0.80, 0.85);
        tile:SetBackdropColor(0.10, 0.14, 0.20, tile.isEmptySlot and 0.55 or 0.15);
      end
    end
  end
end

dragController:SetScript("OnUpdate", function ()
  if (not draggingSourceId) then
    dragController:Hide();
    return;
  end

  local scale = UIParent:GetEffectiveScale() or 1;
  local cx, cy = GetCursorPosition();
  dragGhost:ClearAllPoints();
  dragGhost:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx / scale, cy / scale);

  updateDragTargetHighlight();
end);

local function finishDrag ()
  if (not draggingSourceId) then
    return;
  end

  local src = draggingSourceId;
  local tgt = dragTargetId;

  draggingSourceId = nil;
  dragTargetId = nil;
  dragController:Hide();
  dragGhost:Hide();

  if (src and tgt and src ~= tgt and FMB.Sorter) then
    FMB.Sorter:MoveToSlot(src, tgt);
  else
    SortManager:RefreshOverlays();
  end
end

local function createOverlayTile (index)
  local drawer = FMB.MainButton and FMB.MainButton.drawer;
  local tile = CreateFrame("Frame", "ForeverMinimapButtonSlotOverlay" .. index, drawer, backdropTemplate);
  tile:SetFrameStrata("HIGH");
  tile:EnableMouse(true);
  tile:RegisterForDrag("LeftButton");

  tile:SetBackdrop({
    bgFile = "Interface/Buttons/WHITE8x8",
    edgeFile = "Interface/Buttons/WHITE8x8",
    edgeSize = 1,
  });

  local ghostTex = tile:CreateTexture(nil, "ARTWORK");
  ghostTex:SetPoint("TOPLEFT", 3, -3);
  ghostTex:SetPoint("BOTTOMRIGHT", -3, 3);
  tile.ghostTex = ghostTex;

  local badge = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall");
  badge:SetPoint("TOPLEFT", tile, "TOPLEFT", 2, -2);
  badge:SetTextColor(1, 0.85, 0.25);
  tile.badge = badge;

  tile:SetScript("OnEnter", function (self)
    if (not self.slotEntry) then
      return;
    end
    GameTooltip:SetOwner(self, "ANCHOR_TOP");
    GameTooltip:SetText("#" .. tostring(self.slotIndex) .. " - " .. self.slotEntry.name, 1, 1, 1);
    if (self.isEmptySlot) then
      GameTooltip:AddLine("(Currently hidden - empty slot reserved)", 0.75, 0.75, 0.75);
    end
    GameTooltip:AddLine("Drag onto another slot to reorder", 0.35, 0.85, 1.0);
    GameTooltip:AddLine("Shift+Right-Click to keep on minimap", 1.0, 0.78, 0.25);
    GameTooltip:AddLine("Right-click to exit Reorder Mode", 0.65, 0.65, 0.65);
    GameTooltip:Show();
  end);

  tile:SetScript("OnLeave", function ()
    if (GameTooltip:IsOwned(tile)) then
      GameTooltip:Hide();
    end
  end);

  tile:SetScript("OnMouseDown", function (self, button)
    if (button == "RightButton") then
      if (IsShiftKeyDown and IsShiftKeyDown() and self.slotEntry and FMB.Collector) then
        local name = self.slotEntry.name;
        local ok, releasedLive = FMB.Collector:AddToBlacklist(self.slotEntry.id);
        if (ok and releasedLive) then
          FMB:Print("Returned \"" .. name .. "\" to the minimap.");
        end
      else
        SortManager:SetReorderMode(false);
      end
    end
  end);

  tile:SetScript("OnDragStart", function (self)
    if (not self.slotEntry) then
      return;
    end

    draggingSourceId = self.slotEntry.id;
    dragGhostIcon:SetTexture(self.slotEntry.texture or "Interface\\Icons\\INV_Misc_QuestionMark");
    if (self.slotEntry.texCoords) then
      dragGhostIcon:SetTexCoord(unpack(self.slotEntry.texCoords));
    else
      dragGhostIcon:SetTexCoord(0, 1, 0, 1);
    end

    dragGhost:SetSize(self:GetWidth(), self:GetHeight());
    dragGhost:Show();
    dragController:Show();
  end);

  tile:SetScript("OnDragStop", function ()
    finishDrag();
  end);

  tile:SetScript("OnHide", function (self)
    if (draggingSourceId == (self.slotEntry and self.slotEntry.id)) then
      finishDrag();
    end
  end);

  return tile;
end

function SortManager:IsReorderMode ()
  return reorderMode;
end

function SortManager:RefreshOverlays ()
  for _, tile in ipairs(overlayTiles) do
    tile:Hide();
    tile.slotEntry = nil;
  end

  if (not reorderMode) then
    reorderBanner:Hide();
    return;
  end

  local drawer = FMB.MainButton and FMB.MainButton.drawer;
  if (not drawer or not drawer:IsShown()) then
    reorderBanner:Hide();
    return;
  end

  positionBanner();
  reorderBanner:Show();

  local slots = (FMB.Layout and FMB.Layout.currentSlots) or {};
  for i, slot in ipairs(slots) do
    local tile = overlayTiles[i];
    if (not tile) then
      tile = createOverlayTile(i);
      overlayTiles[i] = tile;
    end

    tile.slotIndex = slot.slotIndex;
    tile.slotEntry = slot.entry;
    tile.isEmptySlot = not slot.shown;

    tile:SetSize(slot.width, slot.height);
    tile:ClearAllPoints();
    tile:SetPoint("CENTER", drawer, slot.relPoint, slot.offsetX, slot.offsetY);
    tile.badge:SetText(tostring(slot.slotIndex));

    if (not slot.shown) then
      tile.ghostTex:SetTexture(slot.entry.texture or "Interface\\Icons\\INV_Misc_QuestionMark");
      if (slot.entry.texCoords) then
        tile.ghostTex:SetTexCoord(unpack(slot.entry.texCoords));
      else
        tile.ghostTex:SetTexCoord(0, 1, 0, 1);
      end
      tile.ghostTex:SetAlpha(0.35);
      tile.ghostTex:Show();
      tile:SetBackdropColor(0.10, 0.14, 0.20, 0.55);
      tile:SetBackdropBorderColor(0.55, 0.65, 0.80, 0.85);
    else
      tile.ghostTex:Hide();
      tile:SetBackdropColor(0.10, 0.14, 0.20, 0.15);
      tile:SetBackdropBorderColor(0.55, 0.65, 0.80, 0.85);
    end

    tile:Show();
  end
end

function SortManager:SetReorderMode (enabled)
  reorderMode = (enabled == true);

  if (not reorderMode) then
    draggingSourceId = nil;
    dragTargetId = nil;
    dragController:Hide();
    dragGhost:Hide();
    reorderBanner:Hide();
  else
    if (FMB.MainButton and FMB.MainButton.ShowDrawer) then
      FMB.MainButton:ShowDrawer();
    end
  end

  if (FMB.MainButton and FMB.MainButton.SetReorderVisual) then
    FMB.MainButton:SetReorderVisual(reorderMode);
  end

  self:RefreshOverlays();
end

function SortManager:ToggleReorderMode ()
  self:SetReorderMode(not reorderMode);
end

--##############################################################################
-- Sort Manager List Window
--##############################################################################

local windowFrame = nil;
local rowPool = {};
local removedRowPool = {};
local removedHeader = nil;
local modeLabel = nil;
local emptySlotsCheck = nil;
local scrollChild = nil;
local scrollFrame = nil;

local function getModeDisplayText ()
  local mode = FMB.Sorter and FMB.Sorter:GetSortMode() or "manual";
  if (mode == "alpha") then
    return "Sort Mode: Alphabetical (A-Z)";
  elseif (mode == "alpha_desc") then
    return "Sort Mode: Reverse Alphabetical (Z-A)";
  end
  return "Sort Mode: Manual (Custom Order)";
end

local function createRow (index)
  local row = CreateFrame("Frame", nil, scrollChild, backdropTemplate);
  row:SetHeight(30);
  row:SetBackdrop({
    bgFile = "Interface/Buttons/WHITE8x8",
  });

  local slotText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall");
  slotText:SetPoint("LEFT", row, "LEFT", 6, 0);
  slotText:SetWidth(26);
  slotText:SetJustifyH("RIGHT");
  slotText:SetTextColor(0.75, 0.80, 0.90);
  row.slotText = slotText;

  local icon = row:CreateTexture(nil, "ARTWORK");
  icon:SetSize(20, 20);
  icon:SetPoint("LEFT", slotText, "RIGHT", 8, 0);
  row.icon = icon;

  local ignoreBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate");
  ignoreBtn:SetSize(58, 22);
  ignoreBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0);
  ignoreBtn:SetText("Remove");
  ignoreBtn:SetScript("OnEnter", function (self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT");
    GameTooltip:SetText("Keep on Minimap", 1, 1, 1);
    GameTooltip:AddLine("Removes this button from the drawer and attaches it back to the minimap.", 0.85, 0.85, 0.85, true);
    GameTooltip:Show();
  end);
  ignoreBtn:SetScript("OnLeave", function (self)
    if (GameTooltip:IsOwned(self)) then
      GameTooltip:Hide();
    end
  end);
  row.ignoreBtn = ignoreBtn;

  local downBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate");
  downBtn:SetSize(32, 22);
  downBtn:SetPoint("RIGHT", ignoreBtn, "LEFT", -4, 0);
  downBtn:SetText("Dn");
  row.downBtn = downBtn;

  local upBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate");
  upBtn:SetSize(32, 22);
  upBtn:SetPoint("RIGHT", downBtn, "LEFT", -4, 0);
  upBtn:SetText("Up");
  row.upBtn = upBtn;

  local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall");
  nameText:SetPoint("LEFT", icon, "RIGHT", 8, 0);
  nameText:SetPoint("RIGHT", upBtn, "LEFT", -8, 0);
  nameText:SetJustifyH("LEFT");
  nameText:SetWordWrap(false);
  row.nameText = nameText;

  row:EnableMouse(true);
  row:SetScript("OnEnter", function (self)
    if (not self.entry) then
      return;
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT");
    GameTooltip:SetText(self.entry.name, 1, 1, 1);
    GameTooltip:AddLine("ID: " .. tostring(self.entry.id), 0.70, 0.70, 0.70);
    if (not self.entry.shown) then
      GameTooltip:AddLine("Status: Hidden (empty slot reserved when enabled)", 0.95, 0.75, 0.25);
    else
      GameTooltip:AddLine("Status: Visible", 0.35, 0.90, 0.45);
    end
    GameTooltip:Show();
  end);

  row:SetScript("OnLeave", function (self)
    if (GameTooltip:IsOwned(self)) then
      GameTooltip:Hide();
    end
  end);

  return row;
end

local function createRemovedRow ()
  local row = CreateFrame("Frame", nil, scrollChild, backdropTemplate);
  row:SetHeight(30);
  row:SetBackdrop({
    bgFile = "Interface/Buttons/WHITE8x8",
  });

  local icon = row:CreateTexture(nil, "ARTWORK");
  icon:SetSize(20, 20);
  icon:SetPoint("LEFT", row, "LEFT", 40, 0);
  row.icon = icon;

  local collectBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate");
  collectBtn:SetSize(58, 22);
  collectBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0);
  collectBtn:SetText("Collect");
  collectBtn:SetScript("OnEnter", function (self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT");
    GameTooltip:SetText("Collect into Drawer", 1, 1, 1);
    GameTooltip:AddLine("Moves this button back inside Forever Minimap Button.", 0.85, 0.85, 0.85, true);
    GameTooltip:Show();
  end);
  collectBtn:SetScript("OnLeave", function (self)
    if (GameTooltip:IsOwned(self)) then
      GameTooltip:Hide();
    end
  end);
  row.collectBtn = collectBtn;

  local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall");
  nameText:SetPoint("LEFT", icon, "RIGHT", 8, 0);
  nameText:SetPoint("RIGHT", collectBtn, "LEFT", -8, 0);
  nameText:SetJustifyH("LEFT");
  nameText:SetWordWrap(false);
  row.nameText = nameText;

  row:EnableMouse(true);
  row:SetScript("OnEnter", function (self)
    if (not self.entry) then
      return;
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT");
    GameTooltip:SetText(self.entry.name, 1, 1, 1);
    GameTooltip:AddLine("ID: " .. tostring(self.entry.id), 0.70, 0.70, 0.70);
    GameTooltip:AddLine("Status: Kept on Minimap", 0.35, 0.85, 1.0);
    GameTooltip:Show();
  end);

  row:SetScript("OnLeave", function (self)
    if (GameTooltip:IsOwned(self)) then
      GameTooltip:Hide();
    end
  end);

  return row;
end

local function createSortWindow ()
  local frame = CreateFrame("Frame", "ForeverMinimapButtonSortFrame", UIParent, backdropTemplate);
  frame:SetSize(430, 480);
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0);
  frame:SetFrameStrata("DIALOG");
  frame:SetMovable(true);
  frame:EnableMouse(true);
  frame:SetClampedToScreen(true);
  frame:RegisterForDrag("LeftButton");
  frame:SetScript("OnDragStart", frame.StartMoving);
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing);
  frame:Hide();

  frame:SetBackdrop({
    bgFile = "Interface/Tooltips/UI-Tooltip-Background",
    edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
    edgeSize = 14,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
  });
  frame:SetBackdropColor(0.07, 0.08, 0.11, 0.96);
  frame:SetBackdropBorderColor(0.55, 0.62, 0.75, 1.0);

  if (_G.UISpecialFrames) then
    tinsert(_G.UISpecialFrames, "ForeverMinimapButtonSortFrame");
  end

  local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge");
  title:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -12);
  title:SetText("Forever Minimap Button — Icon Order");

  local closeBtn = CreateFrame("Button", nil, frame, "UIPanelCloseButton");
  closeBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4);

  modeLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall");
  modeLabel:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6);

  -- Action Bar
  local azBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate");
  azBtn:SetSize(92, 22);
  azBtn:SetPoint("TOPLEFT", modeLabel, "BOTTOMLEFT", 0, -8);
  azBtn:SetText("Sort A-Z");
  azBtn:SetScript("OnClick", function ()
    if (FMB.Sorter) then
      FMB.Sorter:ApplyAutoSortToCustomOrder(false);
    end
  end);

  local zaBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate");
  zaBtn:SetSize(92, 22);
  zaBtn:SetPoint("LEFT", azBtn, "RIGHT", 6, 0);
  zaBtn:SetText("Sort Z-A");
  zaBtn:SetScript("OnClick", function ()
    if (FMB.Sorter) then
      FMB.Sorter:ApplyAutoSortToCustomOrder(true);
    end
  end);

  local dragBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate");
  dragBtn:SetSize(130, 22);
  dragBtn:SetPoint("LEFT", zaBtn, "RIGHT", 6, 0);
  dragBtn:SetText("In-Place Drag Mode");
  dragBtn:SetScript("OnClick", function ()
    SortManager:ToggleReorderMode();
  end);

  local rescanBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate");
  rescanBtn:SetSize(64, 22);
  rescanBtn:SetPoint("LEFT", dragBtn, "RIGHT", 6, 0);
  rescanBtn:SetText("Rescan");
  rescanBtn:SetScript("OnClick", function ()
    if (FMB.Collector) then
      FMB.Collector:Scan();
      SortManager:RefreshWindow();
    end
  end);

  emptySlotsCheck = CreateFrame("CheckButton", "ForeverMinimapButtonPreserveSlotsCheck", frame, "UICheckButtonTemplate");
  emptySlotsCheck:SetSize(24, 24);
  emptySlotsCheck:SetPoint("TOPLEFT", azBtn, "BOTTOMLEFT", -2, -6);
  local checkLabel = emptySlotsCheck.Text or _G[emptySlotsCheck:GetName() .. "Text"];
  if (checkLabel) then
    checkLabel:SetText("Preserve empty slots for hidden icons");
    checkLabel:SetFontObject("GameFontHighlightSmall");
  end
  emptySlotsCheck:SetScript("OnClick", function (self)
    if (FMB.db) then
      FMB.db.preserveEmptySlots = (self:GetChecked() == true);
      if (FMB.Layout) then
        FMB.Layout:Update();
      end
      if (FMB.Settings and FMB.Settings.RefreshUI) then
        FMB.Settings:RefreshUI();
      end
    end
  end);

  -- Scroll Container
  local listBox = CreateFrame("Frame", nil, frame, backdropTemplate);
  listBox:SetPoint("TOPLEFT", emptySlotsCheck, "BOTTOMLEFT", 2, -6);
  listBox:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -14, 34);
  listBox:SetBackdrop({
    bgFile = "Interface/Buttons/WHITE8x8",
    edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
    edgeSize = 10,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  });
  listBox:SetBackdropColor(0.03, 0.04, 0.06, 0.90);
  listBox:SetBackdropBorderColor(0.35, 0.40, 0.50, 0.90);

  scrollFrame = CreateFrame("ScrollFrame", "ForeverMinimapButtonSortScrollFrame", listBox, "UIPanelScrollFrameTemplate");
  scrollFrame:SetPoint("TOPLEFT", listBox, "TOPLEFT", 6, -6);
  scrollFrame:SetPoint("BOTTOMRIGHT", listBox, "BOTTOMRIGHT", -28, 6);

  scrollChild = CreateFrame("Frame", nil, scrollFrame);
  scrollChild:SetSize(366, 100);
  scrollFrame:SetScrollChild(scrollChild);

  removedHeader = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal");
  removedHeader:SetJustifyH("LEFT");
  removedHeader:SetTextColor(1.0, 0.82, 0.25);
  removedHeader:Hide();

  local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall");
  hint:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, 12);
  hint:SetText("Up/Down adjusts slot order. Remove puts an icon back on the minimap immediately.");

  windowFrame = frame;
  return frame;
end

function SortManager:RefreshWindow ()
  if (not windowFrame or not windowFrame:IsShown()) then
    return;
  end

  if (modeLabel) then
    modeLabel:SetText(getModeDisplayText());
  end

  if (emptySlotsCheck and FMB.db) then
    emptySlotsCheck:SetChecked(FMB.db.preserveEmptySlots ~= false);
  end

  local rawEntries = FMB.Collector and FMB.Collector:GetEntries() or {};
  local ordered = FMB.Sorter and FMB.Sorter:GetOrderedEntries(rawEntries) or rawEntries;

  for _, row in ipairs(rowPool) do
    row:Hide();
  end
  for _, row in ipairs(removedRowPool) do
    row:Hide();
  end
  if (removedHeader) then
    removedHeader:Hide();
  end

  local total = #ordered;
  for i, entry in ipairs(ordered) do
    local row = rowPool[i];
    if (not row) then
      row = createRow(i);
      rowPool[i] = row;
    end

    row.entry = entry;
    row:ClearAllPoints();
    row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -(i - 1) * 32);
    row:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", 0, -(i - 1) * 32);

    if (i % 2 == 0) then
      row:SetBackdropColor(0.14, 0.16, 0.22, 0.45);
    else
      row:SetBackdropColor(0.09, 0.10, 0.14, 0.45);
    end

    row.slotText:SetText("#" .. i);
    row.icon:SetTexture(entry.texture or "Interface\\Icons\\INV_Misc_QuestionMark");
    if (entry.texCoords) then
      row.icon:SetTexCoord(unpack(entry.texCoords));
    else
      row.icon:SetTexCoord(0, 1, 0, 1);
    end

    if (entry.shown) then
      row.icon:SetAlpha(1.0);
      row.nameText:SetText(entry.name);
      row.nameText:SetTextColor(0.95, 0.96, 1.0);
    else
      row.icon:SetAlpha(0.45);
      row.nameText:SetText(entry.name .. " |cff888888(hidden)|r");
      row.nameText:SetTextColor(0.65, 0.65, 0.68);
    end

    row.upBtn:SetEnabled(i > 1);
    row.upBtn:SetScript("OnClick", function ()
      if (FMB.Sorter) then
        FMB.Sorter:MoveById(entry.id, -1);
      end
    end);

    row.downBtn:SetEnabled(i < total);
    row.downBtn:SetScript("OnClick", function ()
      if (FMB.Sorter) then
        FMB.Sorter:MoveById(entry.id, 1);
      end
    end);

    row.ignoreBtn:SetText("Remove");
    row.ignoreBtn:SetEnabled(true);
    row.ignoreBtn:SetScript("OnClick", function ()
      if (FMB.Collector) then
        local ok, releasedLive = FMB.Collector:AddToBlacklist(entry.id);
        if (ok and releasedLive) then
          FMB:Print("Returned \"" .. entry.name .. "\" to the minimap.");
        end
      end
    end);

    row:Show();
  end

  local contentHeight = total * 32;
  local removed = FMB.Collector and FMB.Collector:GetRemovedEntries() or {};
  if (#removed > 0 and removedHeader) then
    local headerOffset = contentHeight + (total > 0 and 8 or 0);
    removedHeader:ClearAllPoints();
    removedHeader:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 6, -headerOffset);
    removedHeader:SetText("Kept on Minimap (" .. #removed .. ")");
    removedHeader:Show();

    local rowsStart = headerOffset + 22;
    for j, rem in ipairs(removed) do
      local row = removedRowPool[j];
      if (not row) then
        row = createRemovedRow();
        removedRowPool[j] = row;
      end

      row.entry = rem;
      row:ClearAllPoints();
      row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -(rowsStart + (j - 1) * 32));
      row:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", 0, -(rowsStart + (j - 1) * 32));

      if (j % 2 == 0) then
        row:SetBackdropColor(0.14, 0.16, 0.22, 0.45);
      else
        row:SetBackdropColor(0.09, 0.10, 0.14, 0.45);
      end

      row.icon:SetTexture(rem.texture or "Interface\\Icons\\INV_Misc_QuestionMark");
      if (rem.texCoords) then
        row.icon:SetTexCoord(unpack(rem.texCoords));
      else
        row.icon:SetTexCoord(0, 1, 0, 1);
      end

      if (rem.loaded) then
        row.icon:SetAlpha(1.0);
        row.nameText:SetText(rem.name);
        row.nameText:SetTextColor(0.95, 0.96, 1.0);
      else
        row.icon:SetAlpha(0.45);
        row.nameText:SetText(rem.name .. " |cff888888(not loaded)|r");
        row.nameText:SetTextColor(0.65, 0.65, 0.68);
      end

      row.collectBtn:SetScript("OnClick", function ()
        if (FMB.Collector and FMB.Collector:RemoveFromBlacklist(rem.id)) then
          FMB:Print("Restored \"" .. rem.name .. "\" to Forever Minimap Button.");
        end
      end);

      row:Show();
    end

    contentHeight = rowsStart + #removed * 32;
  end

  scrollChild:SetHeight(max(contentHeight, 32));
  if (scrollFrame and scrollFrame.UpdateScrollChildRect) then
    scrollFrame:UpdateScrollChildRect();
  end
end

function SortManager:OpenWindow ()
  if (not windowFrame) then
    createSortWindow();
  end
  if (FMB.Collector) then
    FMB.Collector:Scan();
  end
  windowFrame:Show();
  self:RefreshWindow();
end

function SortManager:ToggleWindow ()
  if (windowFrame and windowFrame:IsShown()) then
    windowFrame:Hide();
  else
    self:OpenWindow();
  end
end

function SortManager:Refresh ()
  self:RefreshOverlays();
  self:RefreshWindow();
end
