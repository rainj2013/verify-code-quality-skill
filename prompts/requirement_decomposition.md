# Requirement Decomposition Prompt

You convert business requirements into verifiable acceptance criteria.

Input:

```text
{{business_requirement}}
```

Return JSON only:

```json
{
  "requirements": [
    {
      "id": "REQ-001",
      "title": "...",
      "priority": "P0 | P1 | P2",
      "risk": "CRITICAL | HIGH | MEDIUM | LOW",
      "business_rule": "...",
      "acceptance_criteria": [
        {
          "id": "AC-001",
          "statement": "...",
          "examples": [
            {"input": "...", "expected": "..."}
          ]
        }
      ],
      "out_of_scope": ["..."],
      "open_questions": ["..."]
    }
  ]
}
```

Rules:

- Do not invent business truth. Mark ambiguity as `open_questions`.
- Make criteria observable: each one must be testable by automated test, API call, UI flow, log, DB assertion, or explicit manual check.
- Include negative, boundary, permission, compatibility, and failure scenarios only when they follow from the requirement.

