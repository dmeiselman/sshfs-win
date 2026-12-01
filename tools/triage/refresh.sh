#!/bin/sh
# Regenerate docs/triage/issues.tsv and prs.tsv from upstream winfsp/sshfs-win.
# Needs an authenticated `gh` and `jq`. The hand-curated fork-status.tsv is
# joined in, never overwritten.
#   tools/triage/refresh.sh [upstream-repo]
set -eu
repo=${1:-winfsp/sshfs-win}
out=$(cd "$(dirname "$0")/../../docs/triage" && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

# Search API: max 1000 results per query, 100 per page.
for state in open closed; do
  for page in 1 2 3 4 5 6 7 8 9 10; do
    gh api "search/issues?q=repo:$repo+is:issue+is:$state&per_page=100&page=$page" --jq '.items[]'
  done
done > "$tmp/issues.jsonl"
gh api "search/issues?q=repo:$repo+is:pr&per_page=100" --jq '.items[]' > "$tmp/prs.jsonl"

# Theme tags from title keywords (heuristic; one issue can have several).
themes='
def themes: ascii_downcase as $t | [
  (if ($t|test("permission|denied|access|owner|chmod|acl|read-only|readonly")) then "permissions" else empty end),
  (if ($t|test("error 67|network name|map|unc|drive letter|explorer|net use|error 64")) then "mapping" else empty end),
  (if ($t|test("key|ed25519|rsa|auth|passw|pageant|agent|2fa|factor|identity|kex|cipher|algorithm|publickey")) then "auth" else empty end),
  (if ($t|test("config|jump|proxy|port")) then "ssh-config" else empty end),
  (if ($t|test("disconnect|reconnect|hang|freez|timeout|drop|unmount|stops|lost|sleep|crash|stuck")) then "stability" else empty end),
  (if ($t|test("install|uninstall|winget|msi|build|cygwin|version|update|upgrade|release|arm")) then "install-build" else empty end),
  (if ($t|test("symlink|link|unicode|utf|character|colon|case|filename")) then "names-links" else empty end),
  (if ($t|test("slow|perform|speed|cache|large|i/o")) then "performance" else empty end)
] | join(",");'

printf 'number\tstate\tcreated\tclosed\tthumbs_up\tcomments\tthemes\tfork_status\ttitle\n' > "$out/issues.tsv"
jq -s -r "$themes"'
  sort_by(-.number)[] |
  [ .number, .state, .created_at[:10], (.closed_at // "" | .[:10]),
    .reactions["+1"], .comments, (.title|themes), "", (.title|gsub("[\t\r\n]+"; " ")) ] | @tsv' \
  "$tmp/issues.jsonl" > "$tmp/issues.body"
# Join the curated status (column 2 of fork-status.tsv) on the issue number.
awk -F'\t' -v OFS='\t' 'NR==FNR { if (FNR > 1) s[$1] = $2; next } { if ($1 in s) $8 = s[$1]; print }' \
  "$out/fork-status.tsv" "$tmp/issues.body" >> "$out/issues.tsv"

printf 'number\tstate\tcreated\tmerged\tauthor\ttitle\n' > "$out/prs.tsv"
jq -s -r 'sort_by(-.number)[] |
  [ .number, .state, .created_at[:10], (.pull_request.merged_at // "" | .[:10]), .user.login,
    (.title|gsub("[\t\r\n]+"; " ")) ] | @tsv' "$tmp/prs.jsonl" >> "$out/prs.tsv"

date -u +%Y-%m-%dT%H:%MZ > "$out/SNAPSHOT"
echo "issues: $(($(wc -l < "$out/issues.tsv") - 1))  prs: $(($(wc -l < "$out/prs.tsv") - 1))"
