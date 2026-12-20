# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit cmake

DESCRIPTION="UDP Interactive Connectivity Establishment (ICE) library"
HOMEPAGE="https://github.com/paullouisageneau/libjuice"
SRC_URI="https://github.com/paullouisageneau/libjuice/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz"

LICENSE="MPL-2.0"
SLOT="0/1"
KEYWORDS="~amd64"
# The tests contact public STUN/TURN servers
RESTRICT="test"

src_configure() {
	local mycmakeargs=(
		-DCLANG_TIDY=OFF
		-DFUZZER=OFF
		-DNO_TESTS=ON
		-DUSE_NETTLE=OFF
		-DWARNINGS_AS_ERRORS=OFF
	)
	cmake_src_configure
}
