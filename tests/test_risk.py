import runpy
from pathlib import Path
import unittest

policy = runpy.run_path(str(Path(__file__).resolve().parents[1] /
    "profiles/reference/claude-code-subagents/.claude/scripts/aes-risk.py"))["classify"]


class Risk(unittest.TestCase):
    def test_policy(self):
        for scope, files, change, level, fuzz in [
            ("copy", ["README.md"], "", "low", False),
            ("color", ["theme.css"], "saldo", "high", False),
            ("color", ["theme.css"], "", "low", False),
            ("guardar", ["view.rs"], "await", "high", False),
            ("parse csv", [], "", "high", True),
            ("validar", [], "", "medium", False),
            ("copy", ["x.rs"], "", "medium", False),
        ]:
            result = policy(scope, files, change)
            self.assertEqual((result["risk"], result["fuzz_candidate"]), (level, fuzz))
        self.assertTrue(policy("", [], "", ["state"])["stateful"])


if __name__ == "__main__":
    unittest.main()
