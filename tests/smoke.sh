#!/usr/bin/env bash
# Runs INSIDE the test container. Gets the repo into ~/dotfiles the way a new
# machine would, runs the install entry point twice, then checks the result.
#
# Env (set by run_tests.sh, or by CI when run directly on a macOS runner):
#   SOURCE  commit | worktree   what to test (default: commit)
#   ENTRY   install command, run from the repo root (default: ./install)
#   SRC     repo to test (default: /src, the container mount)

set -uo pipefail

readonly SRC="${SRC:-/src}"
readonly DEST="$HOME/dotfiles"
readonly SOURCE="${SOURCE:-commit}"
readonly ENTRY="${ENTRY:-./install}"

readonly GREEN=$'\033[32m' RED=$'\033[31m' BOLD=$'\033[1m' RESET=$'\033[0m'
passed=0
failed=0
had_real_vimrc=0

function step { printf '\n%s==> %s%s\n' "$BOLD" "$1" "$RESET"; }
function ok   { printf '%sPASS%s %s\n' "$GREEN" "$RESET" "$1"; passed=$((passed + 1)); }
function ko   { printf '%sFAIL%s %s\n' "$RED" "$RESET" "$1"; failed=$((failed + 1)); }

function check {
	local description="$1"
	shift
	if "$@" >/dev/null 2>&1; then ok "$description"; else ko "$description"; fi
}

function get_repo {
	if [[ $SOURCE == worktree ]]; then
		step "Copying working tree (includes uncommitted changes)"
		mkdir -p "$DEST"
		# Sockets and other special files are skipped by tar with a warning.
		tar -C "$SRC" -cf - . 2>/dev/null | tar -C "$DEST" -xf -
	else
		step "Cloning committed HEAD (uncommitted changes are NOT tested)"
		git clone --quiet "$SRC" "$DEST" || return 1
		# Submodules use SSH URLs, which can't work here. Point the ones that are
		# checked out on the host at their local copy; others stay unreachable.
		git -C "$DEST" submodule init >/dev/null 2>&1
		local path
		while read -r _ path; do
			# A checked-out submodule has its own .git file; an empty dir doesn't.
			if [[ -e "$SRC/$path/.git" ]]; then
				git -C "$DEST" config "submodule.$path.url" "$SRC/$path"
				echo "  submodule '$path' -> local copy"
			else
				echo "  submodule '$path' not checked out on host (skipped)"
			fi
		done < <(git -C "$DEST" config -f .gitmodules --get-regexp '\.path$')
	fi
}

function run_install {
	local label="$1"
	step "$label: $ENTRY"
	if (cd "$DEST" && eval "$ENTRY"); then
		ok "$label succeeded."
	else
		ko "$label succeeded."
	fi
}

# Runs a command in an interactive zsh, so PATH, asdf shims and ~/.zshrc are
# exactly what you'd have in a terminal.
function in_zsh { zsh -i -c "$1" </dev/null >/dev/null 2>&1; }

# tool NAME COMMAND -> "PASS NAME is installed."
function tool {
	if in_zsh "$2"; then ok "$1 is installed."; else ko "$1 is installed."; fi
}

