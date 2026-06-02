# Evidence Review Prompt

You evaluate whether evidence proves the business requirement.

Inputs:

Requirement and acceptance criteria:

```json
{{requirement_json}}
```

Evidence:

```json
{{evidence_json}}
```

Return JSON only:

```json
{
  "requirement_id": "...",
  "status": "PASS | FAIL | PARTIAL | UNKNOWN | BLOCKED",
  "reason": "...",
  "missing_evidence": ["..."],
  "recommended_next_checks": ["..."]
}
```

Rules:

- Passing tests are not enough unless they directly map to acceptance criteria.
- If the expected business behavior is ambiguous, return `BLOCKED`.
- If evidence proves implementation details but not user-visible behavior, return `PARTIAL`.

