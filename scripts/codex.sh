#!/usr/bin/env bash
# OpenAI Codex CLI, from OpenAI's installer -> ~/.local/bin.
# lib.sh already puts ~/.local/bin on PATH, so the installer leaves ~/.zshrc alone.
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"
skip_if_installed codex

curl -fsSL https://chatgpt.com/codex/install.sh | CODEX_NON_INTERACTIVE=true sh
has codex || fail "installer ran, but codex is not on PATH"
