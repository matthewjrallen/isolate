Isolate is a native macOS menu bar utility. Click the viewfinder to keep the focused window and minimise other eligible windows. Click again to restore them. The right-click menu includes Launch at Login, About Isolate, and Quit.

This Universal build supports Apple silicon and Intel Macs running macOS 15 or later.

### What’s new in 0.2.0

- Open **Settings…** from the menu bar, or press **⌘,** while Isolate is active. The General tab includes Launch at Login.
- The Permissions tab shows live access status, opens System Settings, and offers the running app bundle for dragging on supported versions.
- Setup adapts to Accessibility on macOS 15–26, Device Control and Data Access on 27.0–27.2, and requesting-app selection under System & App Protection Override on 27.3 and later.

### Install from Finder

- **DMG** — Open it and drag Isolate onto the Applications shortcut. Eject the image, then open Isolate from Applications.
- **ZIP** — Double-click to extract it, move Isolate.app to Applications, then open it.
- **First launch** — This build uses ad hoc signing. If macOS blocks it as unidentified, review the warning. If you trust this release, use **System Settings → Privacy & Security → Open Anyway** for Isolate and confirm. [Apple’s Gatekeeper instructions](https://support.apple.com/en-gb/102445)
- **Permissions** — Follow the instructions in **Isolate Settings → Permissions** to allow window management, then retry. The tab opens on first launch if access is missing.

`SHA256SUMS.txt` contains the SHA-256 hash for each download.
