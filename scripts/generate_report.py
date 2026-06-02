#!/usr/bin/env python3
"""Generate a Markdown report from requirement verification JSON outputs."""

from __future__ import annotations

import argparse
import json
from pathlib import Path


def load_json(path: str | None) -> dict:
    if not path:
        return {}
    file_path = Path(path)
    if not file_path.exists():
        return {"status": "MISSING", "path": path}
    return json.loads(file_path.read_text(encoding="utf-8"))


def coverage_lines(metrics: dict) -> list[str]:
    if not metrics:
        return ["Metrics: N/A"]
    lines = []
    for name in sorted(metrics):
        item = metrics.get(name, {})
        value = item.get("percent")
        label = name.replace("_", " ").title()
        if value is None:
            lines.append(f"{label}: N/A")
        else:
            lines.append(f"{label}: {value}%")
    return lines


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--requirements")
    parser.add_argument("--matrix")
    parser.add_argument("--build")
    parser.add_argument("--coverage")
    parser.add_argument("--static-analysis")
    parser.add_argument("--output", default="Verification_Report.md")
    args = parser.parse_args()

    requirements = load_json(args.requirements)
    matrix = load_json(args.matrix)
    build = load_json(args.build)
    coverage = load_json(args.coverage)
    static = load_json(args.static_analysis)

    rows = matrix.get("matrix", [])
    summary = matrix.get("summary", {})
    coverage_metrics = coverage.get("metrics", {})

    lines: list[str] = [
        "# Verification Report",
        "",
        "## Requirement Status",
        "",
    ]
    if summary:
        for status in ["PASS", "FAIL", "PARTIAL", "BLOCKED", "UNKNOWN"]:
            lines.append(f"- {status}: {summary.get(status, 0)}")
    else:
        req_count = len(requirements.get("requirements", []))
        lines.append(f"- UNKNOWN: {req_count}")

    lines.extend(["", "## Acceptance Matrix", ""])
    if not rows:
        lines.append("No acceptance matrix was provided.")
    else:
        lines.append("| Requirement | Priority | Risk | Status | Evidence | Gaps |")
        lines.append("|---|---:|---|---|---:|---|")
        for row in rows:
            gaps = "<br>".join(row.get("gaps", [])) or "-"
            lines.append(
                "| {req} {title} | {priority} | {risk} | {status} | {evidence_count} | {gaps} |".format(
                    req=row.get("requirement_id", ""),
                    title=row.get("title", ""),
                    priority=row.get("priority", ""),
                    risk=row.get("risk", ""),
                    status=row.get("status", "UNKNOWN"),
                    evidence_count=len(row.get("evidence", [])),
                    gaps=gaps,
                )
            )

    lines.extend(
        [
            "",
            "## Build",
            "",
            f"Status: {build.get('status', 'UNKNOWN')}",
            f"Language: {build.get('language', 'unknown')}",
            f"Ecosystem: {build.get('ecosystem', 'unknown')}",
            f"Test Framework: {build.get('test_framework', 'unknown')}",
        ]
    )
    if build.get("command"):
        lines.append(f"Command: `{build['command']}`")
    if build.get("log_file"):
        lines.append(f"Log: `{build['log_file']}`")

    lines.extend(
        [
            "",
            "## Static Analysis",
            "",
            f"Status: {static.get('status', 'SKIPPED')}",
            f"Findings: {len(static.get('findings', []))}",
        ]
    )

    lines.extend(
        [
            "",
            "## Coverage",
            "",
            f"Status: {coverage.get('status', 'UNKNOWN')}",
            f"Language: {coverage.get('language', 'unknown')}",
            f"Coverage Kind: {coverage.get('coverage_kind', 'unknown')}",
            *coverage_lines(coverage_metrics),
            "",
            "Coverage is supporting evidence only. It is not proof of business correctness.",
        ]
    )

    lines.extend(["", "## Missing Evidence", ""])
    missing = [row for row in rows if row.get("status") != "PASS"]
    if not missing:
        lines.append("No missing evidence for the current acceptance matrix.")
    else:
        for row in missing:
            lines.append(f"- {row.get('requirement_id')}: {row.get('status')} - {', '.join(row.get('gaps', []))}")

    gate = gate_status(rows, build)
    lines.extend(
        [
            "",
            "## Recommendation",
            "",
            gate,
            "",
        ]
    )

    Path(args.output).write_text("\n".join(lines), encoding="utf-8")
    print(args.output)
    return 0


def gate_status(rows: list[dict], build: dict) -> str:
    if build.get("status") == "FAIL":
        return "FAIL: build or tests failed. Fix execution failures before accepting the change."
    if any(row.get("status") in {"FAIL", "BLOCKED"} for row in rows):
        return "FAIL: at least one requirement failed or is blocked by ambiguity."
    if any(row.get("status") in {"PARTIAL", "UNKNOWN"} for row in rows):
        return "PARTIAL: implementation may be correct, but evidence is incomplete."
    if rows:
        return "PASS: all mapped requirements have passing evidence."
    return "UNKNOWN: no acceptance matrix was available."


if __name__ == "__main__":
    raise SystemExit(main())
