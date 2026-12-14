# Isolate — Agent instructions

Native menu bar utility that minimises eligible windows except the focused one and restores only those it minimised. macOS 15+, Apple silicon and Intel. Keep the standalone Swift Package Manager/Command Line Tools build; do not introduce an Xcode project or require xcodebuild.

## Agent workflow

- Read this file, applicable nested instructions, README, roadmap and relevant architecture/build/release documentation before editing. Inspect the implementation rather than guessing paths or APIs.
- Keep changes scoped to the requested issue or milestone. Preserve user edits; never silently stash, reset, discard or overwrite unrelated work.
- Start from the latest origin/main in a separate task branch or worktree. Reuse existing task branches where appropriate. Use `release/<version>` for planned version updates, `hotfix/<version>` for hotfix releases, and `feature/<name>`, `fix/<name>` or `docs/<name>` otherwise. Avoid overlapping worktrees and coordinate concurrent agents.
- Review the diff, run relevant checks, update documentation and changelog as appropriate, and commit only task-related changes. Push the branch and open a PR to main with a summary, tests, limitations and relevant issue links. Leave it open for Matthew to review and merge unless explicitly instructed otherwise. Never push directly to main, bypass protection, force-push or rewrite published history. If blocked, report the blocker.
- Keep native macOS UI conventions, keyboard navigation, accessibility, responsive layout and light/dark appearance. Prefer existing services, Apple frameworks and pinned dependencies; avoid unrelated rewrites or new dependencies. Preserve settings, data and bundle identity. Do not add telemetry, mandatory accounts or change licensing without approval.
- Use isolated fixtures and temporary directories for tests. Do not report unperformed checks as passed. Report the branch, PR URL, tests actually run and remaining manual checks.

## Release gate

- Documentation-only and non-versioned work must not bump versions, tag builds or publish releases. For requested version updates, inspect existing versions, milestones and tags; keep marketing version, increasing build number, tag, assets and update metadata consistent.
- Before merge, build/test and stage local artifacts only. Publish only from the reviewed release commit on main after the PR is merged and validation succeeds, following the project-specific release policy below. Older instructions to commit directly to main are superseded by this PR-first gate. Report any conflicting release automation; do not bypass the gate.
- Preserve published tags/assets, bundle ID, signing identity, public key and feed URL. Never expose private keys, credentials or signing secrets, generate replacement keys for existing installations, or claim signing/notarisation that did not occur. If credentials, toolchain or hardware are unavailable, report the blocker rather than invent results.
- For Sparkle releases, sign the exact final ZIP and feed using the established tooling; verify archive signature, version/build, checksum, download URL and deployed HTTPS feed. Keep previous entries intact. Distinguish ad hoc macOS signing from Sparkle signing and Apple notarisation.

## Project-specific requirements

- Read [README.md](README.md), [CHANGELOG.md](CHANGELOG.md) and [docs/SoftwareUpdates.md](docs/SoftwareUpdates.md). Reuse existing Application, MenuBar, Views, Permissions, Preferences, WindowManagement and Updates modules in Sources/Isolate.
- Keep window discovery conservative: ambiguous matches, full-screen/display-filling windows and unsupported windows must be skipped. Preserve already minimised windows, hidden apps, the focused window and windows opened after activation.
- Serialize window operations off the UI thread; preserve unresolved restore state and prevent new isolation during termination/update. Never discard windows pending restoration silently.
- Use the existing OS-aware permission guidance and trust checks, including the version-dependent Accessibility, Device Control and Data Access, and System & App Protection Override labels described in README. Respect denied and limited per-app grants.
- Keep configurable global shortcuts, Hyperkey (four modifiers), conflict handling and Sindre Sorhus KeyboardShortcuts attribution. Preserve the vendored compatibility changes and avoid additional input permissions.
- Run `./Scripts/test.sh`, `./Scripts/build.sh --universal` and, when packaging is affected, `./Scripts/release.sh`. Use the README manual checklist for multi-display, Spaces, Stage Manager, permissions, shortcuts and update/quit restoration; do not operate on real user windows in automated tests.

## Isolate release policy

- Update Resources/Info.plist (CFBundleShortVersionString and integer CFBundleVersion), CHANGELOG.md and Resources/ReleaseNotes.md for versioned work. Use the existing DMG/ZIP packaging and tag-triggered workflow in .github/workflows/release.yml.
- Isolate currently uses approved stable v* tags and a signed feed on the stable branch, unlike Dockyard's beta policy. Do not publish or change that policy without explicit approval. Verify anonymous downloads and signed feed after publication; preserve ad hoc signing disclosures and do not imply notarisation.
