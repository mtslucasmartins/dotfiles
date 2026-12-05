# Dotfiles

Clone and run one command. It tells you which OS it found, then asks for a
**full** install or an **interactive** one where you go category by category
(terminal, common tools, config links, SDKs, containers, dev tools, cloud CLIs)
and choose all, pick, or skip. You see the plan before anything installs.

```sh
git clone https://github.com/mtslucasmartins/dotfiles.git ~/dotfiles
cd ~/dotfiles
make install             # or ./install: interactive
make install-all         # or ./install --all: everything, no questions
./install --public-only  # leave out the private personal layer
./install --dry-run      # answer the questions, see the plan, install nothing
```

Not run from a terminal (CI, a pipe), it installs everything without asking.
Needs only `bash` and `git` (on macOS, `git` comes with the Xcode Command Line
Tools). Re-running is safe: every step skips
what's already done.

A failed step doesn't stop the run. Every selected step is tried, and at the
end a summary lists what changed (**success**), what was already there
(**unchanged**) and what **failed**, with the reason. Fix it and re-run;
finished steps skip. An existing real file where a link goes (say a default
`~/.zshrc`) is moved to `~/.zshrc.backup.<time>` instead of failing.

## Config layers

The "Configuration links" category links each layer's configs from its `links`
file, one `target source` pair per line (source relative to the layer):

```
~/.zshrc          zsh/.zshrc
~/.vimrc          vim/.vimrc
```

| Step | Links file | Offered |
|---|---|---|
| dotfiles | `links` | always |
| personal | `personal/links` (private submodule) | unless `--public-only` |

A correct link is left alone, a wrong one is replaced, and a real file or
folder is moved aside first. Broken links into the layer, next to its targets,
are removed, so deleting a line cleans up its link. Later layers win where
paths overlap. The personal submodule uses SSH: on a new
machine without a key on GitHub that step fails with instructions to add one,
the rest still installs, and you re-run afterwards.

## What gets installed

One script per tool in `scripts/`. The catalog at the top of `./install` lists
every step with its category and the order they run in:

| Script | Installs |
|---|---|
| `base.sh` | Always runs: Homebrew on macOS; curl, git, unzip and CA certificates on Linux |
| `common.sh` | vim, tmux, tree, jq (apt / Homebrew), one step each |
| `zsh.sh` | zsh (macOS already has it) |
| `oh-my-zsh.sh` | Oh My Zsh (keeps our `~/.zshrc`) |
| `starship.sh` | Starship → `~/.local/bin` |
| `fonts.sh` | Nerd Fonts (CodeNewRoman, Ubuntu), pinned by `NERD_FONTS_VERSION` |
| `herdr.sh` | herdr → `~/.local/bin` (upgrade with `herdr update`) |
| `golang.sh` | Go → `/usr/local/go`, pinned by `GO_VERSION` |
| `asdf.sh` | asdf plus the languages it's given, at the versions in `asdf/.tool-versions` (java, maven, nodejs, python, rust/cargo, uv: one step each). Python's build dependencies come with the python step |
| `dotnet.sh` | .NET SDK → `~/.dotnet` from Microsoft's `dotnet-install.sh`, pinned by `DOTNET_CHANNEL` (10.0 LTS); ICU via apt on Linux. Projects pick an SDK with `global.json` |
| `gh.sh`, `gcloud.sh`, `heroku.sh` | GitHub, Google Cloud and Heroku CLIs from their official apt repos (Homebrew on macOS) |
| `awscli.sh` | AWS CLI v2 from AWS's official installer (Homebrew on macOS) |
| `docker.sh` | Linux: Docker Engine + Compose plugin from Docker's apt repo, and adds you to the `docker` group. macOS: Colima + docker CLI + Compose from Homebrew (`colima start` to run the engine) |
| `flatpak.sh` | Flatpak + the Flathub remote (Linux only) |
| `claude.sh`, `codex.sh`, `cursor-agent.sh` | Claude Code, Codex and Cursor's agent CLI (`agent`) from their official installers → `~/.local/bin` |
| `zed.sh` | Zed editor from Zed's installer (`/Applications` on macOS, `~/.local/zed.app` on Linux; `zed` CLI → `~/.local/bin`) |
| `default-shell.sh` | Sets zsh as the login shell |

To add a tool: write `scripts/<tool>.sh` (start with `source .../lib.sh` and
`skip_if_installed <tool>`), then add a line to the `STEPS` catalog in `./install`. In it, use
`unchanged "msg"` when there's nothing to do, `fail "msg"` to stop with a
reason, and `brew_install` on macOS. Don't set an EXIT trap: `lib.sh` uses it
to report the outcome.

## Testing

Runs the whole bootstrap in fresh Ubuntu containers (needs Docker):

```sh
make test                          # ubuntu:24 and ubuntu:26, committed HEAD
make test TARGET=ubuntu:26         # one target
make test WORKTREE=1               # include uncommitted changes
make test TARGET=ubuntu:24 DEBUG=1 # shell into the container afterwards
```

Each run installs twice (the second run must change nothing), then checks the
tools, symlinks, login shell, that every alias in the personal aliases file is
defined in zsh, and that zsh starts without errors.

CI (`.github/workflows/test.yml`) runs the same test on Ubuntu 24.04, Ubuntu
26.04 and macOS in parallel on every push. It fetches the personal submodule
with a read-only deploy key stored in the `PERSONAL_DOTFILES_DEPLOY_KEY` secret. macOS can't
run in Docker; see `docs/how-it-works.md`.

## Not wired in

`vscode/` and `themes/` are kept in the repo but not linked; copy them manually.

## Roadmap

- **Secrets:** keep untracked `{profile}/secrets/.env.secrets`, with a
  `make check-secrets` that compares it against a tracked `.env.secrets.template`.
- **macOS CI:** a GitHub Actions `macos-latest` job running `./install`.
