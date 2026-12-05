#!/usr/bin/env bash
# Claude Code, from Anthropic's native installer -> ~/.local/bin (auto-updates).
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"
skip_if_installed claude

curl -fsSL https://claude.ai/install.sh | bash
has claude || fail "installer ran, but claude is not on PATH"
