# How it works

## `./install`

1. Prints the OS it found, then asks for a full or an interactive install.
   Interactive goes through each category: all, pick (yes/no per step), or
   skip. It shows the plan and asks before doing anything. With `--all`, or
   when stdin isn't a terminal (CI), it selects everything without asking.
2. Fetches the `dotbot` submodule (pinned to a release tag) and asks for sudo
   once, keeping it fresh in the background.
3. Runs the selected steps in catalog order (the `STEPS` list at the top of
   the file). `base` always runs first. A step is a script, run as
   `INSTALL_STEP=<id> bash scripts/<tool>.sh [args]`, or a config layer.
4. Prints the summary: success, unchanged, failed, and what wasn't selected.

Nothing stops at a failure. Each script adds its own row to the summary
through `lib.sh`; `./install` adds one for a script that couldn't start.

## Config layers

A layer step runs Dotbot twice on the layer's `install.conf.yaml`: first
`clean`, `link` and `create` (captured, to count changes and backups), then
any other directive. The private layers (`personal`, `picpay`) are cloned
first; that fails cleanly without an SSH key on GitHub.

The configs step runs before the terminal steps, so oh-my-zsh finds our
`~/.zshrc` and keeps it.

## Writing an install script

```bash
#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"   # set -euo pipefail, helpers
skip_if_installed mytool                            # "unchanged" if already there

curl -fsSL https://example.com/install.sh | sh
has mytool || fail "installer ran, but mytool is not on PATH"
```

`lib.sh` provides `log`, `has`, `is_linux`, `is_macos`, `skip_if_installed`,
`unchanged`, `fail`, `install_packages` (apt or Homebrew, only what's missing)
and `brew_install`. It puts `~/.local/bin` on `PATH`, loads Homebrew's
environment, sets `USER` when it's missing, and reports the script's outcome
on exit, so scripts must not set their own EXIT trap.

Then add the script to the `STEPS` catalog in `./install`.

Keep each tool in its own script so a changed installer is a one-file fix. Pin a
version when the installer supports it (see `NERD_FONTS_VERSION` in `fonts.sh`).

## Link files, not folders, when a tool writes next to its config

herdr writes sockets, logs and sessions into `~/.config/herdr/`. Linking the
whole folder would put them in the repo, so the personal layer links only
`~/.config/herdr/config.toml`.

## Tests

`tests/run_tests.sh` (or `make test`) builds `tests/docker/ubuntu-*/Dockerfile`.
Each image has only sudo, git, python3 and certificates, plus the stock `ubuntu`
user with passwordless sudo. Then it runs `tests/smoke.sh` inside:

1. Clones committed HEAD from the read-only mount (`WORKTREE=1` copies the
   working tree instead). Private submodules are cloned from the host's checkout.
2. Runs `./install` twice (no terminal, so it installs everything). Both runs
   must exit 0.
3. Checks tools, symlinks, login shell, and `zsh -i -c exit` with empty stderr.

Docker can't run macOS. Use a GitHub Actions `macos-latest` runner, or Tart on an
Apple Silicon Mac.
