# Changelog

## 0.4.0

- Added an optional global shortcut in **Settings → Shortcuts** for isolating and restoring windows, including support for all four Hyperkey modifiers.
- Added shortcut conflict feedback and display in the menu bar context menu.
- Added acknowledgements and licence links for KeyboardShortcuts and Sparkle in **About Isolate**.

## 0.3.0

- Added **Check for Updates…** and an Updates tab with Sparkle’s native update interface and automatic-update preferences.
- Added signed update ZIPs, signed release notes and feeds, and release automation for a separate public downloads repository.
- Updates wait for window restoration before Isolate quits.

## 0.2.0

- Added a native Settings window with General and Permissions tabs, a Launch at Login toggle, and ⌘, while Isolate is active.
- Added first-launch permission guidance, live grant status, and recovery from missing or revoked access.
- Matched permission names and setup steps to macOS, including a draggable app icon on systems that accept it and requesting-app selection on macOS 27.3 and later.
- Added a restart action for permission changes that require relaunching Isolate. An active isolation session can restart after its windows have been restored.

## 0.1.0

- First release with window isolation and restoration, Launch at Login, and Universal DMG and ZIP installers.
