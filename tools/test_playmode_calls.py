"""Source preflight for Unity's no-payload SendMessage overload in PlayMode tests."""
from pathlib import Path
import re
import unittest


ROOT = Path(__file__).resolve().parents[1]
PLAYMODE = ROOT / "Assets/EverLife/Foundation/Tests/PlayMode"
# Keep the rule narrow. In particular an explicitly boxed value or a third
# argument is valid. Ignore commented-out calls and strings containing code.
TOKENS = re.compile(
    r'//[^\n]*|/\*[\s\S]*?\*/|@"(?:""|[^"])*"|"(?:\\.|[^"\\])*"'
    r'|(?P<call>\bSendMessage\s*\(\s*(?:"[^"\n]*"|nameof\s*\([^()]*\)|[\w.]+)'
    r'\s*,\s*(?:0+|0[xX]0+|0[bB]0+)\s*\))'
)


def unsafe_lines(source):
    return [source.count("\n", 0, m.start()) + 1
            for m in TOKENS.finditer(source) if m.group("call")]


class PlayModeCalls(unittest.TestCase):
    def test_previous_regression(self):
        for method in ("SetLifeSpeed", "OpenWheel", "QueueFixture"):
            self.assertEqual(unsafe_lines(f'lab.SendMessage("{method}", 0);'), [1])
        self.assertEqual(unsafe_lines("lab.SendMessage(\n nameof(OpenWheel),\n 0);"), [1])

    def test_explicit_payload_and_no_argument_methods(self):
        self.assertEqual(unsafe_lines('''
            lab.SendMessage("ToggleInterior");
            lab.SendMessage("QueueFixture", (object)0);
            lab.SendMessage("QueueFixture", 0, SendMessageOptions.RequireReceiver);
            // lab.SendMessage("QueueFixture", 0);
        '''), [])

    def test_no_ambiguous_calls_in_playmode(self):
        files = sorted(PLAYMODE.rglob("*.cs"))
        self.assertTrue(files, "Missing EverLife PlayMode test sources")
        errors = [f"{path.relative_to(ROOT)}:{line}" for path in files
                  for line in unsafe_lines(path.read_text(encoding="utf-8-sig"))]
        self.assertFalse(errors, "Ambiguous SendMessage zero. Use SendInt or pass "
                         "SendMessageOptions.RequireReceiver as argument 3. " + ", ".join(errors))


if __name__ == "__main__":
    unittest.main()
