# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{12..14} )

inherit cmake optfeature python-single-r1 xdg

MY_PN="OrcaSlicer"
# Pinned in deps/OCCT/OCCT.cmake. The Design (CAD) tab needs the OCCT 8 API,
# ::gentoo only has 7.8, so a static copy is built as upstream does.
OCCT_PV="8.0.1"
# Pinned in deps/SLVS/SLVS.cmake, the CMakeLists.txt comes from OrcaSlicer
SLVS_COMMIT="4d8704523e4bf212fadf5189f92484244f670fea"
# Pinned in deps/libnoise/libnoise.cmake, an OrcaSlicer fork of libnoise
LIBNOISE_PV="1.0"
# Pinned in deps/wxInspector/wxInspector.cmake
WXINSPECTOR_PV="1.0.0"
WX_GTK_VER="3.3-gtk3"

DESCRIPTION="G-code generator for 3D printers (Bambu, Prusa, Voron, Creality, etc.)"
HOMEPAGE="https://www.orcaslicer.com/ https://github.com/OrcaSlicer/OrcaSlicer"
SRC_URI="
	https://github.com/OrcaSlicer/OrcaSlicer/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz
	https://github.com/Open-Cascade-SAS/OCCT/archive/refs/tags/V${OCCT_PV//./_}.tar.gz
		-> opencascade-${OCCT_PV}.tar.gz
	https://github.com/JacobStoren/SolveSpaceLib/archive/${SLVS_COMMIT}.tar.gz
		-> SolveSpaceLib-${SLVS_COMMIT}.tar.gz
	https://github.com/SoftFever/Orca-deps-libnoise/archive/refs/tags/${LIBNOISE_PV}.tar.gz
		-> orcaslicer-libnoise-${LIBNOISE_PV}.tar.gz
	https://github.com/Noisyfox/wxInspector/archive/refs/tags/v${WXINSPECTOR_PV}.tar.gz
		-> wxInspector-${WXINSPECTOR_PV}.tar.gz
"
S="${WORKDIR}/${MY_PN}-${PV}"

# OrcaSlicer AGPL-3, OCCT LGPL-2.1, libslvs GPL-3, libnoise LGPL-2.1,
# wxInspector wxWinLL-3, plus the sources bundled in deps_src
LICENSE="AGPL-3 Boost-1.0 BSD GPL-3 ISC LGPL-2.1 MIT wxWinLL-3 ZLIB"
SLOT="0"
KEYWORDS="~amd64"
IUSE="spacenav"
REQUIRED_USE="${PYTHON_REQUIRED_USE}"
# The unit tests need Catch2 and the bundled dependency prefix layout
RESTRICT="test"

RDEPEND="
	${PYTHON_DEPS}
	app-crypt/libsecret
	dev-cpp/tbb:=
	dev-libs/boost:=[nls]
	>=dev-libs/expat-2.10.0
	dev-libs/glib:2
	dev-libs/gmp:=
	dev-libs/mpfr:=
	dev-libs/openssl:=
	media-gfx/openvdb:=
	media-libs/assimp:=
	media-libs/draco:=
	media-libs/fontconfig
	media-libs/glfw
	media-libs/libjpeg-turbo:=
	media-libs/libpng:=
	media-libs/opencv:=
	media-libs/qhull:=
	media-video/ffmpeg:=
	net-libs/libdatachannel:=
	net-libs/webkit-gtk:4.1
	net-misc/curl
	sci-libs/nlopt:=
	sys-apps/dbus
	virtual/libudev
	virtual/opengl
	virtual/zlib:=
	x11-libs/gtk+:3[X]
	x11-libs/libX11
	x11-libs/pango
	x11-libs/wxGTK:${WX_GTK_VER}=[X,curl,egl,gstreamer,keyring,opengl,webkit]
	spacenav? ( dev-libs/libspnav )
	!media-gfx/orcaslicer-bin
"
DEPEND="${RDEPEND}
	dev-cpp/eigen:3
	dev-libs/cereal
	media-libs/qhull[static-libs]
	>=sci-mathematics/cgal-6.2
