# Changelog

## 1.2.1

### Changes

- Changed background sprites for the modal window.

### Additions

- The shared legacy and stone modal frames support titleless windows and an optional close button. The titleless stone frame uses mirrored top corners, matching horizontal trim, and adjusted corner and side cap sizing.
- The shared modal can keep a child dialog above its parent and block input to that parent while the dialog is open.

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
