#!/bin/bash
set -euo pipefail

# Run as root in a disposable container with a tmpfs mounted at /data.
grep -q ' /data .* - tmpfs ' /proc/self/mountinfo
test "$(id -u)" -eq 0
hook=${HOOK_PATH:-/hooks/entrypoint-pre.d/20_perms_check.sh}
failures=0

run_case() {
	local name=$1 mode=$2 force=$3 owner=$4 full=$5 parent_mode=${6:-755} output actual
	rm -rf /data/cache/cache
	mkdir -p /data/cache/cache
	chown root:root /data/cache
	chmod "$parent_mode" /data/cache
	chmod 777 /data/cache/cache
	printf 'fixture\n' > /data/cache/cache/item
	chmod "$mode" /data/cache/cache/item
	output=$(WEBUSER=www-data FORCE_PERMS_CHECK="$force" bash -e "$hook") || {
		printf 'FAIL %s: hook exited nonzero\n%s\n' "$name" "$output"
		failures=$((failures + 1))
		return
	}
	actual=$(stat -c '%U' /data/cache/cache/item)
	if [[ "$actual" != "$owner" ]]; then
		printf 'FAIL %s: owner %s, expected %s\n%s\n' "$name" "$actual" "$owner" "$output"
		failures=$((failures + 1))
		return
	fi
	if [[ "$output" == *'Doing full checking'* ]]; then
		actual=true
	else
		actual=false
	fi
	if [[ "$actual" != "$full" ]]; then
		printf 'FAIL %s: full check %s, expected %s\n' "$name" "$actual" "$full"
		failures=$((failures + 1))
		return
	fi
	su -s /bin/sh www-data -c 'test -r /data/cache/cache/item && test -w /data/cache/cache/item'
	printf 'PASS %s\n' "$name"
}

for shell in /usr/sbin/nologin /bin/sh; do
	usermod -s "$shell" www-data
	run_case "$shell: accessible cache keeps ownership" 666 false root false
	run_case "$shell: inaccessible cache is repaired" 600 false www-data true
	run_case "$shell: forced check repairs accessible cache" 666 true www-data true
	run_case "$shell: inaccessible ancestor is repaired" 666 false www-data true 700
done
test "$failures" -eq 0
