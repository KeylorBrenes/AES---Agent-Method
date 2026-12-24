"""Offline end-to-end replay. Never evaluate model-supplied source or commands."""
import json
from pathlib import Path
import subprocess
import tempfile
from benchmark import evaluate

HERE = Path(__file__).resolve().parent
PROFILE = HERE.parents[1] / 'profiles/reference/claude-code-subagents'
SCRIPTS = PROFILE / '.claude/scripts'
verify = 'specs/BUG-001/page.adversarial.verify'


def run(*args, ok=True):
    p = subprocess.run(args, cwd=root, text=True, capture_output=True, timeout=20)
    if (p.returncode == 0) != ok:
        raise RuntimeError((args, p.stdout, p.stderr))
    return p.stdout


def write(name, text):
    path = root / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def check(mode, ok=True, ref='.'):
    return run('bash', PROFILE/'ci/run-verify.sh', mode, ref, verify, ok=ok)


with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    run('git', 'init', '-q')
    write('app.py', 'def page(values,cursor,limit):\n    return sorted(x for x in values if not cursor or x >= cursor)[:limit]\n')
    run('git','add','app.py')
    run('git','-c','user.name=Lab','-c','user.email=lab@example.invalid','commit','-qm','baseline')
    risk = json.loads(run('python3', SCRIPTS/'aes-risk.py','HEAD','validate exclusive pagination'))
    assert risk['adversarial']
    files = []
    for f in sorted((HERE/'samples').glob('*.json.raw')):
        try:
            doc = json.loads(f.read_text())
            evaluate(doc)
        except ValueError:
            print('quarantined', f.name)
            continue
        cases = [dict(criterion='AC-01', invariant='exclusive', scenario=json.dumps(x),
                      oracle=json.dumps(y), replay='page') for x,y in doc['B']]
        write(f.name, json.dumps(cases))
        files.append(f.name)
    assert len(files) >= 3
    run("python3", SCRIPTS/"aes-cases.py", "--cycle", *files[:2], ok=False)
    merge = ['python3', SCRIPTS/'aes-cases.py']
    run(*merge, "--cycle", files[0], files[1], files[0], ok=False)
    merged = json.loads(run(*merge, "--cycle", *files))
    write('conflict.json',json.dumps([dict(cases[0],oracle='different')]))
    run(*merge,*files,'conflict.json',ok=False)
    write('broken.json','{')
    run(*merge,'broken.json',ok=False)
    probes = [[json.loads(c['scenario']),json.loads(c['evidence'][0]['oracle'])] for c in merged]
    marker = '# aes: expected-red pagination\n'
    for broken in ['echo AES_ASSERT_PASS pagination; echo AES_ASSERT_FAIL pagination; exit 1',
                   'exit 1','exit 2','missing_aes_executable','exit 0',
                   'echo AES_ASSERT_FAIL wrong; exit 1','# aes: no-red skip\nexit 1']:
        write(verify,marker+broken)
        check('red',False)
        check('green',False)
    adapter = marker + """python3 -B - <<'PYTHON'
import json
from app import page
cases=json.loads(bytes.fromhex('DATA'))
for args, expected in cases:
    before=args[0].copy()
    if page(*args)!=expected or args[0]!=before:
        print("AES_ASSERT_FAIL pagination")
        raise SystemExit(1)
print("AES_ASSERT_PASS pagination")
PYTHON
"""
    write(verify, adapter.replace('DATA',json.dumps(probes).encode().hex()))
    check('red')
    run('git','add',verify)
    run('git','-c','user.name=Lab','-c','user.email=lab@example.invalid','commit','-qm','protected QA')
    write(verify,'exit 0')
    write('app.py','def page(values,cursor,limit):\n    return sorted(x for x in values if not cursor or x > cursor)[:limit]\n')
    check('green',False,'HEAD')
    write('app.py','def page(values, cursor, limit):\n    return sorted(x for x in values if cursor is None or x > cursor)[:limit]\n')
    check('green',True,'HEAD')
    check('red',False,'HEAD')
    print('PASS',len(probes),'probes, RED -> partial fix blocked -> GREEN')
