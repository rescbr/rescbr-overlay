# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit systemd

DESCRIPTION="A fast, modern, and easily configurable web server with automatic TLS (binary)"
HOMEPAGE="https://ferron.sh"
SRC_URI="
	amd64? ( https://github.com/ferronweb/ferron/releases/download/${PV}/ferron-${PV}-x86_64-unknown-linux-gnu.zip )
	arm64? ( https://github.com/ferronweb/ferron/releases/download/${PV}/ferron-${PV}-aarch64-unknown-linux-gnu.zip )
"

S="${WORKDIR}"

LICENSE="MIT"
SLOT="0"
KEYWORDS="-* ~amd64 ~arm64"
IUSE="systemd"

BDEPEND="app-arch/unzip"
RDEPEND="
	acct-user/ferron
	acct-group/ferron
"

RESTRICT="strip"
QA_FLAGS_IGNORED="usr/sbin/ferron usr/bin/ferron-passwd usr/bin/ferron-yaml2kdl usr/bin/ferron-precompress"
QA_PREBUILT="usr/sbin/ferron usr/bin/ferron-passwd usr/bin/ferron-yaml2kdl usr/bin/ferron-precompress"

src_install() {
	dosbin ferron
	dobin ferron-passwd ferron-yaml2kdl ferron-precompress

	insinto /usr/share/ferron
	doins ferron.kdl
	newins ferron.kdl ferron.kdl.example

	insinto /usr/share/ferron/wwwroot
	doins -r wwwroot/*

	newinitd "${FILESDIR}/ferron.initd" ferron
	newconfd "${FILESDIR}/ferron.confd" ferron

	if use systemd; then
		systemd_dounit "${FILESDIR}/ferron.service"
	fi
}

pkg_postinst() {
	setcap cap_net_bind_service=+ep /usr/sbin/ferron || \
		ewarn "Failed to set capabilities on /usr/sbin/ferron"

	elog
	elog "Ferron has been installed. To get started:"
	elog
	elog "  1. Copy the example configuration to /etc/ferron.kdl:"
	elog "     cp /usr/share/ferron/ferron.kdl.example /etc/ferron.kdl"
	elog
	elog "  2. Edit the configuration to suit your needs."
	elog
	elog "  3. Start the service:"
	if use systemd; then
		elog "     systemctl start ferron"
	else
		elog "     rc-service ferron start"
	fi
	elog
}
