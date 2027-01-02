# Copyright 2026-2027 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DISTUTILS_SINGLE_IMPL=1
DISTUTILS_USE_PEP517=standalone
PYTHON_COMPAT=( python3_{12..14} )

inherit distutils-r1 optfeature pypi

# Upstream stopped uploading sdists to PyPI after 2026.3.4 (and removed
# the later ones), so install the wheel. The top-level install.sh is not in
# the wheel; take it from the "Installers: pin unsloth>=${PV}" commit that
# follows each release (upstream does not tag PyPI releases).
INSTALLER_COMMIT="7b03f66ce8e735e93dc9546527e6988060e34d2c"

DESCRIPTION="Fast LLM fine-tuning and RL with the Unsloth Studio web UI and CLI"
HOMEPAGE="
	https://unsloth.ai/
	https://github.com/unslothai/unsloth/
	https://pypi.org/project/unsloth/
"
SRC_URI="
	$(pypi_wheel_url)
	https://raw.githubusercontent.com/unslothai/unsloth/${INSTALLER_COMMIT}/install.sh
		-> ${P}-install.sh
"
S=${WORKDIR}

# Apache-2.0 for the library, AGPL-3 for the CLI and the Studio web UI
# (studio/), MIT for vendored web/tokenizer assets in the Studio backend,
# BSD and BSD-2 for the pdf.js cmaps and OpenJPEG wasm in the web frontend.
LICENSE="Apache-2.0 AGPL-3 BSD BSD-2 MIT"
SLOT="0"
KEYWORDS="~amd64"

# Tests are not in the wheel, and they need the heavy ML stack that is
# deliberately not packaged here plus network access to Hugging Face.
RESTRICT="test"

# This package is deliberately thin: the `unsloth` CLI, the Studio backend
# sources and the pre-built web frontend (shipped in the wheel). The heavy ML
# stack (PyTorch, triton, bitsandbytes, transformers, ... with very tight
# upstream pins that the ::gentoo sci-ml versions cannot satisfy) is NOT
# packaged; upstream's installer provisions it into a per-user venv under
# ~/.unsloth instead -- see pkg_postinst. The python deps below are
# upstream's own base list (pyproject's non-ML dependencies). Upstream caps
# typer<0.29 only to dodge a Windows file-lock during self-update, so it is
# not carried over. dev-python/uv and net-misc/curl are what the installer
# expects from the system (it would otherwise download its own uv binary).
# Single-impl: sci-ml/huggingface_hub is python-single-r1 in ::gentoo.
RDEPEND="
	$(python_gen_cond_dep '
		dev-python/certifi[${PYTHON_USEDEP}]
		dev-python/click[${PYTHON_USEDEP}]
		dev-python/json5[${PYTHON_USEDEP}]
		dev-python/nest-asyncio[${PYTHON_USEDEP}]
		dev-python/pydantic[${PYTHON_USEDEP}]
		dev-python/pyyaml[${PYTHON_USEDEP}]
		dev-python/rich[${PYTHON_USEDEP}]
		dev-python/structlog[${PYTHON_USEDEP}]
		dev-python/typer[${PYTHON_USEDEP}]
	')
	dev-python/uv
	net-misc/curl
	sci-ml/huggingface_hub[${PYTHON_SINGLE_USEDEP}]
"

src_unpack() {
	# Nothing to unpack: the wheel is installed straight from DISTDIR and
	# the installer script is copied in python_install_all.
	:
}

python_compile() {
	distutils_wheel_install "${BUILD_DIR}/install" \
		"${DISTDIR}/$(pypi_wheel_name)"
}

python_install_all() {
	distutils-r1_python_install_all

	# Upstream's first-time installer: creates ~/.unsloth/studio/unsloth_studio
	# with a GPU-matched PyTorch stack plus node and llama.cpp prebuilts, then
	# runs the in-package studio/setup.sh. Invoked via the unsloth-setup
	# wrapper (bash /usr/share/unsloth/install.sh), so no +x needed here.
	insinto /usr/share/${PN}
	newins "${DISTDIR}/${P}-install.sh" install.sh
	newbin "${FILESDIR}"/unsloth-setup unsloth-setup
}

pkg_postinst() {
	elog "This package installs the 'unsloth' CLI and the Unsloth Studio web UI"
	elog "(backend + pre-built frontend). The heavy ML stack (PyTorch, triton,"
	elog "bitsandbytes, pinned transformers/trl, llama.cpp) is NOT part of this"
	elog "package -- upstream provisions it into a per-user environment."
	elog
	elog "First-time setup (as your regular user, NOT root):"
	elog "  unsloth-setup"
	elog "This downloads several GB into ~/.unsloth (GPU-matched PyTorch,"
	elog "llama.cpp and node prebuilts) and may take a while. Set"
	elog "UNSLOTH_SKIP_AUTOSTART=1 to stop it offering to start Studio at the"
	elog "end; on systemd, UNSLOTH_INSTALL_SYSTEMD=1 adds a user service."
	elog
	elog "Then start the web UI with:"
	elog "  unsloth studio"
	elog "It binds http://127.0.0.1:8888 by default (-p/--port, -H/--host)."
	elog
	elog "After upgrading this package, re-run 'unsloth-setup' to bring the"
	elog "~/.unsloth environment in sync. Uninstalling the package does not"
	elog "remove ~/.unsloth; delete it manually if no longer wanted."

	optfeature "running Studio agent tool calls in an OS sandbox" \
		sys-apps/bubblewrap
	optfeature "the triton kernels training speedup" dev-vcs/git
}
