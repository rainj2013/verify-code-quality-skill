---
name: verify-code-quality
description: Use when the user asks to verify whether AI-generated or human-written code in any language satisfies business requirements through a human-in-the-loop verification harness: requirement decomposition, acceptance criteria, impact analysis, verification plan, evidence collection, build/test execution, acceptance matrix, and final quality report. Trigger for /verify, business requirement validation, Pre-PR verification, acceptance testing, or AI coding quality gates.
---

# Verify Code Quality

Run a business-requirement verification harness. The goal is not to review code by taste and not to mutate code mechanically; it is to prove, with human-approved requirements and executable evidence, whether the implementation satisfies the intended business behavior.

## Core Principle

Business truth comes from people. AI can help decompose requirements, scan code, draft test cases, and organize evidence, but it must not invent acceptance criteria or silently decide ambiguous business rules.

## Workflow

1. Capture the business requirement, PRD excerpt, ticket, or user-provided expected behavior.
2. Decompose it into structured requirements and acceptance criteria with `prompts/requirement_decomposition.md`.
3. Ask the human to resolve open questions and approve the criteria before treating them as the oracle.
4. Analyze changed code and impacted surfaces with `prompts/impact_analysis.md`.
5. Generate a verification plan with `scripts/generate_verification_plan.py`.
6. Run build and tests with `scripts/run_tests.sh`; optionally run coverage with `scripts/run_coverage.sh` as supporting evidence.
7. Generate or execute targeted tests/manual checks from `prompts/test_case_generation.md`.
8. Collect evidence in JSON.
9. Build an acceptance matrix with `scripts/build_acceptance_matrix.py`.
10. Generate the final report with `scripts/generate_report.py`.

The loop is:

```text
Requirement -> Criteria -> Verify -> Evidence -> Repair -> Verify
```

## Commands

From a project root or workspace containing the skill:

```bash
scripts/generate_verification_plan.py \
  --requirements examples/requirements.json \
  --output verification-plan.json

scripts/run_tests.sh . build-result.json
scripts/run_coverage.sh . coverage-result.json

scripts/build_acceptance_matrix.py \
  --requirements examples/requirements.json \
  --evidence examples/evidence.json \
  --output acceptance-matrix.json

scripts/generate_report.py \
  --requirements examples/requirements.json \
  --matrix acceptance-matrix.json \
  --build build-result.json \
  --coverage coverage-result.json \
  --output Verification_Report.md
```

## Build Tool Selection

`scripts/run_tests.sh` first looks for `verify.config.json`. If present, `commands.test` is the source of truth. If no config exists, it falls back to common project marker detection. The output is a stable JSON result with `language`, `ecosystem`, `test_framework`, `command`, and `status`.

Project-specific config is preferred for real repositories because one language may have multiple valid test frameworks and tasks:

```json
{
  "language": "java",
  "ecosystem": "gradle",
  "test_framework": "junit5",
  "commands": {
    "test": "./gradlew test",
    "coverage": "./gradlew jacocoTestReport"
  },
  "coverage": {
    "kind": "jacoco",
    "file": "build/reports/jacoco/test/jacocoTestReport.xml"
  }
}
```

Supported test adapters:

- Maven: `pom.xml` or `./mvnw`
- Gradle: `build.gradle`, `build.gradle.kts`, or `./gradlew`
- Node.js: `package.json`
- Python: `pyproject.toml`, `pytest.ini`, `setup.py`, or `requirements.txt`
- Go: `go.mod`
- Rust: `Cargo.toml`
- .NET: `*.csproj` or `*.sln`
- PHP: `composer.json`

Use local wrappers before system commands when available. Missing language tools should be reported as skipped, not fabricated.

## Verification Stages

- **Requirement Decomposition**: convert business intent into observable acceptance criteria and mark ambiguity as open questions.
- **Human Approval**: require a human to confirm criteria before using them as the correctness oracle.
- **Impact Analysis**: identify affected APIs, UI flows, jobs, events, data paths, permissions, and configs.
- **Verification Plan**: map each acceptance criterion to required automated or manual checks.
- **Build Verification**: compile and run existing tests through `verify.config.json` or a detected language adapter.
- **Coverage Analysis**: optional supporting signal through configured tooling, JaCoCo, lcov, coverage.py, Go cover, or other project-specific outputs; never treat coverage as proof of business correctness.
- **Evidence Collection**: collect test names, commands, inputs, expected results, actual results, logs, screenshots, API responses, or manual verification notes.
- **Acceptance Matrix**: show which requirements are proven, partially proven, failed, blocked, or unknown.
- **Final Report**: produce a concise Markdown report focused on requirement satisfaction and missing evidence.

## JSON Contracts

All machine-readable outputs must be JSON so the harness can work with Claude Code, Codex, Cursor, Gemini, Qwen, DeepSeek, or a local model.

Requirement object:

```json
{
  "id": "REQ-001",
  "title": "VIP discount applies only above 100 yuan",
  "priority": "P0",
  "risk": "HIGH",
  "business_rule": "VIP discount applies only when order amount is greater than 100 yuan.",
  "acceptance_criteria": [
    {
      "id": "AC-001",
      "statement": "Given amount is 100 yuan, no VIP discount is applied.",
      "examples": [{"input": "amount=100,vip=true", "expected": "discount=0"}]
    }
  ],
  "open_questions": []
}
```

Evidence object:

```json
{
  "requirement_id": "REQ-001",
  "covers": ["AC-001"],
  "type": "unit",
  "name": "OrderServiceTest.vipDiscountThreshold",
  "status": "PASS",
  "command": "mvn test -Dtest=OrderServiceTest#vipDiscountThreshold",
  "actual_result": "The exact-threshold assertion passed."
}
```

Acceptance matrix row:

```json
{
  "requirement_id": "REQ-001",
  "title": "VIP discount applies only above 100 yuan",
  "status": "PASS",
  "evidence": [],
  "gaps": []
}
```

## Reporting Rules

Lead with requirement status, not code opinions. Include exact commands, test names, inputs, expected results, and actual evidence when available. Mark ambiguous requirements as blocked. Never infer that a requirement passed just because the build passed.

Use `templates/report.md` as the report shape.
