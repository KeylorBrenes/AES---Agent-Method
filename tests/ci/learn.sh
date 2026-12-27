#!/usr/bin/env bash
# AES — The project's own skills (aes-learn.mjs, 09 §8), and that an AES update leaves them alone. No network, no model.
#
# Usage: bash tests/ci/learn.sh
# shellcheck disable=SC2015,SC2016,SC2059  # "test && ok || bad" (ok never fails); literal `…` and $… in what is checked; printf formats from the test
set -uo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"; mkdir -p "$HOME"   # the installer looks at the user's skills folders
pass=0; failed=0
ok() { pass=$((pass + 1)); }
bad() { failed=$((failed + 1)); echo "  ✗ $1"; [[ -z "${2:-}" ]] || printf '      %s\n' "${2//$'\n'/$'\n      '}"; }
expect() { # expect <name> <exit code> <text> <arguments of aes-learn.mjs…>
  local name=$1 want=$2 text=$3 out rc; shift 3
  out=$(node .claude/scripts/aes-learn.mjs "$@" 2>&1); rc=$?
  if [[ $rc != "$want" ]]; then bad "$name: exit $rc, not $want" "$out"
  elif [[ "$out" != *"$text"* ]]; then bad "$name: it does not say '$text'" "$out"; else ok; fi
}
git init -qb dev "$tmp/project"; cd "$tmp/project" || exit 1
git config user.name Test; git config user.email test@example.org
bash "$root/scripts/install-aes.sh" "$PWD" > "$tmp/install.log" 2>&1 || bad "install" "$(tail -5 "$tmp/install.log")"
sed -i 's/^AES_LANG=.*/AES_LANG="es"/' .claude/aes.env; grep -q '^AES_LANG=' .claude/aes.env || echo AES_LANG=es >> .claude/aes.env
mkdir -p docs/aes; printf 'impeccable 1.0 sha256:x 2026-01-01\n' >> docs/aes/skills.lock

expect "a project without its own" 0 "OK (0)" check
[[ -z $(node .claude/scripts/aes-learn.mjs list) ]] && ok || bad "AES's skills are not the project's"
expect "AES's names" 1 "an update would overwrite it" new aes-datos "Úsala cuando haga falta una base con datos"
expect "one word says nothing" 2 "Usage" new datos "Úsala cuando haga falta una base con datos"
expect "a new one" 0 ".claude/skills/preparar-datos/SKILL.md" new preparar-datos "Úsala cuando haga falta una base con cuentas de prueba"
f=.claude/skills/preparar-datos/SKILL.md
grep -q '^## Pasos' "$f" && ok || bad "in the project's language"
expect "never twice" 1 "correct it, do not write another" new preparar-datos "Úsala cuando haga falta una base con cuentas"
expect "half written" 1 "it still has a TODO" check
expect "half written cannot have been tried" 1 "still has a TODO" tried preparar-datos "verificador sonnet, US-003, bien a la primera"
mkdir -p scripts; echo 'echo ok' > scripts/datos.sh
cat > "$f" <<'MD'
---
name: preparar-datos
description: "Úsala cuando haga falta una base con cuentas de prueba"
---

# preparar-datos

## Pasos
1. `bash scripts/datos.sh`

## Nunca
La base real.

## Prueba
`bash scripts/datos.sh` responde `ok`.

## Origen
- **Aprendida de:** FL-US-003-2
- **Probada:**
MD
expect "nobody tried it" 1 "nobody has tried it whole" check
expect "a test nobody describes" 2 "Usage" tried preparar-datos bien
expect "tried" 0 "tried" tried preparar-datos "verificador sonnet, cuentas de US-003, bien a la primera"
expect "complete" 0 "OK (1)" check
cmp -s "$f" .agents/skills/preparar-datos/SKILL.md && ok || bad "Codex has the same"
expect "a role is told when" 0 "$f — Úsala cuando haga falta" list
sed -i 's/La base real\./La base real ni la de otro ítem./' "$f"
expect "it changed and nobody ran it again" 1 "changed after it was last tried" check
node .claude/scripts/aes-learn.mjs tried preparar-datos "programador sonnet, de nuevo entera, bien" > /dev/null
echo x >> .agents/skills/preparar-datos/SKILL.md
expect "another copy for Codex" 1 "aes-learn.mjs sync" check
node .claude/scripts/aes-learn.mjs sync; expect "synced" 0 "OK (1)" check
git add -A; git commit -qm "with a skill"
before=$(git rev-parse HEAD:.claude/skills/preparar-datos)

bash "$root/scripts/install-aes.sh" "$PWD" --upgrade > "$tmp/upgrade.log" 2>&1 || bad "upgrade" "$(tail -5 "$tmp/upgrade.log")"
git add -A; [[ $(git write-tree | xargs -I{} git rev-parse {}:.claude/skills/preparar-datos 2>/dev/null) == "$before" ]] && ok || bad "an AES update leaves it alone" "$(git status --short | head)"
[[ -f .agents/skills/preparar-datos/SKILL.md ]] && ok || bad "and Codex's copy"
expect "still fine after it" 0 "OK (1)" check

git rm -q --cached scripts/datos.sh; rm scripts/datos.sh; mkdir -p scripts; touch scripts/otro.sh
expect "it names a file that is gone" 1 "scripts/datos.sh, which does not exist" check
mkdir -p .claude/skills/vieja-del-equipo; printf -- '---\nname: vieja-del-equipo\ndescription: Una skill que el proyecto ya tenía, con su propio formato.\n---\nHaz esto.\n' > .claude/skills/vieja-del-equipo/SKILL.md
out=$(node .claude/scripts/aes-learn.mjs check 2>&1); [[ "$out" != *vieja-del-equipo* ]] && ok || bad "one the project already had is not refused" "$out"
# Another workflow on this machine (aes-doctor.sh, 06 §6.2): a warning, never a stop.
doctor() { bash .claude/scripts/aes-doctor.sh --only aes 2>&1 | grep -A2 "Other workflows"; }
mkdir -p "$HOME/.claude"; echo '{"enabledPlugins":{"superpowers@claude-plugins-official":true,"clangd-lsp@claude-plugins-official":true}}' > "$HOME/.claude/settings.json"
out=$(doctor); [[ "$out" == *"! the plugin superpowers@claude-plugins-official"* && "$out" != *clangd* ]] && ok || bad "a plugin with its own workflow is a warning" "$out"
echo '{"enabledPlugins":{"superpowers@claude-plugins-official":false}}' > .claude/settings.local.json
out=$(doctor); [[ -z "$out" ]] && ok || bad "turned off in this project" "$out"
echo
echo "The project's own skills: $pass passed, $failed failed."
(( failed == 0 ))
