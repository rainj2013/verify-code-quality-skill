# Order Discount Demo Walkthrough

This demo lets you experience the full requirement verification flow without Maven or external dependencies. `verify.config.json` tells the harness which commands to run. The local `./mvnw` script compiles Java with `javac`, runs a small test harness, and emits a demo JaCoCo XML file.

Run commands from this directory:

```bash
cd examples/order-discount-demo
```

## 1. Read the Business Requirement

The requirement is in `verification/requirements.json`.

Business summary:

- VIP customers get a 10 yuan discount only when amount is greater than 100.
- Amount exactly 100 gets no discount.
- Regular customers do not get VIP discount.
- Coupon orders do not stack with VIP discount.
- Negative amount is rejected.

## 2. Generate Verification Plan

```bash
../../scripts/generate_verification_plan.py \
  --requirements verification/requirements.json \
  --output verification-plan.json
```

## 3. Run Build and Tests

```bash
../../scripts/run_tests.sh . build-result.json
```

## 4. Run Coverage as Supporting Evidence

```bash
../../scripts/run_coverage.sh . coverage-result.json
```

Coverage is not treated as business proof. It only helps show whether the verification touched enough code.

## 5. Experience an Incomplete Evidence Case

```bash
../../scripts/build_acceptance_matrix.py \
  --requirements verification/requirements.json \
  --evidence verification/evidence-incomplete.json \
  --output acceptance-matrix-incomplete.json

../../scripts/generate_report.py \
  --requirements verification/requirements.json \
  --matrix acceptance-matrix-incomplete.json \
  --build build-result.json \
  --coverage coverage-result.json \
  --output Verification_Report_Incomplete.md
```

Open `Verification_Report_Incomplete.md`. It should show incomplete requirement evidence.

## 6. Generate Complete Acceptance Report

```bash
../../scripts/build_acceptance_matrix.py \
  --requirements verification/requirements.json \
  --evidence verification/evidence-complete.json \
  --output acceptance-matrix-complete.json

../../scripts/generate_report.py \
  --requirements verification/requirements.json \
  --matrix acceptance-matrix-complete.json \
  --build build-result.json \
  --coverage coverage-result.json \
  --output Verification_Report_Complete.md
```

Open `Verification_Report_Complete.md`. It should show all requirements passing with mapped evidence.

## Human and AI Collaboration

Human:

- Confirms `requirements.json` matches real business intent.
- Decides whether evidence is acceptable.
- Resolves open questions.

AI:

- Helps decompose requirements.
- Helps identify impacted code paths.
- Drafts tests and evidence entries.
- Explains missing evidence in the report.

Scripts:

- Run build/tests.
- Generate plans.
- Calculate acceptance status deterministically.
- Generate final report.
