#!/usr/bin/env python3
"""Strictly read-only validator for the Global Learning System package.

Exit codes:
  0: No ERROR findings (WARNING/INFO allowed)
  1: One or more ERROR findings
  2: Invalid CLI usage or unreadable root path
"""

from __future__ import annotations

import sys

sys.dont_write_bytecode = True

import argparse
import json
import os
import re
import stat
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Set, Tuple
from urllib.parse import unquote

ALLOWED_PLUGIN_NAMES = ("continuous-learning", "engineering-guardrails")
PROTECTED_PERSONAL_FILES = (
    "learning_index.md",
    "learning_history.md",
    "project_profiles.md",
)
EXPECTED_SKILL_NAMES = (
    "continuous-learning",
    "nlp-span-coreference-qa",
    "windows-python-powershell-env",
    "ml-nlp-eval-integrity",
    "production-audit-and-security-boundaries",
)
AGENTS_MAX_BYTES = 24_000
AGENTS_COMBINED_WARN_BYTES = 12_000
HISTORY_EXPECTED_COLS = 8

BANNED_PATH_OR_PII_PATTERNS: Tuple[Tuple[str, re.Pattern[str]], ...] = (
    ("Windows user profile path", re.compile(r"[A-Za-z]:[/\\]Users[/\\]", re.IGNORECASE)),
    ("macOS user home path", re.compile(r"/Users/[A-Za-z0-9._-]+/")),
    ("Linux user home path", re.compile(r"/home/[A-Za-z0-9._-]+/")),
    ("Local workspace drive path", re.compile(r"E" + r":[/\\]AOU(?:[/\\]|$)", re.IGNORECASE)),
    ("Localhost DB/service port", re.compile(r"\blocalhost:\d{4,5}\b", re.IGNORECASE)),
)

