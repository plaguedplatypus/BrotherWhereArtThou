# Changelog

## 1.3.0

### Additions

- The **Log** tab in Barrows Loot groups drops by boss, shows your collection progress, and refreshes item counts when the game updates them.
- **Other drops** shows your recorded Barrows chest trophy count and keeps it when you clear loot history.

## 1.2.3

### Changes

- Moved the Barrows progress display and boss labels out of the shared UI library to keep Barrows-specific rendering with the plugin.
- Aligned the shared window, tooltip, drag, and scrollbar code with the other plugins while retaining the floating tracker controls and loot layouts.
- The slain tracker uses named game components to read and restore the built-in Barrows overlay across client updates.

## 1.2.2

### Changes

- The Linza KC setting now controls the floating tracker, and the Hub shows Linza KC below Barrows KC whenever she is unlocked.
- Removed the duplicate Linza KC readout from Settings.
- Removed the log message when enabling plugin.

### Additions

- The floating tracker has a backpack button for opening Barrows Loot.

## 1.2.1

### Changes

- Changed background sprites for the modal window.
- The floating slain tracker is on by default for characters without a saved setting.
- Changed the mound labels icons for Melee, Ranged, and Magic.
- Slain brothers use the Barrows tombstone icon on mound labels, even when combat style icons are hidden.
- Hovering mound labels use a compact native examine frame, with each name and icon centered together and “Tunnel” centered on its own line.

### Additions

- Sarcophagi show framed boss labels above the lids, with combat style icons, slain tombstones and strikethroughs, and a second line for the tunnel.
- Added an optional draggable Barrows tracker with a compact boss grid, name-width strikethroughs, slain counts and live Barrows KC.
- The floating tracker shows Linza KC beside Barrows KC when **Show Linza KC** is enabled.
- Added a per-character Window transparency slider that fades the tracker’s background and stone trim while keeping boss status and counters visible.
- Barrows Loot saves reward values from both chest layouts using the game’s named labels and totals them in Combined.

### Fixes

- Removed square markers from the Plugin Hub boss list and fitted slain strikes and tunnel highlights to the names.

## 1.2.0

### Changes

- The Plugin Hub dock, Settings, and Barrows Loot window now use RuneScape's built-in UI. PrettyUI is no longer required.
- Barrows Loot uses a light, warm bronze tint on RuneScape's stone window border, with a dark textured background and inventory slots. Both loot tabs show up to five slots per row.
- Reorganized the plugin so Barrows tracking, loot history, and tunnel routes can be maintained independently of the interface.
- Barrows Loot has a larger resize grip, marked by a diagonal RuneScape arrow over the bottom-right corner.
- Loot tooltips anchor to their scrolled rows, and run headings show a two-column list with slain bosses crossed out.

### Additions

- Added icon for the Plugin Hub ribbon.

### Fixes

- Fixed an error on reload or when opening the plugin from the Plugin Hub that could prevent the Barrows overview from appearing.

## 1.1.3

- Removed the Hide Plugin Ribbon button from the Plugin Hub dock.
- Migrated the dock and loot window to PrettyUI 1.3.0 with automatic component IDs.
- Fixed repeated quest and loot hovers and cleared boss details when leaving a run heading.
- Kept the loot window movable and resizable while the game interface is locked.

## 1.1.2

- Moved the dock, account saves, run tracking, and chest capture into dedicated modules.
- Shared the boss catalog across the dock, loot history, and mound overlays.
