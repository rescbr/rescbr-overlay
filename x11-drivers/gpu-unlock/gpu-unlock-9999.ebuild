# SPDX-License-Identifier: GPL-2.0-only
# Live ebuild: builds the committed state of the upstream gpu-unlock repository.
EAPI=8

inherit git-r3 linux-info

DESCRIPTION="Boot-time tensor core unlock for GeForce RTX 20/30/40 (pre-driver)"
HOMEPAGE="https://github.com/Zagitta/gpu-unlock"
SRC_URI=""
EGIT_REPO_URI="https://github.com/Zagitta/gpu-unlock.git"

LICENSE="GPL-2.0"
SLOT="0"
KEYWORDS="~amd64"
IUSE=""

# NVIDIA driver inputs are downloaded in src_compile (exploit substrate is
# backed up in INPUTS_DIR and used when present).
RESTRICT="network-sandbox mirror bindist"

BDEPEND="dev-lang/python:*"

NV=610.43.03
INPUTS_DIR="/usr/local/portage/distfiles/gpu-unlock"

pkg_setup() {
	linux-info_pkg_setup
	CONFIG_CHECK="PCI FW_LOADER"
	check_extra_config
	# Version of the eselect-selected kernel tree, e.g. linux-6.18.48-gentoo
	KV="$(basename "$(readlink -f /usr/src/linux)")"
	KV="${KV#linux-}"
	export KV
	einfo "Building for kernel ${KV}"
}

src_compile() {
	local inputs="${WORKDIR}/inputs"
	mkdir -p "${inputs}"
	if [[ -d "${INPUTS_DIR}" ]]; then
		cp -t "${inputs}" "${INPUTS_DIR}"/* 2>/dev/null || true
	fi
	# Fetches only what is missing; cached inputs above make this offline.
	python3 firmware/fetch_artifacts.py "${inputs}"

	emake INPUTS="${inputs}" ASSETS="${WORKDIR}/assets" firmware

	# Portage exports ARCH=amd64; the kernel build wants x86.
	emake -C kernel/gpu_unlock KDIR="/lib/modules/${KV}/build" ARCH=x86
}

src_install() {
	# Module
	insinto "/lib/modules/${KV}/extra"
	doins kernel/gpu_unlock/gpu_unlock.ko

	# Firmware consumed by request_firmware() at module load. /lib is NOT
	# merged into /usr on this box; the kernel loader searches /lib/firmware.
	insinto "/lib/firmware/gpu-unlock/${NV}"
	doins "${WORKDIR}"/assets/*.bin
	keepdir "/lib/firmware/gpu-unlock"

	# Load ordering: gpu_unlock before the stock nvidia driver, which dracut
	# keeps out of the initramfs on Gentoo. Inert without the cmdline param.
	insinto /etc/modprobe.d
	newins - gpu-unlock.conf <<<"softdep nvidia pre: gpu_unlock"

	# Licenses and docs
	insinto /usr/share/licenses/${PN}
	doins licenses/*.txt
	insinto /usr/share/licenses/${PN}-firmware
	doins "${WORKDIR}"/assets/NVIDIA-LICENSE firmware/NOTICE.md
	einstalldocs
}

pkg_postinst() {
	depmod -a "${KV}" || eerror "depmod failed for ${KV}; run it manually"
	elog "gpu_unlock is inert until gpu_unlock.targets=all is on the kernel"
	elog "command line (refind_linux.conf on this box)."
	elog "Rebuild with 'emerge ${PN}' after each kernel bump."
}
