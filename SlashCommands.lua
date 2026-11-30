local _, FMB = ...;

local strlower = _G.strlower;
local strsplit = _G.strsplit;
local strtrim = _G.strtrim or function (s) return s:match("^%s*(.-)%s*$"); end;

local function printHelp ()
  FMB:Print("Available commands (/fmb or /foreverminimapbutton):");
  print("  |cffffff00/fmb config|r - Open settings");
  print("  |cffffff00/fmb sort|r - Toggle in-place drag-and-drop reorder mode");
  print("  |cffffff00/fmb order|r - Open Sort Manager list window");
  print("  |cffffff00/fmb list|r - List collected, included, and ignored buttons");
  print("  |cffffff00/fmb include <name>|r - Manually include a minimap button");
  print("  |cffffff00/fmb uninclude <name>|r - Remove a button from include list");
  print("  |cffffff00/fmb remove <name>|r - Remove a button and keep it stuck to the minimap (alias: ignore)");
  print("  |cffffff00/fmb restore <name>|r - Pull a removed button back into the drawer (alias: unignore)");
  print("  |cffffff00/fmb reset|r - Reset main button to screen center");
end

local function handleList ()
  local rawEntries = FMB.Collector and FMB.Collector:GetEntries() or {};
  local ordered = FMB.Sorter and FMB.Sorter:GetOrderedEntries(rawEntries) or rawEntries;

  if (#ordered > 0) then
    FMB:Print("Collected buttons (" .. #ordered .. "):");
    for i, entry in ipairs(ordered) do
      local status = entry.shown and "" or " |cff888888(hidden)|r";
      print(string.format("  #%d %s |cffaaaaaa[%s]|r%s", i, entry.name, entry.id, status));
    end
  else
    FMB:Print("No minimap buttons currently collected.");
  end

  if (FMB.db and next(FMB.db.whitelist) ~= nil) then
    FMB:Print("Manually included buttons:");
    for name in pairs(FMB.db.whitelist) do
      print("  " .. tostring(name));
    end
  end

  if (FMB.db and next(FMB.db.blacklist) ~= nil) then
    FMB:Print("Kept on minimap (removed):");
    for name in pairs(FMB.db.blacklist) do
      print("  " .. tostring(name));
    end
  end
end

local function handleInclude (target)
  if (not target or target == "") then
    FMB:Print("Usage: /fmb include <frameName>");
    return;
  end

  local matches, path, keys = FMB.Collector:SearchButtonByName(target);
  if (#matches == 0) then
    FMB:Print("No global frame found matching \"" .. target .. "\".");
    return;
  end

  if (#matches > 1) then
    FMB:Print("Multiple frames matched \"" .. target .. "\" (use a more specific name):");
    for _, fullPath in ipairs(FMB.Collector:GetFoundButtonPaths(path, keys)) do
      print("  " .. fullPath);
    end
    return;
  end

  if (not FMB.Collector:IsValidFrame(matches[1])) then
    FMB:Print("\"" .. tostring(path) .. "\" is not a valid UI frame.");
    return;
  end

  FMB.Collector:AddToWhitelist(path);
  FMB:Print("Included \"" .. path .. "\".");
end

local function handleUninclude (target)
  if (not target or target == "") then
    FMB:Print("Usage: /fmb uninclude <frameName>");
    return;
  end

  if (FMB.Collector:RemoveFromWhitelist(target)) then
    FMB:Print("Removed \"" .. target .. "\" from include list. Run /reload to restore it to the minimap.");
  else
    FMB:Print("\"" .. target .. "\" is not on the include list.");
  end
end

local function handleIgnore (target)
  if (not target or target == "") then
    FMB:Print("Usage: /fmb remove <buttonName or frameName>");
    return;
  end

  local ok, releasedLive, label = FMB.Collector:AddToBlacklist(target);
  if (ok and releasedLive) then
    FMB:Print("Returned \"" .. tostring(label) .. "\" to the minimap.");
  elseif (ok) then
    FMB:Print("Marked \"" .. tostring(label) .. "\" to stay on the minimap.");
  end
end

local function handleUnignore (target)
  if (not target or target == "") then
    FMB:Print("Usage: /fmb restore <buttonName or frameName>");
    return;
  end

  local ok, matchedKey = FMB.Collector:RemoveFromBlacklist(target);
  if (ok) then
    FMB:Print("Restored \"" .. tostring(matchedKey) .. "\" back to Forever Minimap Button.");
  else
    FMB:Print("\"" .. target .. "\" is not currently kept on the minimap.");
  end
end

local function slashHandler (msg)
  local trimmed = strtrim(msg or "");
  if (trimmed == "") then
    printHelp();
    return;
  end

  local cmd, arg = strsplit(" ", trimmed, 2);
  cmd = strlower(cmd or "");
  arg = strtrim(arg or "");

  if (cmd == "config" or cmd == "settings" or cmd == "options") then
    if (FMB.Settings) then
      FMB.Settings:Open();
    end
  elseif (cmd == "sort") then
    if (FMB.SortManager) then
      FMB.SortManager:ToggleReorderMode();
    end
  elseif (cmd == "order") then
    if (FMB.SortManager) then
      FMB.SortManager:ToggleWindow();
    end
  elseif (cmd == "list") then
    handleList();
  elseif (cmd == "include") then
    handleInclude(arg);
  elseif (cmd == "uninclude") then
    handleUninclude(arg);
  elseif (cmd == "ignore" or cmd == "remove") then
    handleIgnore(arg);
  elseif (cmd == "unignore" or cmd == "restore") then
    handleUnignore(arg);
  elseif (cmd == "reset") then
    if (FMB.MainButton) then
      FMB.MainButton:ResetPosition();
    end
  else
    printHelp();
  end
end

_G.SLASH_FOREVERMINIMAPBUTTON1 = "/fmb";
_G.SLASH_FOREVERMINIMAPBUTTON2 = "/foreverminimapbutton";
_G.SlashCmdList["FOREVERMINIMAPBUTTON"] = slashHandler;
