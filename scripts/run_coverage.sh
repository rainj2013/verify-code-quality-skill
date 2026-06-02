#!/usr/bin/env bash
set -u

PROJECT_ROOT="${1:-.}"
OUT="${2:-coverage-result.json}"

cd "$PROJECT_ROOT" || exit 2

has_cmd() {
  command -v "$1" >/dev/null 2>&1
}

has_json_script() {
  python3 - "$1" "$2" <<'PY'
import json
import sys
from pathlib import Path

path = Path(sys.argv[1])
script = sys.argv[2]
if not path.exists():
    raise SystemExit(1)
data = json.loads(path.read_text(encoding="utf-8"))
if not data.get("scripts", {}).get(script):
    raise SystemExit(1)
PY
}

config_value() {
  python3 - "$1" <<'PY'
import json
import sys
from pathlib import Path

path = Path("verify.config.json")
key = sys.argv[1].split(".")
if not path.exists():
    raise SystemExit(1)
data = json.loads(path.read_text(encoding="utf-8"))
value = data
for part in key:
    if not isinstance(value, dict) or part not in value:
        raise SystemExit(1)
    value = value[part]
if value is None or value == "":
    raise SystemExit(1)
print(value)
PY
}

detect_config_cmd() {
  COMMAND="$(config_value commands.coverage 2>/dev/null || true)"
  if [ -z "$COMMAND" ]; then
    return 1
  fi
  LANGUAGE="$(config_value language 2>/dev/null || printf 'custom')"
  ECOSYSTEM="$(config_value ecosystem 2>/dev/null || printf 'custom')"
  COVERAGE_KIND="$(config_value coverage.kind 2>/dev/null || printf 'unknown')"
  COVERAGE_FILE_OVERRIDE="$(config_value coverage.file 2>/dev/null || true)"
  return 0
}

detect_cmd() {
  if detect_config_cmd; then
    return 0
  fi

  if [ -x "./mvnw" ] || [ -f "pom.xml" ]; then
    LANGUAGE="java"
    ECOSYSTEM="maven"
    COVERAGE_KIND="jacoco"
    if [ -x "./mvnw" ]; then
      COMMAND="./mvnw test jacoco:report"
    elif has_cmd mvn; then
      COMMAND="mvn test jacoco:report"
    else
      REASON="Maven project found, but mvn is not installed and ./mvnw is not executable."
      return 1
    fi
    return 0
  fi

  if [ -x "./gradlew" ] || [ -f "build.gradle" ] || [ -f "build.gradle.kts" ]; then
    LANGUAGE="java"
    ECOSYSTEM="gradle"
    COVERAGE_KIND="jacoco"
    if [ -x "./gradlew" ]; then
      COMMAND="./gradlew test jacocoTestReport"
    elif has_cmd gradle; then
      COMMAND="gradle test jacocoTestReport"
    else
      REASON="Gradle project found, but gradle is not installed and ./gradlew is not executable."
      return 1
    fi
    return 0
  fi

  if [ -f "package.json" ]; then
    LANGUAGE="javascript"
    ECOSYSTEM="node"
    COVERAGE_KIND="lcov"
    if ! has_json_script package.json coverage; then
      REASON="package.json found, but scripts.coverage is missing."
      return 1
    fi
    if [ -f "pnpm-lock.yaml" ] && has_cmd pnpm; then
      COMMAND="pnpm run coverage"
    elif [ -f "yarn.lock" ] && has_cmd yarn; then
      COMMAND="yarn coverage"
    elif has_cmd npm; then
      COMMAND="npm run coverage"
    else
      REASON="Node project found, but npm/pnpm/yarn is not installed."
      return 1
    fi
    return 0
  fi

  if [ -f "pyproject.toml" ] || [ -f "pytest.ini" ] || [ -f "setup.py" ] || [ -f "requirements.txt" ]; then
    LANGUAGE="python"
    ECOSYSTEM="python"
    COVERAGE_KIND="coveragepy"
    if python3 -m coverage --version >/dev/null 2>&1 && python3 -m pytest --version >/dev/null 2>&1; then
      COMMAND="python3 -m coverage run -m pytest && python3 -m coverage xml -o coverage.xml"
    elif python3 -m coverage --version >/dev/null 2>&1; then
      COMMAND="python3 -m coverage run -m unittest discover && python3 -m coverage xml -o coverage.xml"
    else
      REASON="Python project found, but coverage.py is not installed."
      return 1
    fi
    return 0
  fi

  if [ -f "go.mod" ]; then
    LANGUAGE="go"
    ECOSYSTEM="go"
    COVERAGE_KIND="go"
    if has_cmd go; then
      COMMAND="go test ./... -coverprofile=coverage.out && go tool cover -func=coverage.out"
    else
      REASON="Go project found, but go is not installed."
      return 1
    fi
    return 0
  fi

  if [ -f "Cargo.toml" ]; then
    LANGUAGE="rust"
    ECOSYSTEM="cargo"
    COVERAGE_KIND="unknown"
    REASON="Rust project found. Coverage requires project-specific tooling such as cargo-llvm-cov or tarpaulin."
    return 1
  fi

  if find . -maxdepth 2 \( -name '*.csproj' -o -name '*.sln' \) | head -n 1 | grep -q .; then
    LANGUAGE="csharp"
    ECOSYSTEM="dotnet"
    COVERAGE_KIND="unknown"
    REASON=".NET project found. Coverage collection requires project-specific Coverlet or collector configuration."
    return 1
  fi

  if [ -f "composer.json" ]; then
    LANGUAGE="php"
    ECOSYSTEM="composer"
    COVERAGE_KIND="unknown"
    REASON="PHP project found. Coverage requires PHPUnit/Xdebug or PCOV configuration."
    return 1
  fi

  REASON="No supported project marker found."
  return 1
}

