import runpy
from pathlib import Path
import unittest

merge = runpy.run_path(str(Path(__file__).resolve().parents[1] /
    "profiles/reference/claude-code-subagents/.claude/scripts/aes-cases.py"))["merge"]


class Cases(unittest.TestCase):
    def test_sources_and_conflict(self):
        a = dict(criterion="AC-01", invariant="latest", scenario="B A", oracle="B", replay="run")
        b = dict(a, scenario=" B A ", oracle="A")
        result = merge([("qa", [a, a]), ("ocr", [a]), ("challenge", [b])])
        self.assertEqual(len(result), 1)
        self.assertEqual(len(result[0]["evidence"]), 3)
        self.assertTrue(result[0]["disputed"])
        self.assertEqual(merge([("qa", [])]), [])
        self.assertEqual(len(merge([("qa", [a, dict(a, scenario="B  A")])])), 2)
        with self.assertRaises(ValueError):
            merge([("qa", [dict(a, unexpected=True)])])
        with self.assertRaises(ValueError):
            merge([("qa", [{}])])


if __name__ == "__main__":
    unittest.main()
