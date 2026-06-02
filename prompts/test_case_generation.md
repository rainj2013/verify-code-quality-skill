# Test Case Generation Prompt

Generate verification cases from accepted business criteria.

Inputs:

```json
{{acceptance_criteria_json}}
```

Relevant existing tests and code:

```text
{{relevant_code}}
```

Return JSON only:

```json
{
  "test_cases": [
    {
      "requirement_id": "...",
      "criterion_id": "...",
      "type": "unit | integration | api | ui | manual",
      "name": "...",
      "given": "...",
      "when": "...",
      "then": "...",
      "test_code": "...",
      "evidence_expected": "..."
    }
  ]
}
```

Rules:

- Generate the smallest useful set of cases that proves the business behavior.
- Reuse existing fixtures and style.
- Include manual checks only when automation cannot observe the behavior reliably.
- Do not generate tests for requirements marked as ambiguous.

