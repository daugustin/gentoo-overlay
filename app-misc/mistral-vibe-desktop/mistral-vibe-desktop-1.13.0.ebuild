# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit desktop optfeature unpacker xdg

DESCRIPTION="Mistral AI Vibe desktop app (Le Chat, Vibe Code)"
HOMEPAGE="https://mistral.ai/products/vibe/"
# Upstream's bucket is listable; latest-linux.yml names the current release.
# The distfile is renamed: "vibe-<ver>-amd64-linux.deb" is far too generic.
SRC_URI="
	https://storage.googleapis.com/mistralai-ci-desktop-app/vibe-${PV}-amd64-linux.deb
		-> ${P}.deb
"
S="${WORKDIR}"

# Bundled: Electron/Chromium (MIT, BSD), ripgrep (MIT or Unlicense),
# open-computer-use (MIT), a PyInstaller-frozen CPython 3.12 (PSF-2).
LICENSE="Mistral-AI-TOS BSD MIT PSF-2 || ( MIT Unlicense )"
SLOT="0"
KEYWORDS="-* ~amd64"

RESTRICT="bindist mirror strip"

APPDIR="/opt/${PN}"
QA_PREBUILT="${APPDIR#/}/*"

# From scanelf over every ELF in the tree. The .deb's Depends adds
# libnotify, libXss, libXtst and libuuid, none of which is NEEDED or
# dlopen()ed by this Electron; libsecret is dlopen()ed for safeStorage.
# pipewire is NEEDED by resources/bin/linux-system-audio-helper (meeting
# system-audio capture), zlib by the frozen vibe-app-server launcher.
RDEPEND="
	app-accessibility/at-spi2-core:2
	app-crypt/libsecret
	dev-libs/expat
	dev-libs/glib:2
	dev-libs/nspr
	dev-libs/nss
	media-libs/alsa-lib
	media-libs/mesa[gbm(+)]
	media-video/pipewire
	net-print/cups
	sys-apps/dbus
	virtual/libudev
	virtual/zlib:=
	x11-libs/cairo
	x11-libs/gtk+:3
	x11-libs/libX11
	x11-libs/libxcb
	x11-libs/libXcomposite
	x11-libs/libXdamage
	x11-libs/libXext
	x11-libs/libXfixes
	x11-libs/libxkbcommon
	x11-libs/libxkbfile
	x11-libs/libXrandr
	x11-libs/pango
	x11-misc/xdg-utils
"

src_prepare() {
	default

	local res=opt/Vibe/resources
	[[ -f ${res}/package-type && -f ${res}/app-update.yml ]] \
		|| die "updater layout changed"

	# Self-update: the app picks its updater from resources/package-type.
	# With "deb" electron-updater's DebUpdater downloads the next .deb and
	# installs it through pkexec + dpkg/apt, behind Portage's back. Without
	# the file electron-updater falls back to its AppImageUpdater, which
	# stays inactive (checkForUpdates() resolves to null) when $APPIMAGE is
	# unset, so the app never offers or fetches an update. There is no
	# Linux managed-policy switch (AutoUpdateEnabled is macOS/Windows only).
	rm "${res}/package-type" || die

	# Ubuntu-only AppArmor profile, copied to /etc/apparmor.d by the .deb
	# postinst; it only grants userns to an unconfined profile.
	rm "${res}/apparmor-profile" || die

	# koffi ships a musl build next to the glibc one; it is never loaded
	# here and would only trip the NEEDED checks (libc.musl-x86_64.so.1).
	rm -r "${res}/app.asar.unpacked/node_modules/@koromix/koffi-linux-x64/musl_x64" \
		|| die

	# Point the shipped desktop entry at the /usr/bin symlink.
	local entry=usr/share/applications/ai.mistral.lechat.desktop.desktop
	sed -i 's|^Exec=/opt/Vibe/le-chat-desktop |Exec=le-chat-desktop |' \
		"${entry}" || die
	grep -q '^Exec=le-chat-desktop %U$' "${entry}" \
		|| die "desktop entry Exec not rewritten"
}

src_install() {
	# cp -a keeps the executable bits of the Electron binary, the bundled
	# helpers (rg, audio/AEC helpers, vibe-app-server, open-computer-use)
	# and chrome-sandbox. Nothing in the app hardcodes /opt/Vibe.
	dodir "${APPDIR}"
	cp -a opt/Vibe/. "${ED}${APPDIR}/" || die

	# chrome-sandbox must be SUID root for Chromium's setuid sandbox when
	# unprivileged user namespaces are unavailable; with them it is unused.
	fperms 4755 "${APPDIR}/chrome-sandbox"

	# Upstream's command name (its .deb links /usr/bin/le-chat-desktop).
	dosym -r "${APPDIR}/le-chat-desktop" /usr/bin/le-chat-desktop

	# The file name is the app's desktopName / WM class, which
	# xdg-desktop-portal uses to identify it; it also registers the
	# lechat:// scheme used by the sign-in flow.
	domenu usr/share/applications/ai.mistral.lechat.desktop.desktop
	doicon -s 512 usr/share/icons/hicolor/512x512/apps/le-chat-desktop.png
}

pkg_postinst() {
	xdg_pkg_postinst

	optfeature "typing dictated text into the focused window (X11)" \
		x11-misc/xdotool
	optfeature "local Vibe Code sessions, worktrees and pull requests" \
		dev-vcs/git
}
