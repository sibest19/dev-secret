# Spec Delta

## Purpose

The request panel shows the full `run` request next to the macOS Touch ID
prompt. The prompt has room for only one short line, so the panel lets the
person approving see what they are approving before they decide.

## ADDED Requirements

### Requirement: Panel is shown only for run, and only informs
The panel SHALL open only for a Touch ID request made by `run`. Approval and
cancellation SHALL happen only in the macOS prompt. The panel SHALL NOT accept
focus or input, and it SHALL close when the prompt ends.

#### Scenario: Other commands show no panel
- **WHEN** Touch ID is requested for `get`, `set`, `list`, `delete`, `import-env` or `keychain unlock`
- **THEN** no request details are sent and no panel opens

#### Scenario: Panel closes with the prompt
- **WHEN** the person approves, cancels, or the request is interrupted
- **THEN** the panel closes, and approval is decided only by the macOS prompt

### Requirement: Request details are sent privately and never include secret values
`dev-secret` SHALL send every panel field on a private pipe. It SHALL NOT put
them in a file, a command-line argument, the environment or the terminal. It
SHALL NOT read any secret value to build the panel.

#### Scenario: New fields use the same channel
- **WHEN** `run` asks for Touch ID
- **THEN** the requester, working directory, process chain, secret names and command arguments all arrive on the private pipe, and none of them is printed on stderr

### Requirement: Panel shows the request in labelled sections
The panel SHALL show these sections, each with its own heading, in this order:
requester, secret names with their count, command, working directory and process
chain. The requester section SHALL be left out when there is no requester.

#### Scenario: Full request
- **WHEN** `claude` runs `dev-secret run GITHUB_TOKEN NPM_TOKEN -- npm publish` from `~/code/app`
- **THEN** the panel shows separate headed sections for the requester `claude`, the 2 secret names, the command, `~/code/app` and the process chain

#### Scenario: No requester
- **WHEN** `run` is started directly from a shell
- **THEN** the panel has no requester section, and the other sections are shown

### Requirement: Command is shown one argument per line in a monospaced font
The command section SHALL show each argument on its own line, quoted, in a
monospaced font, in the order the command receives them. Empty arguments SHALL
stay visible as `""`.

#### Scenario: Arguments with spaces and empty strings
- **WHEN** the command is `deploy "" "two words"`
- **THEN** the command section shows three lines: `"deploy"`, `""` and `"two words"`

### Requirement: Invisible and ambiguous characters are escaped and visibly marked
Control, format, line and paragraph separator, and default-ignorable characters
SHALL be shown as escapes. Invalid UTF-8 SHALL be shown as `\xHH` bytes. Quotes
and backslashes SHALL be escaped, so an escape can never be mistaken for literal
text. Every escape SHALL be styled differently from the text around it.

#### Scenario: Bidirectional override in an argument
- **WHEN** an argument contains U+202E
- **THEN** it is shown as `\u{202E}` in a distinct style, and the text after it is not reordered

#### Scenario: Literal backslash sequence
- **WHEN** an argument contains the literal characters `\n`
- **THEN** it is shown as `\\n` without the escape style, so it is not confused with a newline

### Requirement: Panel shows the working directory
The panel SHALL show the working directory of the `dev-secret` process, which is
the directory the command will run in. Characters in the path SHALL be escaped
under the same rules as arguments.

#### Scenario: Run from a project folder
- **WHEN** `run` is started in `/Users/me/code/app`
- **THEN** the working directory section shows `/Users/me/code/app`

### Requirement: Panel shows the process chain
The panel SHALL list the ancestor processes of `dev-secret`, shells included. It
SHALL start at the parent and go up to, but not include, PID 1, and list at most
10 processes. Each entry SHALL show the process name and PID. If the chain was
cut off at 10, or a process could not be read, the panel SHALL say the list is
incomplete.

#### Scenario: Agent in a terminal
- **WHEN** the ancestors are `zsh`, then `claude`, then `Terminal`
- **THEN** the process chain section lists `zsh`, `claude` and `Terminal` in that order, each with its PID

#### Scenario: Chain cannot be read
- **WHEN** a process cannot be read while walking the chain
- **THEN** the section lists the processes found so far and says the list is incomplete

### Requirement: Panel states the scope of an approval
The panel SHALL include a fixed notice. It SHALL say that approving unlocks the
whole `dev-secret` keychain, not only the secrets listed, and that the keychain
locks again after an hour without use or when the Mac sleeps.

