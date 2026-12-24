import runpy
import unittest
from pathlib import Path
from unittest.mock import patch

scripts = Path(__file__).resolve().parents[1] / "profiles/reference/claude-code-subagents/.claude/scripts"
runner = runpy.run_path(str(scripts / "aes-fuzz.py"))
classify = runpy.run_path(str(scripts / "aes-risk.py"))["classify"]


class FuzzPolicy(unittest.TestCase):
    def test_admission(self):
        admit = runner["capacity"]
        self.assertTrue(admit(1, 8, 2000000))
        self.assertFalse(admit(8, 8, 2000000))
        self.assertFalse(admit(1, 8, 400000))

    def test_routing(self):
        for value in ("serde", "CSV", "serialización", "decoder"):
            self.assertTrue(classify(value, [], "")["fuzz_candidate"])
        self.assertFalse(classify("selector", ["screen.css"], "")["fuzz_candidate"])

    def test_missing_isolation_blocks(self):
        with patch("sys.argv", ["aes-fuzz.py", "task", "target", "seeds"]), patch.dict("os.environ", {}, clear=True):
            with self.assertRaisesRegex(SystemExit, "BLOCKED"):
                runner["main"]()


if __name__ == "__main__":
    unittest.main()
