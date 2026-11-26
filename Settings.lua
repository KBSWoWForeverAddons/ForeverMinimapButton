local _, FMB = ...;

local CreateFrame = _G.CreateFrame;
local format = _G.format;

local SettingsModule = {};
FMB.Settings = SettingsModule;

local category = nil;
local registeredSettings = {};
local isRefreshing = false;

local function registerModernSettings ()
  local BlizzardSettings = _G.Settings;
  local SliderLabels = _G.MinimalSliderWithSteppersMixin and _G.MinimalSliderWithSteppersMixin.Label;
  local CreateButtonInit = _G.CreateSettingsButtonInitializer;

  local cat, layout = BlizzardSettings.RegisterVerticalLayoutCategory(FMB.ADDON_TITLE);
  category = cat;

  local function registerSetting (key, defaultValue, name, onChanged)
    local variable = FMB.ADDON_NAME .. "_" .. key;
    local setting = BlizzardSettings.RegisterAddOnSetting(
      cat,
      variable,
      key,
      FMB.db,
      type(defaultValue),
      name,
      defaultValue
    );

    registeredSettings[key] = setting;

    if (onChanged) then
      setting:SetValueChangedCallback(function (_, value)
        if (isRefreshing) then
          return;
        end
        onChanged(value);
      end);
    end

    return setting;
  end

  local function registerDropdown (key, defaultValue, name, optionsGetter, tooltip, onChanged)
    local setting = registerSetting(key, defaultValue, name, onChanged);
    BlizzardSettings.CreateDropdown(cat, setting, optionsGetter, tooltip);
  end

  local function registerCheckbox (key, defaultValue, name, tooltip, onChanged)
    local setting = registerSetting(key, defaultValue, name, onChanged);
    BlizzardSettings.CreateCheckbox(cat, setting, tooltip);
  end

  local function registerSlider (key, defaultValue, name, opts)
    local setting = registerSetting(key, defaultValue, name, opts.onChanged);
    local sliderOptions = BlizzardSettings.CreateSliderOptions(opts.min, opts.max, opts.step or 1);

    if (SliderLabels and SliderLabels.Right) then
      if (opts.formatter) then
        sliderOptions:SetLabelFormatter(SliderLabels.Right, opts.formatter);
      else
        sliderOptions:SetLabelFormatter(SliderLabels.Right);
      end
    end

    BlizzardSettings.CreateSlider(cat, setting, sliderOptions, opts.tooltip);
  end

  local function registerActionButton (name, onClick, tooltip)
    if (type(CreateButtonInit) == "function" and layout and layout.AddInitializer) then
      local init = CreateButtonInit(name, name, onClick, tooltip, false);
      layout:AddInitializer(init);
    end
  end

  -- Sort Mode
  registerDropdown("sortMode", "manual", "Icon Sort Mode", function ()
    local container = BlizzardSettings.CreateControlTextContainer();
    container:Add("manual", "Manual (Custom Order)");
    container:Add("alpha", "Alphabetical (A-Z)");
    container:Add("alpha_desc", "Reverse Alphabetical (Z-A)");
    return container:GetData();
  end, "Choose how collected minimap icons are ordered.", function (value)
    if (FMB.Sorter) then
      FMB.Sorter:SetSortMode(value);
    end
  end);

  -- Preserve Empty Slots
  registerCheckbox(
    "preserveEmptySlots",
    true,
    "Preserve empty slots for hidden icons",
    "Keep grid slots reserved when an addon hides its icon so neighboring icons never shift positions.",
    function ()
      if (FMB.Layout) then
        FMB.Layout:Update();
      end
      if (FMB.SortManager) then
        FMB.SortManager:Refresh();
      end
    end
  );

  -- Growth Direction
  registerDropdown("direction", "leftdown", "Growth Layout", function ()
    local container = BlizzardSettings.CreateControlTextContainer();
    container:Add("leftdown", "Left > Down");
    container:Add("leftup", "Left > Up");
    container:Add("downleft", "Down > Left");
    container:Add("downright", "Down > Right");
    container:Add("rightdown", "Right > Down");
    container:Add("rightup", "Right > Up");
    container:Add("upleft", "Up > Left");
    container:Add("upright", "Up > Right");
    return container:GetData();
  end, "Set the direction collected icons grow out from the main button.", function (value)
    if (FMB.Layout) then
      FMB.Layout:SetDirection(value);
    end
  end);

  -- Buttons Per Row
  registerSlider("buttonsPerRow", 5, "Buttons Per Row", {
    min = 1,
    max = 30,
    step = 1,
    tooltip = "Maximum number of icons placed per row (or per column in vertical layouts).",
    onChanged = function ()
      if (FMB.Layout) then
        FMB.Layout:Update();
      end
    end,
  });

  -- Main Button Scale
  registerSlider("scale", 1.0, "Main Button Scale", {
    min = 0.5,
    max = 3.0,
    step = 0.1,
    tooltip = "Scale of the main Forever Minimap Button.",
    formatter = function (value)
      return format("%.1fx", value);
    end,
    onChanged = function ()
      if (FMB.MainButton) then
        FMB.MainButton:ApplyScale();
      end
    end,
  });

  -- Collected Button Scale
  registerSlider("buttonScale", 1.0, "Collected Icon Scale", {
    min = 0.5,
    max = 3.0,
    step = 0.1,
    tooltip = "Scale of the collected minimap icons inside the drawer.",
    formatter = function (value)
      return format("%.1fx", value);
    end,
    onChanged = function ()
      if (FMB.Collector) then
        FMB.Collector:ApplyButtonScale();
      end
    end,
  });

  -- Icon Spacing
  registerSlider("spacing", 2, "Icon Spacing", {
    min = 0,
    max = 12,
    step = 1,
    tooltip = "Pixel spacing between collected icons inside the drawer.",
    onChanged = function ()
      if (FMB.Layout) then
        FMB.Layout:Update();
      end
    end,
  });

  -- Auto Close
  registerCheckbox(
    "autoClose",
    false,
    "Auto-close drawer on mouse leave",
    "Automatically closes the icon drawer when your cursor moves away.",
    function (value)
      if (value and FMB.MainButton) then
        FMB.MainButton:HideDrawer();
      end
    end
  );

  -- Hide Addon Compartment
  if (FMB.hasCompartment) then
    registerCheckbox(
      "hideCompartment",
      false,
      "Hide Blizzard addon compartment button",
      "Hides Blizzard's built-in addon compartment frame next to the minimap.",
      function ()
        FMB:UpdateCompartmentVisibility();
      end
    );
  end

  -- Action Buttons
  registerActionButton("Open Sort Manager", function ()
    if (FMB.SortManager) then
      FMB.SortManager:OpenWindow();
    end
  end, "Open the Sort Manager window to reorder icons with Up/Down buttons.");

  registerActionButton("Toggle In-Place Reorder Mode", function ()
    if (FMB.SortManager) then
      FMB.SortManager:ToggleReorderMode();
    end
  end, "Enter drag-and-drop mode directly on the icon drawer.");

  registerActionButton("Reset Main Button Position", function ()
    if (FMB.MainButton) then
      FMB.MainButton:ResetPosition();
    end
  end, "Move the main button back to the center of the screen.");

  BlizzardSettings.RegisterAddOnCategory(cat);