#### Scenario: Notice is always present
- **WHEN** the panel opens
- **THEN** it shows the notice about the scope of the approval, whatever the request

### Requirement: Panel height fits its content
The panel SHALL size its height to its content, between a minimum and a maximum
height that leaves the native prompt uncovered. It SHALL scroll only when the
content is taller than the maximum. Its width SHALL fit the screen.

#### Scenario: Short request
- **WHEN** the request has one secret and a short command
- **THEN** the panel is no taller than its content and shows no scroll bar

#### Scenario: Very long command
- **WHEN** the command has more arguments than fit at the maximum height
- **THEN** the panel stops at its maximum height and the content scrolls

### Requirement: Panel is placed below the native prompt
The panel SHALL place itself directly below the native Touch ID prompt when it
can locate the prompt's window. Otherwise it SHALL use a fallback position below
the centre of the screen that has the pointer. The panel SHALL never cover the
native prompt.

#### Scenario: Prompt window found
- **WHEN** the prompt's window is visible on screen
- **THEN** the panel's top edge sits just below the prompt, horizontally centred on it

#### Scenario: Prompt window not found
- **WHEN** the prompt's window cannot be located
- **THEN** the panel uses the fallback position and the request carries on normally

### Requirement: Skipped panel is reported on stderr
When the panel cannot be shown for a `run` request, `dev-secret` SHALL print one
line on stderr saying the details panel was not shown and why. The line SHALL
NOT include any request details. The Touch ID request SHALL carry on.

#### Scenario: Screen too small
- **WHEN** `run` asks for Touch ID and no screen has room for the panel
- **THEN** stderr gets one line saying the details panel was not shown, the macOS prompt still appears, and its result decides as before

#### Scenario: No graphical session
- **WHEN** `run` asks for Touch ID without a usable graphical session
- **THEN** stderr gets one line saying the details panel was not shown

### Requirement: Panel uses Liquid Glass on macOS 26 and later
On macOS 26 and later, when Liquid Glass is available at runtime, the panel
SHALL have a Liquid Glass background, a hidden title bar and rounded corners.
Dense text SHALL sit in recessed boxes, not directly on the glass. Otherwise
the panel SHALL keep today's plain window style, with the same content and
behaviour.

#### Scenario: macOS 27
- **WHEN** the panel opens on macOS 27
- **THEN** it has a Liquid Glass background with no visible title bar, and the command and process chain sit in recessed boxes

#### Scenario: macOS 15
- **WHEN** the panel opens on macOS 15
- **THEN** it uses today's plain titled window style and shows the same sections

### Requirement: Panel stays readable under display and accessibility settings
The panel SHALL stay legible in light and dark mode, with Increase Contrast,
and over any wallpaper or window behind it. With Reduce Transparency turned on,
the panel SHALL use an opaque background.

#### Scenario: Reduce Transparency
- **WHEN** Reduce Transparency is on and the panel opens on macOS 27
- **THEN** the panel background is opaque and all text is legible

#### Scenario: Busy wallpaper in dark mode
- **WHEN** the panel opens in dark mode over a high-contrast, colourful background
- **THEN** every section heading, argument and escape is legible

### Requirement: Panel identifies itself as dev-secret
The panel SHALL show a header naming `dev-secret`. The header SHALL say that
the panel shows request details and that the response belongs in the macOS
prompt. The panel SHALL NOT use the Touch ID fingerprint symbol, and SHALL NOT
copy the layout of the system authentication prompt.

#### Scenario: Header is visible
- **WHEN** the panel opens
- **THEN** its header names `dev-secret` and tells the person to respond in the macOS prompt, and no fingerprint symbol appears

### Requirement: Styling never prevents Touch ID
How the panel looks SHALL NOT affect whether the Touch ID request can run.
Whatever SDK the snippet is compiled against, it SHALL compile and run. The
style SHALL be chosen at runtime from what the running system provides, and
the panel SHALL use the plain style when the native look is not available.

#### Scenario: Older Command Line Tools on macOS 27
- **WHEN** `swift` compiles against an SDK older than macOS 26 on a Mac running macOS 27
- **THEN** the snippet compiles, the Touch ID prompt appears and decides as usual, and the panel's style is chosen from what macOS 27 provides at runtime
