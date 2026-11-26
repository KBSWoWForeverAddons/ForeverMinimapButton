local _, FMB = ...;

local CreateFrame = _G.CreateFrame;
local UIParent = _G.UIParent;
local IsAltKeyDown = _G.IsAltKeyDown;
local GameTooltip = _G.GameTooltip;
local tinsert = _G.tinsert;
local executeAfter = _G.C_Timer.After;

local MainButton = {};
FMB.MainButton = MainButton;

local backdropTemplate = _G.BackdropTemplateMixin and "BackdropTemplate" or nil;

--##############################################################################
-- Frame Creation
--##############################################################################

local mainFrame = CreateFrame("Frame", "ForeverMinimapButtonFrame", UIParent, backdropTemplate);
mainFrame:SetFrameStrata(FMB.FRAME_STRATA);
mainFrame:SetFrameLevel(FMB.FRAME_LEVEL);
mainFrame:SetSize(FMB.MAINBUTTON_DEFAULT_SIZE, FMB.MAINBUTTON_DEFAULT_SIZE);
mainFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0);
mainFrame:SetClampedToScreen(true);
mainFrame:EnableMouse(true);
mainFrame:Show();

local logo = mainFrame:CreateTexture(nil, "ARTWORK");
logo:SetTexture(FMB.ICON_TEXTURE);
logo:SetPoint("CENTER", mainFrame, "CENTER", 0, 0);
logo:SetSize(FMB.LOGO_SIZE, FMB.LOGO_SIZE);
logo:SetVertexColor(0.95, 0.96, 1.0, 1.0);

local drawer = CreateFrame("Frame", "ForeverMinimapButtonDrawer", mainFrame, backdropTemplate);
drawer:SetFrameStrata(FMB.FRAME_STRATA);
drawer:SetFrameLevel(FMB.FRAME_LEVEL);
drawer:EnableMouse(true);
drawer:Hide();

MainButton.frame = mainFrame;
MainButton.logo = logo;
MainButton.drawer = drawer;

--##############################################################################
-- Styling (Default + ElvUI/Tukui friendly)
--##############################################################################

local function applyDefaultSkin ()
  local edgeInset = 4;
  local mainInset = 5;
  local r, g, b = FMB:GetPlayerColor();

  mainFrame:SetBackdrop({
    bgFile = "Interface/Tooltips/UI-Tooltip-Background",
    edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
    edgeSize = 18,
    insets = { left = mainInset, right = mainInset, top = mainInset, bottom = mainInset },
  });
  mainFrame:SetBackdropColor(0.10, 0.11, 0.14, 0.94);
  mainFrame:SetBackdropBorderColor(r, g, b, 1.0);

  drawer:SetBackdrop({
    bgFile = "Interface/Tooltips/UI-Tooltip-Background",
    edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
    edgeSize = 14,
    insets = { left = edgeInset, right = edgeInset, top = edgeInset, bottom = edgeInset },
  });
  drawer:SetBackdropColor(0.06, 0.07, 0.09, 0.94);
  drawer:SetBackdropBorderColor(0.65, 0.68, 0.75, 0.90);

  MainButton.normalBorderColor = { 0.65, 0.68, 0.75, 0.90 };
  MainButton.mainBorderColor = { r, g, b, 1.0 };

  if (FMB.Layout and FMB.Layout.SetEdgeOffsets) then
    FMB.Layout:SetEdgeOffsets(edgeInset, -2);
  end
end

local function applyFlatSkin (r, g, b)
  local edgeInset = 2;

  mainFrame:SetBackdrop({
    bgFile = "Interface/Buttons/WHITE8x8",
    edgeFile = "Interface/Buttons/WHITE8x8",
    edgeSize = 2,
    insets = { left = edgeInset, right = edgeInset, top = edgeInset, bottom = edgeInset },
  });
  mainFrame:SetBackdropColor(0.08, 0.08, 0.10, 0.92);
  mainFrame:SetBackdropBorderColor(r, g, b, 1);

  drawer:SetBackdrop({
    bgFile = "Interface/Buttons/WHITE8x8",
    edgeFile = "Interface/Buttons/WHITE8x8",
    edgeSize = 1,
    insets = { left = edgeInset, right = edgeInset, top = edgeInset, bottom = edgeInset },
  });
  drawer:SetBackdropColor(0.05, 0.05, 0.07, 0.92);
  drawer:SetBackdropBorderColor(0.25, 0.25, 0.28, 1);

  MainButton.normalBorderColor = { 0.25, 0.25, 0.28, 1 };
  MainButton.mainBorderColor = { r, g, b, 1 };

  if (FMB.Layout and FMB.Layout.SetEdgeOffsets) then
    FMB.Layout:SetEdgeOffsets(edgeInset, 2);
  end
end

local function initSkin ()
  if (_G.ElvUI or _G.Tukui) then
    local r, g, b = FMB:GetPlayerColor();
    applyFlatSkin(r, g, b);
  else
    applyDefaultSkin();
  end
end

