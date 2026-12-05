#!/usr/bin/env bash
# Make zsh the login shell (takes effect on next login).
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

has zsh || fail "zsh not installed"
zsh_path="$(command -v zsh)"
if is_macos; then
	current="$(dscl . -read "/Users/$USER" UserShell | awk '{print $2}')"
else
	current="$(getent passwd "$USER" | cut -d: -f7)"
fi

# Any zsh counts: macOS ships /bin/zsh and Homebrew adds its own; no need to
# swap one for the other (that would need sudo for nothing).
if [[ ${current##*/} == zsh ]]; then
	unchanged "already zsh ($current), skipping"
fi

grep -qxF "$zsh_path" /etc/shells || echo "$zsh_path" | sudo tee -a /etc/shells >/dev/null
sudo chsh -s "$zsh_path" "$USER"
log "login shell set to $zsh_path (log out and back in)"
