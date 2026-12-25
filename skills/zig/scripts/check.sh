#!/usr/bin/env bash
# check.sh: validate a Zig project. Fails when `zig fmt --check` or
# `zig build test` fails. Also lists uses of APIs whose behaviour changed
# without a compile error; those are warnings and never change the exit status.
#
# Usage: check.sh [PROJECT_DIR]     (default: current directory)
# Exit:  0 passed, 1 a check failed, 2 the check could not run.

set -uo pipefail

dir=${1:-.}
cd "$dir" 2>/dev/null || { printf 'check: cannot enter %s\n' "$dir" >&2; exit 2; }
command -v zig >/dev/null 2>&1 || { printf 'check: zig not found on PATH\n' >&2; exit 2; }

status=0
printf 'check: zig %s in %s\n' "$(zig version)" "$PWD"

# 1. Formatting.
if out=$(zig fmt --check --exclude .zig-cache --exclude zig-cache --exclude zig-out . 2>&1); then
	printf 'check: fmt ok\n'
else
	printf 'check: FAIL zig fmt --check (run `zig fmt .`):\n%s\n' "$out"
	status=1
fi

# 2. Tests.
if [ -f build.zig ]; then
	if zig build test --summary all; then
		printf 'check: build test ok\n'
	else
		printf 'check: FAIL zig build test\n'
		status=1
	fi
else
	printf 'check: no build.zig here, skipped zig build test\n'
fi

# 3. Warnings: calls that compile on Zig 0.17 but may not mean what they did
# before. A text search cannot tell whether a use is correct, so read each one.
warn() { # warn PATTERN MESSAGE
	local hits
	hits=$(grep -rnE --include='*.zig' --exclude-dir=.zig-cache --exclude-dir=zig-cache \
		--exclude-dir=zig-out -e "$1" . 2>/dev/null) || return 0
	printf 'check: warning: %s\n%s\n' "$2" "$hits"
}
warn 'containsAtLeastScalar' \
	'containsAtLeastScalar is (T, list, element, minimum) since 0.17; the old order still compiles:'
warn '@bitCast.*(\[[0-9A-Za-z_.]+\][A-Za-z@]|@Vector)|(\[[0-9A-Za-z_.]+\][A-Za-z@]|@Vector).*@bitCast' \
	'@bitCast on an array or vector packs elements from bit 0 since 0.17; results differ on big-endian targets:'
warn '@hasDecl' \
	'@hasDecl is true only for pub declarations since 0.17, even inside the same file:'
warn 'mem\.(eql|findDiff)\((f16|f32|f64|f80|f128|c_longdouble),' \
	'mem.eql and mem.findDiff compare floats by value since 0.17, so NaN never equals NaN:'

if [ "$status" -eq 0 ]; then printf 'check: passed\n'; else printf 'check: failed\n'; fi
exit "$status"
