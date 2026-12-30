# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit desktop linux-info optfeature xdg

DESCRIPTION="Claude AI Desktop with extra Linux features (unofficial repackage)"
HOMEPAGE="https://claude.ai https://github.com/patrickjaja/claude-desktop-extra"

MY_PV=$(ver_cut 1-3)
MY_PR=$(ver_cut 5)
MY_PN=claude-desktop

# Upstream repackages Anthropic's official Linux .deb: the tarball ships the
# usr/lib/claude-desktop tree verbatim (Electron runtime included) with a
# patched resources/app.asar and its own Computer Use bridges added.
#
# Versioning: the first release of a version is tagged v${MY_PV} (upstream
# package release 1) and maps to a bare ${PV}; re-releases are tagged
# v${MY_PV}-N and map to _pN. The tarball name always carries the number.
#
# On a bump, compare with the previous tarball:
#  - file list and modes (src_install dies on layout changes it knows about)
#  - NEEDED of claude, claude-native-binding.node and the bridges, plus the
#    libraries they dlopen, against RDEPEND
#  - the launcher, and upstream's packaging/ (PKGBUILD depends)
#
# 20.10192.1_p4: linked and dlopened libraries are unchanged. New are the
# cdb-cowork-access helper, which runs the TPM and KVM helpers with a single
# password prompt, and its polkit action.
MY_TAG="v${MY_PV}${MY_PR:+-${MY_PR}}"
SRC_URI="https://github.com/patrickjaja/claude-desktop-extra/releases/download/${MY_TAG}/${MY_PN}-${MY_PV}-${MY_PR:-1}-linux.tar.gz"

S="${WORKDIR}"

LICENSE="Anthropic-TOS"
SLOT="0"
KEYWORDS="~amd64"

IUSE="cowork wayland"

RESTRICT="bindist mirror strip"
QA_PREBUILT="usr/lib/${MY_PN}/*"

# Most entries are the NEEDED libraries of the Electron binary and Anthropic's
# native module (pipewire). mesa only builds libgbm with USE=opengl, and
# Electron calls gdk_x11_* functions, which gtk+ only has with USE=X.
#
# Not linked, but used at runtime:
#  - libsecret: dlopened for persistent sign-in and stored SSH passwords, and
#    its secret-tool for the Chrome cookie import; it pulls in a keyring
#    through virtual/secret-service
#  - libnotify: dlopened for notifications
#  - xdg-desktop-portal: file dialogs, screen sharing, global shortcuts; the
#    backend comes with the desktop
#  - xdg-utils: xdg-open backs every link and "Open in ..." target
#  - socat: --toggle socket client and, with bubblewrap, half of the Claude
#    Code shell sandbox (see pkg_postinst)
#
# Computer Use runs through bundled bridges on X11, wlroots compositors, GNOME
# and KDE Plasma 6.6+. USE=wayland adds the leftovers: ydotool for other
# Wayland compositors, imagemagick's convert for older Plasma.
#
# No dev-util/claude-code: the app downloads and verifies the CLI version it
# needs; a system one is only used via CLAUDE_CODE_LOCAL_BINARY=/path/to/claude.
RDEPEND="
	app-accessibility/at-spi2-core:2
	app-crypt/libsecret
	dev-libs/expat
	dev-libs/glib:2
	dev-libs/nspr
	dev-libs/nss
	media-libs/alsa-lib
	media-libs/mesa[opengl(+)]
	media-video/pipewire
	net-misc/socat
	net-print/cups
	sys-apps/dbus
	sys-apps/xdg-desktop-portal
	virtual/libudev
	x11-libs/cairo
	x11-libs/gtk+:3[X]
	x11-libs/libnotify
	x11-libs/libX11
	x11-libs/libxcb
	x11-libs/libXcomposite
	x11-libs/libXdamage
	x11-libs/libXext
	x11-libs/libXfixes
	x11-libs/libxkbcommon
	x11-libs/libXrandr
	x11-libs/pango
	x11-misc/xdg-utils
	cowork? (
		app-emulation/qemu[qemu_softmmu_targets_x86_64]
		app-emulation/virtiofsd
	)
	wayland? (
		media-gfx/imagemagick
		x11-misc/ydotool
	)
"

pkg_setup() {
	# The local Cowork VM needs /dev/kvm and /dev/vhost-vsock; the app's
	# Cowork "Set up" button also loads vhost_vsock.
	if use cowork; then
		CONFIG_CHECK="~KVM ~VHOST_VSOCK"
		local WARNING_VHOST_VSOCK="needed for /dev/vhost-vsock (local Cowork)"
		linux-info_pkg_setup
	fi
}

