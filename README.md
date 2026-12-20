# WinFeel

**Windows mouse feel for macOS.** Native SwiftUI app. No kernel extension, no daemon, no network.

![WinFeel overview](docs/screenshots/overview.png)

External mice get Windows pointer curves at the HID layer and Edge / Chrome-style wheel scrolling. The built-in trackpad is never touched.

## Features

- **Pointer** — Windows 11 and Windows 7 classic five-point curves, Enhance Pointer Precision toggle, speed 1–20, display-scale calibration, per-report evaluation through the macOS HID filter.
- **Wheel** — Chromium 100 pt per notch, 200 ms ease-in-out, notch merging, instant mode, direction correction, Shift + wheel horizontal scroll, Ctrl + wheel zoom.
- **Side buttons** — Back / Forward shortcuts for Finder, Safari, Xcode and other apps that need them; native side-button events pass through elsewhere.
- **Utilities** — menu-bar controls, login item, conflict detection, per-device HID backup and automatic restore, live pointer-curve inspector, live scroll preview.

| Pointer | Wheel | Devices |
|---|---|---|
| ![Pointer](docs/screenshots/pointer.png) | ![Wheel](docs/screenshots/wheel.png) | ![Devices](docs/screenshots/devices.png) |

## Install

Requires **macOS 14 Sonoma or later**. Universal binary: Apple Silicon + Intel.

1. Download [WinFeel-1.0.0.dmg](dist/WinFeel-1.0.0.dmg) or [WinFeel-1.0.0.zip](dist/WinFeel-1.0.0.zip).
2. Open the DMG and drag **WinFeel** to Applications.
3. Launch it. The build is ad-hoc signed; if macOS blocks the first launch, choose **Open** from the context menu or allow it under **System Settings → Privacy & Security**.

The pointer curve works immediately. Wheel smoothing, Ctrl + wheel zoom and side buttons additionally need **Accessibility** permission, requested inside the app under **设备与权限**.

## Defaults

| Setting | Default |
|---|---|
| Curve | Windows 11 (Windows 8–11 default) |
| Enhance pointer precision | On |
| Pointer speed | 10 / 20 |
| Display scale | Windows 100% / screen 100% |
| Wheel lines per notch | 3 (= 100 pt) |
| Smooth scrolling | On, 200 ms, `cubic-bezier(0.42, 0, 0.58, 1)` |
| Scroll direction | Windows physical direction |
| Shift horizontal / Ctrl zoom / side buttons | On / On / On |

## How it works

### Pointer

WinFeel writes an Apple-format acceleration table to each external mouse's `IOHIDServiceClient` through the private passive `IOHIDEventSystemClientCreateWithType`. `IOHIDPointerScrollFilter` then evaluates the curve on every raw HID report; no user-space work is done while the mouse moves.

```text
X = [0, 0.430008, 1.25, 3.860001, 40.0] × 3.5       counts per report
Win 11 Y = [0, 1.070267, 4.140625, 18.984375, 443.75]
Win 7  Y = [0, 1.369995, 5.300003, 24.300003, 568.0]

k(Win 11) = (Windows scale / screen scale) × (96 / 120) × speed / 10
k(Win 7)  = (Windows scale / screen scale) × (96 / 150) × speed / 10
```

Before writing, the original HID properties are stored in the mouse service under `WinFeelOriginalProperties`. Pausing, quitting, logging out or switching users writes the originals back. A backup left by a crash is restored on the next launch. Reconnect and reboot clear HID tables naturally.

### Wheel

Only discrete, line-based wheel events from a physical HID sender are intercepted. Trackpads, the Magic Mouse and drivers that already produce smooth pixel events pass through.

```text
distance = notches × linesPerNotch × (100 / 3) pt
duration = clamp(14 − |distance| / 60, 6, 12) / 60 s
easing   = cubic-bezier(0.42, 0, 0.58, 1)
```

A notch arriving during an animation accumulates into the target, shortens the remaining duration when still moving toward it, and preserves velocity through the first Bézier control point. Frames are posted as whole-point pixel deltas from a display link; there is no momentum tail. When smooth scrolling is off, each notch jumps immediately.

### Permissions

| Feature | Mechanism | Accessibility |
|---|---|---|
| Pointer curve, speed, EPP, scale calibration | per-device HID table | No |
| Smooth wheel, direction, Shift horizontal, Ctrl zoom | CGEventTap + synthetic events | Yes |
| Side buttons | CGEventTap + keyboard shortcut | Yes |