end

local legacyPanel = nil;

local function registerLegacyPanel ()
  if (type(_G.InterfaceOptions_AddCategory) ~= "function") then
    return;
  end

  local panel = CreateFrame("Frame", "ForeverMinimapButtonLegacyOptions");
  panel.name = FMB.ADDON_TITLE;

  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge");
  title:SetPoint("TOPLEFT", 16, -16);
  title:SetText(FMB.ADDON_TITLE);

  local openSortBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate");
  openSortBtn:SetSize(160, 24);
  openSortBtn:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -16);
  openSortBtn:SetText("Open Sort Manager");
  openSortBtn:SetScript("OnClick", function ()
    if (FMB.SortManager) then
      FMB.SortManager:OpenWindow();
    end
  end);

  local reorderBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate");
  reorderBtn:SetSize(180, 24);
  reorderBtn:SetPoint("LEFT", openSortBtn, "RIGHT", 10, 0);
  reorderBtn:SetText("Toggle In-Place Reorder");
  reorderBtn:SetScript("OnClick", function ()
    if (FMB.SortManager) then
      FMB.SortManager:ToggleReorderMode();
    end
  end);

  _G.InterfaceOptions_AddCategory(panel);
  legacyPanel = panel;
end

function SettingsModule:RefreshUI ()
  if (not FMB.db or next(registeredSettings) == nil) then
    return;
  end

  isRefreshing = true;
  for key, setting in pairs(registeredSettings) do
    if (FMB.db[key] ~= nil and type(setting.SetValue) == "function") then
      setting:SetValue(FMB.db[key]);
    end
  end
  isRefreshing = false;
end

function SettingsModule:Open ()
  if (category and _G.Settings and type(_G.Settings.OpenToCategory) == "function") then
    _G.Settings.OpenToCategory(category:GetID());
  elseif (legacyPanel and type(_G.InterfaceOptionsFrame_OpenToCategory) == "function") then
    _G.InterfaceOptionsFrame_OpenToCategory(legacyPanel);
    _G.InterfaceOptionsFrame_OpenToCategory(legacyPanel);
  elseif (FMB.SortManager) then
    FMB.SortManager:OpenWindow();
  end
end

FMB:OnInit(function ()
  if (_G.Settings and type(_G.Settings.RegisterVerticalLayoutCategory) == "function") then
    registerModernSettings();
  else
    registerLegacyPanel();
  end
end);
