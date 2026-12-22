---
name: dev-secret
description: Handle secrets (API keys, tokens, passwords, credentials) through dev-secret, the macOS keychain CLI. Use whenever a task needs a secret, an env var such as *_API_KEY or *_TOKEN, a login for a CLI or API, or when about to ask the user to paste a credential or to put one in a file, a .env, a command line or a log.
compatibility: macOS with dev-secret on PATH (https://github.com/sibest19/dev-secret).
---

# dev-secret

Secrets are stored in `dev-secret`, a dedicated macOS keychain unlocked with Touch ID when enrolled, otherwise with the keychain password.

If `dev-secret` is not on `PATH`, say so and point the user to the [install instructions](https://github.com/sibest19/dev-secret#install). Do not install it yourself.

## Rules

- Never ask the user to paste a secret.
- Never write a secret value to a file, a command line, a log, or your output.
- Every `dev-secret` command that reads or writes secrets, including `list`, can trigger a Touch ID or password prompt. Before running one, tell the user which secret you need (or that you want to see which secrets exist) and why, so the prompt is never a surprise.
- You are allowed to run `dev-secret list` to find out which secrets are available.

## Commands

- `dev-secret list` shows the secret names, not their values.
- `dev-secret run NAME [NAME ...] -- command [args...]` runs a command with those secrets as environment variables. Prefer this: the value reaches only that one process. One run is one prompt, so put several commands in a single `bash -c '…'` after `--`.
- Use `dev-secret get NAME` only to pipe a value straight into another command, never to display it.
- If a secret is missing, tell the user to add it themselves with `dev-secret set NAME` in their own terminal.
