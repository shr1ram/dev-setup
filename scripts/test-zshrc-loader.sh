#!/usr/bin/env bash
# Tests the ~/.config/zsh.d loader in configs/zshrc, in zsh and in bash (the zshrc can be sourced from
# either), with a throwaway HOME. Run: bash scripts/test-zshrc-loader.sh
set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d "${TMPDIR:-/tmp}/zshrc-loader-test.XXXXXX")"
# The loader block: from its comment to the `fi` that closes it.
sed -n '/^# Drop-in snippets/,/^fi$/p' "$HERE/configs/zshrc" > "$T/loader.sh"
pass=0; fail=0
check() { if [[ "$2" == "$3" ]]; then echo "PASS $1"; pass=$((pass+1)); else echo "FAIL $1: got [$2], want [$3]"; fail=$((fail+1)); fi; }
run() { HOME="$1" "$2" -c ". '$T/loader.sh'; echo rc=\$?" 2>&1 | tr '\n' ' ' | sed 's/ $//'; }

for sh in zsh bash; do
    H="$T/$sh"
    mkdir -p "$H/missing" "$H/empty/.config/zsh.d" "$H/full/.config/zsh.d/dir.zsh"
    check "$sh: no zsh.d folder: silent" "$(run "$H/missing" $sh)" "rc=0"
    check "$sh: empty zsh.d: silent" "$(run "$H/empty" $sh)" "rc=0"
    D="$H/full/.config/zsh.d"
    echo 'echo a' > "$D/a.zsh"; echo 'echo b' > "$D/b.zsh"
    echo 'echo spaced' > "$D/c with space.zsh"
    echo 'echo NOT-ZSH' > "$D/d.txt"
    check "$sh: sources .zsh files in name order, names with spaces too; skips other files and directories" \
        "$(run "$H/full" $sh)" "a b spaced rc=0"
done
echo "passed $pass, failed $fail"; [[ $fail == 0 ]]