"
IDEPEND="media-libs/fontconfig"
BDEPEND="
	${PYTHON_DEPS}
	sys-devel/gettext
	virtual/pkgconfig
"

PATCHES=(
	"${FILESDIR}/${P}-system-deps.patch"
	"${FILESDIR}/${P}-boost-1.89.patch"
	"${FILESDIR}/${P}-wx-3.3.4.patch"
	"${FILESDIR}/${P}-missing-printer-preset.patch"
)

DEPS_PREFIX="${WORKDIR}/deps-prefix"
FONTDIR="/usr/share/fonts/${PN}"

src_prepare() {
	cmake_src_prepare

	# Upstream's seam pcurve fix for BRepMesh, not in an OCCT release yet
	pushd "${WORKDIR}/OCCT-${OCCT_PV//./_}" >/dev/null || die
	eapply "${S}/deps/OCCT/0001-BRepMesh-seam-pcurve-selection.patch"
	popd >/dev/null || die

	# Upstream's SolveSpaceLib CMakeLists only builds a demo
	cp deps/SLVS/CMakeLists.txt.in \
		"${WORKDIR}/SolveSpaceLib-${SLVS_COMMIT}/CMakeLists.txt" || die
}

# Build one of the bundled static dependencies into DEPS_PREFIX
orca_build_dep() {
	local CMAKE_USE_DIR=${1}
	local BUILD_DIR=${1}_build
	shift
	local mycmakeargs=(
		-DBUILD_SHARED_LIBS=OFF
		-DCMAKE_INSTALL_PREFIX="${DEPS_PREFIX}"
		-DCMAKE_INSTALL_LIBDIR=lib
		-DCMAKE_POSITION_INDEPENDENT_CODE=ON
		"${@}"
	)
	cmake_src_configure
	cmake_src_compile
	cmake --install "${BUILD_DIR}" || die
}

src_configure() {
	local wxconf w
	wxconf="gtk3-unicode-${WX_GTK_VER%%-*}"
	for w in "${CHOST}-${wxconf}" "${wxconf}"; do
		[[ -f ${ESYSROOT}/usr/$(get_libdir)/wx/config/${w} ]] && wxconf=${w} && break
	done || die "Failed to find wxWidgets configuration ${wxconf}"
	wxconf="${ESYSROOT}/usr/$(get_libdir)/wx/config/${wxconf}"

	# Options as in deps/OCCT/OCCT.cmake with SLIC3R_CAD=ON
	orca_build_dep "${WORKDIR}/OCCT-${OCCT_PV//./_}" \
		-DBUILD_LIBRARY_TYPE=Static \
		-DBUILD_CPP_STANDARD=C++17 \
		-DBUILD_DOC_Overview=OFF \
		-DBUILD_GTEST=OFF \
		-DBUILD_MODULE_ApplicationFramework=OFF \
		-DBUILD_MODULE_DataExchange=ON \
		-DBUILD_MODULE_Draw=OFF \
		-DBUILD_MODULE_FoundationClasses=OFF \
		-DBUILD_MODULE_ModelingAlgorithms=ON \
		-DBUILD_MODULE_ModelingData=OFF \
		-DBUILD_MODULE_Visualization=OFF \
		-DBUILD_USE_PCH=OFF \
		-DINSTALL_DIR_LAYOUT=Unix \
		-DINSTALL_DIR_BIN=bin/occt \
		-DINSTALL_DIR_CMAKE=lib/cmake/occt \
		-DINSTALL_DIR_INCLUDE=include/occt \
		-DINSTALL_DIR_LIB=lib/occt \
		-DUSE_DRACO=OFF \
		-DUSE_EIGEN=OFF \
		-DUSE_FFMPEG=OFF \
		-DUSE_FREEIMAGE=OFF \
		-DUSE_FREETYPE=OFF \
		-DUSE_OPENVR=OFF \
		-DUSE_RAPIDJSON=OFF \
		-DUSE_TBB=OFF \
		-DUSE_TK=OFF \
		-DUSE_VTK=OFF
	orca_build_dep "${WORKDIR}/SolveSpaceLib-${SLVS_COMMIT}"
	orca_build_dep "${WORKDIR}/Orca-deps-libnoise-${LIBNOISE_PV}" \
		-DCMAKE_POLICY_VERSION_MINIMUM=3.10
	orca_build_dep "${WORKDIR}/wxInspector-${WXINSPECTOR_PV}" \
		-DwxBUILD_SAMPLES=OFF \
		-DwxWidgets_CONFIG_EXECUTABLE="${wxconf}"

	local mycmakeargs=(
		# The internal libraries have no install rules
		-DBUILD_SHARED_LIBS=OFF
		-DCMAKE_PREFIX_PATH="${DEPS_PREFIX}"

		-DBBL_INTERNAL_TESTING=0
		-DBBL_RELEASE_TO_PUBLIC=1
		-DBUILD_TESTS=OFF
		-DCOLORED_OUTPUT=OFF
		-DORCA_BUILD_PYTHON_STUBGEN_MODULE=OFF
		# Not looked up at build time when set; see src_install
		-DORCA_BUNDLED_UV_EXECUTABLE="${EPREFIX}/usr/bin/uv"
		-DORCA_SYSTEM_PYTHON_HOME="${EPREFIX}/usr"
		-DORCA_TOOLS=OFF
		# The bundled FindOpenVDB looks for OpenEXR 2 (IlmBase)
		-DOPENVDB_FIND_MODULE_PATH="${ESYSROOT}/usr/$(get_libdir)/cmake/OpenVDB"
		-DPython3_EXECUTABLE="${PYTHON}"
		-DSLIC3R_BUILD_SANDBOXES=OFF
		-DSLIC3R_CAD=ON
		-DSLIC3R_FHS=ON
		-DSLIC3R_GTK=3
		-DSLIC3R_GUI=ON
		-DSLIC3R_PCH=OFF
		-DSLIC3R_SPNAV=$(usex spacenav)
		-DSLIC3R_STATIC=OFF
		-DwxWidgets_CONFIG_EXECUTABLE="${wxconf}"
	)
	cmake_src_configure
}