AUTHOR_NAME_RE = re.compile(r"Ahmed\s+Abdelghani", re.IGNORECASE)
SECRET_PATTERNS: Tuple[Tuple[str, re.Pattern[str]], ...] = (
    ("OpenAI-style key", re.compile(r"\bsk-[A-Za-z0-9]{20,}\b")),
    ("GitHub PAT", re.compile(r"\bghp_[A-Za-z0-9]{20,}\b")),
    ("Google API key", re.compile(r"\bAIza[0-9A-Za-z_-]{20,}\b")),
    ("Private key block", re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----")),
)
PROHIBITED_FILENAME_PATTERNS: Tuple[re.Pattern[str], ...] = (
    re.compile(r"\.bak($|\.)", re.IGNORECASE),
    re.compile(r"^\.env($|\.)", re.IGNORECASE),
    re.compile(r"\.(db|sqlite|sqlite3|dump|jsonl)$", re.IGNORECASE),
    re.compile(r"^(oauth_creds|google_accounts)\.json$", re.IGNORECASE),
)

TEXT_EXTENSIONS = {".md", ".json", ".py", ".ps1", ".sh", ".txt", ".yml", ".yaml"}
FENCE_OPEN_RE = re.compile(r"^\s{0,3}(`{3,}|~{3,})")


@dataclass
class Finding:
    level: str  # ERROR, WARNING, INFO
    check: str
    path: str
    message: str


@dataclass
class ValidationReport:
    findings: List[Finding] = field(default_factory=list)

    def add(self, level: str, check: str, path: str, message: str) -> None:
        self.findings.append(Finding(level=level, check=check, path=path, message=message))

    @property
    def error_count(self) -> int:
        return sum(1 for f in self.findings if f.level == "ERROR")

    @property
    def warning_count(self) -> int:
        return sum(1 for f in self.findings if f.level == "WARNING")

    @property
    def info_count(self) -> int:
        return sum(1 for f in self.findings if f.level == "INFO")


def is_reparse_or_symlink(path: Path) -> Tuple[bool, Optional[str]]:
    """Fail-closed check for symlinks, NTFS junctions, and reparse points."""
    try:
        if path.is_symlink() or os.path.islink(str(path)):
            return True, "symbolic link detected"
        st = os.lstat(str(path))
        if os.name == "nt":
            attrs = getattr(st, "st_file_attributes", 0)
            reparse_flag = getattr(stat, "FILE_ATTRIBUTE_REPARSE_POINT", 0x0400)
            if attrs & reparse_flag:
                return True, "Windows reparse point / junction detected"
        return False, None
    except OSError as exc:
        return True, f"failed to inspect path attributes safely: {exc}"


def safe_walk_repo(root: Path, report: ValidationReport) -> List[Path]:
    """Walk repository without following symlinks or reparse points."""
    collected: List[Path] = []
    real_root = os.path.realpath(str(root))

    bad_root, reason = is_reparse_or_symlink(root)
    if bad_root:
        report.add("ERROR", "V-11", ".", f"Repository root rejected: {reason}")
        return collected

    stack: List[Path] = [root]
    while stack:
        current = stack.pop()
        try:
            entries = sorted(current.iterdir(), key=lambda p: p.name)
        except OSError as exc:
            rel = str(current.relative_to(root)) if current != root else "."
            report.add("ERROR", "V-11", rel, f"Unable to list directory: {exc}")
            continue

        for entry in entries:
            rel = entry.relative_to(root).as_posix()
            if entry.name == ".git":
                continue
            bad, reason = is_reparse_or_symlink(entry)
            if bad:
                report.add("ERROR", "V-11", rel, f"Rejected unsafe entry ({reason})")
                continue
            real_entry = os.path.realpath(str(entry))
            if not (real_entry == real_root or real_entry.startswith(real_root + os.sep)):
                report.add("ERROR", "V-11", rel, "Path escapes repository root")
                continue
            if entry.is_dir():
                stack.append(entry)
            elif entry.is_file():
                collected.append(entry)
            else:
                report.add("ERROR", "V-11", rel, "Unsupported filesystem object type")

    return sorted(collected, key=lambda p: p.relative_to(root).as_posix())


def iter_non_fenced_lines(text: str) -> List[Tuple[int, str]]:
    """Yield (1-based line_no, raw_line) outside backtick or tilde fenced blocks."""
    out: List[Tuple[int, str]] = []
    fence_char: Optional[str] = None
    fence_len = 0
    for idx, line in enumerate(text.splitlines(), start=1):
        if fence_char is None:
            m = FENCE_OPEN_RE.match(line)
            if m:
                marker = m.group(1)
                fence_char = marker[0]
                fence_len = len(marker)
                continue
            out.append((idx, line))
        else:
            close_re = re.compile(rf"^\s{{0,3}}{re.escape(fence_char)}{{{fence_len},}}\s*$")
            if close_re.match(line):
                fence_char = None
                fence_len = 0
    return out


def mask_inline_code_and_escapes(line: str) -> str:
    """Mask multi-backtick inline code spans and backslash-escaped chars with spaces."""
    n = len(line)
    chars = list(line)
    i = 0
    while i < n:
        if chars[i] == "\\":
            if i + 1 < n:
                chars[i] = " "
                chars[i + 1] = " "
                i += 2
                continue
            i += 1
            continue
        if chars[i] == "`":
            tick_start = i
            tick_len = 0
            while i < n and chars[i] == "`":
                tick_len += 1
                i += 1
            # Find matching closing backtick run of exact length
            j = i
            matched_end = -1
            while j < n:
                if chars[j] == "`":
                    run_start = j
                    run_len = 0
                    while j < n and chars[j] == "`":
                        run_len += 1
                        j += 1
                    if run_len == tick_len:
                        matched_end = j
                        break
                else:
                    j += 1
            if matched_end != -1:
                for k in range(tick_start, matched_end):
                    chars[k] = " "
                i = matched_end
            continue
        i += 1
    return "".join(chars)


def parse_manifest_paths(manifest_path: Path, report: ValidationReport) -> List[str]:
    """Extract bulleted backtick file paths from MANIFEST.md."""
    paths: List[str] = []
    seen: Set[str] = set()
    try:
        text = manifest_path.read_text(encoding="utf-8")
    except OSError as exc:
        report.add("ERROR", "V-01", "MANIFEST.md", f"Cannot read MANIFEST.md: {exc}")
        return paths

    for _, line in iter_non_fenced_lines(text):
        m = re.match(r"^\s*-\s+`([^`]+)`\s*$", line)
        if m:
            raw_entry = m.group(1).strip()
            if (
                not raw_entry
                or "\\" in raw_entry
                or raw_entry.startswith("/")
                or re.match(r"^[A-Za-z]:", raw_entry)
                or "//" in raw_entry
            ):
                report.add("ERROR", "V-01", "MANIFEST.md", f"Unsafe or non-canonical manifest path: {raw_entry}")
                continue
            parts = raw_entry.split("/")
            if any(seg in ("", ".", "..") for seg in parts):
                report.add("ERROR", "V-01", "MANIFEST.md", f"Unsafe or non-canonical manifest path: {raw_entry}")
                continue
            rel = raw_entry
            if rel in seen:
                report.add("ERROR", "V-01", "MANIFEST.md", f"Duplicate manifest entry: {rel}")
            else:
                seen.add(rel)
                paths.append(rel)
    if not paths:
        report.add("ERROR", "V-01", "MANIFEST.md", "No manifest file entries parsed")
    return paths


def parse_frontmatter(text: str) -> Tuple[Optional[Dict[str, str]], Optional[str]]:
    """Parse minimal YAML frontmatter (name + description) using stdlib only."""
    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        return None, "Missing opening '---' frontmatter delimiter"
    end_idx = None
    for idx in range(1, len(lines)):
        if lines[idx].strip() == "---":
            end_idx = idx
            break
    if end_idx is None:
        return None, "Missing closing '---' frontmatter delimiter"

    fm_lines = lines[1:end_idx]
    data: Dict[str, str] = {}
    i = 0
    while i < len(fm_lines):
        raw = fm_lines[i]
        if not raw.strip() or raw.lstrip().startswith("#"):
            i += 1
            continue
        m = re.match(r"^([A-Za-z0-9_-]+)\s*:\s*(.*)$", raw)
        if not m:
            return None, f"Invalid frontmatter line: {raw}"
        key, val = m.group(1), m.group(2).strip()
        if val in (">-", ">", "|-", "|"):
            block: List[str] = []
            i += 1
            while i < len(fm_lines) and (fm_lines[i].startswith(" ") or fm_lines[i].startswith("\t") or not fm_lines[i].strip()):
                block.append(fm_lines[i].strip())
                i += 1
            data[key] = " ".join(part for part in block if part).strip()
            continue
        if (val.startswith('"') and val.endswith('"')) or (val.startswith("'") and val.endswith("'")):
            val = val[1:-1]
        data[key] = val
        i += 1
    return data, None


def github_slug(heading_text: str, counts: Dict[str, int]) -> str:
    """Compute GitHub-style heading anchor slug with duplicate suffix handling."""
    cleaned = re.sub(r"`([^`]*)`", r"\1", heading_text)
    cleaned = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", cleaned)
    cleaned = cleaned.strip().lower()
    cleaned = re.sub(r"[^\w\s-]", "", cleaned, flags=re.UNICODE)
    cleaned = cleaned.replace(" ", "-")
    idx = counts.get(cleaned, 0)
    counts[cleaned] = idx + 1
    return cleaned if idx == 0 else f"{cleaned}-{idx}"


def extract_heading_anchors(text: str) -> Set[str]:
    anchors: Set[str] = set()
    counts: Dict[str, int] = {}
    for _, line in iter_non_fenced_lines(text):
        m = re.match(r"^#{1,6}\s+(.+?)\s*$", line)
        if m:
            anchors.add(github_slug(m.group(1), counts))
    return anchors


def scan_line_links(
    line: str,
) -> Tuple[List[str], List[str], List[str], List[str]]:
    """Scan a single masked Markdown line for links without breaking on nested parens.

    Returns (inline_dests, ref_keys, malformed_errors, unsupported_warnings).
    """
    inline_dests: List[str] = []
    ref_keys: List[str] = []
    malformed: List[str] = []
    unsupported: List[str] = []

    n = len(line)
    i = 0
    while i < n:
        ch = line[i]
        if ch == "<":
            close_gt = line.find(">", i + 1)
            if close_gt != -1:
                inner = line[i + 1 : close_gt].strip()
                if inner.lower().startswith("file://"):
                    inline_dests.append(inner)
                elif re.match(r"^(?:a|img)\b", inner, re.IGNORECASE) and re.search(r"\b(?:href|src)\s*=", inner, re.IGNORECASE):
                    unsupported.append(f"Unsupported HTML link/image tag: <{inner[:40]}...>")
                elif re.match(r"^[a-zA-Z][a-zA-Z0-9+.-]*://", inner):
                    inline_dests.append(inner)
                i = close_gt + 1
                continue

        is_img = ch == "!" and i + 1 < n and line[i + 1] == "["
        if ch == "[" or is_img:
            label_start = i + (2 if is_img else 1)
            # Parse balanced [...] label
            j = label_start
            depth = 1
            while j < n and depth > 0:
                if line[j] == "[":
                    depth += 1
                elif line[j] == "]":
                    depth -= 1
                j += 1
            if depth != 0:
                i += 1
                continue
            label_text = line[label_start : j - 1]
            # Check what follows ']'
            if j < n and line[j] == "(":
                # Balanced (...) destination parsing
                k = j + 1
                while k < n and line[k] in (" ", "\t"):
                    k += 1
                if k < n and line[k] == "<":
                    end_angle = line.find(">", k + 1)
                    if end_angle == -1:
                        malformed.append("Unclosed '<...>' Markdown link destination")
                        i = k + 1
                        continue
                    dest = line[k + 1 : end_angle].strip()
                    p = end_angle + 1
                    p_depth = 1
                    while p < n and p_depth > 0:
                        if line[p] == "(":
                            p_depth += 1
                        elif line[p] == ")":
                            p_depth -= 1
                        p += 1
                    if p_depth != 0:
                        malformed.append("Malformed/unclosed Markdown inline link")
                        i = j + 1
                        continue
                    inline_dests.append(dest)
                    i = p
                    continue
                else:
                    p = k
                    p_depth = 1
                    in_quote: Optional[str] = None
                    while p < n and p_depth > 0:
                        c = line[p]
                        if in_quote is not None:
                            if c == in_quote:
                                in_quote = None
                        else:
                            if c in ('"', "'") and p > k and line[p - 1] in (" ", "\t"):
                                in_quote = c
                            elif c == "(":
                                p_depth += 1
                            elif c == ")":
                                p_depth -= 1
                        p += 1
                    if p_depth != 0:
                        malformed.append("Malformed/unclosed Markdown inline link")
                        i = j + 1
                        continue
                    raw_dest = line[k : p - 1].strip()
                    inline_dests.append(raw_dest)
                    i = p
                    continue
            elif j < n and line[j] == "[":
                # Reference-style [label][id] or [label][]
                end_ref = line.find("]", j + 1)
                if end_ref == -1:
                    malformed.append("Unclosed reference-style Markdown link")
                    i = j + 1
                    continue
                ref_id = line[j + 1 : end_ref].strip() or label_text.strip()
                ref_keys.append(ref_id.lower())
                i = end_ref + 1
                continue
            else:
                # Could be shortcut reference [id]; recorded only if defined in ref_defs
                ref_keys.append(f"__SHORTCUT__:{label_text.strip().lower()}")
                i = j
                continue
        i += 1
    return inline_dests, ref_keys, malformed, unsupported


def split_unescaped_pipes(line: str) -> Tuple[List[str], bool]:
    """Split a Markdown table row on unescaped '|'; detect unescaped '|' inside code spans."""
    cells: List[str] = []
    buf: List[str] = []
    in_code = False
    code_has_unescaped_pipe = False
    i = 0
    while i < len(line):
        ch = line[i]
        if ch == "\\" and i + 1 < len(line) and line[i + 1] == "|":
            buf.append("|")
            i += 2
            continue
        if ch == "`":
            in_code = not in_code
            buf.append(ch)
            i += 1
            continue
        if ch == "|":
            if in_code:
                code_has_unescaped_pipe = True
            cells.append("".join(buf).strip())
            buf = []
            i += 1
            continue
        buf.append(ch)
        i += 1
    cells.append("".join(buf).strip())
    if cells and cells[0] == "":
        cells = cells[1:]
    if cells and cells[-1] == "":
        cells = cells[:-1]
    return cells, code_has_unescaped_pipe


def parse_markdown_tables(text: str) -> List[Tuple[int, List[List[str]], bool]]:
    """Return list of (start_line, rows, had_code_pipe) for Markdown tables."""
    tables: List[Tuple[int, List[List[str]], bool]] = []
    non_fenced = iter_non_fenced_lines(text)
    idx = 0
    while idx < len(non_fenced):
        line_no, line = non_fenced[idx]
        if line.lstrip().startswith("|"):
            rows: List[List[str]] = []
            had_code_pipe = False
            while idx < len(non_fenced) and non_fenced[idx][1].lstrip().startswith("|"):
                cells, code_pipe = split_unescaped_pipes(non_fenced[idx][1])
                if code_pipe:
                    had_code_pipe = True
                rows.append(cells)
                idx += 1
            tables.append((line_no, rows, had_code_pipe))
            continue
        idx += 1
    return tables


def validate_markdown_links(
    root: Path, md_files: Sequence[Path], report: ValidationReport
) -> None:
    anchor_cache: Dict[Path, Set[str]] = {}
    real_root = os.path.realpath(str(root))

    def get_anchors(target: Path) -> Set[str]:
        if target not in anchor_cache:
            try:
                anchor_cache[target] = extract_heading_anchors(target.read_text(encoding="utf-8"))
            except OSError:
                anchor_cache[target] = set()
        return anchor_cache[target]

    ref_def_re = re.compile(r"^\s{0,3}\[([^\]]+)\]\s*:\s*(.+?)\s*$")

    for md_path in md_files:
        rel = md_path.relative_to(root).as_posix()
        try:
            content = md_path.read_text(encoding="utf-8")
        except OSError as exc:
            report.add("ERROR", "V-06", rel, f"Cannot read Markdown file: {exc}")
            continue

        non_fenced = iter_non_fenced_lines(content)
        ref_defs: Dict[str, Tuple[int, str]] = {}
        masked_lines: List[Tuple[int, str]] = []
        for line_no, raw_line in non_fenced:
            mline = mask_inline_code_and_escapes(raw_line)
            rm = ref_def_re.match(mline)
            if rm:
                ref_defs[rm.group(1).strip().lower()] = (line_no, rm.group(2).strip())
            else:
                masked_lines.append((line_no, mline))

        def check_dest(line_no: int, raw_dest: str) -> None:
            dest = raw_dest.strip()
            if dest.startswith("<") and dest.endswith(">"):
                dest = dest[1:-1].strip()
            else:
                title_m = re.match(r'^(.+?)\s+(?:"[^"]*"|\'[^\']*\')\s*$', dest)
                if title_m:
                    dest = title_m.group(1).strip()

            if not dest:
                report.add("ERROR", "V-06", f"{rel}:{line_no}", "Empty Markdown link destination")
                return

            lower = dest.lower()
            if lower.startswith("file://"):
                report.add("ERROR", "V-06", f"{rel}:{line_no}", f"Disallowed file:// link: {dest}")
                return
            if lower.startswith(("http://", "https://", "mailto:")):
                return
            if re.match(r"^[a-zA-Z][a-zA-Z0-9+.-]*:", dest):
                report.add("WARNING", "V-06", f"{rel}:{line_no}", f"Unsupported link URI scheme: {dest}")
                return

            path_part, _, anchor_part = dest.partition("#")
            decoded_path = unquote(path_part)
            if not decoded_path:
                target_file = md_path
            else:
                target_file = md_path.parent / decoded_path
                real_target = os.path.realpath(str(target_file))
                if not (real_target == real_root or real_target.startswith(real_root + os.sep)):
                    report.add("ERROR", "V-06", f"{rel}:{line_no}", f"Link escapes repository root: {dest}")
                    return
                bad_link, reason = is_reparse_or_symlink(target_file)
                if target_file.exists() and bad_link:
                    report.add("ERROR", "V-06", f"{rel}:{line_no}", f"Link points to symlink/reparse target ({reason}): {dest}")
                    return
                if not target_file.exists():
                    report.add("ERROR", "V-06", f"{rel}:{line_no}", f"Missing link target: {dest}")
                    return
                target_file = Path(real_target)

            if anchor_part:
                if target_file.is_file() and target_file.suffix.lower() == ".md":
                    anchors = get_anchors(target_file)
                    if anchor_part.lower() not in anchors:
                        report.add(
                            "ERROR",
                            "V-06",
                            f"{rel}:{line_no}",
                            f"Missing heading anchor '#{anchor_part}' in {target_file.relative_to(real_root).as_posix()}",
                        )

        # Validate all defined reference targets as well
        for _, (def_line, def_dest) in ref_defs.items():
            check_dest(def_line, def_dest)

        for line_no, mline in masked_lines:
            inline_dests, ref_keys, malformed, unsupported = scan_line_links(mline)
            for dest in inline_dests:
                check_dest(line_no, dest)
            for rk in ref_keys:
                if rk.startswith("__SHORTCUT__:"):
                    sk = rk.split(":", 1)[1]
                    if sk in ref_defs:
                        check_dest(line_no, ref_defs[sk][1])
                else:
                    if rk not in ref_defs:
                        report.add("ERROR", "V-06", f"{rel}:{line_no}", f"Unresolved reference-style link [{rk}]")
                    else:
                        check_dest(line_no, ref_defs[rk][1])
            for err_msg in malformed:
                report.add("ERROR", "V-06", f"{rel}:{line_no}", err_msg)
            for warn_msg in unsupported:
                report.add("WARNING", "V-06", f"{rel}:{line_no}", warn_msg)


def validate_package(root: Path) -> ValidationReport:
    report = ValidationReport()
    files = safe_walk_repo(root, report)
    file_rels = {f.relative_to(root).as_posix(): f for f in files}

    # V-01 & V-02: Manifest completeness & unexpected files
    manifest_path = root / "MANIFEST.md"
    if not manifest_path.is_file():
        report.add("ERROR", "V-01", "MANIFEST.md", "Missing required MANIFEST.md")
        manifest_rels: List[str] = []
    else:
        manifest_rels = parse_manifest_paths(manifest_path, report)
        for mrel in manifest_rels:
            if mrel not in file_rels:
                report.add("ERROR", "V-01", mrel, "Required manifest file is missing")
            elif file_rels[mrel].stat().st_size == 0:
                report.add("ERROR", "V-01", mrel, "Required manifest file is empty (0 bytes)")

    manifest_set = set(manifest_rels)
    for rel in sorted(file_rels):
        name = Path(rel).name
        if any(p.search(name) for p in PROHIBITED_FILENAME_PATTERNS):
            report.add("ERROR", "V-10", rel, "Prohibited backup, env, database, or credential file present")
        elif manifest_set and rel not in manifest_set:
            report.add("WARNING", "V-02", rel, "File is not listed in MANIFEST.md")

    # V-03: Plugin manifests
    plugins_dir = root / "plugins"
    found_plugins: List[str] = []
    if plugins_dir.is_dir():
        for pdir in sorted(plugins_dir.iterdir(), key=lambda p: p.name):
            if pdir.is_dir():
                found_plugins.append(pdir.name)
                pjson = pdir / "plugin.json"
                rel_pjson = pjson.relative_to(root).as_posix()
                if not pjson.is_file():
                    report.add("ERROR", "V-03", rel_pjson, "Missing plugin.json")
                    continue
                try:
                    parsed = json.loads(pjson.read_text(encoding="utf-8"))
                except (OSError, json.JSONDecodeError) as exc:
                    report.add("ERROR", "V-03", rel_pjson, f"Invalid JSON in plugin.json: {exc}")
                    continue
                if not isinstance(parsed, dict) or not isinstance(parsed.get("name"), str):
                    report.add("ERROR", "V-03", rel_pjson, "plugin.json must be a JSON object with string 'name'")
                elif parsed["name"] != pdir.name or not re.match(r"^[a-z0-9][a-z0-9-]*$", parsed["name"]):
                    report.add("ERROR", "V-03", rel_pjson, f"plugin.json name '{parsed['name']}' does not match dir '{pdir.name}'")
    if sorted(found_plugins) != sorted(ALLOWED_PLUGIN_NAMES):
        report.add("ERROR", "V-03", "plugins/", f"Expected plugins {list(ALLOWED_PLUGIN_NAMES)}, found {found_plugins}")

    # V-04: Exactly 5 SKILL.md files + frontmatter
    skill_files = [p for rel, p in file_rels.items() if Path(rel).name == "SKILL.md"]
    if len(skill_files) != 5:
        report.add("ERROR", "V-04", ".", f"Expected exactly 5 SKILL.md files, found {len(skill_files)}")
    found_skill_names: Set[str] = set()
    for sf in skill_files:
        rel = sf.relative_to(root).as_posix()
        fm, err = parse_frontmatter(sf.read_text(encoding="utf-8"))
        if err or fm is None:
            report.add("ERROR", "V-04", rel, f"Invalid frontmatter: {err}")
            continue
        sname = fm.get("name", "")
        sdesc = fm.get("description", "")
        if not sname or not re.match(r"^[a-z0-9][a-z0-9-]*$", sname) or sname != sf.parent.name:
            report.add("ERROR", "V-04", rel, f"Frontmatter name '{sname}' invalid or != folder '{sf.parent.name}'")
        if not sdesc:
            report.add("ERROR", "V-04", rel, "Frontmatter description is missing or empty")
        found_skill_names.add(sname)
    if len(skill_files) == 5 and found_skill_names != set(EXPECTED_SKILL_NAMES):
        report.add("ERROR", "V-04", ".", f"Skill set mismatch: found {sorted(found_skill_names)}")

    # V-05: AGENTS.md byte limits
    combined_plugin_agents = 0
    for rel, path in file_rels.items():
        if Path(rel).name == "AGENTS.md":
            size = path.stat().st_size
            if size >= AGENTS_MAX_BYTES:
                report.add("ERROR", "V-05", rel, f"AGENTS.md exceeds {AGENTS_MAX_BYTES} bytes ({size} B)")
            if rel.startswith("plugins/"):
                combined_plugin_agents += size
    if combined_plugin_agents > AGENTS_COMBINED_WARN_BYTES:
        report.add("WARNING", "V-05", "plugins/", f"Combined plugin AGENTS.md size {combined_plugin_agents} B > {AGENTS_COMBINED_WARN_BYTES} B")

    # V-06: Relative Markdown links & anchors
    md_files = [p for rel, p in file_rels.items() if p.suffix.lower() == ".md"]
    validate_markdown_links(root, md_files, report)

    # V-07: learning_index.md consistency
    idx_rel = "plugins/continuous-learning/skills/continuous-learning/references/learning_index.md"
    if idx_rel in file_rels:
        idx_text = file_rels[idx_rel].read_text(encoding="utf-8")
        if "<GEMINI_CONFIG>" not in idx_text:
            report.add("ERROR", "V-07", idx_rel, "Missing canonical <GEMINI_CONFIG> path contract")
        tables = parse_markdown_tables(idx_text)
        if len(tables) < 2:
            report.add("ERROR", "V-07", idx_rel, f"Expected >=2 tables in learning_index.md, found {len(tables)}")
        else:
            t1_start, t1_rows, t1_cp = tables[0]
            t2_start, t2_rows, t2_cp = tables[1]
            if t1_cp or t2_cp:
                report.add("ERROR", "V-07", idx_rel, "Unescaped pipe inside code span in learning_index.md table")
            for r in t1_rows:
                if len(r) != 3:
                    report.add("ERROR", "V-07", idx_rel, f"Table 1 (line {t1_start}) row has {len(r)} columns, expected 3")
            for r in t2_rows:
                if len(r) != 5:
                    report.add("ERROR", "V-07", idx_rel, f"Table 2 (line {t2_start}) row has {len(r)} columns, expected 5")

            registered_ids = {r[0].strip() for r in t2_rows[2:] if r}
            for r in t1_rows[2:]:
                m_id = re.search(r"`((?:L|REF)-\d+)`", r[1])
                if not m_id:
                    report.add("ERROR", "V-07", idx_rel, f"Quick-lookup row missing L-*/REF-* ID: {r[1]}")
                elif m_id.group(1) not in registered_ids:
                    report.add("ERROR", "V-07", idx_rel, f"Quick-lookup ID {m_id.group(1)} missing from Active Customizations table")
                m_sk = re.search(r"\(`([^`]+)`\)", r[1])
                if m_sk:
                    target_ref = m_sk.group(1)
                    if target_ref.startswith("./"):
                        ref_path = file_rels[idx_rel].parent / target_ref[2:]
                        if not ref_path.is_file():
                            report.add("ERROR", "V-07", idx_rel, f"Referenced file missing: {target_ref}")
                    elif target_ref not in found_skill_names:
                        report.add("ERROR", "V-07", idx_rel, f"Referenced skill '{target_ref}' not found in packaged skills")

    # V-08: 8-column learning_history consistency
    hist_paths = [
        "plugins/continuous-learning/skills/continuous-learning/references/learning_history.md",
        "templates/learning_history.template.md",
        "examples/learning_history.example.md",
    ]
    for hrel in hist_paths:
        if hrel not in file_rels:
            continue
        htext = file_rels[hrel].read_text(encoding="utf-8")
        htables = parse_markdown_tables(htext)
        if not htables:
            report.add("ERROR", "V-08", hrel, "Missing 8-column Markdown table")
            continue
        for tstart, hrows, hcp in htables:
            if hcp:
                report.add("ERROR", "V-08", hrel, f"Unescaped '|' inside code span in table starting at line {tstart}")
            for r in hrows:
                if len(r) != HISTORY_EXPECTED_COLS:
                    report.add("ERROR", "V-08", hrel, f"History table row has {len(r)} columns, expected {HISTORY_EXPECTED_COLS}")
        if hrel.endswith("learning_history.md") and "[SYNTHETIC EXAMPLE]" not in htext:
            report.add("ERROR", "V-08", hrel, "Packaged learning_history.md must clearly mark [SYNTHETIC EXAMPLE]")

    # V-09 & V-10: Privacy, personal path, and secret scan
    for rel, path in file_rels.items():
        if path.suffix.lower() not in TEXT_EXTENSIONS:
            continue
        try:
            txt = path.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError) as exc:
            report.add("ERROR", "V-09", rel, f"Cannot decode UTF-8 text file: {exc}")
            continue
        for label, pat in BANNED_PATH_OR_PII_PATTERNS:
            if pat.search(txt):
                report.add("ERROR", "V-09", rel, f"Disallowed personal/private pattern detected ({label})")
        if AUTHOR_NAME_RE.search(txt) and rel != "LICENSE":
            report.add("ERROR", "V-09", rel, "Author full name found outside LICENSE")
        for label, pat in SECRET_PATTERNS:
            if pat.search(txt):
                report.add("ERROR", "V-10", rel, f"Potential secret pattern detected ({label})")

    # V-12: Installer static safety checks (complements—never replaces—runtime adversarial suites)
    def _strip_installer_comments(rel_path: str, text: str) -> str:
        """Strip block, full-line, and trailing comments outside quotes and Bash ${...} expansions."""
        cleaned = text
        if rel_path.endswith(".ps1"):
            cleaned = re.sub(r"<#.*?#>", " ", cleaned, flags=re.DOTALL)

        out_lines: List[str] = []
        is_sh = rel_path.endswith(".sh")
        for line in cleaned.splitlines():
            in_single = False
            in_double = False
            brace_depth = 0
            escape = False
            cut = len(line)
            i = 0
            n = len(line)
            while i < n:
                ch = line[i]
                if escape:
                    escape = False
                    i += 1
                    continue
                if ch == "\\" and not in_single and (is_sh or in_double):
                    escape = True
                    i += 1
                    continue
                if ch == "'" and not in_double:
                    if not is_sh and in_single and i + 1 < n and line[i + 1] == "'":
                        i += 2
                        continue
                    in_single = not in_single
                    i += 1
                    continue
                if ch == "`" and not is_sh and in_double:
                    i += 2
                    continue
                if ch == '"' and not in_single:
                    in_double = not in_double
                    i += 1
                    continue
                if is_sh and not in_single:
                    if ch == "$" and i + 1 < n and line[i + 1] == "{":
                        brace_depth += 1
                        i += 2
                        continue
                    if brace_depth > 0:
                        if ch == "{":
                            brace_depth += 1
                        elif ch == "}":
                            brace_depth -= 1
                        i += 1
                        continue
                if not in_single and not in_double and brace_depth == 0 and ch == "#":
                    if i == 0 or line[i - 1].isspace():
                        cut = i
                        break
                i += 1
            stripped = line[:cut]
            if stripped.strip():
                out_lines.append(stripped)
        return "\n".join(out_lines)

    for irel, req_tokens, structural_patterns in (
        (
            "scripts/install.ps1",
            (
                "$Mode",
                "$DryRun",
                "$TargetDir",
                "$Yes",
                ".bak.",
                "Assert-NoReparseChain",
                "finally",
                "CreatedFiles",
                "BackupPairs",
                "Get-FileHash",
                "MANIFEST.md",
            ),
            (
                (r"(?m)^\s*function\s+Assert-NoReparseChain\b", "Assert-NoReparseChain function definition"),
                (r"(?m)^\s*function\s+Invoke-SafeStagingCleanup\b", "Invoke-SafeStagingCleanup function definition"),
                (r"(?m)^\s*function\s+Add-TrackedCreatedFile\b", "Add-TrackedCreatedFile function definition"),
                (r"(?m)^\s*(?:\}\s*)?finally\s*\{", "finally recovery block"),
                (r"(?m)^\s*\$script:CreatedFiles\s*=", "CreatedFiles transaction initialization"),
                (r"(?m)^\s*\$script:BackupPairs\s*=", "BackupPairs transaction initialization"),
                (r"(?m)\bAssert-NoReparseChain\s+-FullPath\b", "Assert-NoReparseChain enforcement call"),
                (r"(?m)\bInvoke-SafeStagingCleanup\s+-StagingPath\b", "Invoke-SafeStagingCleanup call"),
            ),
        ),
        (
            "scripts/install.sh",
            (
                "--mode",
                "--dry-run",
                "--target-dir",
                "--yes",
                ".bak.",
                "assert_no_symlink_chain",
                "trap",
                "CREATED_FILES",
                "BACKUP_DESTS",
                "sha256_file",
                "mktemp",
                "MANIFEST.md",
                "DONE",
            ),
            (
                (r"(?m)^\s*assert_no_symlink_chain\s*\(\)", "assert_no_symlink_chain function definition"),
                (r"(?m)^\s*cleanup_staging_backup\s*\(\)", "cleanup_staging_backup function definition"),
                (r"(?m)^\s*add_created_file\s*\(\)", "add_created_file function definition"),
                (r"(?m)^\s*sha256_file\s*\(\)", "sha256_file function definition"),
                (r"(?m)^\s*trap\s+on_exit\s+EXIT\b", "EXIT recovery trap"),
                (r"(?m)^\s*CREATED_FILES\+=", "CREATED_FILES transaction update"),
                (r"(?m)^\s*BACKUP_DESTS\+=", "BACKUP_DESTS transaction update"),
                (r"(?m)\bassert_no_symlink_chain\s+\"", "assert_no_symlink_chain enforcement call"),
                (r"(?m)\bcleanup_staging_backup\s+\"", "cleanup_staging_backup call"),
                (r'(?m)\bmktemp\s+"', "exclusive mktemp staging call"),
            ),
        ),
    ):
        if irel not in file_rels:
            continue
        itxt = file_rels[irel].read_text(encoding="utf-8")
        icode = _strip_installer_comments(irel, itxt)
        for req in PROTECTED_PERSONAL_FILES:
            if req not in icode:
                report.add("ERROR", "V-12", irel, f"Installer missing protected personal file guard: {req}")
        for req in req_tokens:
            if req not in icode:
                report.add("ERROR", "V-12", irel, f"Installer missing required contract element: {req}")
        for pat, desc in structural_patterns:
            if not re.search(pat, icode):
                report.add("ERROR", "V-12", irel, f"Installer missing required structural construct: {desc}")
        if re.search(
            r"(?:Remove-Item|ri|del)\b[^\r\n]*-Recurse|rm\s+(?:-[a-zA-Z]*r[a-zA-Z]*|--recursive)",
            icode,
            re.IGNORECASE,
        ):
            report.add("ERROR", "V-12", irel, "Dangerous recursive delete pattern detected in installer")
        if irel == "scripts/install.sh" and re.search(r"\bmkdir\s+-[a-zA-Z]*p\b", icode):
            report.add("ERROR", "V-12", irel, "Unsafe 'mkdir -p' bypasses component-by-component symlink inspection")
        if irel == "scripts/install.ps1" and re.search(r"\b(?:Invoke-Expression|iex)\b", icode, re.IGNORECASE):
            report.add("ERROR", "V-12", irel, "Unsafe dynamic code evaluation detected in PowerShell installer")

    # V-15: Reject CR (0x0D) bytes in any *.sh file in the repository working tree
    for rel, path in sorted(file_rels.items()):
        if path.suffix.lower() != ".sh":
            continue
        try:
            raw_bytes = path.read_bytes()
        except OSError as exc:
            report.add("ERROR", "V-15", rel, f"Cannot read shell script bytes: {exc}")
            continue
        if b"\r" in raw_bytes:
            report.add(
                "ERROR",
                "V-15",
                rel,
                "POSIX shell script contains CR (0x0D) byte(s); LF-only line endings are required",
            )

    # V-14: Enforce parity between README.md and docs/VALIDATION_SUMMARY.md test/manifest counts
    val_summary_rel = "docs/VALIDATION_SUMMARY.md"
    readme_rel = "README.md"
    if val_summary_rel in file_rels and readme_rel in file_rels:
        vs_txt = file_rels[val_summary_rel].read_text(encoding="utf-8")
        rm_txt = file_rels[readme_rel].read_text(encoding="utf-8")
        drift_specs = (
            (
                "Manifest file count",
                r"\|\s*\*\*Manifest Tracked Files\*\*[^|]*\|\s*\*\*`(\d+)`\*\*",
                r"`(\d+)` tracked files in \[MANIFEST\.md\]",
            ),
            (
                "Validator unit test count",
                r"\|\s*\*\*Validator Unit Suite\*\*[^|]*\|\s*\*\*`(\d+)`\*\*",
                r"`(\d+)` unit tests in \[test_validate_package\.py\]",
            ),
            (
                "Windows installer test count",
                r"\|\s*\*\*Windows Installer Suite\*\*[^|]*\|\s*\*\*`(\d+)`\*\*",
                r"`(\d+)` isolated tests in \[test_installer\.ps1\]",
            ),
            (
                "POSIX installer test count",
                r"\|\s*\*\*POSIX Installer Suite[^|]*\|\s*\*\*`(\d+)`\*\*",
                r"`(\d+)` isolated POSIX tests in \[test_installer\.sh\]",
            ),
        )
        for label, vs_pat, rm_pat in drift_specs:
            m_vs = re.search(vs_pat, vs_txt)
            m_rm = re.search(rm_pat, rm_txt)
            if not m_vs:
                report.add("ERROR", "V-14", val_summary_rel, f"Missing canonical '{label}' count in {val_summary_rel}")
            elif not m_rm:
                report.add("ERROR", "V-14", readme_rel, f"Missing '{label}' count reference in {readme_rel}")
            elif m_vs.group(1) != m_rm.group(1):
                report.add(
                    "ERROR",
                    "V-14",
                    readme_rel,
                    f"{label} drift: README.md states {m_rm.group(1)}, {val_summary_rel} states {m_vs.group(1)}",
                )

    report.add(
        "INFO",
        "V-13",
        ".",
        f"Scanned {len(files)} files ({len(found_plugins)} plugins, {len(skill_files)} skills); errors={report.error_count}, warnings={report.warning_count}",
    )
    return report


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(description="Read-only validator for Global Learning System package.")
    parser.add_argument("--root", default=str(Path(__file__).resolve().parent.parent), help="Repository root to validate.")
    parser.add_argument("--json", action="store_true", help="Emit JSON output.")
    args = parser.parse_args(argv)

    root = Path(args.root)
    if not root.exists() or not root.is_dir():
        print(f"[ERROR] Unreadable repository root: {root}", file=sys.stderr)
        return 2

    report = validate_package(root)
    if args.json:
        payload = {
            "root": str(root),
            "errors": report.error_count,
            "warnings": report.warning_count,
            "info": report.info_count,
            "findings": [f.__dict__ for f in report.findings],
        }
        print(json.dumps(payload, indent=2))
    else:
        for f in report.findings:
            print(f"[{f.level}] ({f.check}) {f.path}: {f.message}")
        print(f"SUMMARY: errors={report.error_count}, warnings={report.warning_count}, info={report.info_count}")

    return 1 if report.error_count > 0 else 0


if __name__ == "__main__":
    raise SystemExit(main())
