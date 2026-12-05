#!/usr/bin/env bash
# Cursor's CLI agent, from Cursor's installer -> ~/.local/bin/agent (and cursor-agent).
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"
skip_if_installed agent

curl -fsSL https://cursor.com/install | bash
has agent || fail "installer ran, but agent is not on PATH"
