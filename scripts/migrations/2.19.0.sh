#!/usr/bin/env bash
# 2.19.0: the audit of the whole product; families as a recommendation.
set -uo pipefail
if ! grep -q "^AES_BIND_AUDITOR=" .claude/aes.env 2>/dev/null; then
  echo "todo|AES 2.19.0: add to .claude/aes.env: AES_BIND_AUDITOR=\"claude\" (or another family) and AES_AUDIT_EVERY=0 (audits before each release; N = also every N closed items)"
else
  echo "ok|AES 2.19.0: the audit of the whole product (references/audit.md) runs before each release"
fi
