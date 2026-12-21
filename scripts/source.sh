#!/usr/bin/env bash
# Fetch the kernel source tree.

set -euo pipefail
# shellcheck source=scripts/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

WORKSPACE=${WORKSPACE:?WORKSPACE must be set}
KERNEL_DIR="${WORKSPACE}/android-kernel"

group "Cloning kernel source"
info "${KERNEL_SOURCE} @ ${KERNEL_SOURCE_BRANCH}"

ref_exists "$KERNEL_SOURCE" "$KERNEL_SOURCE_BRANCH" \
	|| die "branch/tag '${KERNEL_SOURCE_BRANCH}' does not exist in ${KERNEL_SOURCE}"

git_clone_ref "$KERNEL_SOURCE" "$KERNEL_SOURCE_BRANCH" "$KERNEL_DIR" true

KVER=$(kernel_version "$KERNEL_DIR") \
	|| die "could not read VERSION/PATCHLEVEL from ${KERNEL_DIR}/Makefile -- is this a kernel tree?"
COMMIT_SHA=$(git -C "$KERNEL_DIR" rev-parse --short HEAD 2>/dev/null || echo "unknown")

export_env KERNEL_VERSION "$KVER"
export_env KERNEL_DIR "$KERNEL_DIR"
export_env KERNEL_COMMIT_SHA "$COMMIT_SHA"
ok "kernel source ready (Linux ${KVER}, commit ${COMMIT_SHA})"
summary "| Kernel | \`${KERNEL_SOURCE##*/}\` @ \`${KERNEL_SOURCE_BRANCH}\` (\`${COMMIT_SHA}\`, Linux ${KVER}) |"
endgroup

# OPPO/OnePlus kernel trees keep OPLUS code (touchpanel, charger, sensors,
# secureguard, oplus_performance, ...) in a separate repo and symlink into it
# with targets like ../../vendor/oplus/... resolved relative to the kernel repo
# root, so the modules repo's vendor/ directory must sit next to the kernel tree
# inside WORKSPACE.
if [ -n "${KERNEL_MODULES_SOURCE:-}" ]; then
	group "Cloning vendor modules"
	info "${KERNEL_MODULES_SOURCE} @ ${KERNEL_MODULES_BRANCH:-<default>}"
	if [ -n "${KERNEL_MODULES_BRANCH:-}" ]; then
		ref_exists "$KERNEL_MODULES_SOURCE" "$KERNEL_MODULES_BRANCH" \
			|| die "branch/tag '${KERNEL_MODULES_BRANCH}' does not exist in ${KERNEL_MODULES_SOURCE}"
	fi
	MODULES_TMP="${WORKSPACE}/.modules_tmp"
	git_clone_ref "$KERNEL_MODULES_SOURCE" "${KERNEL_MODULES_BRANCH:-}" "$MODULES_TMP" false
	[ -d "${MODULES_TMP}/vendor" ] \
		|| die "expected a vendor/ directory at the root of ${KERNEL_MODULES_SOURCE}"
	rm -rf "${WORKSPACE}/vendor"
	mv "${MODULES_TMP}/vendor" "${WORKSPACE}/vendor"
	rm -rf "$MODULES_TMP"
	[ -d "${WORKSPACE}/vendor/oplus" ] \
		|| die "vendor/oplus missing after placing modules tree in ${WORKSPACE}/vendor"
	ok "vendor modules ready: ${WORKSPACE}/vendor ($(du -sh "${WORKSPACE}/vendor" | cut -f1))"
	summary "| Vendor modules | \`${KERNEL_MODULES_SOURCE##*/}\` @ \`${KERNEL_MODULES_BRANCH:-default}\` |"
	endgroup
fi

# LOCALVERSION is used purely to decorate artifact names.
if is_true "${ADD_LOCALVERSION_TO_FILENAME:-false}" && [ -f "${KERNEL_DIR}/localversion" ]; then
	export_env LOCALVERSION "$(cat "${KERNEL_DIR}/localversion")"
else
	export_env LOCALVERSION ""
fi