## Accuracy notes

- Curve shape, speed factors and axis-aligned motion match Windows. Windows 8+ and Windows 7 constants are both implemented.
- macOS measures diagonal speed as `floor(√(dx² + dy²))`; Windows uses `max(|dx|, |dy|) + min(|dx|, |dy|)/2`. Axis-aligned behavior is identical; diagonal lookup speed differs by 6–12%.
- The macOS filter is stateless, so Windows' sub-pixel remainder and cross-segment smoothing are absent. Steady-state output matches; differences are limited to segment transitions and sub-point rounding.
- Wheel timing reproduces Chromium / Edge on Windows. Firefox and native Win32 / XAML apps use different rules.
- `HIDPointerAccelerationTable` and related keys are private macOS interfaces. If a future macOS release stops honoring them, `WinFeel --diagnose` shows the current mouse's `type / index / algorithm / tableBytes`; quitting still restores the original properties.

## Verified

- `./build.sh test` → **119 passed, 0 failed**.
- Real HID on macOS 27.3 / Apple M5 with a Baseus Editor mouse (VID `0x248A`, PID `0x8266`, 400 DPI): active state `WinFeelAcceleration / index=65536 / algorithm=0 / tableBytes=56 / backup=true`; pause and ⌘Q restore `HIDMouseAcceleration / algorithm=2 / tableBytes=102 / backup=false`; resume reapplies the Windows table.
- Apple Silicon + Intel universal binary; ad-hoc signature, DMG and ZIP verified.
- UI interactions verified through the macOS accessibility tree: speed `10→11→10`, curve `Win 11→Win 7→Win 11`, engine `on→pause→on`.
- Intel slice is compiled and lipo-verified; not run on Intel hardware here. Physical wheel-event interception requires granting Accessibility and is not exercised by the automated UI tests.

## Build

Only Xcode Command Line Tools are required. The source avoids SwiftUI macros so it builds without the SwiftUI macro plugin.

```bash
./build.sh test       # compile and run engine tests
./build.sh            # build universal build/WinFeel.app
./build.sh dist       # also produce dist/WinFeel-1.0.0.zip and .dmg
./build/WinFeel.app/Contents/MacOS/WinFeel --diagnose   # read-only HID diagnostics
```

Optional UI screenshot harness (starts and cleanly stops the pointer engine):

```bash
swiftc -swift-version 5 -O -parse-as-library -sdk "$(xcrun --show-sdk-path)" \
  -target arm64-apple-macos14.0 \
  -framework AppKit -framework SwiftUI -framework Combine -framework IOKit \
  -framework ServiceManagement -framework CoreGraphics -framework QuartzCore \
  $(ls Sources/*.swift | grep -v AppMain.swift) Tests/SnapshotMain.swift \
  -o build/SnapshotTests
./build/SnapshotTests build/snapshots
```

## Project layout

```text
Sources/
  AppMain.swift          AppKit entry, window, menus, status item
  AppModel.swift         settings, debounce, permission polling, conflicts, login item
  Models.swift           settings model and JSON persistence
  WindowsModel.swift     Windows curves and Apple HID table encoding
  PointerService.swift   per-mouse HID apply / backup / restore / diagnose
  WheelModel.swift       Bézier, Chromium animation, frame stepping
  ScrollService.swift    event tap thread, wheel, zoom, side buttons
  WheelSupport.swift     CGEvent fields, direction, shortcut mapping
  Charts.swift           gain chart, interactive probe, easing art
  ScrollPreviewView.swift live scroll preview
  ContentView.swift      sidebar, main area, toast
  OverviewView.swift     overview page
  PointerView.swift      pointer settings and calibration
  WheelView.swift        wheel preview and settings
  DevicesView.swift      permissions, mice, engine status, maintenance
Tests/
  EngineTests.swift      engine unit tests
  SnapshotMain.swift     real-view offscreen screenshot harness
Resources/               Info.plist, AppIcon.icns
scripts/make_icon.swift  icon generator
docs/screenshots/        README screenshots
build.sh                 test / build / package
dist/                    WinFeel-1.0.0.dmg, WinFeel-1.0.0.zip
```

## License and notices

MIT License — see [LICENSE](LICENSE). Research and prior-art attribution — see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
