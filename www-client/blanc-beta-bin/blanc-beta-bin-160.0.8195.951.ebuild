# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

CHROMIUM_LANGS="af am ar bg bn ca cs da de el en-GB es es-419 et fa fi fil fr gu he
	hi hr hu id it ja kn ko lt lv ml mr ms nb nl pl pt-BR pt-PT ro ru sk sl sr
	sv sw ta te th tr uk ur vi zh-CN zh-TW"

inherit chromium-2 desktop pax-utils unpacker xdg

MY_PN=${PN%-bin}
MY_P="${MY_PN}_${PV}-1"

DESCRIPTION="Chromium-based preview of the Blanc browser with built-in tracker blocking"
HOMEPAGE="https://blanc.day https://github.com/bnfy/blanc"
SRC_URI="
	amd64? ( https://github.com/bnfy/blanc/releases/download/chromium-beta-linux-${PV}/${MY_P}_amd64.deb )
	arm64? ( https://github.com/bnfy/blanc/releases/download/chromium-beta-linux-${PV}/${MY_P}_arm64.deb )
"
S=${WORKDIR}

# Blanc itself is MIT; the bundled Chromium is BSD plus many third-party
# licenses (see /opt/bnfy/blanc-beta/notices). The Blanc identity artwork
# is reserved by upstream, hence bindist restriction.
LICENSE="MIT BSD"
SLOT="0"
KEYWORDS="-* ~amd64 ~arm64"
IUSE="qt6 selinux"
RESTRICT="bindist mirror strip"

RDEPEND="
	>=app-accessibility/at-spi2-core-2.46.0:2
	app-misc/ca-certificates
	dev-libs/expat
	dev-libs/glib:2
	dev-libs/nspr
	>=dev-libs/nss-3.35
	media-fonts/liberation-fonts
	media-libs/alsa-lib
	media-libs/mesa[gbm(+)]
	net-misc/curl
	net-print/cups
	sys-apps/dbus
	sys-libs/glibc
	virtual/libudev
	x11-libs/cairo
	x11-libs/gdk-pixbuf:2
	|| (
		x11-libs/gtk+:3[X]
		gui-libs/gtk:4[X]
	)
	x11-libs/libdrm
	>=x11-libs/libX11-1.5.0
	x11-libs/libXcomposite
	x11-libs/libXdamage
	x11-libs/libXext
	x11-libs/libXfixes
	x11-libs/libXrandr
	x11-libs/libxcb
	x11-libs/libxkbcommon
	x11-libs/libxshmfence
	x11-libs/pango
	x11-misc/xdg-utils
	qt6? ( dev-qt/qtbase:6[gui,widgets] )
	selinux? ( sec-policy/selinux-chromium )
"

QA_PREBUILT="*"
QA_DESKTOP_FILE="usr/share/applications/.*\\.desktop"
BLANC_HOME="opt/bnfy/${MY_PN}"

pkg_pretend() {
	# Protect against people using autounmask overzealously
	use amd64 || use arm64 || die "${PN} only works on amd64 and arm64"
}

pkg_setup() {
	chromium_suid_sandbox_check_kernel_config
}

src_unpack() {
	:
}

src_install() {
	dodir /
	cd "${ED}" || die
	unpacker

	# Cron job and repository key only re-add the upstream apt/dnf
	# repository, useless on Gentoo.
	rm -r etc/cron.daily "${BLANC_HOME}"/cron || die
	rm "${BLANC_HOME}"/blanc-repository.gpg || die
	# AppArmor profile is only copied into place by the deb postinst.
	rm -r "${BLANC_HOME}"/apparmor.d || die

	mv usr/share/doc/${MY_PN} usr/share/doc/${PF} || die
	gzip -d usr/share/doc/${PF}/changelog.gz || die
	gzip -d usr/share/man/man1/${MY_PN}.1.gz || die

	pushd "${BLANC_HOME}/locales" > /dev/null || die
	chromium_remove_language_paks
	popd > /dev/null || die

	rm "${BLANC_HOME}/libqt5_shim.so" || die
	if ! use qt6; then
		rm "${BLANC_HOME}/libqt6_shim.so" || die
	fi

	local size
	for size in 16 24 32 48 64 128 256 ; do
		newicon -s ${size} "${BLANC_HOME}/product_logo_${size}.png" ${MY_PN}.png
	done

	pax-mark m "${BLANC_HOME}/chrome"
}

pkg_postinst() {
	xdg_pkg_postinst

	elog "Blanc Beta is a pre-release. It keeps its own profile in"
	elog "~/.config/${MY_PN} and does not touch the regular Blanc."
	elog "Protected video (Widevine) is not supported upstream yet."
}
