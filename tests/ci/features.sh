#!/usr/bin/env bash
# AES — The living feature map (aes-features.mjs, 03 §6). No network, no model: a small server and a fake driver.
#
# Usage: bash tests/ci/features.sh
# shellcheck disable=SC2015,SC2016,SC2059  # "test && ok || bad" (ok never fails); literal `…` and $… in what is checked; printf formats from the test
set -uo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
tmp=$(mktemp -d); server=""
trap '[[ -z "$server" ]] || kill "$server" 2>/dev/null; rm -rf "$tmp"' EXIT
pass=0; failed=0
ok() { pass=$((pass + 1)); }
bad() { failed=$((failed + 1)); echo "  ✗ $1"; [[ -z "${2:-}" ]] || printf '      %s\n' "${2//$'\n'/$'\n      '}"; }
expect() { # expect <name> <exit code> <text, or !text> <arguments of aes-features.mjs…>
  local name=$1 want=$2 text=$3 out rc; shift 3
  out=$(node .claude/scripts/aes-features.mjs "$@" 2>&1); rc=$?
  if [[ $rc != "$want" ]]; then bad "$name: exit $rc, not $want" "$out"
  elif [[ "$text" == !* && "$out" == *"${text#!}"* ]]; then bad "$name: it says '${text#!}'" "$out"
  elif [[ "$text" != !* && "$out" != *"$text"* ]]; then bad "$name: it does not say '$text'" "$out"; else ok; fi
}
git init -qb dev "$tmp/project"; cd "$tmp/project" || exit 1
git config user.name Test; git config user.email test@example.org
mkdir -p .claude docs ui api; cp -R "$root/profiles/reference/claude-code-subagents/.claude/scripts" .claude/
echo 'AES_UI_DRIVER="bash driver.sh"' > .claude/aes.env; printf '.aes/\nui/typed.txt\n' > .gitignore
# The driver of a "desktop app" whose window says what ui/window.txt says.
cat > driver.sh <<'SH'
while (( $# )); do case $1 in
  expect) grep -qF -- "$2" ui/window.txt || { echo "expect \"$2\": it is not on the screen"; exit 1; }; shift 2 ;;
  fill) printf '%s\n' "$3" >> ui/typed.txt; shift 3 ;;
  goto|click) echo "$1 $2"; shift 2 ;; *) shift ;; esac; done
SH
echo 'Cuentas; Agregar cuenta' > ui/window.txt; echo 'rutas' > api/accounts.txt
printf '%s\n' '| Funcionalidad | Dónde | Entregada por | Regresión | Notas |' '|---|---|---|---|---|' '| Ver mis cuentas | Escritorio | US-001 | `@US-001` | |' '| Registrar una cuenta | Escritorio | US-002 | `@US-002` | |' > docs/feature-map.md
git add .; git commit -qm base; git update-ref refs/remotes/origin/dev HEAD
expect "a project without cards" 0 "OK (0)" check
expect "and nothing to try" 0 "(0)" stale
expect "the item is told what could have a card" 0 'hint: "Registrar una cuenta" has no card' check US-002

mkdir docs/features
card() { cat > docs/features/cuentas.md; }
card <<'MD'
# Ver mis cuentas
- **Código:** `ui/*`, `api/accounts.txt`
- **Comprobada en:** 

## Cómo se llega
Con al menos una entidad: menú «Cuentas».

## Cómo se prueba
```sh
# la pantalla
bash .claude/scripts/aes-probe.sh ui goto cuentas expect "Agregar cuenta" shot cuentas
bash .claude/scripts/aes-probe.sh GET /accounts.json   # 200 "alias"
```

## Trampas
ninguna conocida
MD
expect "a card nobody links to" 1 "no row of docs/feature-map.md links to it" check
sed -i 's#^| Ver mis cuentas |#| [Ver mis cuentas](features/cuentas.md) |#' docs/feature-map.md
expect "a card never tried" 1 '"Checked on" has no commit' check
git add .; git commit -qm card
expect "without servers it is blocked, not wrong" 3 "blocked cuentas" drive cuentas

sed -i '$a AES_API_CMD="node server.mjs"' .claude/aes.env
expect "a desktop app without its servers did not change" 3 "the servers are not running" drive --all

mkdir srv; echo '[{"alias":"Débito"}]' > srv/accounts.json
python3 -u -m http.server --bind 127.0.0.1 --directory srv 0 > "$tmp/server.log" 2>&1 & server=$!
for _ in {1..50}; do port=$(sed -nE 's/.* port ([0-9]+) .*/\1/p' "$tmp/server.log"); [[ -n "$port" ]] && break; sleep 0.1; done
key=$(printf '%s' "$(git rev-parse --show-toplevel)" | cksum | cut -d' ' -f1)
mkdir -p .aes/servers; printf 'API=http://127.0.0.1:%s\nWEB=\nPID=%s\n' "$port" "$server" > ".aes/servers/$key.env"
expect "the recipe runs as written" 0 "clean   cuentas" drive cuentas --mark
grep -qE "^- \*\*Comprobada en:\*\* \`$(git rev-parse --short=10 HEAD)\` \(20" docs/features/cuentas.md && ok || bad "--mark writes the commit" "$(head -4 docs/features/cuentas.md)"
expect "complete" 0 "OK (1)" check
git add .; git commit -qm marked
expect "fresh" 0 "Every card was tried" stale
expect "the item's hint is gone with the card" 0 "!hint" check US-001

