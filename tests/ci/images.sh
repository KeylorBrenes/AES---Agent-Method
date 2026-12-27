#!/usr/bin/env bash
# AES — CI's own copies of its images (2.26.0, ci/aes-images.sh), with a docker that refuses what each case says.
#
# Usage: bash tests/ci/images.sh
set -uo pipefail
unset "${!GITHUB_@}" ACT
aes=$(cd "$(dirname "$0")/../.." && pwd); profile=$aes/profiles/reference/claude-code-subagents
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
pass=0; failed=0
is() { if [[ "$2" == "$3" ]]; then pass=$((pass + 1)); else failed=$((failed + 1)); printf '  ✗ %s\n      wanted: %s\n      got:    %s\n' "$1" "$3" "$2"; fi; }
mkdir -p "$tmp/bin" "$tmp/p/ci"; cd "$tmp/p" || exit 1
# GIVES: a regex of the images a registry gives; the rest are over the limit
cat > "$tmp/bin/docker" <<'SH'
#!/usr/bin/env bash
echo "$*" >> "$LOG"
case "$1" in
  login) [[ "$(cat)" == "${GOOD_TOKEN:-t}" ]] ;;
  pull) [[ "${!#}" =~ ${GIVES:-^$} ]] || { echo "Data limit exceeded" >&2; exit 1; } ;;
esac
SH
chmod +x "$tmp/bin/docker"
export PATH="$tmp/bin:$PATH" LOG=$tmp/log GITHUB_REPOSITORY=Ana/Tienda GHCR_TOKEN=t AES_IMAGES_WAIT=0
git init -q .; cp "$profile/ci/aes-images.sh" ci/
images() { : > "$LOG"; out=$(bash ci/aes-images.sh "$@" 2>&1); rc=$?; }
pg=public.ecr.aws/docker/library/postgres:17-alpine; own=ghcr.io/ana/tienda/docker/library/postgres:17-alpine

images pull; is "no list: nothing" "$rc $out $(cat "$LOG")" "0 No images in ci/aes-images.txt. "
printf '# the tests\n%s   # the database\n\n' "$pg" > ci/aes-images.txt
GIVES=ghcr images pull; is "its own copy" "$rc $out" "0 $pg: from CI's own copy"
is "under the name the tests use" "$(grep ^tag "$LOG")" "tag $own $pg"
is "nothing asked to the public registries" "$(grep -c "^pull.*amazon\|^pull.*ecr\|^pull.*gcr" "$LOG")" 0
GIVES=ecr images pull; is "no copy yet: its source" "$rc ${out%%$'\n'*}" "0 $pg: from $pg"
GIVES=gcr images pull; is "the source is over its limit: a mirror" "$rc ${out%%$'\n'*}" "0 $(printf 'Data limit exceeded')"
is "the mirror's, under the same name" "$(grep ^tag "$LOG")" "tag mirror.gcr.io/library/postgres:17-alpine $pg"
GIVES=docker.io images pull; is "or Docker Hub" "$(grep ^tag "$LOG")" "tag docker.io/library/postgres:17-alpine $pg"
images pull; is "nobody gives it: a warning, and CI goes on" "$rc $(grep -c '^::warning::' <<< "$out")" "0 1"
is "three rounds of the three places" "$(grep -c 'linux/amd64' "$LOG")" 9
GOOD_TOKEN=x GIVES='ghcr|ecr' images pull; is "without a session it does not ask for the copy" "$rc $(grep -c 'pull.*ghcr' "$LOG")" "0 0"
ACT=true images pull; is "the local CI: nothing" "$rc $(cat "$LOG")" "0 "
GIVES='ecr' images pull quay.io/a/b:1; is "another registry has no mirror" "$(grep -c '^pull.*quay' "$LOG") $(grep -c 'gcr\|docker.io' "$LOG")" "3 0"

GIVES=ecr images sync; is "the copy is refreshed" "$rc $(tail -n1 "$LOG")" "0 push -q $own"
images sync; is "a source that refuses: red, and the earlier copy stays" "$rc $(grep -c ^push "$LOG")" "1 0"
GOOD_TOKEN=x GIVES=. images sync; is "no session: red" "$rc $(grep -c ^push "$LOG")" "1 0"
echo "public.ecr.aws/a/b:1@sha256:00" > ci/aes-images.txt; GIVES=. images sync; is "a digest cannot be copied" "$rc $(grep -c 'pinned by digest' <<< "$out")" "1 1"

printf '%s\n' "$pg" > ci/aes-images.txt; mkdir -p docs
printf 'IMAGE=%s\ndocker run public.ecr.aws/docker/library/debian:bookworm-slim\n' "$pg" > ci/postgres.sh
echo 'docker run public.ecr.aws/docker/library/docker@sha256:7c3e' > ci/engine.sh
# shellcheck disable=SC2016  # the variable is the file's
printf 'services:\n  db:\n    image: "redis:8"\n  own:\n    image: ${IMAGE:-x}\n' > compose.yaml
printf 'FROM --platform=linux/amd64 rust:1 AS build\nFROM build\n' > Dockerfile
echo 'public.ecr.aws/docker/library/node:22' > docs/x.md; git add .
images missing; is "what is used and not listed" "$rc $(paste -sd' ' <<< "$out")" "0 public.ecr.aws/docker/library/debian:bookworm-slim redis:8 rust:1"

# The update writes the list, and says what aes.yml lacks
rm ci/aes-images.txt; mkdir -p .github/workflows; echo 'jobs: {}' > .github/workflows/aes.yml
move() { bash "$aes/scripts/migrations/2.26.0.sh" "$PWD" 2.25.0 2.26.0 2>&1; }
out=$(move); is "the update writes the list" "$(grep -vc '^#' ci/aes-images.txt) $(grep -c '^ok|ci/aes-images.txt' <<< "$out")" "4 1"
is "and asks for the step" "$(grep -c '^todo|.*take the images from their copies' <<< "$out")" 1
is "nothing is missing then" "$(bash ci/aes-images.sh missing)" ""
cp "$profile/.github/workflows/aes.yml" .github/workflows/; before=$(cat ci/aes-images.txt)
echo 'IMAGE=quay.io/a/b:1' > ci/other.sh; git add .; out=$(move)
is "a list that exists only grows" "$(cat ci/aes-images.txt)" "$before"$'\n'quay.io/a/b:1
is "with the step there is nothing to ask" "$(grep -c 'their copies' <<< "$out")" 0
rm ci/aes-images.txt; touch ci/ci-images.sh; out=$(move)
is "a project with copies of its own keeps them" "$(ls ci/aes-images.txt 2>/dev/null) $(grep -c '^ok|CI already pulls' <<< "$out")" " 1"

echo; echo "Images: $pass passed, $failed failed."
(( failed == 0 ))
