"""Replay small changes through the actual AES snapshot, guards and offline Cargo."""
import argparse
import os
from pathlib import Path
import runpy
import subprocess
import tempfile
import time

PROFILE = Path(__file__).resolve().parents[2] / 'profiles/reference/claude-code-subagents'
PREFLIGHT = runpy.run_path(str(PROFILE / '.claude/scripts/aes-preflight.py'))
git = PREFLIGHT['git']
TASK = 'task/US-001/TASK-001'
SOURCE = Path('src/lib.rs')
GOOD = 'pub fn total(a:i32,b:i32)->i32 { a+b }\n'
TEST = '#[test] fn adds() { assert_eq!(basket::total(2,3),5); }\n'


def command(*args, cwd='.', fails=False, **env):
    p = subprocess.run(args, cwd=cwd, env={**os.environ, **env}, text=True,
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
    if (p.returncode != 0) != fails:
        raise AssertionError(f'{args}: unexpected exit {p.returncode}\n{p.stdout}')
    return p.stdout


def commit(label):
    git('add', '-A')
    git('commit', '-qm', label, '--allow-empty')
    return git('rev-parse', 'HEAD')


def fixture():
    git('init', '-q', '-b', 'dev')
    for directory in ('src', 'tests', 'specs/US-001', 'ci'):
        Path(directory).mkdir(parents=True)
    Path('Cargo.toml').write_text('[package]\nname="basket"\nversion="0.1.0"\nedition="2021"\n')
    SOURCE.write_text(GOOD)
    Path('tests/contract.rs').write_text(TEST)
    Path('specs/US-001/TASK-001.scope').write_text('src/*\ntests/*\nmigrations/*\nCargo.toml\n')
    Path('specs/US-001/TASK-001.md').write_text('- **Production budget:** 12\n')
    Path('specs/US-001/TASK-001.criteria').write_text('none\n')
    Path('ci/baseline.txt').write_text('protected baseline')
    Path('ci/stack.sh').write_text("""case "$1" in
declared) echo 'ecosystems: cargo'; echo 'languages: rust' ;;
functions) echo stack_validate; echo stack_task; echo cargo_audit ;;
esac
""")
    command('cargo', 'generate-lockfile', '--offline')
    base = commit('approved baseline')
    for name in ('dev', 'main'):
        git('update-ref', 'refs/remotes/origin/' + name, base)
    git('switch', '-qc', TASK)
    return base


def routes():
    matrix = [(TASK, 'task'), ('qa/US-001', 'qa'), ('spec/US-001', 'spec'),
              ('spec/US-001-close', 'close'), ('chore/CH-001-x', 'maintenance'),
              ('main', 'backmerge'), ('dev', 'release'), ('train/test', 'train'),
              ('task/BUG-001/TASK-001', 'task'), ('spec/BUG-001-fix', 'spec'),
              ('qa/BUG-001', 'qa'), ('task/US-001/TASK-001+TASK-002', 'task')]
    for target in ('dev', 'main'):
        for branch, kind in matrix:
            text = command('bash', PROFILE / 'ci/aes-ctx.sh', BASE='origin/' + target,
                           EVENT='pull_request', HEAD_BRANCH=branch, TARGET=target)
            ctx = dict(line.split('=', 1) for line in text.splitlines())
            valid = branch != 'dev' if target == 'dev' else branch == 'dev' or '/BUG-' in branch
            assert ctx['kind'] == kind and bool(ctx['route_error']) != valid, (branch, target, ctx)
        for event in ('push', 'merge_group'):
            text = command('bash', PROFILE / 'ci/aes-ctx.sh', EVENT=event, TARGET=target, BASE='HEAD')
            assert 'kind=push\n' in text
    print('28 route checks passed', flush=True)


def bom_fixes(tmp):
    # Exercise the repair mode only on disposable files. Never follow a tracked
    # link, overwrite a similarly named neighbor or rewrite a binary.
    with tempfile.TemporaryDirectory(dir=tmp) as folder:
        clone = Path(folder) / 'bom'
        PREFLIGHT['snapshot'](clone, TASK, git('rev-parse', 'HEAD'), 'dev', False)
        text = clone / '-diseño.txt'
        neighbor = clone / '-diseño.txt.aes-bom'
        binary = clone / 'asset'
        linked = tmp / 'external-file'
        text.write_bytes(b'\xef\xbb\xbfhello')
        neighbor.write_text('preserve')
        binary.write_bytes(b'\xef\xbb\xbf\0bytes')
        linked.write_bytes(text.read_bytes())
        (clone / 'symlink').symlink_to(linked)
        command('bash', PROFILE / 'ci/aes-bom.sh', '--fix', cwd=clone)
        assert text.read_bytes() == b'hello'
        assert neighbor.read_text() == 'preserve'
        assert binary.read_bytes() == b'\xef\xbb\xbf\0bytes'
        assert linked.read_bytes() == b'\xef\xbb\xbfhello'
        command('bash', PROFILE / 'ci/aes-bom.sh', cwd=clone)
    print('BOM repair and isolation passed', flush=True)


def approvals(base):
    scope = dict(BASE_REF='origin/dev', TASK_SCOPE_FILE='specs/US-001/TASK-001.scope')
    guard = PROFILE / 'ci/aes-guard.sh'
    for edits, label in [
        ({'Cargo.toml': '\n[dependencies]\nrpassword = "7"\n'}, 'deps'),
        ({SOURCE: '// TODO revisit\n'}, 'markers'),
        ({SOURCE: ''.join(f'pub const A{i}:u8 = {i};\n' for i in range(20))}, 'budget'),
    ]:
        git('restore', '--source', base, '--staged', '--worktree', '.')
        for name, change in edits.items():
            with open(name, 'a') as file:
                file.write(change)
        commit(label)
        result = command('bash', guard, '--preflight', **scope)
        assert f'PENDING [aes:{label}-approved]' in result, result
        command('bash', guard, fails=True, **scope)
        command('bash', guard, **scope, **{'AES_ALLOW_' + label.upper(): '1'})
        Path('outside.txt').write_text('violation')
        commit('mixed')
        result = command('bash', guard, '--preflight', fails=True, **scope)
        assert 'FAIL [surface]' in result and 'PENDING' in result, result
    # A manifest that brings no package needs no approval (2.26.0).
    git('restore', '--source', base, '--staged', '--worktree', '.')
    with open('Cargo.toml', 'a') as file:
        file.write('\n# manifest change')
    commit('comment')
    assert 'no package from outside' in command('bash', guard, **scope)
    print('13 local and remote approval checks passed', flush=True)


def replay(tmp, rounds):
    base = fixture()
    routes()
    bom_fixes(tmp)
    approvals(base)
    manifest = tmp / 'cache.json'
    store = tmp / 'target'
    cases = [
        ('cold', {}, 'cargo', 'Compiling basket'),
        ('warm', {}, 'cargo', 'Fresh basket'),
        ('scope', {'outside.txt': 'unexpected'}, 'aes-guard', 'FAIL [surface]'),
        ('protected', {'specs/US-001/TASK-001.scope': '*'}, 'aes-guard', 'FAIL [protected]'),
        ('protected move', {'ci/baseline.txt': None, 'src/moved.txt': 'protected baseline'},
         'aes-guard', 'FAIL [protected]'),
        ('protected accent', {'ci/á.txt': 'bad'}, 'aes-guard', 'FAIL [protected]'),
        ('SQL', {'migrations/001.sql': 'select 1;'}, 'stack-check', "language 'sql'"),
        ('BOM', {'src/plain.txt': '\ufeffbad'}, 'aes-bom', 'src/plain.txt'),
        ('Unicode BOM', {'src/café con leche.txt': '\ufeffbad'}, 'aes-bom', 'café'),
        ('newline BOM', {'src/line\nbreak': '\ufeffbad'}, 'aes-bom', 'UTF-8 BOM'),
        ('valid accent', {'src/diseño.txt': 'á'}, 'cargo', 'Fresh basket'),
        ('control in path', {'src/tab\tname': 'ok'}, 'aes-guard', 'FAIL [surface]'),
        ('bad manifest', {}, 'cargo', 'Compiling basket'),
        ('type error', {SOURCE: GOOD.replace('a+b', 'false')}, 'compile', 'E0308'),
        ('repair', {}, 'cargo', 'Compiling basket'),
        ('wrong result', {SOURCE: GOOD.replace('a+b', 'a-b')}, 'test', 'adds ... FAILED'),
        ('revert', {}, 'cargo', 'Compiling basket'),
        ('deleted tests', {'tests/contract.rs': None}, 'aes-guard', 'FAIL [tests]'),
        ('budget', {SOURCE: GOOD + ''.join(f'pub const V{i}:u8={i};\n' for i in range(21))},
         'aes-guard', 'FAIL [budget]'),
        ('test change', {'tests/contract.rs': TEST.replace('2,3', '3,2')}, 'cargo', 'Compiling basket'),
        ('restore test', {}, 'cargo', 'Compiling basket'),
        ('no changes', {}, 'cargo', 'Fresh basket'),
    ]
    # Preflight must also distinguish metadata-only and empty commits from source edits.
    for i in range(rounds):
        for label, edits, stage, expected in cases:
            start = time.monotonic()
            git('restore', '--source', base, '--staged', '--worktree', '.')
            for name, content in edits.items():
                path = Path(name)
                path.parent.mkdir(exist_ok=True, parents=True)
                if content is None:
                    path.unlink()
                else:
                    path.write_text(content)
            sha = commit(label)
            SOURCE.write_text('uncommitted; never compile this')
            with tempfile.TemporaryDirectory(dir=tmp) as folder:
                clone = Path(folder) / 'clean'
                PREFLIGHT['snapshot'](clone, TASK, sha, 'dev', False)
                if label == 'bad manifest':
                    manifest.write_text('{"truncated":')
                PREFLIGHT['restore_times'](clone, manifest)
                assert 'uncommitted' not in (clone / SOURCE).read_text()
                for check in ('stack-check', 'aes-bom', 'aes-guard'):
                    output = command('bash', PROFILE / 'ci' / (check + '.sh'), cwd=clone,
                                     fails=stage == check, BASE_REF='origin/dev',
                                     TASK_SCOPE_FILE='specs/US-001/TASK-001.scope')
                    if stage == check:
                        break
                else:
                    output = command('cargo', 'test', '-v', '--offline', '--locked', cwd=clone,
                                     CARGO_TARGET_DIR=str(store), fails=stage != 'cargo')
                needle = 'Fresh basket' if i and label == 'cold' else expected
                assert needle in output, (label, needle, output)
            print(f'{i+1:02} {label:<18} {stage:<12} {time.monotonic()-start:.2f}s', flush=True)

    return len(cases) * rounds


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--rounds', type=int, default=2)
    args = parser.parse_args()
    if args.rounds < 1 or not __debug__:
        parser.error('Use at least one round and enable Python assertions')
    with tempfile.TemporaryDirectory(prefix='aes replay ') as folder:
        tmp = Path(folder)
        os.environ.update(GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM='1',
                          GIT_AUTHOR_NAME='AES', GIT_AUTHOR_EMAIL='test@example.invalid',
                          GIT_COMMITTER_NAME='AES', GIT_COMMITTER_EMAIL='test@example.invalid',
                          CARGO_HOME=str(tmp / 'cargo'))
        project = tmp / 'project'
        project.mkdir()
        original = Path.cwd()
        try:
            os.chdir(project)
            total = replay(tmp, args.rounds)
        finally:
            os.chdir(original)
    print(f'{total} snapshot iterations passed')
