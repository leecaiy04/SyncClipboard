#!/usr/bin/env bash
set -euo pipefail

test "$(getconf GNU_LIBC_VERSION)" = 'glibc 2.28'
test "$(dpkg --print-architecture)" = amd64
getconf GNU_LIBC_VERSION
dpkg --version | sed -n '1p'
apt-get -o Acquire::Check-Valid-Until=false update
apt-get install -y --no-install-recommends /artifacts/SyncClipboard-3.3.5-UOS20-amd64.deb
test "$(dpkg-query -W -f='${Status}' syncclipboard)" = 'install ok installed'
desktop-file-validate /usr/share/applications/xyz.jericx.desktop.syncclipboard.desktop
test -s /usr/lib/syncclipboard/xyz.jericx.desktop.syncclipboard.desktop
grep -Fxq 'TryExec=/usr/lib/syncclipboard/SyncClipboard.Desktop.Default' \
    /usr/lib/syncclipboard/xyz.jericx.desktop.syncclipboard.desktop
test -x /usr/bin/syncclipboard
test -x /usr/bin/syncclipboard-history
test -s /usr/share/icons/hicolor/scalable/apps/xyz.jericx.desktop.syncclipboard.svg

versions() {
    readelf --version-info --wide "$1" | awk '
        /^Version needs section/ { needed=1; next }
        /^Version .* section/ { needed=0 }
        needed { for (i=1; i<NF; i++) if ($i=="Name:" && $(i+1) ~ /^(GLIBC_|GLIBCXX_|CXXABI_)/) print $(i+1) }
    ' | sort -Vu
}
libstdcxx=$(readlink -f /usr/lib/x86_64-linux-gnu/libstdc++.so.6)
cpp_versions=$(objdump -T "$libstdcxx" | awk '{for(i=1;i<=NF;i++) if ($i ~ /^(GLIBCXX_|CXXABI_)/) print $i}' | sort -u)
printf '\nELF ABI requirements:\n'
abi_failed=0
while IFS= read -r -d '' binary; do
    if ! readelf -h "$binary" >/dev/null 2>&1; then
        continue
    fi
    required=$(versions "$binary")
    printf '%s: %s\n' "${binary##*/}" "$(tr '\n' ' ' <<< "$required")"
    while IFS= read -r version; do
        case "$version" in
            GLIBC_[0-9]*) dpkg --compare-versions "${version#GLIBC_}" le 2.28 || abi_failed=1 ;;
            GLIBC_*) echo "Unexpected glibc requirement: $version" >&2; exit 1 ;;
            GLIBCXX_*|CXXABI_*) grep -Fxq "$version" <<< "$cpp_versions" || abi_failed=1 ;;
        esac
    done <<< "$required"
    if ! dependencies=$(ldd "$binary" 2>&1) || grep -q 'not found' <<< "$dependencies"; then
        printf '%s\n' "$dependencies" >&2
        abi_failed=1
    fi
done < <(find /usr/lib/syncclipboard -type f -print0)
test "$abi_failed" -eq 0
for hook in /usr/lib/syncclipboard/libuiohook{,-xrecord}.so; do
    dependencies=$(ldd -r "$hook" 2>&1)
    if grep -E 'not found|undefined symbol' <<< "$dependencies"; then
        exit 1
    fi
done
echo 'PASS: package installs, desktop assets are present, ELF ABI and linker checks passed.'

useradd -m smoke
runuser -u smoke -- dbus-run-session -- xvfb-run -a bash -euo pipefail -c '
    syncclipboard &
    app=$!
    trap "kill $app 2>/dev/null || true; wait $app 2>/dev/null || true" EXIT
    for attempt in {1..30}; do
        kill -0 "$app"
        if xwininfo -root -tree | grep -i syncclipboard; then
            echo "PASS: SyncClipboard created an X11 window."
            exit 0
        fi
        sleep 1
    done
    xwininfo -root -tree
    exit 1
'
echo 'Not tested: UOS hardware, kernel 4.19, DDE tray, Chinese text/image clipboard, account sync.'
