#!/usr/bin/env python3
"""Run the project's AES checks on an isolated snapshot of a proposed push."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import shutil
import tempfile
import uuid

import yaml


def git(*args, cwd=None):
    env = os.environ.copy()
    if cwd:
        for key in git('rev-parse', '--local-env-vars').splitlines():
            env.pop(key, None)
    return subprocess.check_output(['git', *args], cwd=cwd, env=env, text=True).strip()


def setting(name, default=''):
    result = subprocess.run(['git', 'config', '--local', '--get', 'aes.' + name],
                            capture_output=True, text=True)
    if result.returncode not in (0, 1):
        raise RuntimeError(result.stderr)
    return result.stdout.strip() or default


def workflow(path, job):
    # Keep the project's conditions, env, stack action and run blocks together.
    data = yaml.safe_load(path.read_text())
    checks = data['jobs']['checks']
    if checks.get('runs-on') != 'ubuntu-latest':
        raise RuntimeError('Expected the AES ubuntu-latest checks job')
    steps = []
    for step in checks['steps']:
        if ('GH_TOKEN' in step.get('env', {}) or step.get('uses', '').startswith('actions/upload-artifact@')
                or step.get('name', '').startswith('Verifier PASS approved')):
            print('GitHub only:', step.get('name'), file=sys.stderr)
            if step.get('id') == 'approvals':
                steps.append({'id': 'approvals', 'name': 'Local guard assumes no approvals',
                              'run': 'for key in deps markers budget; do echo "$key=0" >> "$GITHUB_OUTPUT"; done'})
            continue
        steps.append(step)
    checks['steps'] = steps
    # PyYAML 1.1 parses the unquoted key "on" as True.
    return {'name': job, 'on': ['push', 'pull_request'], 'env': data.get('env', {}),
            'jobs': {job: checks}}


def run(branch, sha, target, image, plan):
    push = branch in ('dev', 'main') and not target
    target = target or (branch if push else 'dev')
    if target not in ('dev', 'main'):
        raise RuntimeError('Expected target dev or main')
    event = 'push' if push else 'pull_request'
    job = 'aes' + uuid.uuid4().hex[:16]
    root = git('rev-parse', '--show-toplevel')
    with tempfile.TemporaryDirectory(prefix='aes-preflight-') as tmp:
        sandbox = Path(tmp) / 'repo'
        git('init', '-q', str(sandbox), cwd=tmp)

        def local(*args):
            return git(*args, cwd=sandbox)

        # Fetch just the proposed commit and protected refs. Never copy local config,
        # dirty files, hooks, credentials or the original .git directory.
        refs = [sha]
        for name in ('dev', 'main'):
            remote = 'refs/remotes/origin/' + name
            if git('for-each-ref', '--format=%(objectname)', remote):
                refs.append(remote + ':' + remote)
        # Git exports repository-specific variables in hooks. Do not point sandbox commands at the caller.
        local('fetch', '-q', '--no-tags', root, *refs)
        local('remote', 'add', 'origin', 'https://github.com/aes/preflight.git')
        local('checkout', '-q', '--detach', sha)
        payload = {'ref': 'refs/heads/' + branch, 'after': sha}
        if not push:
            base = local('rev-parse', '--verify', 'origin/' + target)
            local('checkout', '-q', '--detach', base)
            local('-c', 'user.name=AES', '-c', 'user.email=local@example.org',
                  'merge', '-q', '--no-ff', '--no-edit', sha)
            payload = {'number': 1, 'pull_request': {'number': 1,
                       'head': {'ref': branch, 'sha': sha}, 'base': {'ref': target, 'sha': base}}}
        print(f'{event}: {branch}@{sha[:10]} → {target} ({job})', file=sys.stderr, flush=True)
        spec = workflow(sandbox / '.github/workflows/aes.yml', job)
        flow = Path(tmp) / 'local.yml'
        flow.write_text(yaml.safe_dump(spec, sort_keys=False))
        event_file = Path(tmp) / 'event.json'
        event_file.write_text(json.dumps(payload))
        if plan:
            print(flow.read_text())
            return
        empty = Path(tmp) / 'empty'
        empty.touch()
        cmd = ['act', event, '-C', str(sandbox), '-W', str(flow), '-e', str(event_file),
               '-j', job, '-P', 'ubuntu-latest=' + image, '--pull=false', '--rm',
               '--network', job, '--container-daemon-socket', '-', '--no-cache-server',
               '--action-cache-path', str(Path(tmp) / 'actions'), '--use-gitignore=false']
        for option in ('secret', 'env', 'input', 'var'):
            cmd.extend(['--' + option + '-file', str(empty)])
        for key in ('AES_SAST', 'AES_SAST_CONFIG', 'AES_UI_DETECT', 'AES_REVIEW_LIMIT',
                    'AES_INLINE_TESTS_RE', 'AES_MINOR_LIMIT', 'AES_RED_EXPECT_TIMEOUT'):
            value = setting('preflight.' + key.replace('_', '-'))
            if value:
                cmd.extend(['--var', key + '=' + value])
        env = {k: v for k, v in os.environ.items() if k in
               ('PATH', 'DOCKER_HOST', 'XDG_RUNTIME_DIR', 'TMPDIR', 'LANG')}
        env['HOME'] = tmp
        subprocess.run(['docker', 'network', 'create', job], check=True, stdout=subprocess.DEVNULL)
        try:
            subprocess.run(cmd, cwd=tmp, env=env, check=True)
        finally:
            subprocess.run(['docker', 'network', 'rm', job], stdout=subprocess.DEVNULL)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--install', action='store_true')
    parser.add_argument('--remove', action='store_true')
    parser.add_argument('--hook', metavar='REMOTE')
    parser.add_argument('--target', choices=['dev', 'main'])
    parser.add_argument('--plan', action='store_true')
    args = parser.parse_args()
    if args.install or args.remove:
        hook = Path(git('rev-parse', '--path-format=absolute', '--git-path', 'hooks/pre-push'))
        if subprocess.run(['git', 'config', '--get', 'core.hooksPath'], stdout=subprocess.DEVNULL).returncode == 0:
            raise RuntimeError('Custom hooksPath: integrate --hook "$1" into the existing hook instead')
        body = """#!/bin/sh