function MainButton:SetReorderVisual (enabled)
  if (enabled) then
    drawer:SetBackdropBorderColor(1.0, 0.78, 0.15, 1.0);
    logo:SetVertexColor(1.0, 0.82, 0.25, 1.0);
  else
    local c = self.normalBorderColor or { 0.65, 0.68, 0.75, 0.90 };
    drawer:SetBackdropBorderColor(c[1], c[2], c[3], c[4]);
    logo:SetVertexColor(0.95, 0.96, 1.0, 1.0);
  end
end

--##############################################################################
-- Context Menu (Right-Click)
--##############################################################################

local contextMenu = CreateFrame("Frame", "ForeverMinimapButtonContextMenu", UIParent, backdropTemplate);
contextMenu:SetFrameStrata("DIALOG");
contextMenu:SetClampedToScreen(true);
contextMenu:EnableMouse(true);
contextMenu:Hide();

contextMenu:SetBackdrop({
  bgFile = "Interface/Tooltips/UI-Tooltip-Background",
  edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
  edgeSize = 12,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
});
contextMenu:SetBackdropColor(0.08, 0.09, 0.12, 0.97);
contextMenu:SetBackdropBorderColor(0.55, 0.60, 0.70, 1.0);

if (_G.UISpecialFrames) then
  tinsert(_G.UISpecialFrames, "ForeverMinimapButtonContextMenu");
end

local menuItems = {
  {
    label = function ()
      if (FMB.SortManager and FMB.SortManager:IsReorderMode()) then
        return "Exit Reorder Mode";
      end
      return "Reorder Icons (Drag)";
    end,
    onClick = function ()
      if (FMB.SortManager) then
        FMB.SortManager:ToggleReorderMode();
      end
    end,
  },
  {
    label = function () return "Open Sort Manager"; end,
    onClick = function ()
      if (FMB.SortManager) then
        FMB.SortManager:OpenWindow();
      end
    end,
  },
  {
    label = function () return "Settings"; end,
    onClick = function ()
      if (FMB.Settings) then
        FMB.Settings:Open();
      end
    end,
  },
  {
    label = function () return "Rescan Buttons"; end,
    onClick = function ()
      if (FMB.Collector) then
        local count = FMB.Collector:Scan();
        FMB:Print("Rescan complete (" .. tostring(count) .. " new button(s) found).");
      end
    end,
  },
};

local menuButtons = {};
local MENU_WIDTH = 172;
local ROW_HEIGHT = 22;

for idx, def in ipairs(menuItems) do
  local btn = CreateFrame("Button", nil, contextMenu);
  btn:SetSize(MENU_WIDTH - 12, ROW_HEIGHT);
  btn:SetPoint("TOPLEFT", contextMenu, "TOPLEFT", 6, -6 - (idx - 1) * ROW_HEIGHT);

  local hl = btn:CreateTexture(nil, "HIGHLIGHT");
  hl:SetAllPoints();
  hl:SetColorTexture(0.30, 0.55, 0.85, 0.35);

  local text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall");
  text:SetPoint("LEFT", btn, "LEFT", 6, 0);
  text:SetJustifyH("LEFT");
  btn.labelText = text;
  btn.def = def;

  btn:SetScript("OnClick", function ()
    contextMenu:Hide();
    def.onClick();
  end);

  tinsert(menuButtons, btn);
end

