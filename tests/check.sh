#!/bin/sh
# Self-test for core/bin/{check,start,close} and core/hooks/pre-commit.
# Builds a throwaway proto project, breaks it one way at a time, and asserts each result.
# Usage: sh tests/check.sh   (run it under dash and bash: both must pass)
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
t=$(mktemp -d) || exit 2
trap 'rm -rf "$t"' EXIT
fails=0
ok()  { printf 'ok   %s\n' "$1"; }
bad() { printf 'FAIL %s\n%s\n' "$1" "$2"; fails=$((fails + 1)); }
# expect <name> <exit-code> <substring> <command...>
expect() {
  name=$1 code=$2 want=$3; shift 3
  out=$("$@" 2>&1); got=$?
  if [ "$got" -ne "$code" ]; then bad "$name (exit $got, wanted $code)" "$out"
  elif [ -n "$want" ] && ! printf '%s' "$out" | grep -qF -- "$want"; then bad "$name (missing: $want)" "$out"
  else ok "$name"; fi
}
today=$(date +%Y-%m-%d)

cd "$t" || exit 2
git init -q . && git config user.email t@t.test && git config user.name t
mkdir -p proto/bin proto/hooks proto/memory
cp "$root"/core/bin/* proto/bin/ && cp "$root/core/hooks/pre-commit" proto/hooks/
cat > AGENTS.md <<'EOF'
## Worklog tags

- `workspace` — the record itself
- `billing` — invoices

## How to work with the owner
EOF
printf '# STATE\n\n**As of:** 2026-01-01\n\n## Next\n\nSomething.\n' > proto/STATE.md
printf '# Worklog\n\nIntro.\n\n---\n\n## 2026-01-01 — Initialized [tags: workspace]\n**Done:** setup.\n**Open state:** None\n**Commits:** (init commit)\n' > proto/WORKLOG.md
printf '# Decisions\n\n---\n\n## DEC-001 — Cents (2026-01-01)\n**Status:** standing\n**Decision:** d\n**Why:** w\n**Alternatives considered:** a\n**Owner:** o\n**Looking back:** _blank_\n' > proto/decisions.md
printf '# Repo Memory Index\n\n- [money](money.md) — money is cents\n' > proto/memory/MEMORY.md
printf -- '---\nname: money\ndescription: money is cents\nmetadata:\n  type: project\n---\n\nInts.\n\n**How to apply:** use ints.\n' > proto/memory/money.md
echo code > app.txt
git add -A && git commit -qm init

expect "clean record passes" 0 "proto check: OK" sh proto/bin/check

# wl <name> <substring> <entry text>: put a bad entry on top, expect check to fail, restore
wl() {
  cp proto/WORKLOG.md wl.bak
  awk -v E="$3" '{ print } $0 == "---" && !d { printf "\n%s\n", E; d = 1 }' wl.bak > proto/WORKLOG.md
  expect "$1" 1 "$2" sh proto/bin/check
  mv wl.bak proto/WORKLOG.md
}
wl "worklog unknown tag" 'unknown tag "export"' "## $today 10:00 — x [tags: export]
**Done:** a
**Open state:** None
**Commits:** none"
wl "worklog bad heading" "heading must be" "## $today - x (tags: billing)
**Done:** a
**Open state:** None
**Commits:** none"
wl "worklog missing Commits" "no **Commits:** line" "## $today 10:00 — x [tags: billing]
**Done:** a
**Open state:** None"
wl "worklog entry over 12 lines" "the cap is 12" "## $today 10:00 — x [tags: billing, #12]
**Done:** a
1
2
3
4
5
6
7
8
9
10
**Open state:** None
**Commits:** none"

cp proto/decisions.md dec.bak
printf -- '\n## DEC-002 — Late (2026-01-02)\n**Status:** standing\n**Decision:** d\n**Why:** w\n**Owner:** o\n**Looking back:** _blank_\n' >> proto/decisions.md
expect "decision appended at the bottom" 1 "newest entries go first" sh proto/bin/check
expect "decision missing Alternatives" 1 "no **Alternatives considered:** line" sh proto/bin/check
mv dec.bak proto/decisions.md

printf -- '---\nname: other\ndescription: x\nmetadata:\n  type: project\n---\n\nBody.\n' > proto/memory/orphan.md
expect "fact not indexed" 1 "orphan.md: not listed" sh proto/bin/check
expect "fact name mismatch" 1 'name must be "orphan"' sh proto/bin/check
expect "fact without How to apply" 1 "How to apply" sh proto/bin/check
rm proto/memory/orphan.md
cp proto/memory/MEMORY.md mem.bak
i=0; while [ $i -lt 25 ]; do echo "- [gone$i](gone$i.md) — x" >> proto/memory/MEMORY.md; i=$((i + 1)); done
expect "memory cap" 1 "26 index lines, the cap is 25" sh proto/bin/check
expect "index line without file" 1 "indexes gone0.md, which does not exist" sh proto/bin/check
mv mem.bak proto/memory/MEMORY.md
i=0; cp proto/STATE.md st.bak; while [ $i -lt 60 ]; do echo x >> proto/STATE.md; i=$((i + 1)); done
expect "STATE cap" 1 "keep it under 60" sh proto/bin/check
mv st.bak proto/STATE.md

# pre-commit: blocks a bad new entry, ignores old ones and code-only commits
git config core.hooksPath proto/hooks
echo more >> app.txt; git add app.txt
expect "code-only commit passes the hook" 0 "" git commit -qm code
awk -v E="## $today 10:00 — bad [tags: nope]
**Done:** a
**Open state:** None
**Commits:** none" '{ print } $0 == "---" && !d { printf "\n%s\n", E; d = 1 }' proto/WORKLOG.md > w && mv w proto/WORKLOG.md
git add proto/WORKLOG.md
expect "hook blocks a bad new entry" 1 'unknown tag "nope"' git commit -qm bad
git commit -q --no-verify -m "legacy bad entry"
cp proto/WORKLOG.md wl.bak
sed -i 's/^## 2026-01-01 — Initialized/ — Initialized/' proto/WORKLOG.md && git add proto/WORKLOG.md
expect "hook blocks a damaged past heading" 1 'was changed or removed' git commit -qm damage
mkdir -p proto/archives && cp wl.bak proto/WORKLOG.md
awk '/^## 2026-01-01/ { skip = 1 } !skip' wl.bak > proto/WORKLOG.md
sed -n '/^## 2026-01-01/,$p' wl.bak > proto/archives/worklog-2026-01.md
git add proto/WORKLOG.md proto/archives
expect "rotation into the archive passes" 0 "" git commit -qm rotate
git reset -q --hard HEAD~1 && rm -f wl.bak
printf '\nNote.\n' >> proto/IDEAS.md 2>/dev/null || printf 'Note.\n' > proto/IDEAS.md
git add proto/IDEAS.md
expect "old bad entries never block a later commit" 0 "" git commit -qm ideas
git reset -q --hard HEAD~2 && git config --unset core.hooksPath

# start / close: session base, stop hook
expect "start prints the top entry" 0 "Initialized [tags: workspace]" sh proto/bin/start
expect "close: nothing done, nothing missing" 0 "nothing missing" sh proto/bin/close
echo work >> app.txt
expect "close: dirty tree" 1 "uncommitted changes" sh proto/bin/close
git commit -qam work
expect "close: work without worklog entry" 1 "added no proto/WORKLOG.md entry" sh proto/bin/close
expect "close: STATE not updated" 1 "STATE.md was not updated" sh proto/bin/close
expect "stop hook blocks once" 2 "added no proto/WORKLOG.md entry" sh -c 'echo "{\"stop_hook_active\": false}" | sh proto/bin/close --hook'
expect "stop hook lets the retry through" 0 "" sh -c 'echo "{\"stop_hook_active\": true}" | sh proto/bin/close --hook'
head=$(git rev-parse HEAD)
expect "compaction keeps the session start" 0 "session hook" sh -c 'echo "{\"source\": \"compact\"}" | sh proto/bin/start --hook'
[ "$(cat .git/proto-session-base)" != "$head" ] && ok "base kept after compaction" || bad "base kept after compaction" "base moved to HEAD"
awk -v E="## $today 10:00 — Work [tags: billing]
**Done:** app.txt
**Open state:** None
**Commits:** none" '{ print } $0 == "---" && !d { printf "\n%s\n", E; d = 1 }' proto/WORKLOG.md > w && mv w proto/WORKLOG.md
sed -i "s/^\*\*As of:\*\* .*/**As of:** $today/" proto/STATE.md
git commit -qam "log"
expect "close: all done" 0 "nothing missing" sh proto/bin/close
expect "stop hook silent when done" 0 "" sh -c 'echo "{\"stop_hook_active\": false}" | sh proto/bin/close --hook'

[ "$fails" -eq 0 ] && echo "all passed" || { echo "$fails failed"; exit 1; }
