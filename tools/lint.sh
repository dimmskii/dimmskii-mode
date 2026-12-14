#!/bin/bash
# Lints every resource (or the ones named): luac5.1 syntax, then luacheck with MTA's client or server
# globals (tools/luacheck/mta-*.txt: the pinned SA:O API stubs plus the functions its luadefs register) plus each resource's own
# globals (anything a file of it assigns at top level). Needs lua5.1 and lua-check (docs/setup.md).
# Usage: tools/lint.sh [resource ...]
set -uo pipefail
HERE="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
EVENT_VARS="source client root resourceRoot localPlayer resource sourceResource sourceResourceRoot exports eventName this guiRoot sourceTimer"
status=0
cd "$ROOT"
"$HERE/sync-libs.sh" --check || status=1
# Shared code is a service's exports (docs/libraries.md): nothing runs another resource's source.
grep -rn --include=*.lua -E '\bloadstring\(' dimmskii-* | sed 's/^/loadstring (use a service export instead): /' | grep . && status=1
# Data maps hold data, no comments: the Map Editor drops them on save. Something kept for later is an
# element switched off (enabled="false", with a note). Only the converter's one-line type headers.
for map in "[data]"/*/*.map; do
    grep -n "<!--" "$map" | grep -vE '^[0-9]+:\s*<!--[^<>]*-->\s*$' | sed "s|^|$map: a comment (the editor drops it; use enabled=\"false\" and a note): |" | grep . && status=1
done
resources=("$@")
[[ ${#resources[@]} -eq 0 ]] && resources=($(ls -d dimmskii-*/ | tr -d /))
for res in "${resources[@]}"; do
    mapfile -d '' files < <(find "$res" -name '*.lua' -print0)
    for f in "${files[@]}"; do luac5.1 -p "$f" || status=1; done
    # The resource's own globals: top-level assignments in any of its files.
    own=$(for f in "${files[@]}"; do luac5.1 -p -l "$f" 2>/dev/null | awk '/SETGLOBAL/ {print $NF}'; done | sort -u | tr '\n' ' ')
    for f in "${files[@]}"; do
        # Client, server or shared, as the resource's meta.xml loads it (server if it isn't listed).
        type=$(grep -oE "<script[^>]*src=\"${f#$res/}\"[^>]*>" "$res/meta.xml" | grep -oE 'type="[a-z]+"' | head -1 | cut -d'"' -f2)
        # Map Editor scripts (edf/, and its source in dimmskii-lib) aren't in meta.xml: the editor runs them on
        # the client. dimmskii-lib's modules not in its meta.xml (offline tools' only) are checked as shared.
        [[ -z "$type" && ( "$f" == */edf/* || "$f" == */edf_lines_client.lua ) ]] && type=client
        [[ -z "$type" && "$f" == dimmskii-lib/lib/* ]] && type=shared
        case "$type" in
            client) mta=$(tr '\n' ' ' < "$HERE/luacheck/mta-client.txt") ;;
            shared) mta=$(cat "$HERE"/luacheck/mta-*.txt | sort -u | tr '\n' ' ') ;;
            *) mta=$(tr '\n' ' ' < "$HERE/luacheck/mta-server.txt") ;;
        esac
        out=$(luacheck --std lua51 --no-max-line-length --no-unused-args --no-self --codes \
            --read-globals $mta $EVENT_VARS --globals $own -- "$f" 2>&1)
        if [[ $? -ne 0 ]]; then echo "$out" | grep -E '^\s+\S+:[0-9]+:[0-9]+' ; status=1; fi
    done
done
exit $status