src_install() {
	local destdir="/usr/lib/${MY_PN}"

	# Install the application tree verbatim. The launcher and the bundled
	# udev helpers expect it at this path, and cp -a preserves the executable
	# bits that doins would strip.
	dodir "${destdir}"
	cp -a "${S}/${MY_PN}/." "${ED}${destdir}/" || die "failed to install app tree"

	# Chromium's setuid sandbox; the launcher does not pass --no-sandbox.
	fperms 4755 "${destdir}/chrome-sandbox"

	# Release stamp for the in-app update check and Help -> About. Without it
	# the app assumes the -1 tag and reports every patch release, this one
	# included, as an update. "format" picks the README section the "Update
	# available" link opens.
	echo "{\"tag\":\"${MY_TAG}\",\"format\":\"gentoo\"}" \
		> "${ED}${destdir}/resources/cdb-release.json" \
		|| die "failed to write release stamp"

	dobin "${S}/launcher/claude-desktop"

	# MIME types of .mcpb/.dxt extensions and .skill files, listed in the
	# desktop entry. The entry is named after the window's app_id, which
	# xdg-desktop-portal needs for persistent grants.
	local mime="${S}/${MY_PN}/resources/linux-mime/com.anthropic.Claude.xml"
	[[ -f ${mime} ]] || die "linux-mime layout changed"
	insinto /usr/share/mime/packages
	doins "${mime}"
	newmenu "${FILESDIR}/com.anthropic.Claude-r2.desktop" \
		com.anthropic.Claude.desktop

	# The opt-in TPM and KVM access rules and their root helpers stay disabled
	# inside the tree until the user enables them in the app. Only the polkit
	# actions are system files, so that pkexec shows the helpers' own prompts.
	local udev="${S}/${MY_PN}/resources/linux-udev"
	local policy=io.github.patrickjaja.claude-desktop-extra
	[[ -f ${udev}/${policy}.tpm-access.policy && -x ${udev}/cdb-tpm-access \
		&& -f ${udev}/70-claude-desktop-extra-tpm.rules \
		&& -f ${udev}/${policy}.kvm-access.policy \
		&& -x ${udev}/cdb-kvm-access \
		&& -f ${udev}/70-claude-desktop-extra-kvm.rules \
		&& -f ${udev}/claude-desktop-extra-vsock.conf \
		&& -f ${udev}/${policy}.cowork-access.policy \
		&& -x ${udev}/cdb-cowork-access ]] \
		|| die "linux-udev layout changed"
	insinto /usr/share/polkit-1/actions
	doins "${udev}/${policy}".{tpm,kvm,cowork}-access.policy

	local icon size
	[[ -f ${S}/icons/hicolor/256x256/apps/${MY_PN}.png ]] \
		|| die "icon tree layout changed"
	for icon in "${S}"/icons/hicolor/*/apps/${MY_PN}.png; do
		size=${icon#*/icons/hicolor/}
		doicon -s "${size%%x*}" "${icon}"
	done

	dodoc "${S}/copyright"

	# The bundled resources/virtiofsd is only used on Ubuntu 22.x, hence the
	# RDEPEND with USE=cowork.
	#
	# Not registered: the GNOME Shell search provider under
	# resources/gnome-search-provider/, so "claude-desktop --diagnose"
	# reports gjs as missing on a GNOME session.
}

