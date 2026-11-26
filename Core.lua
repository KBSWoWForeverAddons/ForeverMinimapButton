local addonName, FMB = ...;
_G.ForeverMinimapButton = FMB;

local CreateFrame = _G.CreateFrame;
local UnitClass = _G.UnitClass;
local RAID_CLASS_COLORS = _G.RAID_CLASS_COLORS;
local C_ClassColor = _G.C_ClassColor;
local GetMouseFoci = _G.GetMouseFoci;
local GetMouseFocus = _G.GetMouseFocus;
local strlower = _G.strlower;
local strtrim = _G.strtrim or function (s) return s:match("^%s*(.-)%s*$"); end;
local tinsert = _G.tinsert;

FMB.ADDON_NAME = addonName;
FMB.ADDON_TITLE = "Forever Minimap Button";
FMB.ICON_TEXTURE = "Interface\\AddOns\\" .. addonName .. "\\Media\\MenuKey.tga";
FMB.FRAME_STRATA = "MEDIUM";
FMB.FRAME_LEVEL = 7;
FMB.MAINBUTTON_MIN_SIZE = 38;
FMB.MAINBUTTON_MAX_SIZE = 56;
FMB.MAINBUTTON_DEFAULT_SIZE = 44;
FMB.LOGO_SIZE = 28;

local DEFAULTS = {
  direction = "leftdown",
  buttonsPerRow = 5,
  scale = 1.0,
  buttonScale = 1.0,
  spacing = 2,
  autoClose = false,
  preserveEmptySlots = true,
  sortMode = "manual",
  customOrder = {},
  whitelist = {
    ZygorGuidesViewerMapIcon = true,
    TrinketMenu_IconFrame = true,
    CodexBrowserIcon = true,
  },
  blacklist = {},
  position = nil,
  buttonsShown = false,
  hideCompartment = false,
};

local VALID_SORT_MODES = {
  manual = true,
  alpha = true,
  alpha_desc = true,
};

local function copyTable (src)
  local dst = {};

  for k, v in pairs(src) do
    if (type(v) == "table") then
      dst[k] = copyTable(v);
    else
      dst[k] = v;
    end
  end

  return dst;
end

local function mergeDefaults (target, defaults)
  for k, v in pairs(defaults) do
    if (type(v) == "table") then
      if (type(target[k]) ~= "table") then
        target[k] = copyTable(v);
      end
    elseif (type(target[k]) ~= type(v)) then
      target[k] = v;
    end
  end
end

--##############################################################################
-- Event Dispatcher & Lifecycle Callbacks
--##############################################################################

local eventFrame = CreateFrame("Frame");
local eventCallbacks = {};
local initCallbacks = {};
local isDatabaseReady = false;

function FMB:RegisterEvent (event, callback)
  if (eventCallbacks[event] == nil) then
    eventCallbacks[event] = {};
    eventFrame:RegisterEvent(event);
  end

  eventCallbacks[event][callback] = true;
end

function FMB:UnregisterEvent (event, callback)
  local list = eventCallbacks[event];
  if (list == nil) then
    return;
  end

  list[callback] = nil;

  if (next(list) == nil) then
    eventCallbacks[event] = nil;
    eventFrame:UnregisterEvent(event);
  end
end

eventFrame:SetScript("OnEvent", function (_, event, ...)
  local list = eventCallbacks[event];
  if (list == nil) then
    return;
  end

  -- Snapshot keys so callbacks can safely unregister during dispatch
  local snapshot = {};
  for cb in pairs(list) do
    tinsert(snapshot, cb);
  end

  for _, cb in ipairs(snapshot) do
    if (list[cb] and cb(...) == true) then
      FMB:UnregisterEvent(event, cb);
    end
  end
end);

--- Register a callback to run once ForeverMinimapButtonDB is initialized.
function FMB:OnInit (callback)
  if (isDatabaseReady) then
    callback();
  else
    tinsert(initCallbacks, callback);
  end
end

--##############################################################################
-- Utilities
--##############################################################################

function FMB:Print (msg)
  print("|cff33ccffForever Minimap Button:|r " .. tostring(msg));
end

function FMB:GetMouseFociCompat ()
  if (type(GetMouseFoci) == "function") then
    return GetMouseFoci();
  end

  if (type(GetMouseFocus) == "function") then
    local focus = GetMouseFocus();
    if (focus ~= nil) then
      return { focus };
    end
  end

  return {};
end

function FMB:GetPlayerColor ()
  local _, className = UnitClass("player");
  if (className) then
    if (C_ClassColor and C_ClassColor.GetClassColor) then
      local color = C_ClassColor.GetClassColor(className);
      if (color) then
        return color:GetRGB();
      end
    end

    if (RAID_CLASS_COLORS and RAID_CLASS_COLORS[className]) then
      local color = RAID_CLASS_COLORS[className];
      return color.r, color.g, color.b, 1;
    end
  end

  return 0.25, 0.58, 0.95, 1;
end

