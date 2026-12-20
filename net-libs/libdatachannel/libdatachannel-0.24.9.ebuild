# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit cmake

# deps/plog submodule; the header-only logger is only used internally
PLOG_COMMIT="94899e0b926ac1b0f4750bfbd495167b4a6ae9ef"

DESCRIPTION="WebRTC network library with Data Channels, Media Transport and WebSockets"
HOMEPAGE="https://libdatachannel.org/ https://github.com/paullouisageneau/libdatachannel"
SRC_URI="
	https://github.com/paullouisageneau/libdatachannel/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz
	https://github.com/SergiusTheBest/plog/archive/${PLOG_COMMIT}.tar.gz -> plog-${PLOG_COMMIT}.tar.gz
"

LICENSE="MPL-2.0 MIT"
SLOT="0/$(ver_cut 1-2)"
KEYWORDS="~amd64"
IUSE="+media +websocket"
# The tests need network access
RESTRICT="test"

RDEPEND="
	dev-libs/openssl:=
	net-libs/libjuice:=
	net-libs/usrsctp
	media? ( net-libs/libsrtp:2= )
"
DEPEND="${RDEPEND}"

src_prepare() {
	rmdir deps/plog || die
	mv "${WORKDIR}/plog-${PLOG_COMMIT}" deps/plog || die
	cmake_src_prepare
}

src_configure() {
	local mycmakeargs=(
		-DNO_EXAMPLES=ON
		-DNO_MEDIA=$(usex !media)
		-DNO_TESTS=ON
		-DNO_WEBSOCKET=$(usex !websocket)
		-DUSE_GNUTLS=OFF
		-DUSE_MBEDTLS=OFF
		-DUSE_NICE=OFF
		-DUSE_SYSTEM_JUICE=ON
		-DUSE_SYSTEM_PLOG=OFF
		-DUSE_SYSTEM_SRTP=ON
		-DUSE_SYSTEM_USRSCTP=ON
		-DWARNINGS_AS_ERRORS=OFF
	)
	cmake_src_configure
}
