# Design

## Context

The panel lives in the Swift snippet embedded in `bin/dev-secret`
(`touchid_swift`), which is compiled by `swift -` at each prompt (DS-3). Bash
sends the request on FD 3 as NUL-separated fields:
`requester, name_count, names..., argv...`. The snippet parses them in
`readDetails`, turns them into one plain string, and shows it in an
`NSTextView` inside a fixed `NSPanel`. `panelFrame` guesses the position from
the centre of the pointer's screen. It returns `nil` when no app is frontmost or
the screen is too small, and the panel is then skipped without a word.
`requester_name` walks up the process tree with `ps -o ppid=,comm=`, at most 10
steps, and skips shells. FD 4 carries the snippet's own diagnostics to stderr.

Constraints:

- `bin/dev-secret` must run under bash 3.2.
- Request details must never leave the pipe (#39).
- The panel must not take focus.
- Every Swift line adds to compile time on every unlock.
- CI runs `make check` on macOS. The window itself is not tested automatically.

## Goals / Non-Goals

**Goals:**

- Meet the requirements in `specs/touch-id-request-panel/spec.md` with as
  little new Swift as practical.
- Keep the Bash and Swift halves in step through one pipe format, checked by
  the existing stub-based unit tests.

**Non-Goals:**

- Showing the panel for commands other than `run`.
- Making the panel movable, interactive or focusable.
- A translucent-material look on macOS before 26. Those systems keep today's
  plain window style.
- Imitating the macOS authentication prompt. The panel should look native, not
  look like the system dialog.
- Replacing the runtime Swift compile with a prebuilt helper. That is DS-3's
  own fix.
- Making the requester or process chain trustworthy. They stay information,
  not proof (DS-1).
- Changing the prompt's reason text or the stderr line printed before it.

## Decisions

### 1. Extend the positional pipe format

The new format is:

```
requester, cwd, chain_complete, chain_count, (pid, name) × chain_count,
name_count, names..., argv...
```

`chain_complete` is `1` or `0`. The parser checks every count against the
number of fields, as it does today, and rejects anything malformed. A rejected
request shows no panel, plus the stderr note from decision 6.

*Alternative:* `key=value` fields. Rejected because Bash and Swift ship in the
same file, so the format never has to work across versions. Positional fields
also keep the parser small.

### 2. One process walk for both the requester and the chain

A single walk records `(pid, name)` for each ancestor, up to 10, stopping
before PID 1. It records whether the walk ended cleanly at PID 1. The requester
is then the first entry that is not a shell. The walk reuses today's naming
rules: strip the login `-`, use the app name for `*.app/*`, keep the basename.
This avoids running `ps` twice per prompt. The existing #26 tests pin the
requester behaviour, so they must pass unchanged.

The walk writes into global arrays rather than printing. Command substitution
would run in a subshell and lose the arrays, and bash 3.2 has no namerefs.
`ensure_unlocked` sends the chain only when there are details, which means only
for `run`.

*Alternative:* keep `requester_name` and add a second walk for `run`. Rejected
because it doubles the `ps` calls and the two lists could disagree.

### 3. Working directory comes from `$PWD`

Use `$PWD`, falling back to `pwd -P` when it is empty. Bash checks an inherited
`PWD` against `.` at startup, so `$PWD` names the real directory. It also keeps
the symlinked form the user typed, which is easier to recognise.

*Alternative:* always use `pwd -P`. Rejected because it is accurate but
surprising when the project lives behind a symlink.

### 4. One attributed text view, not a stack of controls

`displayField` returns styled pieces (ordinary text or escape) instead of a
`String`. The panel builds a single `NSAttributedString`:

- headings in bold secondary label colour;
- the command and the PIDs in `monospacedSystemFont`;
- escapes with a tinted background *and* a different weight, so colour is not
  the only signal;
- the fixed scope notice at the top.

It stays one selectable, read-only `NSTextView`, so VoiceOver can still read
everything without the panel taking focus. Semantic colours keep dark mode
working.

*Alternative:* an `NSStackView` of labels. Rejected because it needs more code
to compile, has harder scrolling, and splits the text that accessibility reads.

### 5. Measure the content, then clamp the height

Lay out the attributed string at the panel's content width with the text
view's layout manager. The panel height is the content plus the panel chrome,
clamped between today's minimum (176 pt) and the space available below the
prompt. The width rule stays as it is: 420 to 680 pt, within the visible frame.

### 6. Find the prompt with the CoreGraphics window list, and show the panel only once placed

After `evaluatePolicy` starts, poll `CGWindowListCopyWindowInfo(.optionOnScreenOnly)`
every 50 ms for up to 1 s. Look for a window owned by the LocalAuthentication UI
process. Without Screen Recording permission, the owner name and bounds are
available but the window title is not, so matching relies on owner name and
layer only.

- **Prompt found:** convert its CG bounds (origin top-left of the primary
  display) to Cocoa coordinates. Place the panel 12 pt below the prompt,
  centred on it.
- **Not found by the deadline:** use today's guess.

The panel is ordered front only after placement, so it never jumps. The prompt
itself takes a moment to appear, so the extra wait is mostly hidden.

*Alternatives:*

- Show the panel at the guess and move it later. Rejected because it jumps,
  and it can briefly cover the prompt.
- Accessibility APIs. Rejected because they need the user to grant permission.

When the panel cannot be shown, the snippet writes one line to FD 4, off the
main thread, as the existing "waiting" line does. It never includes request
fields:

```
Touch ID: request details panel not shown (<reason>).
```

The reasons:

- `no graphical session`: no frontmost app.
- `no room on screen`
- `could not open a window`: `setActivationPolicy` failed.
- `request details unreadable`: the parser rejected the pipe data.

### 7. A fixed scope notice

Text:

> Approving unlocks the whole dev-secret keychain, not only these secrets. It
> locks again after an hour without use, or when the Mac sleeps.

This matches `security set-keychain-settings -lut 3600` in `create_keychain`.
The text is static, so no keychain name is sent on the pipe.

### 8. Look up Liquid Glass at runtime, and fall back to today's style

The snippet looks up `NSGlassEffectView` with `NSClassFromString` and checks
that it responds to the properties it needs (`contentView`, `cornerRadius`)
before setting them through key-value coding. It uses the glass style only
when all of these hold:

- the class exists;
- the properties are there;
- the system is macOS 26 or later;
- Reduce Transparency is off
  (`NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency`).

Otherwise it builds today's plain titled panel around the same content. On
macOS before 26 no translucent-material fallback is attempted, as the user
decided.

*Why not name the class directly behind `#available(macOS 26, *)`?*
`#available` is checked at runtime, but the symbol must still exist at compile
time. The snippet is compiled by `swift -` against whatever SDK the Command Line
Tools provide. On a Mac with an older SDK it would fail to compile. That
surfaces as status 1, "authentication failed or was cancelled", with no
password fallback, so styling would lock the user out of Touch ID.

*Alternative:* `#if compiler(>=6.2)`. Rejected because it tracks the toolchain
version, not the SDK, and the two can differ.

### 9. Glass window frame

The glass style uses:

- style mask `[.titled, .fullSizeContentView, .nonactivatingPanel]`;
- `titlebarAppearsTransparent`, title hidden, standard window buttons hidden;
- `isOpaque = false`, clear background, shadow on;
- an `NSGlassEffectView` as the content view.

The panel keeps its `title` for accessibility and window lists. It keeps
`canBecomeKey` and `canBecomeMain` false, `.floating` level and the current
collection behaviour, so it still never takes focus. A titled window keeps the
system's corner radius, so the panel matches other macOS 26 and 27 windows
without hard-coded values.

*Alternative:* a borderless panel with hand-drawn corners. Rejected because it
needs more code, and corners and shadow drift from the system's.

### 10. Layout inside the single text view

This extends decision 4 and keeps one text view:

- **Header:** a `dev-secret` symbol (for example `key.horizontal`, never
  `touchid`), **dev-secret** in semibold, and the secondary line "Request
  details: respond in the macOS prompt".
- **Scope notice:** a callout with an inline `info.circle` symbol.
- **Section headings:** each starts with an inline SF Symbol, through an
  `NSTextAttachment` of `NSImage(systemSymbolName:)`. For example `person`,
  `key`, `terminal`, `folder` and `arrow.up.square`. The final symbols are
  chosen by eye.
- **Recessed boxes:** the command and process chain paragraphs use an
  `NSTextBlock` with a quaternary fill colour, padding and rounded appearance.
  Dense text then sits on a solid fill instead of directly on the glass.

The text view draws no background, so the glass or the plain window shows
through around the boxes. In the plain style the same attributed text is used,
so the content does not branch.

## Risks / Trade-offs

- **[Risk] The prompt's owner process name differs between macOS versions, or
  is not visible.** → An early spike task records the owner name on current
  macOS. Matching uses a short list of names. Anything else falls back to
  today's guess, so the worst case is today's behaviour.
- **[Risk] Another process running as the user opens a window with a matching
  owner name and pulls the panel away from the real prompt.** → This only
  changes where the panel sits. The panel decides nothing. The threat model
  already says such a process can draw an identical prompt (DS-1).
- **[Trade-off] A larger Swift snippet means a slower prompt on every unlock
  (DS-3).** → Measure compile and launch time before and after on the same Mac,
  and record the numbers in the PR. Keep the additions to the snippet minimal:
  one text view, no new frameworks beyond CoreGraphics, which AppKit already
  loads, and no SwiftUI.
- **[Trade-off] More is visible on screen.** The working directory and process
  chain may show usernames and project paths to anyone looking at the screen.
  → These are the same kind of exposure as the command arguments already shown.
  Note it in DS-1.
- **[Risk] Waiting up to 1 s to place the panel delays the details when the
  prompt is slow to appear.** → The macOS prompt cannot be answered faster than
  it appears. If testing shows the panel lagging noticeably behind the prompt,
  shorten the deadline.
- **[Risk] A native-looking panel is easier to mistake for part of the macOS
  prompt, so people may trust it more.** → The `dev-secret` header, no
  fingerprint symbol, no copy of the prompt's layout, and a DS-1 note that it is
  a `dev-secret` window.
- **[Trade-off] Apple's guidelines aim Liquid Glass at floating controls and
  navigation, not dense content.** → Glass is only the panel's frame and
  background. Dense text sits in recessed boxes with a solid fill. Legibility is
  checked on busy wallpapers in both appearances.
- **[Risk] `NSGlassEffectView`'s property names change, or the class behaves
  differently on a non-activating floating panel.** → Check with `responds(to:)`
  before using key-value coding, and fall back to the plain style. The spike
  checks the behaviour on macOS 27.
- **[Risk] My knowledge of the Liquid Glass APIs comes from macOS 26. macOS 27
  may add or change APIs (for example new glass variants).** → The spike task
  checks the macOS 27 SDK before code is written. The runtime lookup keeps any
  difference from breaking Touch ID.
- **[Risk] The pipe format changes, and an old stub or partial edit sends the
  old layout.** → The parser rejects mismatched counts. The skipped-panel note
  then makes the failure visible instead of silent.

## Migration Plan

There is nothing to migrate. Bash and Swift ship together in `bin/dev-secret`.
After the change, run `make update-hash` so `install.sh` pins the new script.
To roll back, revert the commit.

## Open Questions

- The exact owner name and window layer of the Touch ID prompt on the macOS
  versions we support. The spike task answers this. It does not change the
  approach, because anything unmatched falls back.
- The final colours, spacing, minimum height and SF Symbols. These will be
  tuned by eye on a Mac in light and dark mode, with and without glass.
- Whether macOS 27 offers a glass variant better suited to a content panel than
  the default. The spike answers this. Choosing a variant is a property
  setting, not a change of approach.