# AES local CI
exec python3 "$(git rev-parse --show-toplevel)/.claude/scripts/aes-preflight.py" --hook "$1"
"""
        if hook.is_symlink() or (hook.exists() and hook.read_text() != body):
            raise RuntimeError('Existing pre-push hook preserved. Chain AES manually with a copy of stdin.')
        if args.remove:
            hook.unlink(missing_ok=True)
            return
        if not shutil.which('act') or not shutil.which('docker'):
            raise RuntimeError('Install act and Docker before enabling preflight')
        hook.parent.mkdir(parents=True, exist_ok=True)
        hook.write_text(body)
        hook.chmod(0o755)
        print('Enabled AES pre-push checks for this clone and its worktrees')
        return
    if args.hook:
        if args.hook != 'origin':
            return
        pending = []
        for line in sys.stdin:
            source, sha, dest, _ = line.split()
            if source != '(delete)' and dest.startswith('refs/heads/'):
                pending.append((dest[len('refs/heads/'):], sha))
    else:
        pending = [(git('symbolic-ref', '--short', 'HEAD'), git('rev-parse', 'HEAD'))]
    image = setting('preflightImage', 'catthehacker/ubuntu:act-latest')
    if pending and args.hook and not args.plan:
        git('fetch', '-q', '--no-tags', '--no-write-fetch-head', 'origin', '+refs/heads/dev:refs/remotes/origin/dev',
            '+refs/heads/main:refs/remotes/origin/main')
    for branch, sha in pending:
        target = args.target or setting('preflightTarget.' + branch + '.base')
        if not target and branch not in ('dev', 'main'):
            recorded = git('for-each-ref', '--format=%(refname:short)', 'refs/remotes/origin/main')
            if recorded and branch.startswith(('task/BUG-', 'qa/BUG-', 'spec/BUG-')):
                item = branch.split('/')[1].removesuffix('-close')
                if not git('ls-tree', 'origin/dev', '--', 'specs/' + item) and git('ls-tree', 'origin/main', '--', 'specs/' + item):
                    target = 'main'
        run(branch, sha, target, image, args.plan)


if __name__ == '__main__':
    try:
        main()
    except (OSError, RuntimeError, KeyError, subprocess.CalledProcessError, yaml.YAMLError) as error:
        sys.exit('AES preflight failed: ' + str(error))
