# Impact Analysis Prompt

You identify what must be verified for a code change.

Inputs:

Requirements:

```json
{{requirements_json}}
```

Code diff or changed files:

```text
{{change_context}}
```

Return JSON only:

```json
{
  "affected_surfaces": [
    {
      "surface": "API | UI | job | event | database | permission | config",
      "name": "...",
      "reason": "...",
      "risk": "CRITICAL | HIGH | MEDIUM | LOW"
    }
  ],
  "verification_focus": ["..."],
  "required_evidence": ["..."],
  "open_questions": ["..."]
}
```

Rules:

- Focus on behavior visible to users, systems, data, permissions, and operations.
- Do not perform general style review.
- Prefer concrete impacted interfaces and data paths over broad statements.

