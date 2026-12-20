# Third-party notices and research references

WinFeel is an independent Swift / SwiftUI implementation. Its HID strategy, Windows ballistics
constants, and Chromium scroll model were informed by the following public research and
open-source projects. No code from the projects below is bundled as a library or binary.

## WinMouse research notes

The engineering notes in [anilmetin0/winmouse](https://github.com/anilmetin0/winmouse)
(`docs/research/windows-pointer.md`, `macos-hid.md`, `windows-scroll.md`) were used as a starting
map for Microsoft's curve, hidd's private acceleration table, and Chromium's 2024–2026 behavior.
WinMouse is distributed under the MIT License:

```text
MIT License

Copyright (c) 2026 WinMouse contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Microsoft and Windows pointer ballistics

- Microsoft, *Pointer Ballistics for Windows XP* (2002), archived at
  <https://web.archive.org/web/20110421045930/msdn.microsoft.com/en-us/windows/hardware/gg463319.aspx>.
- Microsoft Learn, *MOUSEINPUT* and *About Mouse Input*.
- MarkC, *Windows 10 + 8.1 + 8 + 7 Mouse Acceleration Fix / Fix Builder* and the libpointing
  `WindowsFunction` reconstruction, as decoded in the WinMouse research notes.
- INRIA libpointing / EchoMouse Windows transfer-function captures.

## Apple HID and CoreGraphics

- Apple open source, `IOHIDFamily` (`IOHIDPointerScrollFilter`, `IOHIDAccelerationTable`,
  `IOHIDAccelerationAlgorithm`) and IOKit headers.
- Apple CoreGraphics event fields (`CGEventTypes.h`), including the pre-acceleration raw delta
  fields introduced in recent SDKs.

## Chromium scroll animation

- Chromium `cc/animation/scroll_offset_animation_curve.cc`,
  `scroll_offset_animation_curve.h`, and `cc/animation/scroll_offset_animation_curve_factory.cc`
  at revision `08da355f`, as documented in the WinMouse research notes.
- Chromium `kScrollbarPixelsPerLine = 100.0f / 3.0f` (`web_input_event_builders_win.cc`).
- Microsoft Edge blog, *Scrolling personality improvements in Microsoft Edge* (2020), and
  Chromium issue 359747082 for the removal of Windows Scrolling Personality.

## Product references

- [LinearMouse](https://github.com/linearmouse/linearmouse) — prior art for per-device HID
  pointer properties on macOS.
- [Mac Mouse Fix](https://github.com/noah-nuebling/mac-mouse-fix) — prior art for per-device
  pointer curve configuration and event routing.
- [Mos](https://github.com/Caldis/Mos) — prior art for smooth scrolling and event taps on macOS.

All product names, trademarks, and registered trademarks are the property of their respective
owners.
