# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{13..15} )
ROCM_VERSION=10.0  # controls AMDGPU_TARGETS
ROCM_MIN_VERSION=6.3  # ggml/src/ggml-hip/CMakeLists.txt

inherit cmake cuda flag-o-matic python-any-r1 rocm toolchain-funcs

MY_PN="llama.cpp"

# On a bump, take the number from
# https://github.com/ggml-org/llama.cpp/releases/download/v${PV}/nightly-tag.txt
# and the commit from the v${PV} tag.
LLAMA_BUILD_NUMBER="13368"
LLAMA_BUILD_COMMIT="7b923e60a"
LLAMA_UI_P="llama-b${LLAMA_BUILD_NUMBER}"
# must match MODEL_HASH in tests/CMakeLists.txt, or the tests try to download it
STORIES15M_COMMIT="7ab42450e893fb3e3e2831676418ebf062aa5be6"
STORIES15M_P="ggml-org-dev_stories15M-q4_0-${STORIES15M_COMMIT}"

DESCRIPTION="Port of Facebook's LLaMA model in C/C++"
HOMEPAGE="https://llama.app/ https://github.com/ggml-org/llama.cpp"
SRC_URI="
	https://github.com/ggml-org/${MY_PN}/archive/refs/tags/v${PV}.tar.gz
		-> ${P}.tar.gz
	test? (
		https://huggingface.co/ggml-org-dev/stories15M/resolve/${STORIES15M_COMMIT}/stories15M-q4_0.gguf
			-> ${STORIES15M_P}.gguf
	)
	web? (
		https://github.com/ggml-org/${MY_PN}/releases/download/b${LLAMA_BUILD_NUMBER}/${LLAMA_UI_P}-ui.tar.gz
	)
"
S="${WORKDIR}/${MY_PN}-${PV}"

# BSD-2: vendor/hash/xxhash
LICENSE="MIT BSD-2"
SLOT="0"
KEYWORDS="~amd64"

X86_CPU_FLAGS=(
	amx_bf16
	amx_int8
	amx_tile
	avx
	avx2
	avx512_bf16
	avx512_vnni
	avx512f
	avx512vbmi
	avx_vnni
	bmi2
	f16c
	fma3
	sse4_2
)
CPU_FLAGS=( "${X86_CPU_FLAGS[@]/#/cpu_flags_x86_}" )

IUSE="
	${CPU_FLAGS[*]}
	blas blis cuda examples flexiblas openblas opencl openmp openssl rdma
	rocm test vulkan +web
"
REQUIRED_USE="
	blas? ( ?? ( blis openblas ) )
	rocm? ( ${ROCM_REQUIRED_USE} )
"

unset X86_CPU_FLAGS CPU_FLAGS

RESTRICT="!test? ( test )"

COMMON_DEPEND="
	blas? (
		virtual/blas[flexiblas=]
		flexiblas? ( sci-libs/flexiblas:=[blis?,openblas?,openmp?] )
		!flexiblas? (
			blis? ( sci-libs/blis:=[openmp?] )
			openblas? ( sci-libs/openblas:=[openmp?] )
		)
	)
	cuda? ( dev-util/nvidia-cuda-toolkit:= )
	openssl? ( dev-libs/openssl:= )
	rdma? ( sys-cluster/rdma-core )
	rocm? (
		>=dev-util/hip-${ROCM_MIN_VERSION}:=
		>=sci-libs/hipBLAS-${ROCM_MIN_VERSION}:=
		>=sci-libs/rocBLAS-${ROCM_MIN_VERSION}:=
	)
	vulkan? ( >=media-libs/shaderc-2026.4 )
"
DEPEND="
	${COMMON_DEPEND}
	opencl? ( dev-util/opencl-headers )
	vulkan? (
		dev-util/spirv-headers
		dev-util/vulkan-headers
	)
"
RDEPEND="
	${COMMON_DEPEND}
	opencl? ( dev-libs/opencl-icd-loader )
	vulkan? ( media-libs/vulkan-loader )
"
BDEPEND="
	blas? ( virtual/pkgconfig )
	opencl? ( ${PYTHON_DEPS} )
	test? ( $(python_gen_any_dep 'dev-python/jinja2[${PYTHON_USEDEP}]') )
	vulkan? ( virtual/pkgconfig )
