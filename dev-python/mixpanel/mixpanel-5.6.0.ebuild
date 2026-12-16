# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DISTUTILS_USE_PEP517=setuptools
PYTHON_COMPAT=( python3_{12..14} )

inherit distutils-r1 pypi

DESCRIPTION="Official Mixpanel analytics library for Python"
HOMEPAGE="
	https://github.com/mixpanel/mixpanel-python
	https://pypi.org/project/mixpanel/
"

# MIT: vendored json-logic (mixpanel/flags/_json_logic.py)
LICENSE="Apache-2.0 MIT"
SLOT="0"
KEYWORDS="~amd64"

# 5.x dropped six; the feature-flags modules (imported from the package
# root) need httpx and asgiref.
RDEPEND="
	>=dev-python/asgiref-3[${PYTHON_USEDEP}]
	>=dev-python/httpx-0.27[${PYTHON_USEDEP}]
	>=dev-python/requests-2.4.2[${PYTHON_USEDEP}]
	<dev-python/requests-3[${PYTHON_USEDEP}]
	dev-python/urllib3[${PYTHON_USEDEP}]
"
BDEPEND="
	test? (
		dev-python/responses[${PYTHON_USEDEP}]
		dev-python/respx[${PYTHON_USEDEP}]
	)
"

PATCHES=(
	# vendor json-logic instead of the 2017 0.7.0a0 pre-release;
	# drop with the next release after 5.6.0
	"${FILESDIR}"/${P}-vendor-json-logic.patch
)

EPYTEST_PLUGINS=( pytest-asyncio )
distutils_enable_tests pytest
