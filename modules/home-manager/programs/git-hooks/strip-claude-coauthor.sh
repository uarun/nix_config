# shellcheck shell=bash
# commit-msg hook: removes Claude co-author trailers and "Generated with Claude Code"
# lines from the message, then the blank lines they leave at the end.
# Co-author lines that name anyone else are kept.
msg=$1
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

grep -viE '^co-authored-by:.*(claude|noreply@anthropic\.com)|generated with \[?claude code' "$msg" >"$tmp" || true
awk '/^[[:space:]]*$/ { blank++; next } { for (; blank > 0; blank--) print ""; print }' "$tmp" >"$msg"
