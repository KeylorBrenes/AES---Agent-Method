#!/usr/bin/env bash
# 2.10.0: one record per item (docs/records/<ID>.md), specs/active/<ID>, aes-items.mjs overlap.
set -uo pipefail
cd "${1:-.}" || exit 0
mkdir -p specs/active 2>/dev/null; [[ -n "$(ls -A specs/active 2>/dev/null)" ]] || : > specs/active/.gitkeep
echo "ok|AES 2.10.0: each close writes its own record (docs/records/<ID>.md) and specs/active/<ID>; the old shared lists keep their history and are still read"