"

PATCHES=(
	"${FILESDIR}"/${PN}-1.2.0-system-shaderc.patch
)

# Print the value for CMAKE_CUDA_ARCHITECTURES, or nothing to keep upstream's
# defaults. CUDAARCHS is already in CMake syntax (89;120); TORCH_CUDA_ARCH_LIST
# is converted (8.9 -> 89-real, 8.9+PTX -> 89).
llama_cuda_archs() {
	if [[ -n ${CUDAARCHS} ]]; then
		echo "${CUDAARCHS// /;}"
		return
	fi

	local arch archs=()
	for arch in ${TORCH_CUDA_ARCH_LIST//;/ }; do
		if [[ ${arch} =~ ^([0-9]+)\.([0-9]a?)(\+PTX)?$ ]]; then
			arch="${BASH_REMATCH[1]}${BASH_REMATCH[2]}"
			[[ -z ${BASH_REMATCH[3]} ]] && arch+="-real"
			archs+=( "${arch}" )
		else
			ewarn "Cannot convert '${arch}' from TORCH_CUDA_ARCH_LIST, using"
			ewarn "upstream's default architectures. Set CUDAARCHS instead."
			return
		fi
	done
	local IFS=";"
	echo "${archs[*]}"
}

python_check_deps() {
	if use test; then
		python_has_version "dev-python/jinja2[${PYTHON_USEDEP}]"
	fi
}

pkg_pretend() {
	[[ ${MERGE_TYPE} != binary ]] && use openmp && tc-check-openmp
}

pkg_setup() {
	if use opencl || use test; then
		python-any-r1_pkg_setup
	fi

	[[ ${MERGE_TYPE} != binary ]] && use openmp && tc-check-openmp
}

src_prepare() {
	cmake_src_prepare

	if use cuda; then
		cuda_src_prepare
		filter-lto # bug #983121
	fi

	if use test; then
		mkdir -p "${BUILD_DIR}" || die
		cp "${DISTDIR}/${STORIES15M_P}.gguf" \
			"${BUILD_DIR}/stories15M-q4_0.gguf" || die
	fi

	if use web; then
		# scripts/ui-assets.cmake embeds these in preference to
		# running npm or downloading, bug #979245
		mv "${WORKDIR}/${LLAMA_UI_P}" ui/apps/chat/dist || die
	fi
}

src_configure() {
	# Upstream releases are built with it, and cmake.eclass drops the default
	# one. Otherwise asserts run in the CPU kernels, and every Vulkan shader
	# is validated when it is compiled at runtime.
	append-cppflags -DNDEBUG

	local mycmakeargs=(
		-DLLAMA_BUILD_IS_DEV=OFF
		-DLLAMA_BUILD_NUMBER="${LLAMA_BUILD_NUMBER}"
		-DLLAMA_BUILD_COMMIT="${LLAMA_BUILD_COMMIT}"
		-DLLAMA_BUILD_EXAMPLES=$(usex examples)
		-DLLAMA_BUILD_SERVER=ON
		-DLLAMA_BUILD_TESTS=$(usex test)
		-DLLAMA_TESTS_INSTALL=OFF
		-DLLAMA_OPENSSL=$(usex openssl)

		# No npm build and no download; USE=web provides the files
		-DLLAMA_BUILD_UI=OFF
		-DLLAMA_USE_PREBUILT_UI=OFF

		# avoid clashing with sci-ml/ggml and app-accessibility/whisper-cpp
		-DCMAKE_INSTALL_INCLUDEDIR="include/${MY_PN}"
		-DCMAKE_INSTALL_LIBDIR="$(get_libdir)/${MY_PN}"
		-DCMAKE_INSTALL_RPATH="\$ORIGIN/../$(get_libdir)/${MY_PN};\$ORIGIN"

		-DGGML_NATIVE=OFF # don't set march
		-DGGML_CCACHE=OFF
		-DGGML_LTO=OFF # only adds flags

		-DGGML_AMX_BF16=$(usex cpu_flags_x86_amx_bf16)
		-DGGML_AMX_INT8=$(usex cpu_flags_x86_amx_int8)
		-DGGML_AMX_TILE=$(usex cpu_flags_x86_amx_tile)
		-DGGML_AVX=$(usex cpu_flags_x86_avx)
		-DGGML_AVX2=$(usex cpu_flags_x86_avx2)
		-DGGML_AVX512=$(usex cpu_flags_x86_avx512f)
		-DGGML_AVX512_BF16=$(usex cpu_flags_x86_avx512_bf16)
		-DGGML_AVX512_VBMI=$(usex cpu_flags_x86_avx512vbmi)
		-DGGML_AVX512_VNNI=$(usex cpu_flags_x86_avx512_vnni)
		-DGGML_AVX_VNNI=$(usex cpu_flags_x86_avx_vnni)
		-DGGML_BMI2=$(usex cpu_flags_x86_bmi2)
		-DGGML_F16C=$(usex cpu_flags_x86_f16c)
		-DGGML_FMA=$(usex cpu_flags_x86_fma3)
		-DGGML_SSE42=$(usex cpu_flags_x86_sse4_2)

		-DGGML_BLAS=$(usex blas)
		-DGGML_CUDA=$(usex cuda)
		-DGGML_CUDA_NCCL=OFF # automagic, not packaged
		-DGGML_HIP=$(usex rocm)
		-DGGML_OPENCL=$(usex opencl)
		-DGGML_OPENMP=$(usex openmp)
		-DGGML_RPC=ON
		-DGGML_RPC_RDMA=$(usex rdma)
		-DGGML_VULKAN=$(usex vulkan)
		-DGGML_VULKAN_SYSTEM_SHADERC=ON
	)

	if use blas; then
		if use flexiblas; then
			mycmakeargs+=( -DGGML_BLAS_VENDOR=FlexiBLAS )
		elif use blis; then
			mycmakeargs+=( -DGGML_BLAS_VENDOR=FLAME )
		elif use openblas; then
			mycmakeargs+=( -DGGML_BLAS_VENDOR=OpenBLAS )
		else
			mycmakeargs+=(
				-DGGML_BLAS_VENDOR=Generic
				# https://cmake.org/cmake/help/latest/module/FindBLAS.html
				-DBLA_PREFER_PKGCONFIG=ON
				-DBLA_PKGCONFIG_BLAS=cblas
			)
		fi
	fi

	if use cuda; then
		local -x CUDAHOSTCXX="$(cuda_gccdir)"
		# tries to recreate dev symlinks
		cuda_add_sandbox
		addpredict "/dev/char/"

		# Upstream presets its own list, so CMake never reads CUDAARCHS
		local cuda_archs="$(llama_cuda_archs)"
		if [[ -n ${cuda_archs} ]]; then
			einfo "Building for CUDA architectures: ${cuda_archs}"
			mycmakeargs+=( -DCMAKE_CUDA_ARCHITECTURES="${cuda_archs}" )
		else
			elog "Building for upstream's default CUDA architectures. To build only"
			elog "for your GPU, set CUDAARCHS (e.g. 89) or TORCH_CUDA_ARCH_LIST"
			elog "(e.g. 8.9) in make.conf."
		fi
	fi

	if use rocm; then
		# Changing compiler with rocm_use_{hipcc,clang} is not necessary
		# Pass HIP compatible flags using dedicated CMake variables
		mycmakeargs+=(
			-DGPU_TARGETS="$(get_amdgpu_flags)"
			-DCMAKE_HIP_FLAGS="$(test-flags-HIPCXX ${CXXFLAGS}) -DNDEBUG"
			# cmake.eclass clears per-build-type flags for C/CXX only; drop
			# CMake's "-O2 -g -DNDEBUG" for HIP
			-DCMAKE_HIP_FLAGS_${CMAKE_BUILD_TYPE^^}=
		)
	fi

	cmake_src_configure
}

src_test() {
	local CMAKE_SKIP_TESTS=(
		# need network access
		test-arg-parser
		test-tokenizers-ggml-vocabs
		# need the llama-cpp-scripts Python project
		test-conversion-fp8
		test-kv-cache-scales
	)
	cmake_src_test
}

src_install() {
	cmake_src_install

	dodoc -r docs

	local readme tool
	for readme in tools/*/README.md; do
		tool=${readme#tools/}
		newdoc "${readme}" "README-${tool%/README.md}.md"
	done
}
