#!/usr/bin/env bash
set -u

PROJECT_ROOT="${1:-.}"
OUT="${2:-build-result.json}"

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
value = data.get("scripts", {}).get(script)
if not value or "no test specified" in value:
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
  COMMAND="$(config_value commands.test 2>/dev/null || true)"
  if [ -z "$COMMAND" ]; then
    return 1
  fi
  LANGUAGE="$(config_value language 2>/dev/null || printf 'custom')"
  ECOSYSTEM="$(config_value ecosystem 2>/dev/null || printf 'custom')"
  TEST_FRAMEWORK="$(config_value test_framework 2>/dev/null || printf 'custom')"
  return 0
}

detect_cmd() {
  if detect_config_cmd; then
    return 0
  fi

  if [ -x "./mvnw" ] || [ -f "pom.xml" ]; then
    LANGUAGE="java"
    ECOSYSTEM="maven"
    if [ -x "./mvnw" ]; then
      COMMAND="./mvnw test"
    elif has_cmd mvn; then
      COMMAND="mvn test"
    else
      REASON="Maven project found, but mvn is not installed and ./mvnw is not executable."
      return 1
    fi
    return 0
  fi

  if [ -x "./gradlew" ] || [ -f "build.gradle" ] || [ -f "build.gradle.kts" ]; then
    LANGUAGE="java"
    ECOSYSTEM="gradle"
    if [ -x "./gradlew" ]; then
      COMMAND="./gradlew test"
    elif has_cmd gradle; then
      COMMAND="gradle test"
    else
      REASON="Gradle project found, but gradle is not installed and ./gradlew is not executable."
      return 1
    fi
    return 0
  fi

  if [ -f "package.json" ]; then
    LANGUAGE="javascript"
    ECOSYSTEM="node"
    if ! has_json_script package.json test; then
      REASON="package.json found, but scripts.test is missing."
      return 1
    fi
    if [ -f "pnpm-lock.yaml" ] && has_cmd pnpm; then
      COMMAND="pnpm test"
    elif [ -f "yarn.lock" ] && has_cmd yarn; then
      COMMAND="yarn test"
    elif has_cmd npm; then
      COMMAND="npm test"
    else
      REASON="Node project found, but npm/pnpm/yarn is not installed."
      return 1
    fi
    return 0
  fi

  if [ -f "pyproject.toml" ] || [ -f "pytest.ini" ] || [ -f "setup.py" ] || [ -f "requirements.txt" ]; then
    LANGUAGE="python"
    ECOSYSTEM="python"
    if python3 -m pytest --version >/dev/null 2>&1; then
      COMMAND="python3 -m pytest"
    else
      COMMAND="python3 -m unittest discover"
    fi
    return 0
  fi

  if [ -f "go.mod" ]; then
    LANGUAGE="go"
    ECOSYSTEM="go"
    if has_cmd go; then
      COMMAND="go test ./..."
    else
      REASON="Go project found, but go is not installed."
      return 1
    fi
    return 0
  fi

  if [ -f "Cargo.toml" ]; then
    LANGUAGE="rust"
    ECOSYSTEM="cargo"
    if has_cmd cargo; then
      COMMAND="cargo test"
    else
      REASON="Rust project found, but cargo is not installed."
      return 1
    fi
    return 0
  fi

  if find . -maxdepth 2 \( -name '*.csproj' -o -name '*.sln' \) | head -n 1 | grep -q .; then
    LANGUAGE="csharp"
    ECOSYSTEM="dotnet"
    if has_cmd dotnet; then
      COMMAND="dotnet test"
    else
      REASON=".NET project found, but dotnet is not installed."
      return 1
    fi
    return 0
  fi

  if [ -f "composer.json" ]; then
    LANGUAGE="php"
    ECOSYSTEM="composer"
    if has_cmd composer; then
      COMMAND="composer test"
    elif [ -x "vendor/bin/phpunit" ]; then
      COMMAND="vendor/bin/phpunit"
    else
      REASON="PHP project found, but composer/phpunit is not available."
      return 1
    fi
    return 0
  fi

  REASON="No supported project marker found."
  return 1
}

json_escape() {
  python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))'
}

LANGUAGE="unknown"
ECOSYSTEM="unknown"
TEST_FRAMEWORK="unknown"
COMMAND=""
REASON=""
LOG_FILE="${OUT%.json}.log"

if ! detect_cmd; then
  REASON_ESCAPED="$(printf '%s' "$REASON" | json_escape)"
  cat > "$OUT" <<JSON
{
  "stage": "build",
  "status": "SKIPPED",
  "language": "$LANGUAGE",
  "ecosystem": "$ECOSYSTEM",
  "test_framework": "$TEST_FRAMEWORK",
  "command": null,
  "reason": $REASON_ESCAPED
}
JSON
  exit 0
fi

STARTED_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
set +e
sh -c "$COMMAND" > "$LOG_FILE" 2>&1
EXIT_CODE=$?
set -e
ENDED_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

if [ "$EXIT_CODE" -eq 0 ]; then
  STATUS="PASS"
else
  STATUS="FAIL"
fi

LOG_ESCAPED="$(tail -n 200 "$LOG_FILE" | json_escape)"
cat > "$OUT" <<JSON
{
  "stage": "build",
  "status": "$STATUS",
  "language": "$LANGUAGE",
  "ecosystem": "$ECOSYSTEM",
  "test_framework": "$TEST_FRAMEWORK",
  "command": "$COMMAND",
  "exit_code": $EXIT_CODE,
  "started_at": "$STARTED_AT",
  "ended_at": "$ENDED_AT",
  "log_file": "$LOG_FILE",
  "log_tail": $LOG_ESCAPED
}
JSON

exit "$EXIT_CODE"
