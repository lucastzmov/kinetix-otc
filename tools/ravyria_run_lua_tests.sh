#!/usr/bin/env bash
# Ravyria: runs the suites of tests/lua inside the client on Linux, each one in its own copy of the client, with its own
# settings and its own virtual screen (xvfb). The Windows runner is tools/run_lua_tests.ps1.
# Usage: tools/ravyria_run_lua_tests.sh [-b otclient] [-j jobs] [-o folder of the logs] [suite...]
# Without suites it runs the ones of tests/lua/ravyria_ci_suites.txt, which pass without the files of data/things.
set -uo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
binary="$root/otclient"
jobs="$(nproc)"
out="$root/build/lua-tests"
while getopts "b:j:o:" option; do
    case "$option" in
        b) binary="$(realpath "$OPTARG")" ;;
        j) jobs="$OPTARG" ;;
        o) mkdir -p "$OPTARG"; out="$(realpath "$OPTARG")" ;;
        *) exit 2 ;;
    esac
done
shift $((OPTIND - 1))
[ -x "$binary" ] || { echo "client not found: $binary"; exit 2; }
mkdir -p "$out"

if [ $# -eq 0 ]; then
    mapfile -t suites < <(sed 's/#.*//' "$root/tests/lua/ravyria_ci_suites.txt" | awk 'NF { print $1 }')
else
    suites=("$@")
fi

run_suite() {
    local suite="$1" work result
    [ -d "$root/tests/lua/$suite" ] || { echo "FAIL $suite: no such suite"; return 1; }
    work="$(mktemp -d)"
    mkdir -p "$work/client/records" "$work/client/tests" "$work/home"
    cp -a "$root"/{data,modules,mods,init.lua,otclientrc.lua,config.ini,cacert.pem,meta.lua} "$work/client/"
    cp -a "$root/tests/lua" "$work/client/tests/"
    cp "$binary" "$work/client/otclient"
    # no test talks to the server
    sed -i 's#https://ravyria\.com\.br#http://127.0.0.1:9#g' "$work/client/init.lua"
    mkdir -p "$work/client/mods/zz_lua_tests"
    find "$root/tests/lua/$suite" -type f -name 'zz_lua_tests*' -exec cp {} "$work/client/mods/zz_lua_tests/" \;
    if compgen -G "$work/client/mods/zz_lua_tests/*.html" > /dev/null; then
        mkdir -p "$work/client/modules/zz_lua_tests"
        cp "$work"/client/mods/zz_lua_tests/*.html "$work/client/modules/zz_lua_tests/"
    fi

    (cd "$work/client" && HOME="$work/home" XDG_RUNTIME_DIR="$work/home" LIBGL_ALWAYS_SOFTWARE=1 ALSOFT_DRIVERS=null \
        timeout -k 5 120 xvfb-run -a -s "-screen 0 1920x1080x24" ./otclient > "$out/$suite.out" 2>&1 < /dev/null)
    cp "$work/client/otclient.log" "$out/$suite.log" 2> /dev/null || : > "$out/$suite.log"
    rm -rf "$work"

    result="$(grep -a "LUATEST SUMMARY" "$out/$suite.log" | tail -n 1 | sed 's/.*SUMMARY //')"
    if [[ "$result" == *"failed=0"* ]]; then
        echo "ok   $suite: $result"
        return 0
    fi
    echo "FAIL $suite: ${result:-did not finish}"
    grep -a "LUATEST FAIL" "$out/$suite.log" | sed 's/.*LUATEST FAIL/       /'
    return 1
}
export -f run_suite
export root binary out

list="$(mktemp)"
printf '%s\n' "${suites[@]}" | xargs -P "$jobs" -I{} bash -c 'run_suite "$1" || echo "$1" >> "$2"' _ {} "$list"
# with the computer busy the steps of a suite may come too early: what failed runs once more, alone
failed=()
while read -r suite; do
    echo "again, alone: $suite"
    run_suite "$suite" || failed+=("$suite")
done < "$list"
rm -f "$list"
if [ "${#failed[@]}" -gt 0 ]; then
    echo "${#failed[@]} of ${#suites[@]} suites failed: ${failed[*]} (logs in $out)"
    exit 1
fi
echo "${#suites[@]} suites passed"
