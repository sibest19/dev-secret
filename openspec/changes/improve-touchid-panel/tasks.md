# Tasks

Tasks marked **(Mac)** need a real Mac with Touch ID. They cannot be verified
in CI or on Linux.

## 1. Spike and baseline (Mac)

- [x] 1.1 **(Mac)** Record the owner name, owner PID path and window layer of
  the Touch ID prompt. Use a throwaway Swift script that calls
  `CGWindowListCopyWindowInfo(.optionOnScreenOnly)` while a
  `LAContext.evaluatePolicy` prompt is open, without Screen Recording
  permission. Verify by pasting the matching window entry and the macOS version
  into the PR description. If no usable entry exists, stop and move placement
  to its own change, as the proposal allows.
- [x] 1.2 **(Mac)** Measure the current prompt's compile-and-show time for
  `dev-secret run` against a throwaway keychain with `HOME` set to a temporary
  directory: median of 5 runs, from command start to prompt visible. Verify by
  recording the numbers in the PR description.
- [ ] 1.3 **(Mac)** Liquid Glass spike on macOS 27 with the current Command
  Line Tools. Use a throwaway Swift script, compiled with `swift -` like the
  snippet, that does three things:
  - looks up `NSGlassEffectView` with `NSClassFromString`;
  - checks `responds(to:)` for `contentView` and `cornerRadius`, and lists any
    macOS 27 glass variants or properties in the SDK headers;
  - shows a glass, non-activating, floating `NSPanel` while an `evaluatePolicy`
    prompt is open.

  Verify by noting in the PR description:
  - that the glass renders without taking focus;
  - what Reduce Transparency does to it;
  - that the same script compiles and falls back cleanly when built against an
    SDK older than macOS 26.

  If glass cannot work on a non-activating panel, stop and move the look to
  its own change, as the proposal allows.

## 2. Bash: collect and send the new fields

- [x] 2.1 Replace `requester_name` with one process walk. It fills global
  arrays of `(pid, name)` for up to 10 ancestors and sets a "complete" flag,
  then derives the requester from the first non-shell entry (design decision
  2). Keep it bash 3.2 compatible. Verify that every existing #26 requester test
  in `test/unit/touchid.bats` passes unchanged, and that `make lint` passes.
- [x] 2.2 Send the new pipe format from `ensure_unlocked` for `run` only:
  `requester, cwd, chain_complete, chain_count, (pid, name)…, name_count, names…, argv…`.
  The working directory is `$PWD`, or `pwd -P` when that is empty. Update the
  two #39 pipe tests to the new layout. Add unit tests that use `FAKE_PS_CHAIN`
  for:
  - a full chain ending at PID 1 (complete);
  - a chain longer than 10 (incomplete);
  - `ps` failing part-way (incomplete);
  - a working directory containing a newline.
  Verify with `make test-unit`.
- [x] 2.3 Add a unit test that the new fields never reach stderr for `run`.
  Verify the test fails if the working directory or chain is echoed with
  `info`, then passes.
- [x] 2.4 Confirm that "only run sends details for the panel (#39)" still
  passes. Verify with `make test-unit`.

## 3. Swift: parse and render the panel

- [ ] 3.1 Update `readDetails` to parse the new format and reject any count
  mismatch. Verify on a Mac with a throwaway harness: feed valid, truncated and
  over-counted inputs on FD 3. Only the valid one yields details.
- [ ] 3.2 Change `displayField` to return styled pieces (ordinary text or
  escape) with the current escaping rules unchanged. Verify on a Mac with a
  harness on these inputs:
  - U+202E;
  - a literal `\n`;
  - an embedded quote;
  - a real newline;
  - invalid UTF-8 (`\xFF`);
  - `café ✓`.
  Each gives the same escaped text as today, with escape pieces marked and
  literal backslashes not marked.
- [ ] 3.3 Build the attributed panel text (design decision 4):
  - the scope notice;
  - headed sections in spec order, with the requester left out when it is
    empty;
  - one monospaced, quoted argument per line;
  - the working directory, escaped;
  - the process chain as `name (pid)`, with "list incomplete" when the flag
    is 0;
  - escapes styled with a background and a weight change.

  Verify **(Mac)** by running `run` with the #39 test arguments in light and
  dark mode, and checking every spec scenario under "labelled sections",
  "one argument per line", "escaped and visibly marked", "working directory",
  "process chain" and "scope of an approval".
- [ ] 3.4 Size the panel from the measured text height, clamped between 176 pt
  and the space below the prompt (design decision 5). Verify **(Mac)** with:
  - a one-secret `run -- true`: no scroll bar, the panel no taller than its
    content;
  - a 200-argument command: the panel at maximum height and scrolling.
- [ ] 3.5 Check that VoiceOver still reads the whole panel text without the
  panel taking focus. Verify **(Mac)** with VoiceOver on: the macOS prompt keeps
  focus and the panel text can be navigated.
