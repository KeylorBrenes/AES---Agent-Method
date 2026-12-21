#!/usr/bin/env bash
# Linux integration test with a disposable daemon and no host socket in the runner.
set -euo pipefail
script=$PWD/profiles/reference/claude-code-subagents/.claude/scripts/aes-preflight.py
tmp=$(mktemp -d)
cleanup() {
  while read -r volume; do docker volume rm "$volume" >/dev/null; done < <(awk '/^Build cache: aes-build-/ {print $3}' "$tmp/log")
  rm -rf "$tmp"
}
trap cleanup EXIT
git init -qb dev "$tmp/project"
cd "$tmp/project"
git config user.name AES
git config user.email local@example.org
mkdir -p .github/workflows specs/BUG-001
cat > .github/workflows/aes.yml <<'YAML'
name: aes
on: [push]
jobs:
  checks:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
      - run: bash specs/BUG-001/test.verify
YAML
cat > specs/BUG-001/test.verify <<'EOF'
set -eu
test ! -S /var/run/docker.sock
test "$DOCKER_HOST" = unix:///aes-engine/docker.sock
docker info --format '{{json .SecurityOptions}}' | grep rootless
docker build -t aes-isolated-test - <<'DOCKER'
FROM public.ecr.aws/docker/library/debian:bookworm-slim
RUN echo ok
LABEL test=aes
DOCKER
test "$(docker inspect aes-isolated-test --format '{{.Config.Labels.test}}')" = aes
EOF
git add .
git commit -qm initial
git update-ref refs/remotes/origin/dev HEAD
python3 "$script" >"$tmp/log" 2>&1 || { tail -20 "$tmp/log"; exit 1; }
echo 'Rootless nested build passed'