contextMenu:SetSize(MENU_WIDTH, 12 + #menuItems * ROW_HEIGHT);

local function isDescendant (parent, child)
  if (not parent or not child) then
    return false;
  end
  if (parent == child) then
    return true;
  end

  local cur = child.GetParent and child:GetParent();
  while (cur ~= nil) do
    if (cur == parent) then
      return true;
    end
    cur = cur.GetParent and cur:GetParent();
  end

  return false;
end

local function toggleContextMenu ()
  if (contextMenu:IsShown()) then
    contextMenu:Hide();
    return;
  end

  for _, btn in ipairs(menuButtons) do
    btn.labelText:SetText(btn.def.label());
  end

  contextMenu:ClearAllPoints();
  contextMenu:SetPoint("TOPLEFT", mainFrame, "BOTTOMLEFT", 0, -2);
  contextMenu:Show();
end

-- Close popup menu when clicking anywhere outside it (where supported)
pcall(function ()
  FMB:RegisterEvent("GLOBAL_MOUSE_DOWN", function ()
    if (not contextMenu:IsShown()) then
      return;
    end

    for _, focus in ipairs(FMB:GetMouseFociCompat()) do
      if (isDescendant(contextMenu, focus) or isDescendant(mainFrame, focus)) then
        return;
      end
    end

    contextMenu:Hide();
  end);
end);

--##############################################################################
-- Drawer Toggle, Moving & Auto-Close
--##############################################################################

function MainButton:ShowDrawer ()
  if (FMB.Collector) then
    FMB.Collector:Scan();
  end
  if (FMB.Layout) then
    FMB.Layout:Update();
  end
  if (FMB.db) then
    FMB.db.buttonsShown = true;
  end
  drawer:Show();
end

function MainButton:HideDrawer ()
  if (FMB.SortManager and FMB.SortManager:IsReorderMode()) then
    FMB.SortManager:SetReorderMode(false);
  end
  if (FMB.db) then
    FMB.db.buttonsShown = false;
  end
  drawer:Hide();
end

function MainButton:ToggleDrawer ()
  if (drawer:IsShown()) then
    self:HideDrawer();
  else
    self:ShowDrawer();
  end
end

local autoClosePending = false;

local function evaluateAutoClose ()
  autoClosePending = false;

  if (not FMB.db or not FMB.db.autoClose or not drawer:IsShown()) then
    return;
  end

  if (FMB.SortManager and FMB.SortManager:IsReorderMode()) then
    return;
  end

  if (contextMenu:IsShown()) then
    return;
  end

  for _, focus in ipairs(FMB:GetMouseFociCompat()) do
    if (isDescendant(drawer, focus) or isDescendant(mainFrame, focus)) then
      return;
    end
  end

  MainButton:HideDrawer();
end

function MainButton:CheckAutoClose ()
  if (not FMB.db or not FMB.db.autoClose or not drawer:IsShown()) then
    return;
  end

  if (not autoClosePending) then
    autoClosePending = true;
    executeAfter(0.08, evaluateAutoClose);
  end
end

local function stopMovingMainButton ()
  mainFrame:SetScript("OnMouseUp", nil);
  mainFrame:SetMovable(false);
  mainFrame:StopMovingOrSizing();

  if (FMB.db) then
    local point, _, relativePoint, x, y = mainFrame:GetPoint();
    FMB.db.position = {
      point = point or "CENTER",
      relativePoint = relativePoint or "CENTER",
      x = x or 0,
      y = y or 0,
    };
  end

  if (GameTooltip:IsOwned(mainFrame)) then
    GameTooltip:Hide();
  end
end

local function startMovingMainButton ()
  contextMenu:Hide();
  mainFrame:SetScript("OnMouseUp", stopMovingMainButton);
  mainFrame:SetMovable(true);
  mainFrame:StartMoving();
end

mainFrame:SetScript("OnMouseDown", function (_, button)
  if (button == "MiddleButton" or IsAltKeyDown()) then
    startMovingMainButton();
  elseif (button == "LeftButton") then
    contextMenu:Hide();
    MainButton:ToggleDrawer();
  elseif (button == "RightButton") then
    toggleContextMenu();
  end
end);

mainFrame:SetScript("OnEnter", function (self)
  if (not (FMB.SortManager and FMB.SortManager:IsReorderMode())) then
    logo:SetVertexColor(1.0, 0.90, 0.45, 1.0);
  end

  if (FMB.db and FMB.db.position == nil) then
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT");
    GameTooltip:SetText(FMB.ADDON_TITLE, 1, 1, 1);
    GameTooltip:AddLine("Left-Click: Toggle icon drawer", 0.85, 0.85, 0.85);
    GameTooltip:AddLine("Right-Click: Sort & Settings menu", 0.85, 0.85, 0.85);
    GameTooltip:AddLine("Middle-Drag or Alt+Drag: Move button", 0.35, 0.85, 1.0);
    GameTooltip:Show();
  end
end);

mainFrame:SetScript("OnLeave", function ()
  if (not (FMB.SortManager and FMB.SortManager:IsReorderMode())) then
    logo:SetVertexColor(0.95, 0.96, 1.0, 1.0);
  else
    logo:SetVertexColor(1.0, 0.82, 0.25, 1.0);
  end

  if (GameTooltip:IsOwned(mainFrame)) then
    GameTooltip:Hide();
  end

  MainButton:CheckAutoClose();
end);

drawer:SetScript("OnLeave", function ()
  MainButton:CheckAutoClose();
end);

function MainButton:ApplyScale ()
  if (FMB.db) then
    mainFrame:SetScale(FMB.db.scale or 1.0);
  end
end

function MainButton:ResetPosition ()
  mainFrame:ClearAllPoints();
  mainFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0);
  if (FMB.db) then
    FMB.db.position = nil;
  end
  FMB:Print("Main button position reset to screen center.");
end

--##############################################################################
-- Pet Battle Visibility
--##############################################################################

FMB:RegisterEvent("PET_BATTLE_OPENING_START", function ()
  mainFrame:Hide();
end);

FMB:RegisterEvent("PET_BATTLE_CLOSE", function ()
  mainFrame:Show();
end);

--##############################################################################
-- Startup Restoration
--##############################################################################

FMB:OnInit(function ()
  initSkin();
  MainButton:ApplyScale();

  if (type(FMB.db.position) == "table" and FMB.db.position.point) then
    local pos = FMB.db.position;
    mainFrame:ClearAllPoints();
    mainFrame:SetPoint(pos.point, UIParent, pos.relativePoint or pos.point, pos.x or 0, pos.y or 0);
  end

  if (FMB.db.buttonsShown == true) then
    drawer:Show();
  else
    drawer:Hide();
  end

  if (_G.C_PetBattles and type(_G.C_PetBattles.IsInBattle) == "function" and _G.C_PetBattles.IsInBattle()) then
    mainFrame:Hide();
  end

  if (FMB.Layout and FMB.Layout.Update) then
    FMB.Layout:Update();
  end
end);
