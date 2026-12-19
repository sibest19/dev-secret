# Spike results

Run on 2026-12-19 on the maintainer's MacBook Pro. No keychain was touched.
These notes feed the PR description.

## 1.1 Touch ID prompt window: usable

The prompt can be found in the CoreGraphics window list without Screen
Recording permission.

- **System:** macOS 27.2.1 (26B131).
- **Prompt window in `CGWindowListCopyWindowInfo(.optionOnScreenOnly)`:**
  - Owner name: `coreautha`
  - Owner executable:
    `/System/Library/Frameworks/LocalAuthentication.framework/Support/coreautha.bundle/Contents/MacOS/coreautha`
  - Layer 1000. It was the only window on that layer.
  - Bounds X 734, Y 221–225, width 260, height 241–257, in CG top-left
    coordinates. They match the visible prompt in a screenshot.
- **Height grows with the reason text.** It was 257 pt with a longer requester
  and 241 pt with a shorter one. Placement must read the real bounds on each
  request.
- **Timing:** the window appears about 0.15 s after `evaluatePolicy`, moves by
  up to 1 pt while it animates in, and is gone about 0.1 s after the prompt
  closes.
- **Without Screen Recording permission** (run as a launchd job,
  `CGPreflightScreenCaptureAccess=false`): owner name, PID, path, layer and
  bounds are all readable. The window title is not.
- **Not tested:** more than one display.

## 1.2 Baseline timing

Each run is `DEV_SECRET_TOUCHID_CHECK_ONLY=check swift - < snippet.swift`, which
compiles the snippet and runs only the biometrics check, with no prompt. Five
runs each.

| Snippet | Runs (s) | Median |
| --- | --- | --- |
| `origin/main` 96426fd (377 lines, the baseline for this change) | 0.863, 0.741, 0.710, 0.701, 0.719 | **0.719 s** |
| older 18-line snippet before #40, for reference | 0.569, 0.276, 0.272, 0.276, 0.270 | 0.276 s |

Toolchain:

- Apple Swift 6.4.4, target arm64-apple-macosx27.2.0.
- Xcode 27.3 (27C47). `swift -` compiles against `MacOSX27.3.sdk`.
- Command Line Tools package 27.2.0.0.1792721180.

## 1.3 Liquid Glass on a non-activating panel: works

**Runtime lookup.** `NSClassFromString("NSGlassEffectView")` exists. Instances
respond to these properties and their setters:

- `contentView`
- `cornerRadius` (default 8)
- `tintColor`
- `style` (default 0)
- `effectIsInteractive`

**What the SDK headers declare:**

- `NSGlassEffectView`
- the `NSGlassEffectViewStyle` enum: `Regular`, `Clear`
- `NSGlassEffectContainerView`
- `NSBezelStyleGlass`

The only addition in the macOS 27.3 SDK over 26.5 is `effectIsInteractive`.

**On the panel.** The test panel was `[.titled, .fullSizeContentView,
.nonactivatingPanel]`, floating, with a transparent hidden title bar, a clear
background and the glass view set as content through KVC.

- The glass renders, and the label and a monospaced inset box are legible.
- After `orderFrontRegardless`, the frontmost app stayed `coreautha`, and
  neither the app nor the panel became active or key.
- Corners are rounded by default, and `cornerRadius` can be changed through KVC.

**Compile safety.** Typechecked against `MacOSX26.5.sdk` with
`-target arm64-apple-macosx14.0`:

| Code | Result |
| --- | --- |
| Runtime lookup + KVC | compiles |
| `origin/main` snippet | compiles |
| `NSGlassEffectView` named directly | fails |
| `effectIsInteractive` against the 26.5 SDK | fails even inside `if #available(macOS 27, *)` ("has no member") |

This last case is exactly the failure the runtime lookup avoids.

**Still open:**

- The panel's effect with Reduce Transparency on. It is off on this Mac.
- Whether the prompt stayed usable with the glass panel open. Waiting on the
  user.
- A real SDK older than macOS 26. None is installed on this Mac; the oldest is
  26.5.

**Notes for the implementation:**

- Never call `screencapture` or any screen-capture API. On macOS 27 it shows a
  consent dialog on top of the Touch ID prompt.
- Plain `xcrun --show-sdk-path` on this Mac points at a Command Line Tools SDK
  path that does not exist. Do not rely on it.

## 6.1 After the change

The Mac child measured this on the same Mac after the Swift side landed
(`23ce05b`), the same way as 1.2, with five runs, alternating the new snippet
with the baseline:

| Snippet | Median |
| --- | --- |
| New | 0.85 s |
| Baseline, re-measured | 0.69 s |

That is +0.16 s (+24%), above the 15% review flag. The maintainer reviewed it
and accepted it on 2026-12-19: the real fix is DS-3's planned prebuilt helper.
About 70 ms is typechecking. The rest grows with the amount of code, and no
single expression is slow.

## Checks left untested (maintainer's decision, 2026-12-19)

These are listed in the PR as known gaps, to check during review:

- **3.5:** VoiceOver.
- **3.6:** Reduce Transparency, and a real pre-26 SDK. The 26.5 SDK typecheck
  targeting macOS 14 passed.
- **3.8:** the plain style on screen. It only appears with Reduce Transparency
  on.
- **3.9:** legibility screenshots in light, dark and plain, with Increase
  Contrast, over a busy wallpaper.
- **4.1:** a second display. The main display passed, and so did the fallback
  with the owner match broken.
- **4.2:** the SSH, `no room on screen` and `could not open a window` reasons.
  `request details unreadable` passed.
