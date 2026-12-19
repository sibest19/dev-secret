# Proposal

## Why

The panel that opens below the Touch ID prompt for `run` (#39, #40) has the right
information but is hard to read. The requester, the secret names and the whole
command sit in one block of plain text. The panel leaves out two things that
help you decide: where the command will run, and which chain of programs led to
the request. It also says nothing about how much an approval actually unlocks.
Its size is fixed. Its position is guessed from the screen centre, because
AppKit does not expose the native prompt's frame. When the guess cannot fit, the
panel is silently skipped. It also looks like an old utility window: a title
bar and a framed text box, out of place next to the macOS 26 and 27 system it
sits beside. The panel is the only place the full request is shown, so each of
these gaps weakens the decision it exists to support.

## What Changes

- **Clearer layout.** The panel shows labelled sections instead of one text
  block: requester, secret names, command, working directory and process chain.
  The command is in a monospaced font with one argument per line. Escaped
  invisible characters (`\n`, `\u{202E}`, `\xFF`) are styled so they stand out
  from ordinary text. The escaping rules themselves stay the same.
- **More context.** The panel adds:
  - the working directory the command will run in;
  - the chain of ancestor processes, shells included, from `dev-secret`'s
    parent upwards;
  - a fixed notice that approving unlocks the whole keychain, not only the
    secrets listed.
  `dev-secret` collects these fields in Bash and sends them on the existing
  private pipe, as it already does for the other request fields.
- **Placement and sizing.** The panel's height fits its content, up to a limit,
  and scrolls only past that limit. The panel tries to find the native prompt's
  window on screen and place itself directly below it. If it cannot, it falls
  back to today's guess. When the panel cannot be shown at all, `dev-secret`
  prints one line on stderr saying so. Before, nothing told you that details
  were missing.
- **Native look and feel (macOS 26 and later).** The panel uses a Liquid Glass
  background, a hidden title bar and rounded corners. A header names
  `dev-secret`, the section headings carry SF Symbols, and the command and
  process chain sit in recessed boxes so dense text is never directly on the
  glass. It follows light and dark mode and respects Reduce Transparency and
  Increase Contrast. It stays clearly a `dev-secret` window: it does not copy
  the system prompt's look or use the Touch ID fingerprint symbol.
  - On macOS before 26, or when Liquid Glass is not available to the code at
    runtime, the panel keeps today's plain window style. The new sections,
    context, sizing and placement still apply.
  - The styling must never stop Touch ID from working, whichever SDK `swift`
    compiles against.
- **Unchanged:**
  - The panel only appears for `run`.
  - It only informs: approval and cancellation stay in the macOS prompt.
  - Requests still take turns through the lock file.
  - Secret values are never read for the panel.
  - The short prompt text and the stderr line are not changed.

This change touches four related parts of the panel. Placement and the native
look carry most of the uncertainty. Finding the prompt's window and the Liquid
Glass APIs both have to be confirmed on a real Mac running macOS 27. If either
spike fails or grows, that part can move to its own change without holding
back layout and context.

## Capabilities

### New Capabilities

- `touch-id-request-panel`: the window shown with the Touch ID prompt for `run`.
  It covers what the panel shows, how it lays the information out, how it
  looks, where it appears, and what happens when it cannot be shown.

### Modified Capabilities

None. No specs exist in `openspec/specs/` yet.

## Impact

- **Code:** `bin/dev-secret`.
  - The Bash side: `ensure_unlocked` and `cmd_run` collect the working
    directory and process chain, and the pipe gets new fields.
  - The embedded Swift snippet: `readDetails`, `panelFrame`, `makePanel`,
    finding the prompt's window, and the window style.
- **Tests:**
  - `test/unit/touchid.bats`: the pipe format assertions for #39 change.
  - `test/stubs/touchid/swift` and `test/stubs/touchid/ps` may need small
    extensions.
  - The window itself can only be checked by hand on macOS.
- **Docs:**
  - `docs/THREAT_MODEL.md` DS-1: the panel now shows the working directory and
    process chain, and the same "information, not proof" limits apply to them.
    A more native look also makes the panel easier to mistake for part of the
    system prompt, which it is not.
  - DS-3 still applies, and a larger Swift snippet makes each prompt slower to
    compile.
  - The README Touch ID section, the man page, and `CHANGELOG.md` (Unreleased).
- **Installer:** `install.sh` needs `make update-hash` after `bin/dev-secret`
  changes.
- **Dependencies:** none new.
  - Finding the prompt's window uses CoreGraphics window listing, which needs
    no extra permission for window bounds and owner names.
  - Liquid Glass comes from AppKit on macOS 26 and later, and is looked up at
    runtime so older SDKs still compile.
