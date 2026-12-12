# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DISTUTILS_USE_PEP517=uv-build
PYTHON_COMPAT=( python3_{13..14} )

inherit distutils-r1

DESCRIPTION="GPU task manager: per-process VRAM, engine load and LLM memory breakdown"
HOMEPAGE="https://github.com/shanselman/gputaskman"
SRC_URI="https://github.com/shanselman/gputaskman/archive/refs/tags/v${PV}.tar.gz -> ${P}.gh.tar.gz"

LICENSE="MIT"
SLOT="0"
KEYWORDS="~amd64 ~arm64"
IUSE="nvidia"

RDEPEND="
	>=dev-python/psutil-7.2.2[${PYTHON_USEDEP}]
	>=dev-python/textual-8.2.8[${PYTHON_USEDEP}]
	nvidia? ( >=dev-python/nvidia-ml-py-13.615.71[${PYTHON_USEDEP}] )
"

distutils_enable_tests unittest

python_test() {
	eunittest -s tests
}

pkg_postinst() {
	elog "AMD, Intel, Mali and Asahi GPUs are read through DRM fdinfo and sysfs."
	elog "Only processes you can inspect are listed; run as root to see the"
	elog "GPU usage of other users' processes."
}
