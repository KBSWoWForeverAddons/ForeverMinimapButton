# Changelog

## [v1.1.0] - 2026-11-29

### Added
- Live **Remove to Minimap / Restore to Drawer** support without requiring `/reload`:
  - Click **Remove** in the Sort Manager window (`/fmb order`) to detach an icon and return it directly to the minimap edge.
  - **Shift + Right-Click** any slot tile in In-Place Reorder Mode (`/fmb sort`) to return that icon to the minimap.
  - Added `/fmb remove <name>` and `/fmb restore <name>` slash commands (matching friendly name or frame ID).
  - Added a **Kept on Minimap** section in the Sort Manager window with one-click **Collect** buttons to bring removed icons back into the drawer.
- Larger square main button (`44×44` default) with a thicker outer border and scaled Menu Key icon.

### Changed
- Prevented buttons returned to the minimap from triggering drawer auto-close on hover leave, and avoided duplicating button hooks across release/re-collect cycles.

## [v1.0.0] - 2026-11-26

### Added
- Initial release of **Forever Minimap Button**.
- Automatic collection of `LibDBIcon-1.0`, `LibMapButton-1.1`, whitelisted frames, and standard minimap buttons (ignoring Blizzard secure frames and map pins).
- Persistent **Manual (Custom Order)**, **Alphabetical (A–Z)**, and **Reverse Alphabetical (Z–A)** sort modes, sorting late-loading buttons immediately.
- **In-Place Drag Mode** (`/fmb sort`) to drag and drop icons directly on the drawer without accidentally clicking them.
- **Sort Manager Window** (`/fmb order`) with Up/Down slot controls, A–Z / Z–A sorting, and Ignore buttons.
- **Preserve empty slots for hidden icons** option (enabled by default) so hidden icons keep their reserved grid slots without shifting neighbors.
- 8 growth directions, configurable buttons per row, icon spacing, independent main button and icon scaling, auto-close drawer, pet battle hiding, ElvUI/Tukui flat styling, and Context Menu key icon.