function FMB:GetFrameName (frame)
  if (type(frame) == "table" and type(frame.GetName) == "function") then
    local name = frame:GetName();
    if (type(name) == "string" and name ~= "") then
      return name;
    end
  end

  return nil;
end

function FMB:GetFriendlyName (button, id)
  local label = nil;

  if (type(button) == "table") then
    if (type(button.dataObject) == "table" and type(button.dataObject.label) == "string" and button.dataObject.label ~= "") then
      label = button.dataObject.label;
    end
  end

  if (not label) then
    label = id or "Unknown Button";
    label = label:gsub("^LibDBIcon10_", "");
    label = label:gsub("^LDBI:", "");
    label = label:gsub("^LMB:", "");
    label = label:gsub("MinimapButton$", "");
    label = label:gsub("MinimapFrame$", "");
    label = label:gsub("MinimapIcon$", "");
    label = strtrim(label);
    if (label == "") then
      label = id or "Unknown Button";
    end
  end

  return label;
end

local function isValidTextureValue (tex)
  return (type(tex) == "string" and tex ~= "") or (type(tex) == "number" and tex > 0);
end

function FMB:GetButtonTexture (button)
  if (type(button) ~= "table") then
    return "Interface\\Icons\\INV_Misc_QuestionMark";
  end

  local candidates = {
    button.icon,
    button.Icon,
    button.texture,
    button.Texture,
  };

  for _, region in ipairs(candidates) do
    if (type(region) == "table" and type(region.GetTexture) == "function") then
      local tex = region:GetTexture();
      if (isValidTextureValue(tex)) then
        local coords = nil;
        if (type(region.GetTexCoord) == "function") then
          local ulx, uly, _, _, _, _, lrx, lry = region:GetTexCoord();
          if (ulx and uly and lrx and lry) then
            coords = { ulx, lrx, uly, lry };
          end
        end
        return tex, coords;
      end
    end
  end

  if (type(button.GetNormalTexture) == "function") then
    local normalTex = button:GetNormalTexture();
    if (normalTex and type(normalTex.GetTexture) == "function") then
      local tex = normalTex:GetTexture();
      if (isValidTextureValue(tex)) then
        return tex, nil;
      end
    end
  end

  if (type(button.GetRegions) == "function") then
    local fallbackTex = nil;
    for _, region in ipairs({ button:GetRegions() }) do
      if (type(region) == "table" and type(region.IsObjectType) == "function" and region:IsObjectType("Texture")) then
        local tex = region:GetTexture();
        if (isValidTextureValue(tex)) then
          local texStr = type(tex) == "string" and strlower(tex) or "";
          if (not texStr:find("trackingborder") and not texStr:find("minimap%-trackingborder") and not texStr:find("highlight")) then
            return tex, nil;
          end
          if (not fallbackTex) then
            fallbackTex = tex;
          end
        end
      end
    end

    if (fallbackTex) then
      return fallbackTex, nil;
    end
  end

  return "Interface\\Icons\\INV_Misc_QuestionMark", nil;
end

--##############################################################################
-- Addon Compartment Support (Retail / Supported Clients)
--##############################################################################

local compartmentFrame = _G.AddonCompartmentFrame;
FMB.hasCompartment = (compartmentFrame ~= nil);

function FMB:UpdateCompartmentVisibility ()
  if (not compartmentFrame or not FMB.db) then
    return;
  end

  if (FMB.db.hideCompartment) then
    compartmentFrame:Hide();
  else
    compartmentFrame:Show();
  end
end

local function initAddonCompartment ()
  if (not compartmentFrame) then
    return;
  end

  compartmentFrame:HookScript("OnShow", function (self)
    if (FMB.db and FMB.db.hideCompartment) then
      self:Hide();
    end
  end);
end

--##############################################################################
-- Initialization
--##############################################################################

FMB:RegisterEvent("ADDON_LOADED", function (loadedAddon)
  if (loadedAddon ~= addonName) then
    return;
  end

  if (type(_G.ForeverMinimapButtonDB) ~= "table") then
    _G.ForeverMinimapButtonDB = {};
  end

  local db = _G.ForeverMinimapButtonDB;
  mergeDefaults(db, DEFAULTS);

  if (not VALID_SORT_MODES[db.sortMode]) then
    db.sortMode = "manual";
  end

  if (db.buttonsPerRow < 1) then
    db.buttonsPerRow = 1;
  elseif (db.buttonsPerRow > 50) then
    db.buttonsPerRow = 50;
  end

  if (db.scale <= 0) then
    db.scale = 1.0;
  end

  if (db.buttonScale <= 0) then
    db.buttonScale = 1.0;
  end

  if (db.spacing < 0) then
    db.spacing = 0;
  end

  FMB.db = db;
  isDatabaseReady = true;

  initAddonCompartment();
  FMB:UpdateCompartmentVisibility();

  for _, cb in ipairs(initCallbacks) do
    cb();
  end
  initCallbacks = {};

  return true;
end);
