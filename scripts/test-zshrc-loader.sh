#!/usr/bin/env bash
# Tests the ~/.config/zsh.d loader in configs/zshrc, in zsh and in bash (the zshrc can be sourced from
# either), with a throwaway HOME and a clean environment (system find, no inherited functions).
# Run: bash scripts/test-zshrc-loader.sh
set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d "${TMPDIR:-/tmp}/zshrc-loader-test.XXXXXX")"
trap 'rm -rf "$T"' EXIT
# The loader block: from its comment to the `fi` that closes it.
sed -n '/^# Drop-in snippets/,/^fi$/p' "$HERE/configs/zshrc" > "$T/loader.sh"
pass=0; fail=0
check() { if [[ "$2" == "$3" ]]; then echo "PASS $1"; pass=$((pass+1)); else echo "FAIL $1: got [$2], want [$3]"; fail=$((fail+1)); fi; }
# Source the loader in a clean <shell> with HOME=<home>, then run <after> in the same shell. Paths go in
# through the environment, never into the shell source, so any TMPDIR works.
run() { # <home> <shell> [after]
    # env -i drops PATH before it looks up the shell, so resolve it here (a Homebrew or CI zsh lives
    # outside /usr/bin:/bin); the shell itself still runs with the system PATH and so the system find.
    local shell; shell="$(command -v "$2")" || { echo "no $2 on PATH"; return; }
    env -i HOME="$1" PATH=/usr/bin:/bin LOADER="$T/loader.sh" AFTER="${3:-}" "$shell" -c '. "$LOADER"; echo "rc=$?"; eval "$AFTER"' 2>&1 \
        | tr '\n' ' ' | sed 's/ $//'
}

# TEST_SHELLS: the shells to test (default zsh and bash), e.g. a Homebrew zsh by its name on PATH.
for sh in ${TEST_SHELLS:-zsh bash}; do
    H="$T/$sh"
    mkdir -p "$H/missing" "$H/empty/.config/zsh.d" "$H/full/.config/zsh.d/dir.zsh" "$H/full/.config/zsh.d/nested"
    check "$sh: no zsh.d folder: silent" "$(run "$H/missing" $sh)" "rc=0"
    check "$sh: empty zsh.d: silent" "$(run "$H/empty" $sh)" "rc=0"
    D="$H/full/.config/zsh.d"
    echo 'echo a' > "$D/a.zsh"; echo 'echo b' > "$D/b.zsh"
    echo 'echo spaced' > "$D/c with space.zsh"
    echo 'echo NOT-ZSH' > "$D/d.txt"
    echo 'echo NESTED' > "$D/nested/n.zsh"
    check "$sh: sources .zsh files in name order, names with spaces too; skips other files, directories and subfolders" \
        "$(run "$H/full" $sh)" "a b spaced rc=0"
    # Snippets must run in this shell, not a child: what they set is still there afterwards.
    printf 'SNIPPET_VAR=set-by-snippet\nalias snippet_alias="echo alias-works"\n' > "$D/e.zsh"
    check "$sh: snippets run in the current shell (a variable and an alias survive)" \
        "$(run "$H/full" $sh 'echo "var=${SNIPPET_VAR:-unset}"; alias snippet_alias >/dev/null 2>&1 && echo alias=set || echo alias=unset')" \
        "a b spaced rc=0 var=set-by-snippet alias=set"
done
echo "passed $pass, failed $fail"; [[ $fail == 0 ]]
