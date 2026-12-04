### Rendering

* Liquid glass is the only look on every platform (iOS, macOS, Android, web, desktop). Never add a non-glass fallback, a platform opt-out, or a setting for it.
* Put chrome on glass through `GlassSurface`, `showGlassSheet`, `GlassAlertDialog`, and `GlassSimpleDialog`; do not use `AlertDialog`, `SimpleDialog`, or `showModalBottomSheet` directly.
* Pages in the shell are transparent over `AmbientArtworkBackdrop`; do not give page scaffolds an opaque background.
* Keep content (artwork grids, track rows, settings rows) flat on the black background; glass is for navigation, playback, sheets, and dialogs only.
* Glass edges use the iOS 27 rim light (`rimLight`, `fresnelStrength`, `lightIntensity`); keep them on so glass reads as glass.
* Keep glass surfaces on `GlassQuality.premium`; the `standard` renderer draws a hairline rim that `SpotifinGlass.settings` cannot subdue.
* Reuse `SpotifinPlayButton` for play and pause; the global `iconButtonTheme` mutes `IconButton.filled` foregrounds.
