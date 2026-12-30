#!/bin/sh
# Runs the git pre-commit checks on uncommitted files when Claude finishes.
# If they fail, exit code 2 sends Claude back to fix them.
input=$(cat)

# Claude may have moved into another repository, whose files are not ours to check.
repository() { git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null; }
[ "$(repository .)" = "$(repository "$CLAUDE_PROJECT_DIR")" ] || exit 0
cd "$(git rev-parse --show-toplevel)" || exit 0

changed_files() {
  git diff -z --name-only --diff-filter=d HEAD
  git ls-files -z --others --exclude-standard
}
[ "$(changed_files | wc -c)" -gt 0 ] || exit 0

output=$(changed_files | xargs -0 poetry run pre-commit run --files 2>&1) && exit 0

# Claude has already had one try, so let it stop instead of going round in circles.
if printf '%s' "$input" | grep -Eq '"stop_hook_active": *true'; then
  echo '{"systemMessage": "The pre-commit checks still fail. Run them to see why."}'
  exit 0
fi

echo "The pre-commit checks failed."
printf 'The pre-commit checks failed. Fix this before you finish:\n%s\n' "$output" >&2
exit 2
