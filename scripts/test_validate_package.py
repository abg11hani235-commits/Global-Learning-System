#!/usr/bin/env python3
"""Focused unit tests for scripts/validate_package.py using isolated temp fixtures."""

from __future__ import annotations

import sys

sys.dont_write_bytecode = True

import hashlib
import os
import shutil
import subprocess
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
        shutil.copytree(REPO_ROOT, dest, symlinks=False, ignore=shutil.ignore_patterns(".git", "__pycache__"))
        return tmp, dest

    def append_doc(self, pkg: Path, rel_path: str, extra: str) -> None:
        p = pkg / rel_path
        p.write_text(p.read_text(encoding="utf-8") + "\n" + extra + "\n", encoding="utf-8")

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
            self.assertTrue(any(f.check == "V-01" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_03_unexpected_file_warning(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            (pkg / "skills" / "unexpected.md").write_text("# Extra\n", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-02" and f.level == "WARNING" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_04_invalid_plugin_json(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            (pkg / "plugins" / "continuous-learning" / "plugin.json").write_text("{bad json", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-03" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_05_wrong_plugin_name(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            (pkg / "plugins" / "continuous-learning" / "plugin.json").write_text('{"name": "wrong-name"}', encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-03" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_06_invalid_skill_frontmatter(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            sk = pkg / "skills" / "windows-python-powershell-env" / "SKILL.md"
            sk.write_text("---\nname: mismatch\n---\n# Bad\n", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-04" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_07_wrong_skill_count(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            extra_dir = pkg / "skills" / "extra-skill"
            extra_dir.mkdir()
            (extra_dir / "SKILL.md").write_text("---\nname: extra-skill\ndescription: x\n---\n", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-04" and "Expected exactly 5" in f.message for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_08_oversized_agents_md(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            ag = pkg / "plugins" / "engineering-guardrails" / "rules" / "AGENTS.md"
            ag.write_text("x" * 24_500, encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-05" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_09_valid_inline_and_relative_links(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            self.append_doc(pkg, "docs/ARCHITECTURE.md", "[Install](./INSTALLATION.md)\n[Root](../README.md)")
            rep = vp.validate_package(pkg)
            self.assertFalse(any(f.check == "V-06" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_10_valid_local_image_and_ref_image(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            (pkg / "docs" / "diagram.png").write_bytes(b"PNGDATA")
            self.append_doc(
                pkg,
                "docs/ARCHITECTURE.md",
                "![Inline Diagram](./diagram.png)\n![Ref Diagram][diag]\n\n[diag]: ./diagram.png",
            )
            rep = vp.validate_package(pkg)
            self.assertFalse(any(f.check == "V-06" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_11_reference_style_link_valid_and_unresolved(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            self.append_doc(pkg, "docs/ARCHITECTURE.md", "[How It Works][how]\n\n[how]: ./HOW_IT_WORKS.md")
            rep_ok = vp.validate_package(pkg)
            self.assertFalse(any(f.check == "V-06" and f.level == "ERROR" for f in rep_ok.findings))

            self.append_doc(pkg, "docs/ARCHITECTURE.md", "[Broken Ref][missing_ref]")
            rep_bad = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-06" and "Unresolved reference-style" in f.message for f in rep_bad.findings))
        finally:
            tmp.cleanup()

    def test_12_url_encoded_and_spaced_paths(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            spaced = pkg / "docs" / "space doc.md"
            spaced.write_text("# Space Heading\n", encoding="utf-8")
            self.append_doc(
                pkg,
                "docs/ARCHITECTURE.md",
                "[Encoded](./space%20doc.md#space-heading)\n[Angle Space](<./space doc.md>)",
            )
            rep = vp.validate_package(pkg)
            self.assertFalse(any(f.check == "V-06" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_13_heading_and_duplicate_heading_anchors(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            dup = pkg / "docs" / "dup.md"
            dup.write_text("# Section\n\n## Item\n\n## Item\n", encoding="utf-8")
            self.append_doc(pkg, "docs/ARCHITECTURE.md", "[First](./dup.md#item)\n[Second](./dup.md#item-1)")
            rep = vp.validate_package(pkg)
            self.assertFalse(any(f.check == "V-06" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_14_missing_heading_anchor_fails(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            self.append_doc(pkg, "docs/ARCHITECTURE.md", "[BadAnchor](./INSTALLATION.md#nonexistent-anchor)")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-06" and "Missing heading anchor" in f.message for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_15_nested_parentheses_in_destination(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            nested = pkg / "docs" / "guide(v2).md"
            nested.write_text("# Nested\n", encoding="utf-8")
            self.append_doc(pkg, "docs/ARCHITECTURE.md", "[Nested](./guide(v2).md#nested)")
            rep = vp.validate_package(pkg)
            self.assertFalse(any(f.check == "V-06" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_16_escaped_markdown_syntax_ignored(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            self.append_doc(pkg, "docs/ARCHITECTURE.md", r"Escaped \[NotALink\](./does_not_exist.md)")
            rep = vp.validate_package(pkg)
            self.assertFalse(any(f.check == "V-06" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_17_tilde_fenced_code_blocks_ignored(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            self.append_doc(
                pkg,
                "docs/ARCHITECTURE.md",
                "~~~\n[FakeInTilde](./missing_in_tilde.md)\n~~~\n",
            )
            rep = vp.validate_package(pkg)
            self.assertFalse(any(f.check == "V-06" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_18_file_uri_rejected(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            self.append_doc(pkg, "docs/ARCHITECTURE.md", "[File](file:///tmp/example)")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-06" and "file://" in f.message for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_19_repo_root_escape_rejected(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            (Path(tmp.name) / "outside.md").write_text("# Outside\n", encoding="utf-8")
            self.append_doc(pkg, "docs/ARCHITECTURE.md", "[Escape](../../outside.md)")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-06" and "escapes repository root" in f.message for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_20_html_link_unsupported_warning(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            self.append_doc(pkg, "docs/ARCHITECTURE.md", '<a href="./INSTALLATION.md">HTML Link</a>')
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-06" and f.level == "WARNING" and "HTML" in f.message for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_21_learning_index_wrong_id(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            idx = pkg / "plugins" / "continuous-learning" / "skills" / "continuous-learning" / "references" / "learning_index.md"
            idx.write_text(idx.read_text(encoding="utf-8").replace("`L-004`", "`L-999`"), encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-07" and "L-999" in f.message for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_22_learning_index_missing_skill(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            idx = pkg / "plugins" / "continuous-learning" / "skills" / "continuous-learning" / "references" / "learning_index.md"
            idx.write_text(
                idx.read_text(encoding="utf-8").replace("(`windows-python-powershell-env`)", "(`nonexistent-skill`)"),
                encoding="utf-8",
            )
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-07" and "nonexistent-skill" in f.message for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_23_history_five_column_row_fails(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            hist = pkg / "plugins" / "continuous-learning" / "skills" / "continuous-learning" / "references" / "learning_history.md"
            hist.write_text("[SYNTHETIC EXAMPLE]\n| A | B | C | D | E |\n|---|---|---|---|---|\n| 1 | 2 | 3 | 4 | 5 |\n", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-08" and "expected 8" in f.message for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_24_history_unescaped_pipe_in_code_span_fails(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            hist = pkg / "plugins" / "continuous-learning" / "skills" / "continuous-learning" / "references" / "learning_history.md"
            hist.write_text(
                "[SYNTHETIC EXAMPLE]\n| 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |\n|---|---|---|---|---|---|---|---|\n| a | b | c | `x | y` | e | f | g | h |\n",
                encoding="utf-8",
            )
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-08" and "Unescaped" in f.message for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_25_personal_path_leak_fails(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            leaked_path = "C:" + "\\Users\\ExampleUser\\file"
            (pkg / "README.md").write_text(f"Leaked path {leaked_path}\n", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-09" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_26_backup_artifact_fails(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            (pkg / "skills" / "SKILL.md.bak.20261126_000000").write_text("bak", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-10" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_27_credential_artifact_fails(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            leaked_tok = "ghp_" + ("1" * 24)
            (pkg / ".env").write_text(f"API_KEY={leaked_tok}\n", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-10" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_28_symlink_or_junction_rejection(self) -> None:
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

    def test_29_unsafe_installer_recursive_delete_rejected(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            ps1 = pkg / "scripts" / "install.ps1"
            ps1.write_text("Remove-Item -Path $TargetDir -Recurse -Force\n", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-12" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_30_unreadable_root_exit_2(self) -> None:
        missing_dir = str(Path(tempfile.gettempdir()) / "__definitely_missing_pkg_dir__")
        code = vp.main(["--root", missing_dir])
        self.assertEqual(code, 2)

    def test_31_local_drive_path_leak_fails(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            leaked_local = "E:" + "\\AOU\\PrivateFolder"
            (pkg / "README.md").write_text(f"Local path {leaked_local}\n", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-09" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_32_malformed_manifest_entries_rejected(self) -> None:
        for bad_entry in ("../outside.md", "/abs/path.md", "./README.md", "docs//ARCHITECTURE.md", "docs\\ARCHITECTURE.md"):
            tmp, pkg = self.make_fixture()
            try:
                manifest = pkg / "MANIFEST.md"
                manifest.write_text(manifest.read_text(encoding="utf-8") + f"\n- `{bad_entry}`\n", encoding="utf-8")
                rep = vp.validate_package(pkg)
                self.assertTrue(
                    any(f.check == "V-01" and f.level == "ERROR" and "non-canonical" in f.message for f in rep.findings),
                    f"Expected V-01 rejection for malformed manifest entry: {bad_entry}",
                )
            finally:
                tmp.cleanup()

    def test_33_unsafe_mkdir_p_in_posix_installer_rejected(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            sh = pkg / "scripts" / "install.sh"
            sh.write_text(sh.read_text(encoding="utf-8") + "\nmkdir -p \"$TARGET_DIR\"\n", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-12" and f.level == "ERROR" and "mkdir -p" in f.message for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_34_missing_transaction_tracking_in_ps_installer_rejected(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            ps1 = pkg / "scripts" / "install.ps1"
            ps1.write_text(ps1.read_text(encoding="utf-8").replace("BackupPairs", "DisabledPairs"), encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-12" and f.level == "ERROR" and "BackupPairs" in f.message for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_35_comment_only_v12_tokens_rejected_ps(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            ps1 = pkg / "scripts" / "install.ps1"
            ps1.write_text(
                "<#\n"
                "$Mode $DryRun $TargetDir $Yes .bak. Assert-NoReparseChain finally\n"
                "CreatedFiles BackupPairs Get-FileHash MANIFEST.md\n"
                "learning_index.md learning_history.md project_profiles.md\n"
                "function Assert-NoReparseChain {} function Invoke-SafeStagingCleanup {}\n"
                "function Add-TrackedCreatedFile {} finally { $script:CreatedFiles $script:BackupPairs }\n"
                "#>\n"
                "# Dummy commented-out installer\n"
                "Write-Host 'no-op'\n",
                encoding="utf-8",
            )
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-12" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_36_comment_only_v12_tokens_rejected_sh(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            sh = pkg / "scripts" / "install.sh"
            sh.write_text(
                "#!/usr/bin/env bash\n"
                "# --mode --dry-run --target-dir --yes .bak. assert_no_symlink_chain mktemp\n"
                "# trap CREATED_FILES BACKUP_DESTS sha256_file MANIFEST.md DONE\n"
                "# learning_index.md learning_history.md project_profiles.md\n"
                "# assert_no_symlink_chain() cleanup_staging_backup() add_created_file()\n"
                "# trap on_exit EXIT CREATED_FILES+= BACKUP_DESTS+= mktemp \"x\"\n"
                "echo 'no-op'\n",
                encoding="utf-8",
            )
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-12" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_37_duplicate_manifest_entry_rejected(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            manifest = pkg / "MANIFEST.md"
            manifest.write_text(manifest.read_text(encoding="utf-8") + "\n- `README.md`\n", encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(
                any(f.check == "V-01" and f.level == "ERROR" and "Duplicate manifest entry" in f.message for f in rep.findings)
            )
        finally:
            tmp.cleanup()

    def test_38_inline_comment_v12_tokens_rejected_ps(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            ps1 = pkg / "scripts" / "install.ps1"
            ps1.write_text(
                "Write-Host 'noop' # $Mode $DryRun $TargetDir $Yes .bak. Assert-NoReparseChain finally "
                "CreatedFiles BackupPairs Get-FileHash MANIFEST.md learning_index.md learning_history.md "
                "project_profiles.md function Assert-NoReparseChain function Invoke-SafeStagingCleanup "
                "function Add-TrackedCreatedFile $script:CreatedFiles = $script:BackupPairs = "
                "Assert-NoReparseChain -FullPath Invoke-SafeStagingCleanup -StagingPath\n",
                encoding="utf-8",
            )
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-12" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_39_inline_comment_v12_tokens_rejected_sh(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            sh = pkg / "scripts" / "install.sh"
            sh.write_text(
                "#!/usr/bin/env bash\n"
                "echo 'noop' # --mode --dry-run --target-dir --yes .bak. assert_no_symlink_chain mktemp "
                "trap CREATED_FILES BACKUP_DESTS sha256_file MANIFEST.md DONE learning_index.md "
                "learning_history.md project_profiles.md assert_no_symlink_chain() cleanup_staging_backup() "
                "add_created_file() sha256_file() trap on_exit EXIT CREATED_FILES+= BACKUP_DESTS+= mktemp \"x\"\n",
                encoding="utf-8",
            )
            rep = vp.validate_package(pkg)
            self.assertTrue(any(f.check == "V-12" and f.level == "ERROR" for f in rep.findings))
        finally:
            tmp.cleanup()

    def test_40_readme_validation_summary_drift_rejected(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            import re

            readme = pkg / "README.md"
            orig = readme.read_text(encoding="utf-8")
            drifted, n = re.subn(
                r"`\d+` unit tests in \[test_validate_package\.py\]",
                "`99` unit tests in [test_validate_package.py]",
                orig,
            )
            self.assertEqual(n, 1, "README.md must contain canonical validator unit test count")
            readme.write_text(drifted, encoding="utf-8")
            rep = vp.validate_package(pkg)
            self.assertTrue(
                any(f.check == "V-14" and f.level == "ERROR" and "drift" in f.message for f in rep.findings)
            )
        finally:
            tmp.cleanup()

    def test_41_missing_mktemp_staging_in_posix_installer_rejected(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            sh = pkg / "scripts" / "install.sh"
            txt = sh.read_text(encoding="utf-8")
            mutated = txt.replace('mktemp "${dest}.tmp.$$.XXXXXX"', 'printf "%s" "${dest}.tmp.$$.${RANDOM:-0}"')
            mutated = mutated.replace('mktemp "${backup_path}.tmp.$$.XXXXXX"', 'printf "%s" "${backup_path}.tmp.$$.${RANDOM:-0}"')
            self.assertNotEqual(txt, mutated)
            sh.write_text(mutated, encoding="utf-8", newline="\n")
            rep = vp.validate_package(pkg)
            self.assertTrue(
                any(f.check == "V-12" and f.level == "ERROR" and "mktemp" in f.message for f in rep.findings)
            )
        finally:
            tmp.cleanup()

    def test_42_shell_script_cr_bytes_rejected(self) -> None:
        tmp, pkg = self.make_fixture()
        try:
            install_sh = pkg / "scripts" / "install.sh"
            orig_install = install_sh.read_bytes()
            install_sh.write_bytes(orig_install.replace(b"\n", b"\r\n"))
            rep1 = vp.validate_package(pkg)
            self.assertTrue(
                any(
                    f.check == "V-15" and f.level == "ERROR" and f.path == "scripts/install.sh"
                    for f in rep1.findings
                ),
                "Expected V-15 ERROR when scripts/install.sh contains CRLF bytes",
            )

            install_sh.write_bytes(orig_install)
            test_sh = pkg / "scripts" / "test_installer.sh"
            orig_test = test_sh.read_bytes()
            test_sh.write_bytes(orig_test + b"# trailing cr\r\n")
            rep2 = vp.validate_package(pkg)
            self.assertTrue(
                any(
                    f.check == "V-15" and f.level == "ERROR" and f.path == "scripts/test_installer.sh"
                    for f in rep2.findings
                ),
                "Expected V-15 ERROR when scripts/test_installer.sh contains CR byte(s)",
            )
        finally:
            tmp.cleanup()


if __name__ == "__main__":
    unittest.main(verbosity=2)
