"""Offline tests: python -m unittest test_safety.py (no paid API calls)."""
import ast
import pathlib
import tempfile
import unittest

source = pathlib.Path(__file__).with_name("app.py").read_text(encoding="utf-8")
tree = ast.parse(source)
keep = []
for node in tree.body:
    if isinstance(node, (ast.Import, ast.ImportFrom)):
        if isinstance(node, ast.Import) and any(a.name == "streamlit" for a in node.names):
            continue
        keep.append(node)
    elif isinstance(node, (ast.FunctionDef, ast.ClassDef)):
        keep.append(node)
    elif isinstance(node, ast.Assign) and all(isinstance(t, ast.Name) and t.id in
            {"NAMES", "ROLES", "PHASES", "PRESETS", "SECRET", "DB"} for t in node.targets):
        keep.append(node)
ns = {"__file__": str(pathlib.Path(__file__).with_name("app.py"))}
exec(compile(ast.Module(body=keep, type_ignores=[]), "app.py", "exec"), ns)

class SafetyTests(unittest.TestCase):
    def test_secret(self):
        for prefix in ("sk-", "sk-ant-", "AIza", "ghp_", "github_pat_"):
            self.assertTrue(ns["secret_found"](prefix + "A" * 40))
        self.assertFalse(ns["secret_found"]("ordinary task"))

    def test_window(self):
        logs = []
        for i in range(12):
            phase, who = ns["stage"](i)
            logs.append(dict(phase=phase, agent=ns["NAMES"][who],
                target=ns["NAMES"][(who+1)%4] if phase == "교차 검토" else None,
                output="x"*5000))
        self.assertEqual(len(ns["selected_logs"](logs, 0)), 0)
        self.assertEqual(len(ns["selected_logs"](logs, 4)), 4)
        self.assertEqual(len(ns["selected_logs"](logs, 8)), 2)
        self.assertEqual(len(ns["selected_logs"](logs, 12)), 4)
        self.assertLess(len(ns["prompt_for"]("goal", ns["ROLES"], logs, 12)), 10000)

    def test_budget(self):
        with tempfile.TemporaryDirectory() as tmp:
            ns["DB"] = pathlib.Path(tmp)/"budget.sqlite3"
            ns["reserve"]("a", .10, .20, .25)
            ns["reserve"]("a", .10, .20, .25)
            with self.assertRaises(ns["BudgetBlocked"]):
                ns["reserve"]("a", .01, .20, .25)
            with self.assertRaises(ns["BudgetBlocked"]):
                ns["reserve"]("b", .10, .20, .25)
            ns["lock_budget"]()
            with self.assertRaises(ns["BudgetBlocked"]):
                ns["reserve"]("c", .01, .20, .75)

    def test_safe_error(self):
        exc = ValueError("sensitive original message")
        self.assertEqual(ns["safe_error"](exc), "ValueError")
        exc.status_code = 401
        self.assertEqual(ns["safe_error"](exc), "ValueError (HTTP 401)")

if __name__ == "__main__":
    unittest.main()
