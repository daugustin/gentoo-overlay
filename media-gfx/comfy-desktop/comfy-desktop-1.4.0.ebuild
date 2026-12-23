# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{12..15} )

inherit desktop python-single-r1 xdg

DESCRIPTION="Install, run and manage ComfyUI setups from one desktop app"
HOMEPAGE="https://github.com/Comfy-Org/Comfy-Desktop"
# Built from the v${PV} tag by files/comfy-desktop-mkdist.sh (pnpm install,
# electron-vite build, electron-builder --dir); the build needs network in
# every step, so it runs on the maintainer's host.
SRC_URI="https://files.hossie.de/gentoo/distfiles/${P}-dist.tar.xz"

# AGPL-3+ for the app (dual-licensed upstream, commercial option not taken);
# the rest covers the bundled Electron/Chromium runtime, the npm dependencies
# in app.asar and the bundled 7za from 7zip-bin.
LICENSE="
	AGPL-3+
	Apache-2.0
	BSD
	BSD-2
	ISC
	LGPL-2.1+
	MIT
	MPL-2.0
	unRAR
"
SLOT="0"
KEYWORDS="-* ~amd64"
REQUIRED_USE="${PYTHON_REQUIRED_USE}"
RESTRICT="bindist mirror strip test"

# Upstream bundles a python-build-standalone CPython 3.13 with pygit2 and uv
# as resources/bootstrap-python. It runs resources/lib/git_operations.py
# (clone/fetch/tag queries for ComfyUI and custom nodes), and since 1.4.0 its
# uv creates a small numpy venv in the user's cache for the template search
# (resources/lib/fta-sidecar.pyz). The dist tarball leaves it out and
# src_install points the same paths at the system python and uv instead; the
# scripts are plain Python 3 and handle old and new pygit2 enum APIs. ComfyUI
# itself never uses this interpreter: every install the app creates downloads
# its own relocatable Python + PyTorch environment.
# dev-vcs/git is the app's own fallback when pygit2 cannot authenticate
# (e.g. a gitconfig rewriting GitHub HTTPS to SSH).
RDEPEND="
	${PYTHON_DEPS}
	$(python_gen_cond_dep '
		dev-python/pygit2[${PYTHON_USEDEP}]
	')
	dev-python/uv
	>=app-accessibility/at-spi2-core-2.46.0:2
	app-misc/ca-certificates
	dev-libs/expat
	dev-libs/glib:2
	dev-libs/nspr
	dev-libs/nss
	dev-vcs/git
	media-libs/alsa-lib
	media-libs/libglvnd
	media-libs/mesa
	net-print/cups
	sys-apps/dbus
	virtual/libudev
	x11-libs/cairo
	x11-libs/gtk+:3
	x11-libs/libdrm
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
"

QA_PREBUILT="opt/${PN}/*"

src_install() {
	local destdir="/opt/${PN}"

	# Install the electron-builder linux-unpacked tree verbatim. cp -a keeps
	# the executable bits of the Electron binary, chrome-sandbox, node-pty's
	# spawn-helper and the bundled 7za. The app treats any executable under
	# /opt or /usr as system-managed and never installs its own updates.
	dodir "${destdir}"
	cp -a "${S}/app/." "${ED}${destdir}/" || die "failed to install app tree"

	# Chromium's setuid sandbox; without it Electron falls back to user
	# namespaces and aborts where those are disabled.
	fperms 4755 "${destdir}/chrome-sandbox"

	# The git helper: tryConfigureBootstrapPygit2() runs
	# resources/bootstrap-python/bin/python3 -s -u resources/lib/
	# git_operations.py and accepts it once "healthcheck" prints "ok pygit2".
	local lib="${destdir}/resources/lib"
	[[ -f ${ED}${lib}/git_operations.py && -f ${ED}${lib}/pygit2_compat.py ]] \
		|| die "resources/lib layout changed"
	dosym "${PYTHON}" "${destdir}/resources/bootstrap-python/bin/python3"

	# bootstrapUvExecutable() looks only here, never in PATH; without it the
	# template search silently stays unavailable.
	[[ -f ${ED}${lib}/fta-sidecar.pyz ]] || die "template search sidecar missing"
	dosym -r /usr/bin/uv "${destdir}/resources/bootstrap-python/bin/uv"
	python_optimize "${ED}${lib}"

	dosym "${destdir}/comfyui-desktop-2" "/usr/bin/${PN}"

	# Same identity as upstream's .deb: icon name, comfy:// handler, the
	# "Comfy" display name (since 1.4.0) and the WM_CLASS Electron derives
	# from productName, which is still "Comfy Desktop".
	newicon -s 512 "${S}/comfy-desktop.png" comfyui-desktop-2.png
	make_desktop_entry --eapi9 "${PN}" \
		-a "%U" \
		-d comfyui-desktop-2 \
		-n "Comfy" \
		-i comfyui-desktop-2 \
		-c "AudioVideo;Graphics;3DGraphics;" \
		-e "MimeType=x-scheme-handler/comfy;" \
		-e "StartupWMClass=Comfy Desktop"

	dodoc "${S}/BUILD-INFO"
}

pkg_postinst() {
	xdg_pkg_postinst

	elog "Every ComfyUI install created in the app downloads its own"
	elog "self-contained environment (currently CPython 3.13 plus PyTorch for"
	elog "NVIDIA, AMD ROCm or Intel XPU, 2-9 GB) into the directory chosen in"
	elog "the app. The system ${EPYTHON} only runs the app's git helper and"
	elog "the template search."
	elog
	elog "Telemetry (PostHog, Datadog RUM) is opt-in on the first-run consent"
	elog "screen and can be turned off later under Settings -> Telemetry."
	elog "Update notices are informational only; update through Portage."
}
