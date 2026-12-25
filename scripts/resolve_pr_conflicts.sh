#!/usr/bin/env bash
set -euo pipefail

# Resolve recurring PR conflicts by preferring this branch's versions
# for known conflict-prone files after merging the latest base branch.

BASE_BRANCH="${1:-origin/main}"

CONFLICT_FILES=(
  "APGI-Explorer/AppDelegate.swift"
  "APGI-Explorer/CrashReportingManager.swift"
  "APGI-Explorer/FileStorageManager.swift"
  "APGI-Explorer/MenuBarView.swift"
  "APGI-Explorer/ScreenshotAutomationEngine.swift"
  "APGI-Explorer/SettingsView.swift"
  "APGI-Explorer/SettingsViews/DataPrivacySettingsView.swift"
  "README.md"
)

if [[ "$BASE_BRANCH" == -* ]] || ! git check-ref-format "refs/heads/$BASE_BRANCH"; then
  echo "Invalid base branch" >&2
  exit 1
fi
if [[ -n "$(git status --porcelain)" ]] || git rev-parse --quiet --verify MERGE_HEAD >/dev/null; then
  echo "Start from a clean working tree with no merge in progress." >&2
  exit 1
fi

echo "[1/4] Fetching latest refs..."
git fetch --all --prune

echo "[2/4] Starting merge from ${BASE_BRANCH}..."
if git merge --no-commit --no-ff "$BASE_BRANCH"; then
  if ! git rev-parse --quiet --verify MERGE_HEAD >/dev/null; then
    echo "Branch is already up to date."
    exit 0
  fi
elif ! git rev-parse --quiet --verify MERGE_HEAD >/dev/null || [[ -z "$(git ls-files -u)" ]]; then
  echo "Merge failed without resolvable conflicts." >&2
  exit 1
fi

echo "[3/4] Resolving known conflict files with --ours..."
for f in "${CONFLICT_FILES[@]}"; do
  if git ls-files -u -- "$f" | grep -q .; then
    git checkout --ours -- "$f"
    git add "$f"
    echo "  resolved: $f"
  fi
done

# If any unknown conflicts remain, fail clearly so they are handled explicitly.
if [[ -n "$(git diff --name-only --diff-filter=U)" ]]; then
  echo "ERROR: unresolved conflicts remain:"
  git diff --name-only --diff-filter=U
  exit 2
fi

echo "[4/4] Finalizing merge commit..."
# Record both parents even when every resolved file matches our version.
git commit -m "Merge ${BASE_BRANCH} and resolve recurring PR conflicts"
echo "Done."
