#!/usr/bin/env bash
#
# Tests the opt-in Coral USB /dev/coral symlink passthrough (issue #50).
#
# No Proxmox host is needed. install.sh is loaded without running main, and
# FRIGATE_LXC_CONF points the mount writer at a temp config file.
#
# Run: bash tests/test_coral_symlink.sh

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

PASSED=0
FAILED=0
check() {
    local description="$1" expected="$2" actual="$3"
    if [ "$expected" = "$actual" ]; then
        echo "  ok    $description"
        PASSED=$((PASSED + 1))
    else
        echo "  FAIL  $description"
        echo "        expected: $(printf '%q' "$expected")"
        echo "        actual:   $(printf '%q' "$actual")"
        FAILED=$((FAILED + 1))
    fi
}

# Load the functions of install.sh without running it. Written to a temp file
# first because bash 3.2 on macOS cannot source from process substitution.
INST_UNDER_TEST="$WORK/install-under-test.sh"
sed 's/^main "\$@"$//' "$ROOT/install.sh" > "$INST_UNDER_TEST"
source "$INST_UNDER_TEST" > /dev/null
# install.sh enables strict mode when sourced; relax it here.
set +eu

echo "Coral USB /dev/coral symlink passthrough (opt-in, issue #50)"

DRY_RUN=false
CT_ID=100
DETECTED_CORAL=USB
REBOOT_REQUIRED=false
LOG_FILE="$WORK/install.log"
: > "$LOG_FILE"
FRIGATE_LXC_CONF="$WORK/100.conf"
: > "$FRIGATE_LXC_CONF"

configure_coral_usb_symlink_passthrough > /dev/null

check "mount entry is written for a USB Coral" \
    "1" "$(grep -cFx 'lxc.mount.entry: /dev/coral dev/coral none bind,optional,create=file' "$FRIGATE_LXC_CONF")"

configure_coral_usb_symlink_passthrough > /dev/null

check "running it again does not duplicate the mount entry" \
    "1" "$(grep -cFx 'lxc.mount.entry: /dev/coral dev/coral none bind,optional,create=file' "$FRIGATE_LXC_CONF")"

# Without a USB Coral the function stays out of the config entirely.
DETECTED_CORAL=none
FRIGATE_LXC_CONF="$WORK/101.conf"
: > "$FRIGATE_LXC_CONF"

configure_coral_usb_symlink_passthrough > /dev/null

check "no mount entry is written without a USB Coral" \
    "0" "$(grep -c 'dev/coral' "$FRIGATE_LXC_CONF" || true)"

# The flag is accepted by option parsing and shows in help.
help_out="$(bash "$ROOT/install.sh" --coral-symlink --help 2>&1)"
help_status=$?
check "--coral-symlink --help exits cleanly" "0" "$help_status"
check "help text documents --coral-symlink" \
    "yes" "$(grep -q -- '--coral-symlink' <<< "$help_out" && echo yes || echo no)"

echo
echo "Passed: $PASSED  Failed: $FAILED"
[ "$FAILED" -eq 0 ]
