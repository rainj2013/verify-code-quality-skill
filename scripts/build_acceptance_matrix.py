#!/usr/bin/env python3
"""Build a requirement acceptance matrix from structured requirements and evidence."""

from __future__ import annotations

import argparse
import json
from pathlib import Path


def load_json(path: str) -> dict:
    return json.loads(Path(path).read_text(encoding="utf-8"))


def normalize_status(value: str | None) -> str:
    status = (value or "").upper()
    if status in {"PASS", "FAIL", "PARTIAL", "UNKNOWN", "BLOCKED"}:
        return status
    return "UNKNOWN"


def missing_criteria(req: dict, evidence: list[dict]) -> list[str]:
    missing = []
    for criterion in req.get("acceptance_criteria", []):
        criterion_id = criterion.get("id")
        if criterion_id and not any(criterion_id in item.get("covers", []) for item in evidence):
            missing.append(criterion_id)
    return missing


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--requirements", required=True, help="requirements JSON file")
    parser.add_argument("--evidence", required=True, help="verification evidence JSON file")
    parser.add_argument("--output", default="acceptance-matrix.json")
    args = parser.parse_args()

    requirements = load_json(args.requirements).get("requirements", [])
    evidence = load_json(args.evidence).get("evidence", [])
    evidence_by_req: dict[str, list[dict]] = {}
    for item in evidence:
        evidence_by_req.setdefault(item.get("requirement_id"), []).append(item)

    rows = []
    summary = {"PASS": 0, "FAIL": 0, "PARTIAL": 0, "UNKNOWN": 0, "BLOCKED": 0}
    for req in requirements:
        req_id = req.get("id")
        related = evidence_by_req.get(req_id, [])
        statuses = [normalize_status(item.get("status")) for item in related]
        missing = missing_criteria(req, related)
        if not related:
            status = "UNKNOWN"
        elif any(item == "FAIL" for item in statuses):
            status = "FAIL"
        elif any(item == "BLOCKED" for item in statuses):
            status = "BLOCKED"
        elif missing:
            status = "PARTIAL"
        elif all(item == "PASS" for item in statuses):
            status = "PASS"
        elif any(item == "PASS" for item in statuses):
            status = "PARTIAL"
        else:
            status = "UNKNOWN"

        summary[status] += 1
        rows.append(
            {
                "requirement_id": req_id,
                "title": req.get("title"),
                "priority": req.get("priority", "P2"),
                "risk": req.get("risk", "MEDIUM"),
                "acceptance_criteria": req.get("acceptance_criteria", []),
                "status": status,
                "evidence": related,
                "gaps": gap_reasons(req, related, status),
            }
        )

    payload = {"summary": summary, "matrix": rows}
    Path(args.output).write_text(json.dumps(payload, indent=2), encoding="utf-8")
    print(args.output)
    return 0


def gap_reasons(req: dict, evidence: list[dict], status: str) -> list[str]:
    if status == "PASS":
        return []
    if not evidence:
        return ["No evidence mapped to this requirement."]
    gaps = [f"No evidence covers acceptance criterion {criterion_id}." for criterion_id in missing_criteria(req, evidence)]
    if not gaps and status != "PASS":
        gaps.append("Evidence exists but does not fully prove the requirement.")
    return gaps


if __name__ == "__main__":
    raise SystemExit(main())