- [ ] 3.6 Add the style choice (design decision 8). Use the glass style only
  when the runtime lookup succeeds, the system is macOS 26 or later, and Reduce
  Transparency is off. Otherwise use today's plain titled panel. Never reference
  a macOS 26 symbol by name. Verify **(Mac)** that:
  - the snippet compiles and Touch ID works with the current SDK;
  - the same holds against an SDK older than macOS 26 (from spike 1.3), with
    the plain style shown;
  - Reduce Transparency on gives the plain style.
- [ ] 3.7 Build the glass window frame (design decision 9): full-size content,
  transparent hidden title bar, no window buttons, clear background with a
  shadow, and `NSGlassEffectView` as the content view. Focus behaviour is
  unchanged. Verify **(Mac)** on macOS 27 that the panel shows glass with
  system-rounded corners, no title bar or buttons, and that the macOS prompt
  keeps focus.
- [ ] 3.8 Add the header, the scope callout, the heading symbols and the
  recessed boxes for the command and process chain (design decision 10). Use no
  `touchid` symbol. Verify **(Mac)** against the spec scenarios under
  "identifies itself as dev-secret" and "Liquid Glass on macOS 26 and later",
  in both the glass and plain styles.
- [ ] 3.9 Check legibility. Verify **(Mac)** in light mode, in dark mode, with
  Increase Contrast, and over a busy colourful wallpaper. Attach screenshots of
  the glass style in light and dark mode and of the plain style to the PR
  description.

## 4. Swift: placement and skipped-panel note

- [ ] 4.1 After `evaluatePolicy` starts, poll the CoreGraphics window list every
  50 ms for up to 1 s for the owner found in 1.1. Convert the bounds to Cocoa
  coordinates and place the panel 12 pt below the prompt, centred on it. Order
  the panel front only once placed. Fall back to the current `panelFrame` guess
  at the deadline. Verify **(Mac)** with:
  - the prompt on the main and a secondary display: the panel sits below the
    prompt and never covers it;
  - the owner match temporarily broken: the fallback is used and the request
    still completes.
- [ ] 4.2 Write `Touch ID: request details panel not shown (<reason>).` on FD 4,
  off the main thread, for each skip path. The reasons are `no graphical
  session`, `no room on screen`, `could not open a window` and `request details
  unreadable`. Verify **(Mac)**:
  - over SSH, the line appears with `no graphical session` and Touch ID still
    decides;
  - with a deliberately malformed pipe, it appears with `request details
    unreadable`;
  - the line never contains request fields.
- [ ] 4.3 Confirm that interruption and teardown still work with the polling
  in place. Verify **(Mac)** that Ctrl-C during the 1 s placement window closes
  the panel, ends the request with status 1 and does not ask for the password.
  Verify that `make test-integration` passes.

## 5. Docs, security notes and release bookkeeping

- [ ] 5.1 Update `docs/THREAT_MODEL.md`:
  - DS-1: the panel now shows the working directory and process chain; process
    names are self-chosen and only information; another process can pull the
    panel's position (design risk); the native look does not make it part of
    the macOS prompt, and any process can draw a window that looks the same.
  - DS-3: the snippet now also uses the CoreGraphics window list.

  Verify that the text matches the implemented behaviour.
- [ ] 5.2 Update the README Touch ID section and `man/dev-secret.1` to describe
  the new sections, the scope notice, the placement below the prompt, the
  Liquid Glass look on macOS 26 and later (plain style otherwise) and the
  stderr line when the panel is skipped. Remove "On a screen too small to fit
  both, only the prompt is shown" in favour of the new note. Verify by reading
  both against the spec.
- [ ] 5.3 Add a `CHANGELOG.md` entry under Unreleased → Changed. Verify that it
  follows the existing Keep a Changelog style.
- [ ] 5.4 Run `make update-hash`, then `make check`. Verify that `make check`
  passes locally on macOS and in CI.

## 6. Integration check (Mac)

- [ ] 6.1 **(Mac)** Repeat the timing from 1.2 on the same Mac. Verify that
  the before and after medians are both in the PR description. Flag any
  increase above 15% for review before merging.
- [ ] 6.2 **(Mac)** End-to-end: from an agent session (for example `claude`),
  run `dev-secret run GITHUB_TOKEN -- printenv GITHUB_TOKEN | wc -c` against a
  throwaway keychain. Verify that the panel shows all sections correctly
  placed, approving runs the command, and cancelling stops it with no password
  fallback.

## Workflow follow-up

- Open one PR for this change, separate from the OpenSpec setup, per AGENTS.md.
- Archive the change with `openspec archive improve-touchid-panel` after the PR
  merges, so `openspec/specs/touch-id-request-panel/spec.md` is created.
