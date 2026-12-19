# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

# NOTE: SRC_URI must be the PyPI sdist (pypi.eclass default). The git
# repo carries version "0.0.0" which is only injected at publish time,
# so a GitHub tag tarball would build with a bogus version.

EAPI=8

DISTUTILS_USE_PEP517=setuptools
PYTHON_COMPAT=( python3_{12..14} )

inherit distutils-r1 pypi

DESCRIPTION="CLI tool for installing and managing ComfyUI"
HOMEPAGE="
	https://github.com/Comfy-Org/comfy-cli
	https://pypi.org/project/comfy-cli/
"

LICENSE="GPL-3"
SLOT="0"
KEYWORDS="~amd64"

# - Upstream pins mixpanel<5 and posthog<8. Both majors were checked
#   against comfy_cli/tracking.py: the Mixpanel/Consumer and Posthog
#   constructor kwargs, capture()/track()/flush() and the atexit hook
#   names comfy-cli unregisters are unchanged, and t.comfy.org proxies
#   posthog 8's /i/v1 capture endpoint. The mixpanel pin is a Windows
#   pydantic-core DLL workaround (and 5.6 no longer pulls pydantic).
#   The pins are relaxed in src_prepare so installed metadata matches.
#   https://github.com/Comfy-Org/comfy-cli/pull/1185
# - typer<0.29 (upstream PR #1156) is relaxed too: PR #1157 (in 1.30.0+)
#   makes help_json.py read typer 0.29's type_descriptor, and the v1.32.0
#   release commit passes the full suite on typer 0.29.3 in upstream's
#   newest-typer CI lane. Upstream only kept the cap out of caution.
# - semver~=3.0.2 is ignored; ::gentoo only has 3.1+.
# - uv and ruff are genuine runtime deps: comfy-cli shells out to both
#   binaries (uv for its DependencyCompiler, ruff to format generated
#   code). dev-python/uv and dev-util/ruff provide the executables. If
#   a future version queries their pip dist-info via importlib.metadata
#   this will need revisiting.
RDEPEND="
	>=dev-python/blake3-1.0.9[${PYTHON_USEDEP}]
	>=dev-python/certifi-2024.7.4[${PYTHON_USEDEP}]
	>=dev-python/charset-normalizer-3[${PYTHON_USEDEP}]
	>=dev-python/comfy-sdk-0.6.0[${PYTHON_USEDEP}]
	dev-python/cookiecutter[${PYTHON_USEDEP}]
	>=dev-python/gitpython-3.1.50[${PYTHON_USEDEP}]
	dev-python/httpx[${PYTHON_USEDEP}]
	dev-python/imageio-ffmpeg[${PYTHON_USEDEP}]
	>=dev-python/mixpanel-5[${PYTHON_USEDEP}]
	dev-python/packaging[${PYTHON_USEDEP}]
	dev-python/pathspec[${PYTHON_USEDEP}]
	>=dev-python/posthog-8[${PYTHON_USEDEP}]
	<dev-python/posthog-9[${PYTHON_USEDEP}]
	>=dev-python/psutil-6[${PYTHON_USEDEP}]
	dev-python/pyyaml[${PYTHON_USEDEP}]
	dev-python/questionary[${PYTHON_USEDEP}]
	dev-python/requests[${PYTHON_USEDEP}]
	dev-python/rich[${PYTHON_USEDEP}]
	>=dev-python/semver-3.0.2[${PYTHON_USEDEP}]
	>=dev-python/tomlkit-0.13[${PYTHON_USEDEP}]
	<dev-python/tomlkit-0.16[${PYTHON_USEDEP}]
	>=dev-python/typer-0.12.5[${PYTHON_USEDEP}]
	>=dev-python/typing-extensions-4.7[${PYTHON_USEDEP}]
	>=dev-python/uv-0.11.15
	dev-python/websocket-client[${PYTHON_USEDEP}]
	dev-util/ruff
"

# Test suite exists (pytest) but several tests hit the network / git;
# deselect as needed once you run FEATURES=test.
distutils_enable_tests pytest

src_prepare() {
	distutils-r1_src_prepare
	sed -i -e 's/"mixpanel<5"/"mixpanel"/' \
		-e 's/"posthog>=6,<8"/"posthog>=6,<9"/' \
		-e 's/"typer>=0.12.5,<0.29"/"typer>=0.12.5"/' pyproject.toml || die
	grep -q '"mixpanel"' pyproject.toml || die "mixpanel pin not relaxed"
	grep -q '"posthog>=6,<9"' pyproject.toml || die "posthog pin not relaxed"
	grep -q '"typer>=0.12.5"' pyproject.toml || die "typer pin not relaxed"
}

pkg_postinst() {
	elog "comfy-cli sends anonymous usage analytics (mixpanel/posthog)."
	elog "Disable with:  comfy tracking disable"
	elog ""
	elog "Point it at an existing ComfyUI checkout with:"
	elog "  comfy set-default /path/to/ComfyUI"
}
