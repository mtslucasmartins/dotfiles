# Shared helpers, sourced by the install scripts.
# shellcheck shell=bash

set -Eeuo pipefail

# Tools installed per-user land here; make them visible during install too.
export PATH="$HOME/.local/bin:$PATH"

# ./install names the step (INSTALL_STEP=python for `asdf.sh python`); run on
# their own, scripts are named after their file.
STEP="${INSTALL_STEP:-${0##*/}}"
STEP="${STEP%.sh}"

function log  { printf '  [%s] %s\n' "$STEP" "$*"; }
function has  { command -v "$1" >/dev/null 2>&1; }
function is_macos { [[ $(uname -s) == Darwin ]]; }
function is_linux { [[ $(uname -s) == Linux ]]; }

# --- Outcome ----------------------------------------------------------------
# ./install points INSTALL_REPORT at a file and prints it as a summary at the
# end. Every script adds one row when it exits: STATUS<TAB>NAME<TAB>DETAIL,
# where STATUS is success (changed something), unchanged or failed. A script
# that exits non-zero is failed; one that calls `unchanged` is unchanged;
# anything else is success. Run on their own, scripts report nothing.
_outcome=success
_detail=""

# report STATUS NAME [DETAIL] — add a row (also for sub-steps, see asdf.sh).
function report {
	[[ -n ${INSTALL_REPORT:-} ]] || return 0
	printf '%s\t%s\t%s\n' "$1" "$2" "${3:-}" >> "$INSTALL_REPORT"
}

# unchanged MESSAGE — nothing to do: log why and stop as "unchanged".
function unchanged { log "$*"; _outcome=unchanged; exit 0; }

# fail MESSAGE — stop as "failed", with MESSAGE in the summary.
function fail { log "$*" >&2; _detail="$*"; exit 1; }

# set -e stops at the first failing command; remember which one it was.
function _on_err { [[ -n $_detail ]] || _detail="failed: $BASH_COMMAND"; }
function _on_exit {
	local code=$?
	if ((code != 0)); then
		report failed "$STEP" "${_detail:-exit code $code}"
	else
		report "$_outcome" "$STEP" "$_detail"
	fi
}
trap _on_err ERR
trap _on_exit EXIT

# Stop as "unchanged" when a tool is already present (keeps re-runs cheap).
function skip_if_installed {
	if has "$1"; then
		unchanged "$1 already installed ($(command -v "$1")), skipping"
	fi
}

# --- Homebrew (macOS) -------------------------------------------------------
# Each script is its own process, so load brew's environment here: otherwise
# only the script that installed brew could find it (/opt/homebrew isn't on
# the default PATH on Apple Silicon).
if ! has brew; then
	for _brew in /opt/homebrew/bin/brew /usr/local/bin/brew; do
		[[ -x $_brew ]] && { eval "$("$_brew" shellenv)"; break; }
	done
	unset _brew
fi

# brew_install [--cask] PKG... — fails clearly when Homebrew is missing.
function brew_install {
	has brew || fail "Homebrew is not installed (it's set up by the packages step)"
	brew install --quiet "$@"
}

# $USER isn't always set (containers, cron); fall back to the real account.
export USER="${USER:-$(id -un)}"

# add_apt_repo NAME KEY_URL "deb ... " — adds a signed apt repository once.
# Use "[signed-by=KEYRING]" in the deb line; it's replaced with the key's path.
# Text keys are saved as .asc and binary ones as .gpg, so apt reads either
# without needing gpg installed.
function add_apt_repo {
	local name="$1" key_url="$2" line="$3" tmp keyring
	[[ -f /etc/apt/sources.list.d/$name.list ]] && return 0

	tmp="$(mktemp)"
	curl -fsSL --retry 3 -o "$tmp" "$key_url"
	if head -c 5 "$tmp" | grep -q -- '-----'; then
		keyring="/etc/apt/keyrings/$name.asc"
	else
		keyring="/etc/apt/keyrings/$name.gpg"
	fi
	sudo install -D -m 0644 "$tmp" "$keyring"
	rm -f "$tmp"

	echo "${line//KEYRING/$keyring}" | sudo tee "/etc/apt/sources.list.d/$name.list" >/dev/null
	sudo apt-get update -qq
}

# apt_install PKG... — quiet, non-interactive install. If it fails (stale or
# empty package lists on a fresh machine), refreshes the lists and retries once.
function apt_install {
	has apt-get || fail "apt-get not found (only apt-based Linux is supported)"
	sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends "$@" >/dev/null 2>&1 \
		&& return 0
	log "refreshing apt package lists"
	sudo apt-get update -qq
	sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends "$@" >/dev/null
}

# missing_packages PKG... — prints the ones not installed (apt or Homebrew).
# grep without -q: with pipefail, -q can turn a match into a failure.
function missing_packages {
	local pkg
	for pkg in "$@"; do
		if is_macos; then
			brew list --versions "$pkg" >/dev/null 2>&1 || echo "$pkg"
		else
			dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep 'install ok installed' >/dev/null || echo "$pkg"
		fi
	done
}

# install_packages PKG... — installs the missing ones with apt or Homebrew.
# Returns 1 when everything was already there (nothing to do).
function install_packages {
	local missing
	missing=($(missing_packages "$@"))
	((${#missing[@]})) || return 1
	log "installing: ${missing[*]}"
	if is_macos; then brew_install "${missing[@]}"; else apt_install "${missing[@]}"; fi
}
