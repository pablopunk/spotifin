# Spotifin Design System

## 1. Brand Direction

Spotifin looks and behaves like a native Apple app (Apple Music on iOS 26 and macOS Tahoe) on every platform, including Android, web, Windows, and Linux. Content sits flat on pure black; navigation, playback, sheets, and dialogs float above it as liquid glass. Solid Aurora Cyan marks actions and active states, and the multicolor gradient stays on the logo.

**Key characteristics:**
- Pure black content background with Apple system grays for grouped surfaces
- Liquid glass for every piece of chrome, with no opt-out and no non-glass fallback
- Floating glass tab bar with the mini player as its accessory on phones; floating glass sidebar and player bar on wide screens
- iOS behavior everywhere: Cupertino page transitions, swipe back, bouncing scroll, and Cupertino switches
- System font (SF Pro) on Apple devices, Manrope elsewhere
- Album artwork remains the main source of content color

## 2. Color Palette

### Brand
- **Aurora Cyan** (`#39F4D1`): Primary accent, CTA, focus, progress, and active state
- **Electric Blue** (`#33BFFF`): Logo gradient midpoint
- **Pulse Violet** (`#9B68FF`): Logo gradient end
- **Aurora gradient**: `linear-gradient(90deg, #39F4D1 0%, #33BFFF 52%, #9B68FF 100%)`

### Surfaces (Apple dark system colors)
- **Background** (`#000000`): Content background behind all glass
- **Control fill** (`#FFFFFF` at 12%): Inputs, secondary buttons and the tab indicator, tinted by the artwork behind them
- **Raised** (`#2C2C2E`): Menus and snackbars, which stay opaque
- **Hover** (`#3A3A3C`): Hover, pressed, and inactive tracks
- **Glass fill** (`#FFFFFF` at 8%): Selected rows and cards drawn on glass
- **Separator** (`#38383A`): Hairline dividers
- **Glass**: `GlassSurface` with `#1C1C1E` tint (32% on shader renderers; 50% plus a 30px backdrop blur on web and desktop fallbacks)

### Text
- **Primary** (`#FFFFFF`): Titles and important content
- **Secondary** (`#98989F`): Metadata and inactive navigation

### Semantic
- **Negative** (`#FF453A`): Errors and destructive actions
- **Warning** (`#FF9F0A`): Warnings
- **Information** (`#0A84FF`): Neutral notices

## 3. Gradient Rules

### Use the aurora gradient for
- The logo and wordmark only

### Do not use the aurora gradient for
- Buttons, playback controls, navigation, progress, or focus
- Body text, metadata, surfaces, cards, or dividers
- Error, warning, favorite, or download status
- Album-art overlays

Use Aurora Cyan for all primary actions and active states. Controls placed over cyan use `#0B0D12` for strong contrast.

## 4. Typography

Use the system font on iOS and macOS and **Manrope** elsewhere, with iOS text sizes.

| Role | Size | Weight | Notes |
|------|------|--------|-------|
| Large page title | 34px | 700 | `headlineLarge` |
| Section title | 22px | 700 | `headlineSmall` |
| Card heading | 20px | 700 | `titleLarge` |
| Navigation bar title | 17px | 600 | Centered |
| Body | 17px / 15px | 400 | `bodyLarge` / `bodyMedium` |
| Row title | 16px | 500 | List tiles |
| Metadata | 13px | 400 | Secondary color |
| Button | 15px | 600 | Compact, direct labels |

## 5. Components

### Ambient artwork
- The current track's artwork, blurred (sigma 100) at 55% opacity, saturated 1.15x and dimmed by a black scrim, sits behind the whole window and behind every page (`AmbientArtworkBackdrop`), so glass picks up the artwork's colors
- With nothing playing the background is plain black

### Glass chrome
- Phones: `GlassTabBar.bottom` with the mini player (`PlayerBar`) as the accessory
- Wide screens: sidebar, player side panel, and player bar each float in a `GlassSurface`, inset 8px
- Sheets use `showGlassSheet` (inset 8px, 32px radius); dialogs use `GlassAlertDialog` / `GlassSimpleDialog`

### Primary playback control
- Solid Aurora Cyan circle with a black icon; 48px standard, 64px featured

### Buttons
- Primary: Aurora Cyan capsule with black label
- Secondary: white 12% capsule with white label, no outline
- Text: Aurora Cyan label, like iOS bar buttons

### Navigation selection
- Sidebar: white 8% fill, cyan icon, white semibold label
- Tabs: cyan icon and label on the glass tab bar; segmented tabs use a `#2C2C2E` capsule indicator

### Search input
- White 12% capsule, no border at rest, Aurora Cyan focus ring

### Cards and lists
- Artwork cards are flat: no background at rest, white 8% fill on hover, 16px radius
- Settings use inset grouped white 8% sections with 26px radius and hairline separators

### Menus
- `#2C2C2E` surface with 16px radius

## 6. Layout

### Spacing
Use an 8px base rhythm with practical steps of 4, 8, 12, 16, 20, 24, and 32px.

### Radius
- 6px: Small artwork
- 10px: Artwork tiles and list rows
- 16px: Panels, menus, and cards
- 26px: Glass chrome, dialogs, and grouped sections
- 32px: Sheets
- Capsule: Buttons, inputs, and tab indicators

## 7. Depth

Depth comes from glass, not shadows. Content is flat black; chrome floats on glass above it; sheets and dialogs float on glass above a dimmed barrier.

## 8. Responsive Behavior

| Range | Behavior |
|------|----------|
| Under 576px | Glass tab bar with mini player accessory and glass sheets |
| 576–895px | Adaptive grids and compact controls |
| 896–1149px | Collapsed desktop sidebar |
| 1150–1399px | Extended sidebar |
| 1400px and above | Optional persistent right panels |

Keep search available at every size, preserve playback access, and reduce columns before shrinking artwork below a useful size.

## 9. Do and Do Not

### Do
- Keep the content flat and black, and put every piece of chrome on glass
- Keep the aurora gradient exclusive to the logo
- Use Aurora Cyan for CTAs, active controls, focus, and progress
- Preserve strong contrast and visible keyboard focus
- Let album artwork supply most view-specific color
- Keep controls tactile with pill and circular geometry

### Do not
- Use gradients outside the logo
- Introduce unrelated decorative colors
- Use Aurora Cyan for semantic statuses
- Reduce contrast to create a glow effect
- Add spacious marketing-page layouts to dense application views

## 10. Implementation Reference

```dart
const auroraGradient = LinearGradient(
  colors: [Color(0xFF39F4D1), Color(0xFF33BFFF), Color(0xFF9B68FF)],
);
```

Start each design from how Apple Music does it, put chrome on glass, add album artwork, use Aurora Cyan for interactive emphasis, and keep the aurora gradient exclusive to the logo.
