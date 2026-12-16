# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DISTUTILS_USE_PEP517=hatchling
PYTHON_COMPAT=( python3_{12..14} )

inherit distutils-r1 pypi

DESCRIPTION="Python SDK for running ComfyUI workflows via the Comfy API v2"
HOMEPAGE="
	https://github.com/Comfy-Org/comfy-python-sdk
	https://pypi.org/project/comfy-sdk/
"

LICENSE="MIT"
SLOT="0"
KEYWORDS="~amd64"

# pillow and websockets back the optional Preview.to_pil() and
# client.realtime paths; both are imported lazily.
RDEPEND="
	>=dev-python/blake3-0.4[${PYTHON_USEDEP}]
	>=dev-python/httpx-0.27[${PYTHON_USEDEP}]
	>=dev-python/pydantic-2.6[${PYTHON_USEDEP}]
"
BDEPEND="
	test? (
		dev-python/pyyaml[${PYTHON_USEDEP}]
		dev-python/websockets[${PYTHON_USEDEP}]
	)
"

EPYTEST_IGNORE=(
	# live Comfy API
	tests/integration/
)

EPYTEST_PLUGINS=( pytest-asyncio )
distutils_enable_tests pytest
