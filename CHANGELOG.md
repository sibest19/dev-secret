# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and
this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed

- The panel below the Touch ID prompt for `run` showed the request as one block
  of plain text in a fixed-size window, at a position guessed from the centre of
  the screen, and was left out without a word when it did not fit. It now shows
  the program that asked, the secret names, the command one argument per line,
  the working directory and the chain of processes that led to the request,
  each under its own heading, with a notice that approving unlocks the whole
  keychain. Escaped invisible characters stand out from the text around them.
  The panel sits directly below the prompt, is as tall as its content, and uses
  Liquid Glass on macOS 26 and later. When it cannot be shown, `dev-secret` now
  prints one line on stderr saying so.

### Fixed

- The installer used to suggest `dev-secret init` after every install. It now
  shows that hint only when the configured keychain file is missing
  ([#25](https://github.com/sibest19/dev-secret/issues/25)).

## [0.5.0] - 2026-11-28

### Changed

- The Touch ID prompt for `run` only had room for the first 40 characters of
  the command, which is rarely enough to tell what you are approving. A
  `dev-secret` panel now opens below the prompt with the whole command, the
  program that asked and every secret name. Invisible characters in arguments
  are shown as escapes. Touch ID requests from `dev-secret` now take turns, so
  a panel is not shown next to another `dev-secret` request's prompt
  ([#39](https://github.com/sibest19/dev-secret/issues/39)).
- Interrupting a Touch ID request, or a request that failed for an unexpected
  reason, used to ask for the keychain password. It now stops. The password is
  still asked when Touch ID cannot be used: no sensor or fingerprints, a
  lockout, or no `swift`
  ([#39](https://github.com/sibest19/dev-secret/issues/39)).
- Future versions are licensed under AGPL-3.0-or-later instead of MIT. Versions
  previously published under MIT retain their original license
  ([#32](https://github.com/sibest19/dev-secret/issues/32)).

## [0.4.0] - 2026-10-16

### Changed

- The Touch ID prompt always said "Unlock dev-secrets keychain", whatever was
  asking and whatever it would do with the secrets. It now names the program
  that started `dev-secret`, the action, the command for `run`, and every
  secret involved, for example `let claude read GITHUB_TOKEN with dev-secret`.
  The same text is printed on stderr before the prompt. `import-env` now asks
  for Touch ID after you confirm the import, so the prompt can list those
  secrets, and not at all when there is nothing to import
  ([#26](https://github.com/sibest19/dev-secret/issues/26)).

## [0.3.0] - 2026-10-14

### Added

- Releases now include their signed build provenance as an asset,
  `dev-secret-X.Y.Z.intoto.jsonl`. Before, it was only available through
  GitHub's attestations API. `SECURITY.md` explains how to verify a download
  with it ([#17](https://github.com/sibest19/dev-secret/issues/17)).

### Changed

- `install.sh` installed whatever `bin/dev-secret` was on `main`, checked against
  a hash that also came from `main`. It now downloads the `dev-secret` asset of
  a pinned release, and is itself published as a release asset: install with
  `curl -fsSL https://github.com/sibest19/dev-secret/releases/latest/download/install.sh | bash`
  ([#8](https://github.com/sibest19/dev-secret/issues/8)).

## [0.2.1] - 2026-10-14

### Fixed

- A Touch ID lockout (too many failed attempts) was reported as "Touch ID not
  available", while `doctor` said Touch ID was available. The fallback message,
  `doctor`, `keychain status` and `biometric status` now share one check and
  name the reason, including how to clear a lockout ([#14](https://github.com/sibest19/dev-secret/issues/14)).

## [0.2.0] - 2026-10-14

### Added

- Repository scaffolding: bats test suites (unit and integration), ShellCheck and
  shfmt checks, CI and release workflows, man page, bash and zsh completions,
  Homebrew formula template.
- `scripts/check-bash32`, run by `make lint`, rejects bash 4+ syntax.
- `SECURITY.md` and `docs/THREAT_MODEL.md`, documenting known weaknesses DS-1 to DS-5.

### Changed

- The script now runs under `/bin/bash` (macOS's bash 3.2) instead of whichever
  `bash` comes first on `PATH`.

### Fixed

- `import-env` stored whitespace before an inline comment, a whole comment after a
  tab, and the quote characters of a quoted value followed by a comment or
  trailing spaces as part of the secret ([#2](https://github.com/sibest19/dev-secret/issues/2)).
- Secret values and the keychain password no longer appear in process arguments,
  where `ps` shows them to other local users: they are sent to `security -i` on
  stdin, and `run` passes values through the environment. Values over about
  1.9 KB still use an argument, with a warning ([#6](https://github.com/sibest19/dev-secret/issues/6)).
- `keychain biometric enable` failed when re-enrolling an existing Touch ID
  credential ([#4](https://github.com/sibest19/dev-secret/issues/4)).
- `set --stdin` stored trailing newlines, and `get`/`run` returned any value
  containing a newline, tab or non-ASCII character as hex. Trailing
  newlines are now dropped on input, and values are read back byte-exact,
  including ones stored by earlier versions ([#1](https://github.com/sibest19/dev-secret/issues/1)).
- `init` corrupted the user keychain search list: indented `security list-keychains`
  output was parsed wrongly, so every run added mangled paths and duplicated the
  dedicated keychain.
- `init` aborted with "unbound variable" on bash 3.2 when the search list was empty.
- `set` failed (or showed a GUI authorization prompt) when overwriting an existing
  secret.

## [0.1.0]

Initial version (`c2f59b8`), installed from `main` with `install.sh`; never tagged.

[Unreleased]: https://github.com/sibest19/dev-secret/compare/v0.5.0...HEAD
[0.5.0]: https://github.com/sibest19/dev-secret/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/sibest19/dev-secret/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/sibest19/dev-secret/compare/v0.2.1...v0.3.0
[0.2.1]: https://github.com/sibest19/dev-secret/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/sibest19/dev-secret/releases/tag/v0.2.0
[0.1.0]: https://github.com/sibest19/dev-secret/tree/c2f59b8
