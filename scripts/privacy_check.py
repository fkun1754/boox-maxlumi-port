#!/usr/bin/env python3
"""
Automated privacy hygiene check before committing or pushing to a public GitHub repo.
Fails with non-zero exit code if local paths, hostnames, usernames, ADB serials,
or forbidden binary artifacts are detected.
"""
import os
import re
import sys

FORBIDDEN_EXTS = {
    ".img", ".simg", ".upx", ".zip", ".7z", ".apk", ".jar", ".dex", ".so", ".idsig"
}

PATTERNS = [
    ("Windows local path", re.compile(r"(?i)[A-Z]:\\(?:Users|Program|OneDrive)\\")),
    ("WSL mount path", re.compile(r"/mnt/[a-z]/")),
    ("Linux home path", re.compile(r"/home/[a-zA-Z0-9._-]+/")),
    ("Private IP", re.compile(r"\b(?:192\.168\.\d{1,3}\.\d{1,3}|10\.\d{1,3}\.\d{1,3}\.\d{1,3})\b")),
    ("Hardcoded adb -s serial", re.compile(r"adb\s+-s\s+(?!<DEVICE_SERIAL>)[A-Za-z0-9]{6,}")),
    ("Hardcoded fastboot -s serial", re.compile(r"fastboot\s+-s\s+(?!<DEVICE_SERIAL>)[A-Za-z0-9]{6,}")),
    ("Local env/host trace", re.compile(r"(?i)(?:fkun1(?!754)|FKunStar|OneDrive[\\/]ownfiles|ownfiles|gemini-pc-agent)")),
]


def main() -> int:
    root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    issues = []

    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in {".git", "__pycache__"}]
        for fname in filenames:
            fpath = os.path.join(dirpath, fname)
            rel = os.path.relpath(fpath, root)
            if rel.replace("\\", "/") == "scripts/privacy_check.py":
                continue

            ext = os.path.splitext(fname)[1].lower()
            if ext in FORBIDDEN_EXTS:
                issues.append(f"[BINARY] Forbidden file type in repo: {rel}")
                continue

            try:
                with open(fpath, "r", encoding="utf-8") as f:
                    for lineno, line in enumerate(f, 1):
                        for label, pat in PATTERNS:
                            if pat.search(line):
                                issues.append(f"[{label}] {rel}:{lineno}: {line.strip()[:120]}")
            except UnicodeDecodeError:
                issues.append(f"[NON-UTF8] Unexpected binary/non-UTF8 file: {rel}")

    if issues:
        print("PRIVACY CHECK FAILED:")
        for item in issues:
            print("  -", item)
        return 1

    print("PRIVACY CHECK PASSED: 0 leaks, 0 forbidden binaries.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