echo 'Cuentas; Nueva cuenta' > ui/window.txt; git commit -qam "the button has another name"
expect "its code changed" 0 "cuentas: ui/window.txt" stale
expect "the card is no longer true" 1 "changed cuentas" drive --stale --mark
expect "and it stays old" 0 "1 of 1 cards" stale
sed -i 's/expect "Agregar cuenta"/expect "Nueva cuenta"/' docs/features/cuentas.md
expect "corrected" 0 "1 clean, 0 changed" drive --stale --mark
git add .; git commit -qm corrected
echo '[]' > srv/accounts.json
expect "the body is compared too" 1 "changed cuentas" drive cuentas
rm srv/accounts.json
expect "and the status" 1 "it answered 404" drive cuentas

git update-ref refs/remotes/origin/dev HEAD
git switch -qc task/US-003/TASK-001; echo 'otra ruta' >> api/accounts.txt; git commit -qam x
expect "QA and the verifier find the card" 0 "docs/features/cuentas.md — Ver mis cuentas (it changes api/accounts.txt)" for task/US-003/TASK-001
git switch -q dev
expect "a branch no card covers" 0 "No card covers" for dev

git worktree add -q -b spec/US-009-close "$tmp/close" HEAD; cp docs/features/cuentas.md "$tmp/close/docs/features/otra.md"; echo '[{"alias":1}]' > srv/accounts.json
expect "a card of the close, on the servers of this checkout" 0 "clean   otra" drive otra --mark --cards "$tmp/close"
[[ -z $(git status --porcelain docs) && $(grep Comprobada "$tmp/close/docs/features/otra.md") == *"$(git rev-parse --short=10 HEAD)"* ]] && ok || bad "it is marked there, not here" "$(git status --short)"

sed -i "s#ui goto cuentas #ui goto cuentas fill remitentes \$'a@x\\\\nb; c@x' #" docs/features/cuentas.md; echo '[{"alias":1}]' > srv/accounts.json
expect "a value of several lines" 0 "1 clean" drive cuentas
[[ $(cat ui/typed.txt) == $'a@x\nb; c@x' ]] && ok || bad "the two lines arrive" "$(cat ui/typed.txt; grep fill docs/features/cuentas.md)"

# The id of what an earlier step created: a card cannot count on being the first one on the database.
mkdir srv/accounts; echo '{"data":{"owner":{"name":"x"},"id":7}}' > srv/created.json; echo '{"id":7,"alias":"Ahorros"}' > srv/accounts/7; echo '[{"id":9}]' > srv/list.json
steps() { git checkout -q docs; sed -i "/^bash /d" docs/features/cuentas.md; for l in "$@"; do sed -i "/^\`\`\`\$/i bash .claude/scripts/aes-probe.sh $l" docs/features/cuentas.md; done; }
steps 'GET /created.json   # 200 "owner"' 'GET /list.json   # 200 "9"' 'GET /accounts/{id}   # 200 "Ahorros"'
expect "a step uses the id an earlier one answered" 0 "1 clean" drive cuentas
expect "and there is nothing to say about it" 0 "!fixed id" check
steps 'GET /list.json   # 200 "9"' 'GET /accounts/{id}   # 200 "Ahorros"'
expect "nobody answered it: not a change of the product" 3 "no earlier answer of this card has {id}" drive cuentas
steps 'GET /accounts/7   # 200 "Ahorros"'
expect "a fixed id gets a hint" 0 "a fixed id only works on an empty database" check
git checkout -q docs

recipe() { sed -i "/^bash /d; s#^\`\`\`sh#&\n$1#" docs/features/cuentas.md; expect "$2" 1 "$3" check; expect "$2 (and it does not run)" 3 "blocked" drive cuentas; }
recipe 'bash .claude/scripts/aes-probe.sh ui goto cuentas shot x' "a step that expects nothing" "it proves nothing"
recipe 'bash .claude/scripts/aes-probe.sh GET /accounts.json' "a request without its answer" "does not say the status"
recipe 'touch pwned' "another command" 'only "bash .claude/scripts/aes-probe.sh'
recipe 'bash .claude/scripts/aes-probe.sh ui expect x; touch pwned' "a second command behind the first" "it uses ;"
recipe 'bash .claude/scripts/aes-probe.sh ui expect "$(touch pwned)"' "a substitution" 'it uses $'
[[ ! -e pwned ]] && ok || bad "a recipe ran another command"
git checkout -q docs; git rm -q ui/window.txt api/accounts.txt; git commit -qm gone
expect "a feature that is gone" 1 "matches no file" check
rm docs/features/cuentas.md
expect "a link to a card that is gone" 1 "which does not exist" check
expect "a name that does not exist" 2 "no card nada" drive nada
echo
echo "Living feature map: $pass passed, $failed failed."
(( failed == 0 ))
