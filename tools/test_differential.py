"""Exercise reduction through the real machine and page runner."""
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import differential as diff


class DifferentialTests(unittest.TestCase):
    def test_seed(self):
        self.assertEqual(diff.generate(0), diff.generate(0))
        self.assertNotEqual(diff.generate(0), diff.generate(1))

    def test_multiway_coverage(self):
        for seed, expected in zip(diff.MULTIWAY, (1, 8, 0)):
            blocks, cases, arms, kernels = diff.multiway(seed)
            self.assertEqual(kernels, expected)
            self.assertEqual((blocks, cases, arms, kernels), diff.multiway(seed))
            self.assertEqual({len(args) for args in cases}, set(range(1, len(arms) + 2)))
            self.assertEqual({args[0] for args in cases[-2:]}, {"0", "1"})

    def test_multiway_shrinking_keeps_input_and_map(self):
        blocks, cases, _, _ = diff.multiway(88)
        kept, args = diff.shrink(blocks, cases[4], lambda rows, _: blocks[4] in rows, many=True)
        self.assertEqual(kept, [blocks[0], blocks[4], blocks[-1]])
        self.assertEqual(args, ["0"] + cases[4][1:])

    def test_independent_arithmetic(self):
        arms = [[(3, "+")], [(-5, "*")]]
        diff.verify_arithmetic(arms, ["2", "alt"], {"stdout": "0 -5 0 1"})
        diff.verify_arithmetic(arms, ["2", "alt", "alt"], {"stdout": "3 4 0 1"})
        with self.assertRaisesRegex(SystemExit, "Unexpected arithmetic"):
            diff.verify_arithmetic(arms, ["2"], {"stdout": "3 4 3 4"})

    def test_failure_and_replay(self):
        observe = diff.observe

        def wrong_page(command, args):
            result = observe(command, args)
            if command[0] == "node" and "level proxy" in command[-1].read_text():
                result["stdout"] = result["stdout"].replace(" false", " wrong")
            return result

        with tempfile.TemporaryDirectory() as tmp, patch.object(diff, "OUT", Path(tmp)):
            folder = Path(tmp) / "73" / "reduced"
            with patch.object(diff, "observe", wrong_page):
                with self.assertRaisesRegex(SystemExit, "Mismatch saved"):
                    diff.check(73, False)
                with self.assertRaisesRegex(SystemExit, "first difference"):
                    diff.fixture(folder)
            self.assertEqual((folder / "case.s").read_text(),
                             next(b for b in diff.generate(73)[0] if "level proxy" in b))
            data = json.loads((folder / "case.json").read_text())
            self.assertEqual(data["args"], ["0"])
            diff.fixture(folder)

    def test_status_and_location(self):
        self.assertEqual(diff.difference(dict(status=0), dict(status=1))[0], "status")
        self.assertEqual(diff.difference(dict(status=1, stderr="line 1"),
                                         dict(status=1, stderr="line 2"))[0], "stderr")


if __name__ == "__main__":
    unittest.main()
