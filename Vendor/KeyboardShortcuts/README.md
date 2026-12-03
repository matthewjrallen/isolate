# KeyboardShortcuts

SwiftPM source, tests and licence from [KeyboardShortcuts 3.1.0](https://github.com/sindresorhus/KeyboardShortcuts/releases/tag/3.1.0), pinned at commit `772133d9dbe800fdac0473226822994c5c162c58`.

The standalone Apple Command Line Tools lack the SwiftUI and preview compiler plugins. This copy uses a standard `EnvironmentKey` in place of `@Entry`, explicit `State` property types in place of `@State`, and omits the Xcode previews. Its deployment target matches Isolate’s macOS 15 minimum so the Intel slice uses the system Swift runtime. The shortcut registration and recording implementation comes from the pinned release.

The localization lookup checks the containing app’s resources before using `Bundle.module` so the packaged app can find its translations with either SwiftPM build system.
