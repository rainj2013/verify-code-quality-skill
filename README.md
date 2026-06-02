# verify-code-quality

`verify-code-quality` is a language-agnostic, human-in-the-loop verification harness for checking whether code satisfies business requirements.

It is not an AI reviewer and no longer depends on mutation testing. The project treats human-approved acceptance criteria as the source of truth, then uses AI and scripts to build a verification plan, collect evidence, and produce an acceptance matrix.

## Structure

```text
.
├── SKILL.md
├── README.md
├── verify.config.example.json
├── scripts/
│   ├── run_tests.sh
│   ├── run_coverage.sh
│   ├── generate_verification_plan.py
│   ├── build_acceptance_matrix.py
│   └── generate_report.py
├── prompts/
│   ├── requirement_decomposition.md
│   ├── impact_analysis.md
│   ├── evidence_review.md
│   └── test_case_generation.md
├── templates/
│   └── report.md
└── examples/
    ├── requirements.json
    ├── evidence.json
    └── order-discount-demo/
```

## Positioning

The tool answers this question:

```text
Does the implementation satisfy the approved business requirement, and what evidence proves it?
```

It does not ask:

```text
Can we mechanically alter code and see whether tests fail?
```

## MVP Workflow

1. Convert PRD/ticket/user requirement into structured acceptance criteria.
2. Human reviews and approves the criteria.
3. AI scans the change and identifies impacted behavior surfaces.
4. Script generates a verification plan.
5. Developer or AI adds targeted tests and/or manual checks.
6. Harness runs build/tests and collects evidence.
7. Script builds an acceptance matrix.
8. Report states PASS/FAIL/PARTIAL/BLOCKED/UNKNOWN per requirement.

## Example

Generate a verification plan:

```bash
scripts/generate_verification_plan.py \
  --requirements examples/requirements.json \
  --output verification-plan.json
```

Build an acceptance matrix:

```bash
scripts/build_acceptance_matrix.py \
  --requirements examples/requirements.json \
  --evidence examples/evidence.json \
  --output acceptance-matrix.json
```

Generate a report:

```bash
scripts/generate_report.py \
  --requirements examples/requirements.json \
  --matrix acceptance-matrix.json \
  --output Verification_Report.md
```

## Evidence Model

Evidence can be:

- unit test
- integration test
- API verification
- UI flow verification
- database assertion
- log assertion
- permission check
- compatibility check
- manual acceptance note

Every evidence item must map to at least one acceptance criterion.

## Language Adapters

The verification core is language-agnostic. `scripts/run_tests.sh` and `scripts/run_coverage.sh` provide lightweight default adapters while keeping the output JSON shape stable.

The adapters are intentionally not exhaustive. Different projects use different test frameworks even inside one language, such as JUnit, TestNG, Spock, Cucumber, pytest, unittest, Jest, Vitest, Playwright, Go test, Ginkgo, Cargo test, or custom integration suites.

For reliable project-specific execution, copy `verify.config.example.json` to the target project as `verify.config.json` and define commands explicitly:

```json
{
  "language": "java",
  "ecosystem": "maven",
  "test_framework": "testng",
  "commands": {
    "test": "./mvnw test -DsuiteXmlFile=src/test/resources/testng.xml",
    "coverage": "./mvnw test jacoco:report -DsuiteXmlFile=src/test/resources/testng.xml"
  },
  "coverage": {
    "kind": "jacoco",
    "file": "target/site/jacoco/jacoco.xml"
  }
}
```

`commands.test` can be any command that returns exit code `0` on success and non-zero on failure. `commands.coverage` is optional.

```bash
scripts/run_tests.sh .
scripts/run_coverage.sh .
```

Default test detection:

| Ecosystem | Marker | Test command |
|---|---|---|
| Maven | `pom.xml` or `./mvnw` | `./mvnw test` or `mvn test` |
| Gradle | `build.gradle`, `build.gradle.kts`, or `./gradlew` | `./gradlew test` or `gradle test` |
| Node.js | `package.json` | `npm test`, `pnpm test`, or `yarn test` |
| Python | `pyproject.toml`, `pytest.ini`, `setup.py`, or `requirements.txt` | `python3 -m pytest` or `python3 -m unittest discover` |
| Go | `go.mod` | `go test ./...` |
| Rust | `Cargo.toml` | `cargo test` |
| .NET | `*.csproj` or `*.sln` | `dotnet test` |
| PHP | `composer.json` | `composer test` or `vendor/bin/phpunit` |

Default coverage adapters:

| Ecosystem | Coverage source |
|---|---|
| Maven/Gradle | JaCoCo XML |
| Node.js | `coverage/lcov.info` from a `coverage` script |
| Python | `coverage.py` XML |
| Go | `go test -coverprofile` |
| Rust/.NET/PHP | Skipped by default unless `verify.config.json` provides a coverage command |

Coverage remains useful as a supporting signal, but it does not prove business correctness by itself.

## Roadmap

- Add `collect_diff_context.py` for changed-file and impacted-surface extraction.
- Add `pre_pr_gate.py` for configurable quality gate decisions.
- Add `risk_policy.json` for team-specific thresholds and evidence requirements.
- Add automated evidence import from JUnit XML, Surefire, Gradle, pytest, Go test JSON, Cargo, Playwright traces, and API test outputs.
- Add requirement-to-test traceability comments.
- Add behavior coverage matrix by API/UI/job/data path.
- Add CI adapters for GitHub Actions, GitLab CI, and Jenkins.
- Add support for manual evidence attachments and reviewer sign-off.
