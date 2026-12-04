---
name: duo-mockups
description: Take Spotifin screenshots on the iPhone Duo simulator (open, half folded, closed, Coverflow) and render them on a 3D iPhone Duo with a transparent background for the README. Use when the user asks for new README screenshots, device mockups, or Duo shots.
---

# iPhone Duo mockups

The result is four transparent PNGs in `assets/screenshots/`: `duo-open.png`, `duo-split.png`, `duo-closed.png`, `duo-coverflow.png`. The README shows them in two tables.

## 1. Get the Duo simulator

The Duo needs its own runtime, separate from the plain iOS one.

```bash
xcrun simctl runtime list                       # look for "iOS 27.2 (24B91016s)"
xcodebuild -downloadPlatform iOS -buildVersion 24B91016s   # ~8 GB, only if missing
xcrun simctl create "Spotifin iPhone Duo" com.apple.CoreSimulator.SimDeviceType.iPhone-Duo com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4
xcrun simctl boot <udid>                        # once: the Device panel hides simulators that never booted
```

Then `device_list` and `device_open` it. The panel may draw a generic phone frame; it is still a Duo.

## 2. Take the screenshots

Use the `agent-device` command that `device_open` returns (`$A` below).

```bash
mise exec -- flutter build ios --simulator --debug
$A install com.pablopunk.spotifin build/ios/iphonesimulator/Runner.app
$A open com.pablopunk.spotifin
```

- Sign in: ask for the server, user and password with `request_secret` (`delivery: "file"`), or let the user type them in the Device panel. Refs expire after every action, so run `snapshot -i` before each `fill`.
- Start a song from Recently played so the artwork backdrop shows, then pause it right away.
- Save each shot to one folder with `$A screenshot <dir>/duo-<pose>.png --pixel-density 3`:

| File | Pose |
| --- | --- |
| `duo-closed.png` | `$A fold closed` |
| `duo-open.png` | `$A fold open` |
| `duo-split.png` | `$A fold half-open` (player and queue on the right half) |
| `duo-coverflow.png` | `$A fold closed`, then `$A orientation landscape-left`; set `portrait` again after |

Re-snapshot after every fold: the panel size changes.

## 3. Render the 3D mockups

```bash
.agents/skills/duo-mockups/render.sh <dir with the four shots> assets/screenshots
```

The script needs `agent-browser`, `magick` and T3 Code's device hub installed. It:

- takes the Duo model (`iphone-duo.glb`) and the hinge bend code (`createFlexDeformer`) from the hub's files under `~/.t3/tools/expo-device-hub/`;
- serves `render.html` on port 8193 and renders each pose in a headless browser;
- trims each image and limits it to 1200x900.

To change a camera angle or fold, edit the `render` lines in `render.sh`:

| Parameter | Meaning |
| --- | --- |
| `angle` | hinge angle: 0 closed, 180 flat |
| `yaw`, `pitch`, `roll` | rotation in degrees |
| `dist` | camera distance in meters |
| `display=cover` | use the outer screen |
| `rot` | quarter turns of the screenshot |

Look at the results before you commit them.
