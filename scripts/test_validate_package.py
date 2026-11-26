#!/usr/bin/env python3
"""Unit tests for scripts/validate_package.py using isolated temp fixtures."""

from __future__ import annotations

import sys

sys.dont_write_bytecode = True

import hashlib
import os
import shutil
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import validate_package as vp  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parent.parent


def snapshot_tree(root: Path) -> dict[str, str]:
    """Return relative-path -> SHA-256 map without following symlinks."""
    snap: dict[str, str] = {}
    for dirpath, dirnames, filenames in os.walk(root, followlinks=False):
        dirnames[:] = sorted(d for d in dirnames if d != ".git")
        for fn in sorted(filenames):
            p = Path(dirpath) / fn
            if p.is_symlink():
                snap[p.relative_to(root).as_posix()] = "SYMLINK"
            else:
                snap[p.relative_to(root).as_posix()] = hashlib.sha256(p.read_bytes()).hexdigest()
    return snap


class ValidatorTestSuite(unittest.TestCase):
    def make_fixture(self) -> tuple[tempfile.TemporaryDirectory[str], Path]:
        tmp = tempfile.TemporaryDirectory()
        dest = Path(tmp.name) / "pkg"
        shutil.copytree(REPO_ROOT, dest, symlinks=False)
        # Ensure PHASE_3_IMPLEMENTATION_REPORT.md exists inside fixture if not yet written on disk
        report = dest / "PHASE_3_IMPLEMENTATION_REPORT.md"
        if not report.exists():
            report.write_text("# Placeholder Report\n", encoding="utf-8")
        return tmp, dest

    def test_01_valid_package_and_read_only(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            before = snapshot_tree(pkg)
            code = vp.main(["--root", str(pkg)])
            after = snapshot_tree(pkg)
            self.assertEqual(code, 0)
            self.assertEqual(before, after, "Validator must not modify fixture files")
        finally:
            tmp.cleanup()

    def test_02_missing_required_file(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            (pkg / "templates" / "learning_proposal.template.md").unlink()
            rep = vp.validate_package(pkg)
            self.assertGreater(rep.error_count, 0)
            self.assertTrue(any(f.check == "V-01" for f in rep.findings if f.level == "ERROR"))
        finally:
            tmp.cleanup()

    def test_03_unexpected_prohibited_file(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            (pkg / "skills" / "unexpected.md").write_text("# Extra\n", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-02" and f.level == "WARNING" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_04_invalid_plugin_json_and_wrong_name(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            pjson = pkg / "plugins" / "continuous-learning" / "plugin.json"
            pjson.write_text("{bad json", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-03" and f.level == "ERROR" for f in rep.findings))

            pjson.write_text('{"name": "wrong-name"}', encoding="utf-8")
            rep2 = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-03" and f.level == "ERROR" for f in rep2.findings))
        finally:
            tmp.cleanup()

    def test_05_invalid_skill_frontmatter_and_wrong_count(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            sk = pkg / "skills" / "windows-python-powershell-env" / "SKILL.md"
            sk.write_text("---\nname: mismatch\n---\n# Bad\n", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-04" and f.level == "ERROR" for f in rep.findings))

            extra_dir = pkg / "skills" / "extra-skill"
            extra_dir.mkdir()
            (extra_dir / "SKILL.md").write_text("---\nname: extra-skill\ndescription: x\n---\n", encoding="utf-8")
            rep2 = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-04" and "Expected exactly 5" in f.message for f in rep2.findings))
        finally:
            tmp.cleanup()

    def test_06_oversized_agents_md(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            ag = pkg / "plugins" / "engineering-guardrails" / "rules" / "AGENTS.md"
            ag.write_text("x" * 24_500, encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-05" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_07_broken_links_anchors_url_encoded_and_file_uri(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            doc = pkg / "docs" / "ARCHITECTURE.md"
            spaced = pkg / "docs" / "space doc.md"
            spaced.write_text("# Target Heading\n", encoding="utf-8")
            # Valid URL-encoded link with anchor should pass V-06
            doc.write_text(doc.read_text(encoding="utf-8") + "\n[Spaced](./space%20doc.md#target-heading)\n", encoding="utf-8")
            rep_ok = vp.validate_package(pkg)
            self.assertFalse(any(f.check == "V-06" and f.level == "ERROR" for f in rep_ok.findings))

            # Missing target, missing anchor, and file:// must fail
            doc.write_text("[Missing](./no_such.md)\n[BadAnchor](./space%20doc.md#missing)\n[File](file:///C:/test)\n", encoding="utf-8")
            rep_bad = vp.validate_package(pkg)
            v6 = [f for f in rep_bad.findings if f.check == "V-06" and f.level == "ERROR"]
            self.assertGreaterEqual(len(v6), 3)
        finally:
            tmp.cleanup()

    def test_08_learning_index_wrong_id_and_missing_skill(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            idx = pkg / "plugins" / "continuous-learning" / "skills" / "continuous-learning" / "references" / "learning_index.md"
            txt = idx.read_text(encoding="utf-8").replace("`L-004` (`windows-python-powershell-env`)", "`L-999` (`nonexistent-skill`)")
            idx.write_text(txt, encoding="utf-8")
            rep = vp.validate_package(pkg)
            v7 = [f for f in rep.findings if f.check == "V-07" and f.level == "ERROR"]
            self.assertGreaterEqual(len(v7), 2)
        finally:
            tmp.cleanup()

    def test_09_history_five_col_and_unescaped_pipe(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            hist = pkg / "plugins" / "continuous-learning" / "skills" / "continuous-learning" / "references" / "learning_history.md"
            hist.write_text(
                "[SYNTHETIC EXAMPLE]\n| A | B | C | D | E |\n|---|---|---|---|---|\n| 1 | 2 | 3 | 4 | 5 |\n",
                encoding="utf-8",
            )
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-08" and f.level == "ERROR" for f in rep.findings))

            hist.write_text(
                "[SYNTHETIC EXAMPLE]\n| 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |\n|---|---|---|---|---|---|---|---|\n| a | b | c | `x | y` | e | f | g | h |\n",
                encoding="utf-8",
            )
            rep2 = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-08" and "Unescaped" in f.message for f in rep2.findings))
        finally:
            tmp.cleanup()

    def test_10_privacy_backup_and_credential_leaks(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            leaked_path = "C:" + "\\Users\\ExampleUser\\file"
            leaked_tok = "ghp_" + ("1" * 24)
            (pkg / "README.md").write_text(f"Leaked path {leaked_path}\n", encoding="utf-8")
            (pkg / "skills" / "SKILL.md.bak.20261126_000000").write_text("bak", encoding="utf-8")
            (pkg / ".env").write_text(f"API_KEY={leaked_tok}\n", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-09" and f.level == "ERROR" for f in rep.findings))
            self.assertTrue(any(f.check == "V-10" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_11_symlink_or_junction_rejection(self) -> None:
        tmp, pkg = self.make_fixture()
        outside = Path(tmp.name) / "outside_dir"
        outside.mkdir()
        (outside / "secret.txt").write_text("secret", encoding="utf-8")
        try:
            link_path = pkg / "docs" / "escape_link"
            created = False
            try:
                os.symlink(str(outside), str(link_path), target_is_directory=True)
                created = True
            except OSError:
                if os.name == "nt":
                    import subprocess

                    res = subprocess.run(
                        ["cmd", "/c", "mklink", "/J", str(link_path), str(outside)],
                        capture_output=True,
                        text=True,
                    )
                    created = res.returncode == 0
            if not created:
                self.skipTest("Symlink/junction creation not permitted in this environment")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-11" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_12_unsafe_installer_patterns(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            ps1 = pkg / "scripts" / "install.ps1"
            ps1.write_text("Remove-Item -Path $TargetDir -Recurse -Force\n", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-12" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_13_unreadable_root_exit_2(self) -> None:
        missing_dir = str(Path(tempfile.gettempdir()) / "__definitely_missing_pkg_dir__")
        code = vp.main(["--root", missing_dir])
        self.assertEqual(code, 2)


if __name__ == "__main__":
    unittest.main(verbosity=2)
