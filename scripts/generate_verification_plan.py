#!/usr/bin/env python3
"""Generate a deterministic verification plan skeleton from requirements JSON."""

from __future__ import annotations

import argparse
import json
from pathlib import Path


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--requirements", required=True)
    parser.add_argument("--output", default="verification-plan.json")
    args = parser.parse_args()

    requirements = json.loads(Path(args.requirements).read_text(encoding="utf-8")).get("requirements", [])
    plan = []
    for req in requirements:
        risk = req.get("risk", "MEDIUM").upper()
        checks = ["unit_or_service_test", "manual_acceptance_check"]
        if risk in {"HIGH", "CRITICAL"}:
            checks.extend(["integration_test", "regression_check", "edge_case_review"])
        for criterion in req.get("acceptance_criteria", []):
            plan.append(
                {
                    "requirement_id": req.get("id"),
                    "criterion_id": criterion.get("id"),
                    "criterion": criterion.get("statement"),
                    "risk": risk,
                    "recommended_checks": checks,
                    "evidence_required": [
                        "test name or manual verification step",
                        "input data",
                        "expected result",
                        "actual result",
                        "logs/screenshots/API response when applicable",
                    ],
                }
            )

    Path(args.output).write_text(json.dumps({"plan": plan}, indent=2), encoding="utf-8")
    print(args.output)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

