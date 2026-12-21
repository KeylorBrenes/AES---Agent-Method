#!/usr/bin/env bash
# Infer only explicit local Docker fixtures. Never read .env files or execute test code.
set -uo pipefail
python3 - "$1" <<'PY' || echo 'fail|Cannot prepare PostgreSQL for local checks|Review ci/preflight-postgres.json'
import json
from pathlib import Path
import re
import subprocess
import sys

root = Path(sys.argv[1])
config = root / 'ci/preflight-postgres.json'
if config.exists():
    print('ok|Keeping project PostgreSQL configuration')
    sys.exit()
if config.is_symlink() or config.parent.is_symlink():
    sys.exit(1)

found = set()
incomplete = False
files = subprocess.check_output(['git', 'ls-files', '-z'], cwd=root).decode().split('\0')
for name in files:
    path = root / name
    if 'tests' not in Path(name).parts or path.suffix not in ('.rs', '.js', '.ts', '.py'):
        continue
    if path.is_symlink() or not path.is_file():
        continue
    text = path.read_text(errors='replace')
    if 'docker' not in text or 'POSTGRES_PASSWORD=' not in text:
        continue
    images = set(re.findall(r"""["']((?:public\.ecr\.aws/docker/library/)?postgres:[a-z0-9.-]+)["']""", text))
    if not images:
        continue
    ports = set(re.findall(r'127\.0\.0\.1:(\d+):5432', text))
    if not ports and '${port}:5432' in text:
        ports = set(re.findall(r'AES_PORT_(\d+)', text))
        adapter = path.with_name('database.ts')
        if not ports and adapter.is_file() and not adapter.is_symlink() and str(adapter.relative_to(root)) in files:
            ports = set(re.findall(r'AES_PORT_(\d+)\s*\?\?\s*\1\b', adapter.read_text()))
    users = set(re.findall(r"""["']POSTGRES_USER=([a-z_][a-z0-9_]{0,62})["']""", text))
    passwords = set(re.findall(r"""["']POSTGRES_PASSWORD=([^"']+)["']""", text))
    if len(images) != 1 or len(ports) != 1 or len(users) != 1 or passwords != users:
        incomplete = True
        continue
    found.add((images.pop(), int(ports.pop()), users.pop()))

if incomplete or len(found) > 1:
    print('fail|Ambiguous test database settings|Declare ci/preflight-postgres.json explicitly')
elif found:
    image, port, user = found.pop()
    if not 1024 <= port <= 65535:
        sys.exit(1)
    config.parent.mkdir(exist_ok=True)
    with config.open('x') as stream:
        json.dump(dict(image=image, port=port, user=user, password=user), stream, indent=2)
        stream.write('\n')
    print(f'ok|Prepared isolated PostgreSQL on loopback port {port} before pre-push')
PY