pkg_postinst() {
	xdg_pkg_postinst

	if [[ -z ${REPLACING_VERSIONS} ]]; then
		elog "Upstream renamed the project from claude-desktop-bin to"
		elog "claude-desktop-extra. Installed paths and the app identity are"
		elog "unchanged, so shortcuts and portal grants stay valid. On first"
		elog "launch the app migrates the user config"
		elog "~/.config/Claude/claude-desktop-bin.jsonc (themes, feature-flag"
		elog "overrides) to claude-desktop-extra.jsonc, keeping the old file as a"
		elog "backup -- nothing to do by hand."
	fi

	elog "Computer Use is served by bundled first-party bridges on X11,"
	elog "wlroots compositors (Sway/Hyprland/Niri), GNOME Wayland and KDE"
	elog "Plasma Wayland -- no external tools are needed for those sessions."
	if use wayland; then
		elog "ydotool is only used on exotic Wayland compositors without a"
		elog "bundled bridge; there, ensure the ydotoold daemon is running."
	fi

	elog "\"claude-desktop --diagnose\" reports each host tool the app execs"
	elog "(found, or found only via the PATH fallback), whether every Computer"
	elog "Use bridge runs here, and a closing list of problems found."

	# Announce opt-in features once, to whoever has not seen them.
	local v show_flags=1 show_models=1 show_tpm=1 show_kvm=1 show_artifact=
	for v in ${REPLACING_VERSIONS}; do
		ver_test "${v}" -ge 2.9939.4 && show_flags=
		ver_test "${v}" -ge 2.31226.1_p2 && show_models=
		ver_test "${v}" -ge 4.4212.0_p5 && show_tpm=
		ver_test "${v}" -ge 4.23118.0_p6 && show_kvm=
		# Only 6.28899.6_p4 carried the patch set's own "Install as app".
		[[ ${v} == 6.28899.6_p4* ]] && show_artifact=1
	done
	if [[ -n ${show_artifact} ]]; then
		elog "\"Install as app\" now uses Claude's own implementation, which names"
		elog "its menu entries com.anthropic.Claude.ArtifactApp_<id>.desktop."
		elog "Artifacts installed as apps with 6.28899.6_p4 (artifact-<id>.desktop"
		elog "under ~/.local/share/applications) may need to be installed again"
		elog "from the app."
	fi
	if [[ -n ${show_flags} ]]; then
		elog "Persistent Electron/Chromium flags for every launch (menu and"
		elog "autostart included) go in ~/.config/claude-desktop-flags.conf,"
		elog "honoring \$XDG_CONFIG_HOME: one or more flags per line, # comments."
	fi
	if [[ -n ${show_models} ]]; then
		elog "Models from Anthropic-compatible endpoints (OpenRouter, LiteLLM,"
		elog "DeepSeek, ...) can be added to the Code tab's model picker under"
		elog "Settings -> Extra -> Models. The feature is off by default."
	fi

	optfeature "MCP servers that need a system Node.js" net-libs/nodejs

	optfeature "Hardware Buddy (Nibblet) Bluetooth pairing" net-wireless/bluez

	# dlopened for recording and for muting other sound meanwhile; also needs
	# a PulseAudio server. Without either, dictation reports "Microphone
	# unavailable".
	optfeature "Quick write dictation (with a running PulseAudio server)" \
		"media-libs/libpulse media-video/pipewire[sound-server]" \
		"media-libs/libpulse media-sound/pulseaudio-daemon"

	# Without the ssh client the app falls back to a bundled SSH library.
	optfeature "Remote Control / remote SSH sessions via the OpenSSH client" \
		net-misc/openssh

	# Only engages when an administrator configured a sandbox policy.
	optfeature "sandboxed Claude Code runs under a managed policy" \
		sys-apps/bubblewrap

	# logind's idle inhibitor (systemd-inhibit or elogind-inhibit), used on
	# desktops without a GNOME or freedesktop power service, e.g. sway.
	if ! has_version sys-apps/systemd; then
		optfeature "\"Keep computer awake\" on sway, Hyprland, niri or i3" \
			sys-auth/elogind
	fi

	# Set up/Enable/Disable run the bundled helpers through pkexec;
	# "disable" clears the device node's ACL with setfacl.
	optfeature "TPM/KVM access buttons (Settings -> Extra -> Cowork (Linux))" \
		sys-auth/polkit
	optfeature "turning TPM or KVM access off again (setfacl)" sys-apps/acl
	if [[ -n ${show_tpm} ]]; then
		elog "Cloud Cowork and Dispatch reach this computer's Computer Use only"
		elog "with access to /dev/tpmrm0. To grant it to the active seat user"
		elog "through an opt-in udev rule, use Settings -> Extra -> Cowork (Linux)"
		elog "-> Set up, or run:"
		elog "  /usr/lib/${MY_PN}/resources/linux-udev/cdb-tpm-access enable"
		elog "as root (\"disable\" removes the rule again). Without a logind seat,"
		elog "add the user to the tss group instead."
	fi
	if use cowork && [[ -n ${show_kvm} ]]; then
		elog "The local Cowork VM needs read/write on /dev/kvm and"
		elog "/dev/vhost-vsock. To grant both to the active seat user through an"
		elog "opt-in udev rule (and load vhost_vsock at boot), use Settings ->"
		elog "Extra -> Cowork (Linux) -> Set up, or run:"
		elog "  /usr/lib/${MY_PN}/resources/linux-udev/cdb-kvm-access enable"
		elog "as root (\"disable\" removes it again), then restart the app."
	fi
}
