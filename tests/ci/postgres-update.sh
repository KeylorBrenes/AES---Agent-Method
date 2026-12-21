#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git init -q "$tmp"
mkdir "$tmp/tests"
run() { bash scripts/migrations/2.23.1.sh "$tmp" 2.22.0 2.23.1; }
config="$tmp/ci/preflight-postgres.json"
run
test ! -e "$config"
cat > "$tmp/tests/db.rs" <<'EOF'
Command::new("docker").args(["run","-p","127.0.0.1:55432:5432","POSTGRES_USER=demo","POSTGRES_PASSWORD=demo","postgres:17-alpine"]);
EOF
git -C "$tmp" add tests
run | grep -q '^ok|Prepared'
jq -e '.port == 55432 and .user == "demo" and .image == "postgres:17-alpine"' "$config"
echo '{"port":6000}' > "$config"
run
grep -q 6000 "$config"
rm "$config"
sed s/55432/65432/ "$tmp/tests/db.rs" > "$tmp/tests/other.rs"
git -C "$tmp" add tests
run | grep -q '^fail|'
test ! -e "$config"
rm "$tmp/tests/other.rs"
sed -i s/PASSWORD=demo/PASSWORD=private/ "$tmp/tests/db.rs"
run | grep -q '^fail|'
test ! -e "$config"