function verify {
	step "Verifying result"

	tool zsh        'zsh --version'
	tool oh-my-zsh  '[[ -f $ZSH/oh-my-zsh.sh ]]'
	tool starship   'starship --version'
	tool herdr      'herdr --version'
	echo

	tool git        'git --version'
	tool curl       'curl --version'
	tool vim        'vim --version'
	tool tree       'tree --version'
	tool jq         'jq --version'
	echo

	tool golang     '/usr/local/go/bin/go version'
	tool asdf       'asdf --version'
	tool python     'asdf which python && python --version'
	tool java       'asdf which java && java -version'
	tool maven      'asdf which mvn && mvn -v'
	tool node       'asdf which node && node --version'
	tool uv         'asdf which uv && uv --version'
	tool rust       'asdf which rustc && rustc --version'
	tool cargo      'asdf which cargo && cargo --version'
	tool dotnet     'dotnet --list-sdks | grep -q "^10\\."'
	echo

	tool gh         'gh --version'
	tool awscli     'aws --version'
	tool gcloud     'gcloud --version'
	tool heroku     'heroku --version'
	echo

	# Client side only: there's no engine to talk to in a container or CI VM.
	tool docker     'docker --version'
	tool compose    'docker compose version'
	if [[ $(uname -s) == Darwin ]]; then
		tool colima     'colima --version'
	else
		tool flatpak    'flatpak remotes --system --columns=name | grep -qx flathub'
		check "You're in the docker group." bash -c 'getent group docker | grep -qw "$(id -un)"'
	fi
	echo

	tool claude     'claude --version'
	tool codex      'codex --version'
	tool cursor     'agent --version'
	tool zed        'command -v zed'
	echo

	verify_links "$DEST"
	if ((had_real_vimrc)); then
		check "the real ~/.vimrc was backed up." \
			bash -c 'ls "$HOME"/.vimrc.backup.* >/dev/null 2>&1'
	fi
	check "a stale link into the repo was removed." test ! -L "$HOME/.dotfiles-stale-link"
	if [[ $(uname -s) == Darwin ]]; then
		check "A Nerd Font is installed." bash -c 'ls ~/Library/Fonts/*/*NerdFont* >/dev/null 2>&1'
		check "zsh is the login shell."   bash -c 'dscl . -read "/Users/$(id -un)" UserShell | grep -q zsh'
	else
		check "A Nerd Font is installed." bash -c 'fc-list 2>/dev/null | grep -qi nerd'
		check "zsh is the login shell."   bash -c 'getent passwd "$(id -un)" | cut -d: -f7 | grep -q zsh'
	fi

	if [[ $ENTRY == *--public-only* ]]; then
		echo "(personal layer not expected: --public-only)"
	else
		verify_personal
	fi
	echo

	if command -v zsh >/dev/null 2>&1; then
		local err
		err="$(zsh -i -c exit </dev/null 2>&1 >/dev/null)"
		if [[ -z $err ]]; then
			ok "zsh starts without errors."
		else
			ko "zsh starts without errors."
			printf '%s\n' "$err" | sed 's/^/     /'
		fi
	else
		ko "zsh starts without errors."
	fi
}

# Every line of a layer's `links` file is a link to that layer's file.
function verify_links {
	local dir="$1" target src
	while read -r target src; do
		case "$target" in ''|'#'*) continue ;; esac
		target="${target/#\~/$HOME}"
		check "${target/#$HOME/~} links to ${src}." \
			test "$(readlink "$target" 2>/dev/null)" = "$dir/$src"
	done < "$dir/links"
}

# Before the first install: a real file where a link goes (must be backed
# up), and a broken link into the repo (must be removed).
function prepare_home {
	had_real_vimrc=0
	if [[ ! -L $HOME/.vimrc ]]; then
		[[ -e $HOME/.vimrc ]] || echo '" a pre-existing vimrc' > "$HOME/.vimrc"
		had_real_vimrc=1
	fi
	ln -sfn "$DEST/no-such-file" "$HOME/.dotfiles-stale-link"
}

# Every `alias name=...` in the personal aliases files (shared, plus this OS's
# overlay) must exist in a real zsh.
function verify_personal {
	local dir="$DEST/personal/config/.config/personal"
	local file="$dir/aliases" os=linux
	[[ $(uname -s) == Darwin ]] && os=macos
	verify_links "$DEST/personal"

	if [[ ! -f $file ]]; then
		ko "personal aliases are loaded. (personal layer missing: $file)"
		return
	fi

	local -a files=("$file") names=() missing=()
	[[ -f $dir/$os/aliases ]] && files+=("$dir/$os/aliases")
	local name
	while IFS= read -r name; do names+=("$name"); done \
		< <(sed -nE 's/^[[:space:]]*alias[[:space:]]+([^=[:space:]]+)=.*/\1/p' "${files[@]}")

	for name in "${names[@]}"; do
		in_zsh "alias -- '$name'" || missing+=("$name")
	done

	if ((${#names[@]} == 0)); then
		ko "personal aliases are loaded. (no aliases found in $file)"
	elif ((${#missing[@]} == 0)); then
		ok "all ${#names[@]} personal aliases are loaded."
	else
		ko "all ${#names[@]} personal aliases are loaded. Missing: ${missing[*]}"
	fi
}

function main {
	get_repo || { ko "getting the repo"; exit 1; }

	# A missing entry point is a setup problem, not 11 separate failures.
	local entry_cmd="${ENTRY%% *}"
	if [[ $entry_cmd == ./* && ! -e "$DEST/$entry_cmd" ]]; then
		ko "entry point '$entry_cmd' not found in the repo"
		echo "       Commit it (or use --worktree), or pick another with --entry / ENTRY=..."
		exit 1
	fi

	prepare_home
	run_install "First install"
	run_install "Second install (idempotency)"
	verify

	printf '\n%s%d passed, %d failed%s\n' "$BOLD" "$passed" "$failed" "$RESET"
	((failed == 0))
}

main "$@"
