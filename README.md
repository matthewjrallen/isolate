# Isolate

[**Download the latest release**](https://github.com/matthewjrallen/isolate/releases/latest)

Isolate is a native macOS menu bar utility. Click its viewfinder icon to keep the focused window and temporarily minimise other eligible windows, including windows from the same app. Click again to restore them. Isolate runs offline and keeps window references in memory for the duration of the session.

## Install from Finder

Isolate runs on **macOS 15 or later** on Apple silicon and Intel Macs. The Universal downloads are standalone apps for both architectures. Use a GitHub account with access to this private repository to download them.

### DMG

1. Download the `.dmg` asset and double-click it. If its window doesn’t open automatically, select **Isolate** in the Finder sidebar.
2. Drag **Isolate** onto the **Applications** shortcut and eject the disk image.
3. Open **Isolate** from **Applications**. Its viewfinder appears in your menu bar.

### ZIP

1. Download the `.zip` asset and double-click it to extract `Isolate.app`.
2. Drag the extracted app into **Applications**, then open it from there.

### First launch

Isolate releases use ad hoc signing and are distributed without Apple notarisation. Gatekeeper may block the first launch as an unidentified app. If you trust the release and macOS offers **Open Anyway**, go to **System Settings → Privacy & Security**, choose **Open Anyway** for Isolate, and confirm. A managed Mac may restrict this option. [Apple’s Gatekeeper instructions](https://support.apple.com/en-gb/102445)

### Update or uninstall

- **Update** — Choose **Quit Isolate** from its right-click menu so it can restore any affected windows. Install the latest copy in the same Applications folder and choose **Replace** in Finder. If macOS asks for permission again, use **Isolate Settings → Permissions** to approve the new copy.
- **Uninstall** — Turn off **Launch at Login** and choose **Quit Isolate**. Move Isolate from Applications to the Bin and remove its entry from the permission pane listed below.

## Use Isolate

1. Focus an app window and left-click the viewfinder in the menu bar. The centre dot indicates that Isolate is active.
2. Left-click again to restore the windows Isolate minimised. A window opened while isolation is active stays available.
3. Right-click the icon and choose **Settings…** to configure **Launch at Login** or check **Permissions**. Press **⌘,** while Isolate is active to reopen Settings. The right-click menu also lets you toggle isolation, check **About Isolate**, and quit. A dash next to **Launch at Login** means macOS needs approval in **System Settings → General → Login Items**. [Apple’s Service Management documentation](https://developer.apple.com/documentation/servicemanagement/smappservice)

### Allow window management

On first launch without permission, Isolate opens **Settings → Permissions** once. You can close the window and grant access later. Attempting isolation without access reopens the tab. Use the button there to open the permission pane under **System Settings → Privacy & Security**.

| macOS | Permission pane | How to allow Isolate |
| --- | --- | --- |
| 15 through 26 | Accessibility | Turn on Isolate if it’s listed. Otherwise drag its icon from Isolate Settings into the list, or add the installed app with **+**. |
| 27.0 through 27.2 | Device Control and Data Access | Turn on Isolate if it’s listed. Otherwise drag its icon into the list, or add the installed app with **+**. |
| 27.3 and later | System & App Protection Override | Select Isolate from the list of requesting apps. If macOS offers **Choose Apps**, select only the apps you want Isolate to manage. |

**Show in Finder** reveals the running copy for manual setup on versions that accept adding an app bundle. On macOS 27.3 and later, the first click requests access through macOS and opens **Privacy & Security**. If the approval view doesn’t open, select **System & App Protection Override** there. Use **Request Access Again** if Isolate is missing from the requesting-app list. Apple describes the separate Accessibility category as intended for assistive technologies, so Isolate directs window-management setup to the app-control category. [Apple’s permission split announcement](https://developer.apple.com/news/?id=oqng0zjk), [Apple Developer Technical Support](https://developer.apple.com/forums/thread/857997), [Apple’s guide to per-app access](https://support.apple.com/en-us/149699)

The tab checks `AXIsProcessTrusted()` when it opens, when apps switch, and once a second while the Permissions tab is open. After the indicator says **Granted**, focus the window you want to keep and click Isolate again. If access is enabled in System Settings but the status stays unchanged, use **Restart Isolate**. Isolate keeps running if it has windows it still needs to restore. If access is managed by your organisation, ask the administrator for help. [Apple’s trust API](https://developer.apple.com/documentation/applicationservices/1460720-axisprocesstrusted)

## Project structure

| Path | Responsibility |
| --- | --- |
| `Sources/Isolate/Application` | App lifecycle, operation coordination and restore on quit |
| `Sources/Isolate/MenuBar`, `Sources/Isolate/Views` | Native status item, context menu and About panel |
| `Sources/Isolate/Permissions`, `Sources/Isolate/Preferences` | Version-aware permission guidance, local preferences and Launch at Login |
| `Sources/Isolate/WindowManagement` | Window discovery, Accessibility calls and isolation state on a serial background queue |
| `Resources`, `Scripts` | Bundle metadata, Finder layout, icon generation, and build, test and release scripts |
| `Tests/IsolateTests` | Session and window-matching tests |
| `.github/workflows/release.yml` | Builds, validates and publishes a release when a version tag is pushed |

## Known limitations

- Public APIs provide the onscreen Quartz window list and Accessibility window references independently. Isolate matches them by owner PID and bounds and skips ambiguous matches, including coincident windows from the same app. A missing or ambiguous focused window leaves isolation inactive. Custom windows, floating panels, system overlays, and apps that reject minimisation can remain visible. [Core Graphics window listing](https://developer.apple.com/documentation/coregraphics/cgwindowlistoption/optiononscreenonly), [Accessibility element APIs](https://developer.apple.com/documentation/applicationservices/axuielement_h)
- Each connected display contributes its current onscreen windows. Isolate skips windows that fill a display, including full-screen windows. Activation from a display-filling focused window leaves isolation inactive. Stage Manager and Spaces visibility depend on what macOS reports as onscreen. When a window has been minimised, macOS controls the workspace and stacking behaviour on restore.
- macOS and each window’s owning app preserve its frame on minimise and restore. Isolate restores back to front and can raise the original focus window within its app when appropriate. Exact stacking across apps and focus during Space transitions are best effort.
- If an app is hidden after activation or temporarily stops responding, Isolate keeps unresolved windows to retry. Show the app and click again. For a revoked permission, re-enable access while Isolate is still running, then retry. A normal quit attempts restoration and asks before discarding unresolved windows. A force quit or crash loses the in-memory session, so restore those windows from the Dock or their app.

## Troubleshooting

- **A rebuild asks for access again.** Ad hoc signatures identify a specific build. A changed binary or bundle, or a move to another path, can invalidate the existing permission entry. Quit the old copy, remove its stale entry in Privacy & Security, then open the installed copy and follow **Settings → Permissions**. Keep one installed copy at a stable path. [Apple’s code signing requirements](https://developer.apple.com/documentation/Technotes/tn3127-inside-code-signing-requirements?changes=_3)
- **Clicking leaves the icon inactive.** Focus a visible, standard window. If two windows from its app have identical bounds, move one slightly and retry. Right-click **Activate Isolate** to check for permission guidance.
- **Isolate is missing after login.** Launch the installed copy and check **Launch at Login** and **System Settings → General → Login Items**. If you moved or re-signed the app, toggle registration again from the installed copy.
- **The build fails at SDK or tool discovery.** Check the active developer directory and SDK under Developer builds. To check the signature of a local bundle, use `codesign --verify --strict --verbose=2 dist/Isolate.app`.

## Developer builds

Use Apple’s Command Line Tools or Xcode with Swift 6 and the macOS 15 SDK or later. Verify the selected toolchain with `xcode-select -p`, `swift --version`, and `xcrun --sdk macosx --show-sdk-version`. If the standalone tools are missing, request Apple’s installer with `xcode-select --install`.

```sh
./Scripts/build.sh                # Host architecture at dist/Isolate.app
./Scripts/build.sh --universal    # Apple silicon and Intel at the same path
open dist/Isolate.app
```

Developers can also install the local build with `./Scripts/install.sh` and launch it with `open "$HOME/Applications/Isolate.app"`.

## Packaging and publishing

```sh
./Scripts/release.sh
```

The script runs the tests and builds the Universal app. It validates the signature and macOS deployment target in both slices, mounts the DMG, extracts the ZIP, and rechecks the app in each. The bundle, DMG, ZIP, and `SHA256SUMS.txt` appear under `dist/releases/v<version>/`. To verify both downloads, save them next to `SHA256SUMS.txt` and run `shasum -a 256 -c SHA256SUMS.txt` from that folder.

`Resources/InstallerLayout.dsstore` holds the DMG’s Finder window size and icon positions. To change the layout, arrange the app and Applications shortcut on a writable staging volume in Finder, close the window, and copy that volume’s `.DS_Store` to the fixture. The release script applies it without launching Finder on the build machine. To add Developer ID distribution later, sign with hardened runtime in `Scripts/build.sh`, then notarise and staple before packaging in `Scripts/release.sh`.

For a future release, update `CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist` and update `Resources/ReleaseNotes.md`. Validate with `./Scripts/release.sh`, then commit the source changes. With a GitHub account that has permission to push to the repository and update workflows, run the following commands.

```sh
tag="v$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)"
git tag -a "$tag" -m "Isolate $tag"
git push origin main
git push origin "refs/tags/$tag"
```

GitHub Actions publishes the release and uploads both archives and checksums after the `v*` tag is pushed. The tag must match the app version. The local script only prepares and validates artifacts. If Git prompts for authentication and you use GitHub CLI, run `gh auth login` and `gh auth setup-git`. [GitHub CLI authentication](https://cli.github.com/manual/gh_auth_login)

## Testing

```sh
./Scripts/test.sh
```

The automated tests cover isolation state, window matching, and the permission version boundaries at macOS 26, 27.0, 27.2, and 27.3. The checklist below covers behaviour that requires a graphical macOS session. In particular, the requesting-app picker, the optional per-app grant, and any restart requirement still need testing on macOS 27.3 or later.

- [ ] Download the DMG and ZIP from GitHub. Inspect the DMG layout in Finder and drag the app to Applications. Extract the ZIP with Archive Utility and verify it can be installed the same way.
- [ ] Open the downloaded app from Applications and check the Gatekeeper flow. Repeat startup on an Intel Mac and on macOS 15 when available.
- [ ] Launch a fresh installed copy without permission and verify that Permissions opens once. Close it and relaunch, then click to isolate and verify that Permissions reopens without moving windows or displaying a system prompt.
- [ ] Open Settings from the context menu and with **⌘,** while Isolate is active. Check there is one fixed-size window, both tabs work, the menu bar icon and About stay available, and no Dock icon appears. Verify light and dark mode.
- [ ] On macOS 15–26 and 27.0–27.2, click the permission button and confirm it opens the matching pane. Drag the icon into the list from both installation locations. Test **Show in Finder** and confirm that the dragged file is the same `.app`.
- [ ] On macOS 27.3 or later, test a clean install, an existing grant, and the Privacy & Security fallback. Pick Isolate and limit it to one app. Check that it manages that app, leaves unapproved apps alone, and recovers from denial without requesting full-device access.
- [ ] Grant and revoke access while the Permissions tab is open and after returning from System Settings. If the status stays stale, try restarting. Verify that the restart action keeps Isolate open when it still has windows to restore.
- [ ] Isolate and restore overlapping windows across several apps, with at least two windows in the focused app. Check that typing stays in the focused window, that windows resume their original geometry and that stacking is reasonable.
- [ ] Start with both a minimised window and a hidden app. Verify they remain in that state after both toggles.
- [ ] Connect another display. Test different display arrangements, including a display to the left of the main display, and verify eligible windows on both displays.
- [ ] With windows in multiple Spaces, isolate from one Space and verify the others are undisturbed. Change Spaces while active and check restoration.
- [ ] Test with a full-screen app, both as the focused app and alongside another display. Verify that Isolate leaves the full-screen window alone.
- [ ] Enable Stage Manager and test the current group. Inspect any other groups and check that their windows remain available.
- [ ] Close the focused window while active. Repeat by closing a minimised window where the app permits it, and by quitting an affected app. Restore the remaining windows.
- [ ] Open a new window while active. Make it focused and verify that it remains available when you restore.
- [ ] Toggle rapidly with several windows open. Check the final state after the operation completes and verify that another toggle restores the tracked windows.
- [ ] Revoke permission while active, attempt to restore, then grant access again and retry with Isolate still running.
- [ ] Quit while active, including during an in-progress toggle. Verify that affected windows restore before Isolate exits.
- [ ] On the installed copy, enable Launch at Login, sign out and in, and verify Isolate launches. Repeat after disabling it.
- [ ] Check both icon states in light and dark mode. Inspect Activity Monitor while idle and during toggles for sustained CPU use or growth across repeated sessions.
