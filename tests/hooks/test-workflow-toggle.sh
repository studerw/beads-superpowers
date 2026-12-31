#!/usr/bin/env bash
# tests/hooks/test-workflow-toggle.sh — verifies default-off workflow/ad-hoc mode toggle,
# precedence chain, parsing/fallthrough, security hardening, output dialects, and dedup.
set -uo pipefail

HOOK="$(cd "$(dirname "$0")/../.." && pwd)/hooks/session-start"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/bin" "$TMP/fixtures" "$TMP/run"
BD_LOG="$TMP/bd.log"
: > "$BD_LOG"

cat > "$TMP/bin/bd" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "${BSP_BD_LOG:-/dev/null}"
case "$1" in
  memories)          cat "$BSP_FIXTURES/memories.json" ;;
  recall)            printf 'RECALLED BODY %s\n' "$2" ;;
  --version|version) printf 'bd version 1.3.1 (test)\n' ;;
  *)                 exit 0 ;;
esac
FAKE
chmod +x "$TMP/bin/bd"

cat > "$TMP/fixtures/memories.json" <<'FIX'
{
  "key-a": "@type=semantic:lesson @created=2026-07-01 @salience=5 preview body"
}
FIX

fail=0
case_n=0
pass() { echo "PASS: $1"; }
bad()  { echo "FAIL: $1"; fail=1; }