json_escape() {
  python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))'
}

find_coverage_file() {
  case "$COVERAGE_KIND" in
    jacoco)
      find . \( -path '*/site/jacoco/jacoco.xml' -o -path '*/reports/jacoco/test/jacocoTestReport.xml' \) | head -n 1
      ;;
    lcov)
      find . \( -path '*/coverage/lcov.info' -o -name 'lcov.info' \) | head -n 1
      ;;
    coveragepy)
      find . -name 'coverage.xml' | head -n 1
      ;;
    go)
      find . -name 'coverage.out' | head -n 1
      ;;
    *)
      if [ -n "${COVERAGE_FILE_OVERRIDE:-}" ]; then
        printf '%s\n' "$COVERAGE_FILE_OVERRIDE"
      fi
      return 0
      ;;
  esac
}

parse_metrics() {
  python3 - "$1" "$2" <<'PY'
import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

kind, path = sys.argv[1], Path(sys.argv[2])
metrics = {}

def ratio(name, covered, total):
    metrics[name] = {
        "covered": covered,
        "missed": max(total - covered, 0),
        "total": total,
        "percent": round((covered / total) * 100, 2) if total else None,
    }

if kind == "jacoco":
    root = ET.parse(path).getroot()
    for counter in root.findall("counter"):
        metric = counter.attrib.get("type", "").lower()
        missed = int(counter.attrib.get("missed", "0"))
        covered = int(counter.attrib.get("covered", "0"))
        ratio(metric, covered, missed + covered)
elif kind == "coveragepy":
    root = ET.parse(path).getroot()
    line_rate = float(root.attrib.get("line-rate", "0"))
    branch_rate = float(root.attrib.get("branch-rate", "0"))
    metrics["line"] = {"percent": round(line_rate * 100, 2)}
    metrics["branch"] = {"percent": round(branch_rate * 100, 2)}
elif kind == "lcov":
    found = hit = branch_found = branch_hit = 0
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.startswith("LF:"):
            found += int(line[3:])
        elif line.startswith("LH:"):
            hit += int(line[3:])
        elif line.startswith("BRF:"):
            branch_found += int(line[4:])
        elif line.startswith("BRH:"):
            branch_hit += int(line[4:])
    ratio("line", hit, found)
    ratio("branch", branch_hit, branch_found)
elif kind == "go":
    text = path.read_text(encoding="utf-8", errors="replace")
    total = covered = 0
    for line in text.splitlines()[1:]:
        parts = line.split()
        if len(parts) < 3:
            continue
        count = int(parts[-2])
        statements = int(parts[-1])
        total += statements
        if count > 0:
            covered += statements
    ratio("statement", covered, total)

print(json.dumps(metrics))
PY
}

LANGUAGE="unknown"
ECOSYSTEM="unknown"
COVERAGE_KIND="unknown"
COVERAGE_FILE_OVERRIDE=""
COMMAND=""
REASON=""
LOG_FILE="${OUT%.json}.log"

if ! detect_cmd; then
  REASON_ESCAPED="$(printf '%s' "$REASON" | json_escape)"
  cat > "$OUT" <<JSON
{
  "stage": "coverage",
  "status": "SKIPPED",
  "language": "$LANGUAGE",
  "ecosystem": "$ECOSYSTEM",
  "coverage_kind": "$COVERAGE_KIND",
  "command": null,
  "reason": $REASON_ESCAPED,
  "metrics": {}
}
JSON
  exit 0
fi

set +e
sh -c "$COMMAND" > "$LOG_FILE" 2>&1
EXIT_CODE=$?
set -e

COVERAGE_FILE="$(find_coverage_file || true)"

if [ "$EXIT_CODE" -ne 0 ]; then
  STATUS="FAIL"
elif [ -z "$COVERAGE_FILE" ]; then
  STATUS="SKIPPED"
else
  STATUS="PASS"
fi

if [ -n "$COVERAGE_FILE" ]; then
  METRICS="$(parse_metrics "$COVERAGE_KIND" "$COVERAGE_FILE")"
else
  METRICS="{}"
fi

python3 - "$OUT" "$STATUS" "$LANGUAGE" "$ECOSYSTEM" "$COVERAGE_KIND" "$COMMAND" "$EXIT_CODE" "$LOG_FILE" "$COVERAGE_FILE" "$METRICS" <<'PY'
import json
import sys

out, status, language, ecosystem, coverage_kind, command, exit_code, log_file, coverage_file, metrics = sys.argv[1:]
payload = {
    "stage": "coverage",
    "status": status,
    "language": language,
    "ecosystem": ecosystem,
    "coverage_kind": coverage_kind,
    "command": command,
    "exit_code": int(exit_code),
    "log_file": log_file,
    "coverage_file": coverage_file or None,
    "metrics": json.loads(metrics),
}
with open(out, "w", encoding="utf-8") as fh:
    json.dump(payload, fh, indent=2)
    fh.write("\n")
PY

[ "$EXIT_CODE" -eq 0 ]
