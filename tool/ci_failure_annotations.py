#!/usr/bin/env python3
"""Emit complete GitHub Actions error annotations for Flutter test output.

GitHub truncates each ``::error::`` message near 4 KB and renders roughly ten
annotations per step. ``flutter test --reporter failures-only`` prints verbose
stack frames that previously pushed real assertion diffs past both limits.
This helper drops pure stack-trace noise and splits the remaining report into
<=2700-character chunks (at most nine annotations).
"""

from __future__ import annotations

import sys
from pathlib import Path

_NOISE_PREFIXES = (
    "package:",
    "<asynchronous",
    "(elided",
    "When the exception",
    "This was caught",
    "The test description was:",
    "\u2550\u2550",
)


def compact_lines(raw: str) -> list[str]:
    kept: list[str] = []
    frames_left = 0
    for line in raw.splitlines():
        stripped = line.strip()
        if not stripped:
            continue
        if "[E]" in line or "EXCEPTION CAUGHT" in line or "thrown running" in line:
            frames_left = 5
        if stripped.startswith("#"):
            if frames_left <= 0:
                continue
            frames_left -= 1
        elif stripped.startswith(_NOISE_PREFIXES):
            continue
        kept.append(line)
    return kept


def escape_workflow_command(value: str) -> str:
    return (
        value.replace("%", "%25")
        .replace("\r", "%0D")
        .replace("\n", "%0A")
    )


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: ci_failure_annotations.py <report-file>", file=sys.stderr)
        return 2
    raw = Path(sys.argv[1]).read_text(encoding="utf-8", errors="replace")
    text = "\n".join(compact_lines(raw))[-24000:]
    for index in range(0, min(len(text), 9 * 2700), 2700):
        chunk = text[index : index + 2700]
        line_no = index // 2700 + 1
        print(
            f"::error file={sys.argv[1]},line={line_no}::"
            f"{escape_workflow_command(chunk)}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
