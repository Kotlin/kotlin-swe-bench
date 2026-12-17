#!/bin/bash
set -euo pipefail

mkdir -p /logs/verifier
rm -f \
  /logs/verifier/reward.txt \
  /logs/verifier/reward.json \
  /logs/verifier/all-testsuites.xml
echo 0 > /logs/verifier/reward.txt

if ! command -v python3 >/dev/null 2>&1; then
  if ! apt-get update -qq ||
    ! DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends python3; then
    echo "ERROR: failed to install Python." >&2
    exit 0
  fi
  rm -rf /var/lib/apt/lists/*
fi

cd /camunda-bpm-taskpool

# Separate verifier: this container starts from the task image, not from the agent's.
# Rebuild the agent's tree from the patch the collect hook in task.toml captured: back
# to the base commit (the image's own uncommitted setup edits are part of the patch),
# then apply it. Test reports come only from this run, so any the image or the patch
# brought are dropped.
AGENT_CHANGES=/logs/artifacts/agent_changes.patch
if [[ ! -f "$AGENT_CHANGES" ]] ||
  ! git reset -q --hard c259133114e1aa9e6f4984eb8576ea1783693b99 ||
  ! git clean -q -fd ||
  { [[ -s "$AGENT_CHANGES" ]] && ! git apply --binary --whitespace=nowarn "$AGENT_CHANGES"; } ||
  ! find . \( -path '*/build/test-results' -o -path '*/target/surefire-reports' \
    -o -path '*/target/failsafe-reports' \) -type d -prune -exec rm -rf {} +; then
  echo "ERROR: cannot restore the agent's changes from $AGENT_CHANGES." >&2
  rm -f /logs/verifier/reward.txt
  exit 1
fi

test_files=()
while IFS= read -r diff_header; do
  if [[ "$diff_header" != "diff --git a/"* ]]; then
    continue
  fi

  diff_paths="${diff_header#diff --git a/}"
  old_path="${diff_paths%% b/*}"
  new_path="${diff_paths#* b/}"
  test_files+=("$old_path")

  if [[ "$new_path" != "$old_path" ]]; then
    test_files+=("$new_path")
  fi
done < /tests/test.patch

# Restore patch-managed files so agent changes cannot block the oracle patch.
for f in "${test_files[@]}"; do
  if git restore --source=HEAD -- "$f" 2>/dev/null; then
    continue
  fi

  git rm --cached -f -- "$f" 2>/dev/null || true
  rm -f -- "$f" || exit 1
done
git apply --whitespace=nowarn /tests/test.patch


./mvnw test -B --no-transfer-progress -Dsurefire.printSummary=true && find . -name '*.xml' -path '*/surefire-reports/*' -exec cat {} + || true

# The parent pom's surefire excludes keep the *ITest classes out of the run above, so the
# three classes test.patch changes never executed, and a patch that only made them compile
# passed. Run them now. -Dtest also names every class the first run executed: the pom sets
# failIfNoTests=true, which a -D property cannot override, so a module with no match fails.
tests=$(python3 - <<'PY'
import glob
import xml.etree.ElementTree as ET

names = {"DataEntryRepositoryITest", "TaskRepositoryITest", "JpaPolyflowViewServiceDataEntryITest"}
for path in glob.glob("**/surefire-reports/TEST-*.xml", recursive=True):
    for case in ET.parse(path).iter("testcase"):
        names.add(case.get("classname", "").split(".")[-1].split("$")[0])
print(",".join(sorted(names - {""})))
PY
)
./mvnw test -B --no-transfer-progress -pl view/jpa -am -Dtest="$tests" -Dsurefire.failIfNoSpecifiedTests=false || true

XML_OUT=/logs/verifier/all-testsuites.xml
if bash /tests/kotlin_logs_collector.sh --root . --output "$XML_OUT" 2>/dev/null; then
  python3 /tests/junit_compare.py \
    --xml      "$XML_OUT" \
    --expected /tests/expected_tests.json \
    --reward   /logs/verifier/reward.txt
fi
