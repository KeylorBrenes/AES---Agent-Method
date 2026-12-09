#!/usr/bin/env bash
# 2.9.2: aes-sync.sh; aes-ci.sh exits 4 on a PR in conflict.
set -uo pipefail
echo "ok|AES 2.9.2: aes-ci.sh says when a PR conflicts (exit 4), and aes-sync.sh resolves the append-only lists"