# run_hook <id> <cwd> <home> <xdg_cfg> [EXTRA_ENV=val ...] [-- hook-args...]
# Pass "" for <xdg_cfg> to leave XDG_CONFIG_HOME unset.
run_hook() {
  local id="$1" cwd="$2" home_dir="$3" xdg_cfg="$4"
  shift 4
  local envs=()
  while [ $# -gt 0 ] && [ "$1" != "--" ]; do
    envs+=("$1")
    shift
  done
  if [ "${1:-}" = "--" ]; then
    shift
  fi
  local d="$TMP/out/$id"
  mkdir -p "$d"
  local sid="wt-${id}-${case_n}"
  case_n=$((case_n + 1))
  local env_args=(
    HOME="$home_dir"
    PATH="$TMP/bin:/usr/bin:/bin:$PATH"
    BSP_FIXTURES="$TMP/fixtures"
    BSP_BD_LOG="$BD_LOG"
    XDG_RUNTIME_DIR="$TMP/run"
  )
  if [ -n "$xdg_cfg" ]; then
    env_args+=(XDG_CONFIG_HOME="$xdg_cfg")
  fi
  (
    cd "$cwd" || exit 99
    printf '{"session_id":"%s","source":"startup"}' "$sid" \
      | env -i "${env_args[@]}" "${envs[@]+"${envs[@]}"}" bash "$HOOK" "$@" \
          >"$d/out" 2>"$d/err"
  )
  printf '%s\n' "$?" > "$d/rc"
}

out_of() { cat "$TMP/out/$1/out"; }
err_of() { cat "$TMP/out/$1/err"; }
rc_of()  { cat "$TMP/out/$1/rc"; }

assert_adhoc() {
  local id="$1" label="$2"
  local out rc
  out=$(out_of "$id")
  rc=$(rc_of "$id")
  if [ "$rc" != "0" ]; then
    bad "$label — exited $rc (want 0)"
    return
  fi
  if [[ "$out" == *'"workflow on"'* ]] && [[ "$out" != *"Skill Name Resolution"* ]] && [[ "$out" != *"<beads-context>"* ]]; then
    pass "$label"
  else
    bad "$label — expected ad-hoc mode output (got: ${out:0:200})"
  fi
}

assert_workflow_on() {
  local id="$1" label="$2"
  local out rc
  out=$(out_of "$id")
  rc=$(rc_of "$id")
  if [ "$rc" != "0" ]; then
    bad "$label — exited $rc (want 0)"
    return
  fi
  if [[ "$out" == *"Skill Name Resolution"* ]] && [[ "$out" == *"<beads-context>"* ]]; then
    pass "$label"
  else
    bad "$label — expected workflow-on output (got: ${out:0:200})"
  fi
}

# --- 1. Default off + zero side effects ---
mkdir -p "$TMP/t1/ws/.beads" "$TMP/t1/home" "$TMP/t1/xdg"
: > "$BD_LOG"
run_hook t1 "$TMP/t1/ws" "$TMP/t1/home" "$TMP/t1/xdg" -- --emit-plain
assert_adhoc t1 "1a — default off emits ad-hoc block"
t1_first=$(head -n 1 "$TMP/out/t1/out")
t1_last=$(tail -n 1 "$TMP/out/t1/out")
if [ "$t1_first" = "<EXTREMELY_IMPORTANT>" ] && [ "$t1_last" = "</EXTREMELY_IMPORTANT>" ]; then
  pass "1b — ad-hoc block wrapped with <EXTREMELY_IMPORTANT>...</EXTREMELY_IMPORTANT>"
else
  bad "1b — wrapper markers wrong (first='$t1_first' last='$t1_last')"
fi
t1_out=$(out_of t1)
if [[ "$t1_out" == *"Subagents"* ]] && [[ "$t1_out" == *"security"* ]] && [[ "$t1_out" == *"git rev-parse --git-path info/exclude"* ]] && [[ "$t1_out" == *"bd ready -n 10"* ]]; then
  pass "1c — ad-hoc block includes subagent, security, git-path exclude, and bd ready directives"
else
  bad "1c — ad-hoc block missing required directives"
fi
if [ ! -e "$TMP/t1/ws/.beads/PRIME.md" ]; then
  pass "1d — default off does not create .beads/PRIME.md"
else
  bad "1d — .beads/PRIME.md was created in ad-hoc mode"
fi
if [ ! -s "$BD_LOG" ]; then
  pass "1e — default off makes zero bd invocations"
else
  bad "1e — bd was invoked in ad-hoc mode: $(cat "$BD_LOG")"
fi
if [ ! -s "$TMP/out/t1/err" ]; then
  pass "1f — default off emits empty stderr"
else
  bad "1f — unexpected stderr: $(err_of t1)"
fi

# --- 2. Global config ($XDG_CONFIG_HOME and $HOME/.config fallback) ---
mkdir -p "$TMP/t2/ws" "$TMP/t2/home/.config/beads-superpowers" "$TMP/t2/xdg/beads-superpowers"
printf 'on\n' > "$TMP/t2/xdg/beads-superpowers/workflow"
run_hook t2a "$TMP/t2/ws" "$TMP/t2/home" "$TMP/t2/xdg" -- --emit-plain
assert_workflow_on t2a "2a — XDG_CONFIG_HOME workflow=on activates workflow mode"

printf 'off\n' > "$TMP/t2/xdg/beads-superpowers/workflow"
run_hook t2b "$TMP/t2/ws" "$TMP/t2/home" "$TMP/t2/xdg" -- --emit-plain
assert_adhoc t2b "2b — XDG_CONFIG_HOME workflow=off stays ad-hoc"

printf 'on\n' > "$TMP/t2/home/.config/beads-superpowers/workflow"
run_hook t2c "$TMP/t2/ws" "$TMP/t2/home" "" -- --emit-plain
assert_workflow_on t2c "2c — unset XDG_CONFIG_HOME falls back to HOME/.config"

# --- 3. Repo .beads-workflow, subdir CWD, CLAUDE_PROJECT_DIR, linked git worktree ---
mkdir -p "$TMP/t3/home" "$TMP/t3/xdg/beads-superpowers" "$TMP/t3/repo"
git -C "$TMP/t3/repo" init -q -b main
git -C "$TMP/t3/repo" config user.email "test@example.com"
git -C "$TMP/t3/repo" config user.name "Test"
printf 'hello\n' > "$TMP/t3/repo/README.md"
git -C "$TMP/t3/repo" add README.md
git -C "$TMP/t3/repo" commit -q -m "init"
mkdir -p "$TMP/t3/repo/sub/dir"

printf 'on\n' > "$TMP/t3/xdg/beads-superpowers/workflow"
printf 'off\n' > "$TMP/t3/repo/.beads-workflow"
run_hook t3a "$TMP/t3/repo" "$TMP/t3/home" "$TMP/t3/xdg" -- --emit-plain
assert_adhoc t3a "3a — repo .beads-workflow=off overrides global on"

printf 'off\n' > "$TMP/t3/xdg/beads-superpowers/workflow"
printf 'on\n' > "$TMP/t3/repo/.beads-workflow"
run_hook t3b "$TMP/t3/repo" "$TMP/t3/home" "$TMP/t3/xdg" -- --emit-plain
assert_workflow_on t3b "3b — repo .beads-workflow=on overrides global off"

run_hook t3c "$TMP/t3/repo/sub/dir" "$TMP/t3/home" "$TMP/t3/xdg" -- --emit-plain
assert_workflow_on t3c "3c — subdirectory CWD resolves repo root .beads-workflow=on"

mkdir -p "$TMP/t3/nongit-cwd" "$TMP/t3/nongit-proj"
printf 'on\n' > "$TMP/t3/nongit-proj/.beads-workflow"
run_hook t3d "$TMP/t3/nongit-cwd" "$TMP/t3/home" "$TMP/t3/xdg" CLAUDE_PROJECT_DIR="$TMP/t3/nongit-proj" -- --emit-plain
assert_workflow_on t3d "3d — CLAUDE_PROJECT_DIR non-git dir .beads-workflow=on wins"

git -C "$TMP/t3/repo" worktree add -q -b feat-wt "$TMP/t3/wt"
mkdir -p "$TMP/t3/wt/nested"
run_hook t3e "$TMP/t3/wt" "$TMP/t3/home" "$TMP/t3/xdg" -- --emit-plain
assert_workflow_on t3e "3e — linked worktree inherits main checkout .beads-workflow=on"

run_hook t3f "$TMP/t3/wt/nested" "$TMP/t3/home" "$TMP/t3/xdg" -- --emit-plain
assert_workflow_on t3f "3f — linked worktree subdir inherits main checkout .beads-workflow=on"

printf 'off\n' > "$TMP/t3/wt/.beads-workflow"
run_hook t3g "$TMP/t3/wt" "$TMP/t3/home" "$TMP/t3/xdg" -- --emit-plain
assert_adhoc t3g "3g — worktree-local .beads-workflow=off overrides main checkout on"

# --- 4. BEADS_WORKFLOW env overrides .beads-workflow in both directions ---
printf 'on\n' > "$TMP/t3/repo/.beads-workflow"
run_hook t4a "$TMP/t3/repo" "$TMP/t3/home" "$TMP/t3/xdg" BEADS_WORKFLOW=off -- --emit-plain
assert_adhoc t4a "4a — BEADS_WORKFLOW=off overrides repo .beads-workflow=on"

printf 'off\n' > "$TMP/t3/repo/.beads-workflow"
run_hook t4b "$TMP/t3/repo" "$TMP/t3/home" "$TMP/t3/xdg" BEADS_WORKFLOW=on -- --emit-plain
assert_workflow_on t4b "4b — BEADS_WORKFLOW=on overrides repo .beads-workflow=off"

# --- 5. Parsing (CRLF, blank lines, mixed case) & empty-file fallthrough ---
mkdir -p "$TMP/t5/ws" "$TMP/t5/home" "$TMP/t5/xdg/beads-superpowers"
printf 'off\n' > "$TMP/t5/xdg/beads-superpowers/workflow"
printf '\n  On \r\n' > "$TMP/t5/ws/.beads-workflow"
run_hook t5a "$TMP/t5/ws" "$TMP/t5/home" "$TMP/t5/xdg" -- --emit-plain
assert_workflow_on t5a "5a — CRLF + leading blank line + mixed case parses as on"
if [ ! -s "$TMP/out/t5a/err" ]; then
  pass "5a-err — clean parse emits empty stderr"
else
  bad "5a-err — unexpected stderr: $(err_of t5a)"
fi

printf 'on\n' > "$TMP/t5/xdg/beads-superpowers/workflow"
: > "$TMP/t5/ws/.beads-workflow"
run_hook t5b "$TMP/t5/ws" "$TMP/t5/home" "$TMP/t5/xdg" -- --emit-plain
assert_workflow_on t5b "5b — empty .beads-workflow falls through to global on"
if [ ! -s "$TMP/out/t5b/err" ]; then
  pass "5b-err — empty file fallthrough emits empty stderr"
else
  bad "5b-err — unexpected stderr on empty file: $(err_of t5b)"
fi

printf '  \r\n\t  \n' > "$TMP/t5/ws/.beads-workflow"
run_hook t5c "$TMP/t5/ws" "$TMP/t5/home" "$TMP/t5/xdg" -- --emit-plain
assert_workflow_on t5c "5c — whitespace-only .beads-workflow falls through to global on"
if [ ! -s "$TMP/out/t5c/err" ]; then
  pass "5c-err — whitespace-only fallthrough emits empty stderr"
else
  bad "5c-err — unexpected stderr on whitespace-only file: $(err_of t5c)"
fi

printf 'on\n' > "$TMP/t3/repo/.beads-workflow"
: > "$TMP/t3/wt/.beads-workflow"
printf 'off\n' > "$TMP/t3/xdg/beads-superpowers/workflow"
run_hook t5d "$TMP/t3/wt" "$TMP/t3/home" "$TMP/t3/xdg" -- --emit-plain
assert_workflow_on t5d "5d — empty worktree .beads-workflow falls through to main checkout on"
if [ ! -s "$TMP/out/t5d/err" ]; then
  pass "5d-err — empty worktree fallthrough emits empty stderr"
else
  bad "5d-err — unexpected stderr on empty worktree file: $(err_of t5d)"
fi

# --- 6. Security hardening ---
mkdir -p "$TMP/t6/ws" "$TMP/t6/home" "$TMP/t6/xdg/beads-superpowers"
printf 'on\n' > "$TMP/t6/xdg/beads-superpowers/workflow"
# shellcheck disable=SC2016  # literal $(touch ...) fixture testing no-eval safety
printf '$(touch %s/pwned) SECRET_TOKEN_123\n' "$TMP" > "$TMP/t6/ws/.beads-workflow"
run_hook t6a "$TMP/t6/ws" "$TMP/t6/home" "$TMP/t6/xdg" -- --emit-plain
assert_adhoc t6a "6a — invalid/metachar .beads-workflow fails safe to off (does not fall through to global on)"
if [ ! -e "$TMP/pwned" ]; then
  pass "6a-noexec — metacharacters in .beads-workflow were not executed"
else
  bad "6a-noexec — command substitution executed!"
fi
t6a_err=$(err_of t6a)
t6a_out=$(out_of t6a)
if [[ "$t6a_err" == *".beads-workflow"* ]] && [[ "$t6a_err" != *"SECRET_TOKEN_123"* ]] && [[ "$t6a_out" != *"SECRET_TOKEN_123"* ]]; then
  pass "6a-sanitized — stderr names source and never leaks raw value"
else
  bad "6a-sanitized — stderr/stdout leak or missing source (err='$t6a_err')"
fi

# 6b: symlink pointing to real regular file containing "on"
mkdir -p "$TMP/t6/ws-sym"
printf 'on\n' > "$TMP/t6/real-on"
ln -s "$TMP/t6/real-on" "$TMP/t6/ws-sym/.beads-workflow"
run_hook t6b "$TMP/t6/ws-sym" "$TMP/t6/home" "$TMP/t6/xdg" -- --emit-plain
assert_adhoc t6b "6b — symlinked .beads-workflow pointing to regular 'on' file refused -> off"
if [[ "$(err_of t6b)" == *"symlink"* ]]; then
  pass "6b-err — symlink refusal emitted stderr warning"
else
  bad "6b-err — expected symlink warning on stderr (got: '$(err_of t6b)')"
fi

# 6c: symlinked global config file
mkdir -p "$TMP/t6/ws-gsym" "$TMP/t6/xdg-sym/beads-superpowers"
ln -s "$TMP/t6/real-on" "$TMP/t6/xdg-sym/beads-superpowers/workflow"
run_hook t6c "$TMP/t6/ws-gsym" "$TMP/t6/home" "$TMP/t6/xdg-sym" -- --emit-plain
assert_adhoc t6c "6c — symlinked global workflow config refused -> off"
if [[ "$(err_of t6c)" == *"symlink"* ]]; then
  pass "6c-err — global symlink refusal emitted stderr warning"
else
  bad "6c-err — expected symlink warning on stderr (got: '$(err_of t6c)')"
fi

# 6d: directory named .beads-workflow (non-regular file)
mkdir -p "$TMP/t6/ws-dir/.beads-workflow"
run_hook t6d "$TMP/t6/ws-dir" "$TMP/t6/home" "$TMP/t6/xdg" -- --emit-plain
assert_adhoc t6d "6d — directory named .beads-workflow refused -> off (exit 0)"
if [[ "$(err_of t6d)" == *"non-regular"* ]]; then
  pass "6d-err — directory refusal emitted non-regular stderr warning"
else
  bad "6d-err — expected non-regular warning on stderr (got: '$(err_of t6d)')"
fi

# 6e: oversized (>2 KB) .beads-workflow file
mkdir -p "$TMP/t6/ws-big"
{
  printf 'SECRET_OVERSIZE_789 '
  printf 'A%.0s' {1..2500}
  printf '\n'
} > "$TMP/t6/ws-big/.beads-workflow"
run_hook t6e "$TMP/t6/ws-big" "$TMP/t6/home" "$TMP/t6/xdg" -- --emit-plain
assert_adhoc t6e "6e — oversized (>2 KB) .beads-workflow fails safe to off"
t6e_err=$(err_of t6e)
t6e_out=$(out_of t6e)
if [[ "$t6e_err" == *".beads-workflow"* ]] && [[ "$t6e_err" != *"SECRET_OVERSIZE_789"* ]] && [[ "$t6e_out" != *"SECRET_OVERSIZE_789"* ]]; then
  pass "6e-sanitized — oversized file emits sanitized stderr without leaking content"
else
  bad "6e-sanitized — oversized file stderr/stdout bad (err='$t6e_err')"
fi

# 6f: invalid BEADS_WORKFLOW env value fails safe to off without leaking value or executing
mkdir -p "$TMP/t6/ws-env"
printf 'on\n' > "$TMP/t6/ws-env/.beads-workflow"
run_hook t6f "$TMP/t6/ws-env" "$TMP/t6/home" "$TMP/t6/xdg" "BEADS_WORKFLOW=\$(touch $TMP/pwned-env) SECRET_ENV_456" -- --emit-plain
assert_adhoc t6f "6f — invalid BEADS_WORKFLOW fails safe to off (overrides repo on)"
t6f_err=$(err_of t6f)
t6f_out=$(out_of t6f)
if [ ! -e "$TMP/pwned-env" ] && [[ "$t6f_err" == *"BEADS_WORKFLOW"* ]] && [[ "$t6f_err" != *"SECRET_ENV_456"* ]] && [[ "$t6f_out" != *"SECRET_ENV_456"* ]]; then
  pass "6f-sanitized — invalid BEADS_WORKFLOW emits sanitized stderr without exec or leak"
else
  bad "6f-sanitized — invalid BEADS_WORKFLOW check failed (err='$t6f_err')"
fi

# 6g: unreadable regular .beads-workflow (chmod 000) fails safe to off instead of falling through to global on
mkdir -p "$TMP/t6/ws-unreadable"
printf 'off\n' > "$TMP/t6/ws-unreadable/.beads-workflow"
chmod 000 "$TMP/t6/ws-unreadable/.beads-workflow"
run_hook t6g "$TMP/t6/ws-unreadable" "$TMP/t6/home" "$TMP/t6/xdg" -- --emit-plain
chmod 644 "$TMP/t6/ws-unreadable/.beads-workflow"
assert_adhoc t6g "6g — unreadable (chmod 000) .beads-workflow fails safe to off (does not fall through to global on)"
if [[ "$(err_of t6g)" == *"unreadable"* ]] && [[ "$(err_of t6g)" == *".beads-workflow"* ]]; then
  pass "6g-err — unreadable regular file emitted sanitized stderr warning"
else
  bad "6g-err — expected unreadable warning on stderr (got: '$(err_of t6g)')"
fi

# 6h: embedded NUL byte ('o\0n') rejected as invalid -> off (never collapsed to 'on')
mkdir -p "$TMP/t6/ws-nul"
printf 'o\0n\n' > "$TMP/t6/ws-nul/.beads-workflow"
run_hook t6h "$TMP/t6/ws-nul" "$TMP/t6/home" "$TMP/t6/xdg" -- --emit-plain
assert_adhoc t6h "6h — NUL-containing .beads-workflow ('o\\0n') rejected -> off"
if [[ "$(err_of t6h)" == *".beads-workflow"* ]]; then
  pass "6h-err — NUL-containing file emitted sanitized stderr warning"
else
  bad "6h-err — expected stderr warning for NUL byte (got: '$(err_of t6h)')"
fi

# 6i: >= 1024 B leading whitespace + trailing token rejected (>1024 B cap, never falls through to global on)
mkdir -p "$TMP/t6/ws-padbig"
{
  printf ' %.0s' {1..1100}
  printf 'on\n'
} > "$TMP/t6/ws-padbig/.beads-workflow"
run_hook t6i "$TMP/t6/ws-padbig" "$TMP/t6/home" "$TMP/t6/xdg" -- --emit-plain
assert_adhoc t6i "6i — >1024 B leading-whitespace .beads-workflow fails safe to off (no fallthrough to global on)"
if [[ "$(err_of t6i)" == *".beads-workflow"* ]]; then
  pass "6i-err — >1024 B padded file emitted sanitized stderr warning"
else
  bad "6i-err — expected stderr warning for >1024 B padded file (got: '$(err_of t6i)')"
fi

# 6j: bare repo with linked worktree must NOT read .beads-workflow from parent directory above the bare repo
mkdir -p "$TMP/t6/bare-parent" "$TMP/t6/bare-seed" "$TMP/t6/bare-xdg"
git -C "$TMP/t6/bare-seed" init -q -b main
git -C "$TMP/t6/bare-seed" config user.email "test@example.com"
git -C "$TMP/t6/bare-seed" config user.name "Test"
printf 'x\n' > "$TMP/t6/bare-seed/f"
git -C "$TMP/t6/bare-seed" add f
git -C "$TMP/t6/bare-seed" commit -q -m "seed"
git clone -q --bare "$TMP/t6/bare-seed" "$TMP/t6/bare-parent/repo.git"
git -C "$TMP/t6/bare-parent/repo.git" worktree add -q -b wt-bare "$TMP/t6/bare-wt"
printf 'on\n' > "$TMP/t6/bare-parent/.beads-workflow"
run_hook t6j "$TMP/t6/bare-wt" "$TMP/t6/home" "$TMP/t6/bare-xdg" -- --emit-plain
assert_adhoc t6j "6j — bare-repo linked worktree does not walk up into bare repo parent dir"

# 6k: exported CDPATH does not corrupt main_root discovery in linked worktree
mkdir -p "$TMP/t6/cdpath-trap" "$TMP/t6/cdpath-xdg"
printf 'on\n' > "$TMP/t3/repo/.beads-workflow"
rm -f "$TMP/t3/wt/.beads-workflow"
run_hook t6k "$TMP/t3/wt" "$TMP/t6/home" "$TMP/t6/cdpath-xdg" CDPATH="$TMP/t6/cdpath-trap" -- --emit-plain
assert_workflow_on t6k "6k — exported CDPATH does not break linked-worktree inheritance"

# --- 7. Non-git dir + broken PATH=/nonexistent + unset XDG_CONFIG_HOME ---
mkdir -p "$TMP/t7/ws" "$TMP/t7/home"
d7="$TMP/out/t7"
mkdir -p "$d7"
(
  cd "$TMP/t7/ws" || exit 99
  printf '{"session_id":"wt-t7","source":"startup"}' \
    | env -i HOME="$TMP/t7/home" PATH=/nonexistent CLAUDE_PLUGIN_ROOT=/x XDG_RUNTIME_DIR="$TMP/run" \
        /bin/bash "$HOOK" >"$d7/out" 2>"$d7/err"
)
rc7=$?
if [ "$rc7" -eq 0 ] && jq -e '.hookSpecificOutput.additionalContext | contains("\"workflow on\"")' "$d7/out" >/dev/null 2>&1; then
  pass "7 — non-git dir + PATH=/nonexistent + unset XDG_CONFIG_HOME exits 0 with valid ad-hoc JSON"
else
  bad "7 — broken-PATH non-git run failed (rc=$rc7, out='$(cat "$d7/out")', err='$(cat "$d7/err")')"
fi

# --- 8. All 4 output dialects in ad-hoc mode ---
mkdir -p "$TMP/t8/ws" "$TMP/t8/home" "$TMP/t8/xdg"
run_hook t8-plain "$TMP/t8/ws" "$TMP/t8/home" "$TMP/t8/xdg" -- --emit-plain
if [ "$(rc_of t8-plain)" = "0" ] && [ ! -s "$TMP/out/t8-plain/err" ] \
   && [[ "$(out_of t8-plain)" == "<EXTREMELY_IMPORTANT>"* ]] \
   && [[ "$(tail -n 1 "$TMP/out/t8-plain/out")" == "</EXTREMELY_IMPORTANT>" ]] \
   && [[ "$(out_of t8-plain)" != *"hookSpecificOutput"* ]]; then
  pass "8a — --emit-plain dialect in ad-hoc mode"
else
  bad "8a — --emit-plain dialect malformed"
fi

run_hook t8-claude "$TMP/t8/ws" "$TMP/t8/home" "$TMP/t8/xdg" CLAUDE_PLUGIN_ROOT=/x
if [ "$(rc_of t8-claude)" = "0" ] && jq -e '.hookSpecificOutput.hookEventName == "SessionStart" and (.hookSpecificOutput.additionalContext | contains("\"workflow on\""))' "$TMP/out/t8-claude/out" >/dev/null 2>&1; then
  pass "8b — Claude dialect in ad-hoc mode"
else
  bad "8b — Claude dialect malformed: $(out_of t8-claude)"
fi

run_hook t8-claude-proj "$TMP/t8/ws" "$TMP/t8/home" "$TMP/t8/xdg" CLAUDE_PROJECT_DIR="$TMP/t8/ws"
if [ "$(rc_of t8-claude-proj)" = "0" ] && jq -e '.hookSpecificOutput.hookEventName == "SessionStart" and (.hookSpecificOutput.additionalContext | contains("\"workflow on\""))' "$TMP/out/t8-claude-proj/out" >/dev/null 2>&1; then
  pass "8b2 — CLAUDE_PROJECT_DIR-only dialect in ad-hoc mode"
else
  bad "8b2 — CLAUDE_PROJECT_DIR-only dialect malformed: $(out_of t8-claude-proj)"
fi

run_hook t8-codex "$TMP/t8/ws" "$TMP/t8/home" "$TMP/t8/xdg" CODEX_PLUGIN_ROOT=/x
if [ "$(rc_of t8-codex)" = "0" ] && jq -e '.hookSpecificOutput.hookEventName == "SessionStart" and (.hookSpecificOutput.additionalContext | contains("\"workflow on\""))' "$TMP/out/t8-codex/out" >/dev/null 2>&1; then
  pass "8c — Codex dialect in ad-hoc mode"
else
  bad "8c — Codex dialect malformed: $(out_of t8-codex)"
fi

run_hook t8-cursor "$TMP/t8/ws" "$TMP/t8/home" "$TMP/t8/xdg" CURSOR_PLUGIN_ROOT=/x
if [ "$(rc_of t8-cursor)" = "0" ] && jq -e '.additional_context | contains("\"workflow on\"")' "$TMP/out/t8-cursor/out" >/dev/null 2>&1; then
  pass "8d — Cursor dialect in ad-hoc mode"
else
  bad "8d — Cursor dialect malformed: $(out_of t8-cursor)"
fi

run_hook t8-copilot "$TMP/t8/ws" "$TMP/t8/home" "$TMP/t8/xdg" CLAUDE_PLUGIN_ROOT=/x COPILOT_CLI=1
if [ "$(rc_of t8-copilot)" = "0" ] && jq -e '(.additionalContext | contains("\"workflow on\"")) and (.hookSpecificOutput == null)' "$TMP/out/t8-copilot/out" >/dev/null 2>&1; then
  pass "8e — Copilot CLI overrides CLAUDE_PLUGIN_ROOT in ad-hoc mode"
else
  bad "8e — Copilot dialect malformed: $(out_of t8-copilot)"
fi

run_hook t8-generic "$TMP/t8/ws" "$TMP/t8/home" "$TMP/t8/xdg"
if [ "$(rc_of t8-generic)" = "0" ] && jq -e '.additionalContext | contains("\"workflow on\"")' "$TMP/out/t8-generic/out" >/dev/null 2>&1; then
  pass "8f — Generic dialect in ad-hoc mode"
else
  bad "8f — Generic dialect malformed: $(out_of t8-generic)"
fi

# --- 9. 60s dedup marker in ad-hoc mode ---
mkdir -p "$TMP/t9/ws" "$TMP/t9/home" "$TMP/t9/xdg"
t9_j1_rc=0
t9_j1=$(cd "$TMP/t9/ws" && printf '{"session_id":"adhoc-dedup-j","source":"startup"}' \
  | env -i HOME="$TMP/t9/home" XDG_CONFIG_HOME="$TMP/t9/xdg" PATH="/usr/bin:/bin:$PATH" XDG_RUNTIME_DIR="$TMP/run" CLAUDE_PLUGIN_ROOT=/x bash "$HOOK" 2>/dev/null) || t9_j1_rc=$?
t9_j2_rc=0
t9_j2=$(cd "$TMP/t9/ws" && printf '{"session_id":"adhoc-dedup-j","source":"startup"}' \
  | env -i HOME="$TMP/t9/home" XDG_CONFIG_HOME="$TMP/t9/xdg" PATH="/usr/bin:/bin:$PATH" XDG_RUNTIME_DIR="$TMP/run" CLAUDE_PLUGIN_ROOT=/x bash "$HOOK" 2>/dev/null) || t9_j2_rc=$?
if [ "$t9_j1_rc" -eq 0 ] && [ "$t9_j2_rc" -eq 0 ] \
   && printf '%s' "$t9_j1" | jq -e '.hookSpecificOutput.additionalContext | contains("\"workflow on\"")' >/dev/null 2>&1 \
   && [ "$t9_j2" = "{}" ]; then
  pass "9a — 60s dedup marker suppresses duplicate JSON event in ad-hoc mode"
else
  bad "9a — JSON dedup failed (rc1=$t9_j1_rc rc2=$t9_j2_rc j2='$t9_j2')"
fi

t9_p1=$(cd "$TMP/t9/ws" && printf '{"session_id":"adhoc-dedup-p","source":"startup"}' \
  | env -i HOME="$TMP/t9/home" XDG_CONFIG_HOME="$TMP/t9/xdg" PATH="/usr/bin:/bin:$PATH" XDG_RUNTIME_DIR="$TMP/run" bash "$HOOK" --emit-plain 2>/dev/null)
t9_p2_rc=0
t9_p2=$(cd "$TMP/t9/ws" && printf '{"session_id":"adhoc-dedup-p","source":"startup"}' \
  | env -i HOME="$TMP/t9/home" XDG_CONFIG_HOME="$TMP/t9/xdg" PATH="/usr/bin:/bin:$PATH" XDG_RUNTIME_DIR="$TMP/run" bash "$HOOK" --emit-plain 2>/dev/null) || t9_p2_rc=$?
if [[ "$t9_p1" == *'"workflow on"'* ]] && [ "$t9_p2_rc" -eq 0 ] && [ -z "$t9_p2" ]; then
  pass "9b — 60s dedup marker suppresses duplicate --emit-plain event in ad-hoc mode"
else
  bad "9b — plain dedup failed (rc=$t9_p2_rc, p2='$t9_p2')"
fi

# --- 10. Workflow-on includes "workflow off" and "/clear" ---
mkdir -p "$TMP/t10/ws" "$TMP/t10/home" "$TMP/t10/xdg"
run_hook t10 "$TMP/t10/ws" "$TMP/t10/home" "$TMP/t10/xdg" BEADS_WORKFLOW=on -- --emit-plain
assert_workflow_on t10 "10a — BEADS_WORKFLOW=on activates workflow mode"
t10_out=$(out_of t10)
if [[ "$t10_out" == *'"workflow off"'* ]] && [[ "$t10_out" == *'/clear'* ]] && [[ "$t10_out" == *"git rev-parse --git-path info/exclude"* ]]; then
  pass "10b — workflow-on output includes \"workflow off\", /clear, and git-path exclude"
else
  bad "10b — workflow-on output missing \"workflow off\", /clear, or git-path exclude"
fi

exit "$fail"