src_compile() {
	cmake_src_compile

	# Upstream ships the compiled catalogs only in its binary packages
	local po lang
	for po in localization/i18n/*/OrcaSlicer_*.po; do
		lang=${po%/*}
		lang=${lang##*/}
		mkdir -p resources/i18n/${lang} || die
		msgfmt --check-format --check-header \
			-o resources/i18n/${lang}/OrcaSlicer.mo "${po}" || die
	done
}

src_install() {
	cmake_src_install

	# Header-only library bundled in deps_src
	rm -r "${ED}"/usr/include "${ED}"/usr/lib/cmake || die
	rmdir --ignore-fail-on-non-empty "${ED}"/usr/lib || die

	# Python plugin dependencies are installed with uv, which is looked up
	# here when it was not installed at build time
	rm -rf "${ED}"/usr/share/${MY_PN}/tools || die
	dosym -r /usr/bin/uv /usr/share/${MY_PN}/tools/uv/uv

	# Fonts added at runtime with wxFont::AddPrivateFont crash Pango >= 1.48.
	# OrcaSlicer skips that when fontconfig already knows the fonts, which is
	# how upstream's Flatpak installs them. The GUI still reads them from
	# resources/fonts.
	dodir "${FONTDIR}"
	mv "${ED}"/usr/share/${MY_PN}/fonts/* "${ED}${FONTDIR}"/ || die
	rmdir "${ED}"/usr/share/${MY_PN}/fonts || die
	dosym -r "${FONTDIR}" /usr/share/${MY_PN}/fonts
}

orca_update_fontcache() {
	if [[ -z ${ROOT} ]]; then
		ebegin "Updating global fontcache"
		fc-cache -fs
		eend $?
	fi
}

pkg_postinst() {
	orca_update_fontcache
	xdg_pkg_postinst

	optfeature "installing the dependencies of Python plugins" dev-python/uv
	use spacenav && optfeature "3D mouse support through the spacenavd daemon" \
		app-misc/spacenavd
	elog "Network printing to Bambu Lab printers needs Bambu's proprietary"
	elog "network plugin, which OrcaSlicer offers to download on first use."
}

pkg_postrm() {
	orca_update_fontcache
	xdg_pkg_postrm
}
