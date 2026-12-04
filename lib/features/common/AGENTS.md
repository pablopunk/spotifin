### Rendering

* Liquid glass is the only look on every platform (iOS, macOS, Android, web, desktop). Never add a non-glass fallback, a platform opt-out, or a setting for it.
* Put chrome on glass through `GlassSurface`, `showGlassSheet`, `GlassAlertDialog`, and `GlassSimpleDialog`; do not use `AlertDialog`, `SimpleDialog`, or `showModalBottomSheet` directly.
* Pages in the shell are transparent over `AmbientArtworkBackdrop`; do not give page scaffolds an opaque background.
* Anything pinned over scrolling content (search bar, pinned tabs) uses `GlassSurface.overContent` (darker, blurrier glass); static controls and grouped rows use the translucent `controlFill` / `glassFill` tints.
* Keep content (artwork grids, track rows, settings rows) flat on the black background; glass is for navigation, playback, sheets, and dialogs only.
* Only bottom bars (player bar, tab bar, mini player) get reflective edges, via `GlassSurface.bottomBar` / `SpotifinGlass.bottomBarSettings`; every other glass keeps soft edges.
* Keep glass surfaces on `GlassQuality.premium`; the `standard` renderer draws a hairline rim that `SpotifinGlass.settings` cannot subdue.
* Reuse `SpotifinPlayButton` for play and pause; the global `iconButtonTheme` mutes `IconButton.filled` foregrounds.
