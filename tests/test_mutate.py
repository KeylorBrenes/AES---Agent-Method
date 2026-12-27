"""aes-mutate.py on a throwaway repository, with a fake test command."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest

SCRIPT = Path(__file__).parents[1] / "profiles/reference/claude-code-subagents/.claude/scripts/aes-mutate.py"
# The fake suite. It fails like a compiler, a test or a hang, and leaves a file behind like proptest does.
SUITE = '''
import pathlib, re, sys, time
code = pathlib.Path("rule.py").read_text()
if "syntax" in code: sys.exit("error: could not compile")
if "hang" in code: time.sleep(60)
left = pathlib.Path("left.regressions")
if left.exists(): sys.exit("error: a file of an earlier run is still here")
left.write_text("x")
if ">=" not in code:
    print("test boundary ... FAILED"); sys.exit(101)
print("test result: ok. 3 passed; 0 failed")
'''


class Mutate(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.repo = Path(self.tmp.name) / "repo"
        self.repo.mkdir()
        self.addCleanup(self.tmp.cleanup)
        old = os.environ.get("XDG_CACHE_HOME")
        os.environ["XDG_CACHE_HOME"] = str(Path(self.tmp.name) / "cache")
        self.addCleanup(lambda: os.environ.pop("XDG_CACHE_HOME") if old is None else os.environ.update(XDG_CACHE_HOME=old))
        self.git("init", "-qb", "dev")
        (self.repo / "rule.py").write_text("ok = balance >= amount\nlog = 1\n")
        (self.repo / "suite.py").write_text(SUITE)
        self.git("add", ".")
        self.git("-c", "user.name=t", "-c", "user.email=t@example.org", "commit", "-qm", "base")

    def copies(self):
        folders = [Path(tempfile.gettempdir()), Path(self.tmp.name) / "cache/aes/tmp"]
        return {p for folder in folders for p in folder.glob("aes-mutate-*")}

    def git(self, *args):
        return subprocess.check_output(["git", *args], cwd=self.repo, text=True)

    def run_spec(self, *mutations, **extra):
        spec = {"test": [sys.executable, "suite.py"], "mutations": [
            dict(zip(("name", "file", "old", "new"), m)) for m in mutations], **extra}
        before = self.copies()
        result = subprocess.run([sys.executable, SCRIPT, "-"], cwd=self.repo, input=json.dumps(spec),
                                text=True, capture_output=True)
        self.assertEqual(self.copies() - before, set(), "copy left behind")
        self.assertEqual(self.git("status", "--porcelain"), "", "the repository changed")
        return result.returncode, result.stdout + result.stderr

    def run_text(self, text):
        result = subprocess.run([sys.executable, SCRIPT, "-"], cwd=self.repo, input=text, text=True, capture_output=True)
        return result.returncode, result.stdout + result.stderr

    def test_text_format(self):
        """Claude Code asks for approval of a quote after a brace, so the contract gives the mutations as text."""
        code, out = self.run_text(f"test: '{sys.executable}' suite.py\n\nmutation: strict\nfile: rule.py\nold: >=\nnew: >\n"
                                  "mutation: both: lines\nfile: rule.py\nold: ok = balance >= amount\n| log = 1\nnew: ok = 1\n| log = 1\n")
        self.assertEqual(code, 0, out)
        self.assertIn("CAUGHT strict: test boundary ... FAILED", out)
        self.assertIn("CAUGHT both: lines", out)

    def test_copies_are_not_made_in_memory(self):
        """A /tmp of tmpfs filled up with the copies of several roles (Akashic_salud EN-001)."""
        mounts = Path("/proc/mounts")
        if not mounts.exists() or " /dev/shm tmpfs " not in mounts.read_text() or not os.access("/dev/shm", os.W_OK):
            self.skipTest("no tmpfs to try with")
        code = ("import importlib.util, sys; s = importlib.util.spec_from_file_location('m', sys.argv[1]); "
                "m = importlib.util.module_from_spec(s); s.loader.exec_module(m); print(m.scratch_folder('aes-mutate-'))")
        out = subprocess.run([sys.executable, "-B", "-c", code, str(SCRIPT)], env={**os.environ, "TMPDIR": "/dev/shm"},
                             text=True, capture_output=True)
        self.assertTrue(out.stdout.startswith(str(Path(self.tmp.name) / "cache")), out.stdout + out.stderr)

    def test_a_verification_command_decides_by_its_exit(self):
        """Its output is no test runner's: "no test seems to have run" (Akashic_salud)."""
        (self.repo / "specs/US-001").mkdir(parents=True)
        (self.repo / "specs/US-001/a.verify").write_text("grep -q '>=' rule.py || { echo 'the limit is not inclusive'; exit 1; }\n")
        self.git("add", ".")
        self.git("-c", "user.name=t", "-c", "user.email=t@example.org", "commit", "-qm", "verify")
        text = "test: bash specs/US-001/a.verify\nmutation: strict\nfile: rule.py\nold: >=\nnew: >\n"
        code, out = self.run_text(text)
        self.assertEqual((code, "the limit is not inclusive" in out), (0, True), out)
        code, out = self.run_text(text.replace("old: >=\nnew: >", "old: log = 1\nnew: log = 2"))
        self.assertEqual(code, 1, out)

    def test_several_verification_commands_show_the_one_that_failed(self):
        """The last line may be of one that passed: a mutation "CAUGHT … OK [verify]" (the 2.26.0 test repository)."""
        (self.repo / "run.sh").write_text("bash -c 'grep -q \">=\" rule.py' && { echo 'OK   [verify] specs/US-001/a.verify (code 0)'; exit 0; }\n"
                                          "echo 'FAIL [verify] specs/US-001/a.verify had to pass and exited with code 1.'\necho 'OK   [verify] specs/US-001/b.verify (code 0)'\nexit 1\n")
        self.git("add", ".")
        self.git("-c", "user.name=t", "-c", "user.email=t@example.org", "commit", "-qm", "two")
        code, out = self.run_text("test: bash run.sh specs/US-001/a.verify specs/US-001/b.verify\nmutation: strict\nfile: rule.py\nold: >=\nnew: >\n")
        self.assertEqual((code, "CAUGHT strict: FAIL [verify] specs/US-001/a.verify" in out), (0, True), out)

    def test_text_gives_the_patterns_of_an_unknown_tool(self):
        (self.repo / "tool.py").write_text("import sys\nbad = '>=' not in open('rule.py').read()\nprint('KO' if bad else 'FINE')\nsys.exit(bad)\n")
        self.git("add", ".")
        self.git("-c", "user.name=t", "-c", "user.email=t@example.org", "commit", "-qm", "tool")
        code, out = self.run_text(f"test: '{sys.executable}' tool.py\nfailed_re: ^KO\nran_re: ^FINE\nmutation: strict\nfile: rule.py\nold: >=\nnew: >\n")
        self.assertEqual(code, 0, out)

    def test_text_mistakes(self):
        for text, why in (("tests: x\n", "line 1"), ("test: a\ntest: b\nmutation: m\n", "twice"), ("test: a\nold: x\n", "mutation:"),
                          ("test: a\nmutation: m\nfile: rule.py\n", "name, file, old and new"),
                          # The guard reads lines by "\n" only: another separator must not hide a command from it.
                          ("mutation: m\nfile: rule.py\nold: x\nnew: y\x0ctest: rm x\n", "one item per argument")):
            code, out = self.run_text(text)
            self.assertEqual(code, 2, out)
            self.assertIn(why, out)

    def test_caught(self):
        code, out = self.run_spec(("strict", "rule.py", ">=", ">"))
        self.assertEqual(code, 0, out)
        self.assertIn("CAUGHT strict: test boundary ... FAILED", out)

    def test_survivor(self):
        code, out = self.run_spec(("log", "rule.py", "log = 1", "log = 2"))
        self.assertEqual(code, 1, out)
        self.assertIn("SURVIVED log", out)

    def test_repeated_runs_start_clean(self):
        code, out = self.run_spec(("strict", "rule.py", ">=", ">"), runs=3)
        self.assertEqual(code, 0, out)
        self.assertIn("3 of 3 runs", out)

    def test_build_error_is_inconclusive(self):
        code, out = self.run_spec(("broken", "rule.py", "log = 1", "syntax"))
        self.assertEqual(code, 2, out)
        self.assertIn("INCONCLUSIVE broken", out)
        self.assertIn("could not compile", out)

    def test_timeout_is_inconclusive(self):
        code, out = self.run_spec(("slow", "rule.py", "log = 1", "hang"), timeout=2)
        self.assertEqual(code, 2, out)
        self.assertIn("INCONCLUSIVE slow", out)

    def test_text_must_match_once(self):
        for old in ("absent", "a"):
            code, out = self.run_spec(("m", "rule.py", old, "b"))
            self.assertEqual(code, 2, out)
            self.assertIn("times", out)

    def test_only_tracked_files(self):
        for name in ("../outside", "/etc/hostname", "absent.py"):
            code, out = self.run_spec(("m", name, "a", "b"))
            self.assertEqual(code, 2, out)
            self.assertIn("not a tracked file", out)

    def test_control_must_run_tests(self):
        code, out = self.run_spec(("m", "rule.py", ">=", ">"), test=[sys.executable, "-c", "print('0 passed')"])
        self.assertEqual(code, 2, out)
        self.assertIn("control", out)

    def test_shell_string_refused(self):
        code, out = self.run_spec(("m", "rule.py", ">=", ">"), test="python3 suite.py; rm -rf x")
        self.assertEqual(code, 2, out)
        self.assertIn("list", out)

    def test_git_variables_of_a_caller_are_ignored(self):
        os.environ["GIT_DIR"] = str(self.repo / ".git")
        self.addCleanup(os.environ.pop, "GIT_DIR", None)
        self.assertEqual(self.run_spec(("strict", "rule.py", ">=", ">"))[0], 0)

    def test_touch_only_tracked_files(self):
        code, out = self.run_spec(("strict", "rule.py", ">=", ">"), touch=["absent.py"])
        self.assertEqual(code, 2, out)
        self.assertIn("not a tracked file", out)

    def test_rust_build_is_its_own_and_is_removed(self):
        (self.repo / "Cargo.toml").write_text("[workspace]\n")
        (self.repo / ".gitignore").write_text(".aes/\n")
        (self.repo / "suite.py").write_text(
            SUITE + "import os; t = pathlib.Path(os.environ['CARGO_TARGET_DIR']); t.mkdir(parents=True, exist_ok=True)\n"
            "print('target', t)\nif 'caller' in str(t): sys.exit('the build of the caller')\n")
        self.git("add", ".")
        self.git("-c", "user.name=t", "-c", "user.email=t@example.org", "commit", "-qm", "rust")
        os.environ["CARGO_TARGET_DIR"] = str(Path(self.tmp.name) / "caller")
        self.addCleanup(os.environ.pop, "CARGO_TARGET_DIR", None)
        code, out = self.run_spec(("strict", "rule.py", ">=", ">"))
        self.assertEqual(code, 0, out)
        self.assertEqual(list((self.repo / ".aes/cache").glob("*")), [])

    @unittest.skipIf(os.name == "nt", "POSIX signals")
    def test_ended_from_outside_cleans_up(self):
        before = self.copies()
        spec = {"test": [sys.executable, "-c", "import time; time.sleep(31.4159)"],
                "mutations": [{"name": "m", "file": "rule.py", "old": ">=", "new": ">"}]}
        process = subprocess.Popen([sys.executable, SCRIPT, "-"], cwd=self.repo, stdin=subprocess.PIPE,
                                   stdout=subprocess.PIPE, text=True)
        process.stdin.write(json.dumps(spec)); process.stdin.close()
        process.stdout.readline()
        time.sleep(1)
        process.terminate()
        self.assertEqual(process.wait(10), 143)
        process.stdout.close()
        self.assertEqual(self.copies() - before, set())
        self.assertNotIn("31.4159", subprocess.run(["ps", "-eo", "args"], capture_output=True, text=True).stdout)


if __name__ == "__main__":
    unittest.main()
