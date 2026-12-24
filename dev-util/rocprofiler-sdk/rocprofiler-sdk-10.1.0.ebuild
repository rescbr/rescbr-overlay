# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

# submodule commits pinned by rocm-systems at tag therock-10.1
ABSEIL_CPP_SHA=255c84dadd02
CEREAL_SHA=40a30defcb88
ELFIO_SHA=575bfdb12cd9
FILESYSTEM_SHA=8a2edd6d92ed
FMT_SHA=407c905e45ad
GOTCHA_SHA=b944da10ff9b
JSON_SHA=e41905fcb093
PERFETTO_SHA=eb5ef24c58d1
PTL_SHA=48df41625430
PYBIND11_SHA=914c06fb252b
YAML_CPP_SHA=7b469b4220f9
OTF2_PV=3.0.3

PYTHON_COMPAT=( python3_{12..14} )
inherit cmake python-single-r1

DESCRIPTION="ROCm Profiler SDK library and rocprofv3 tool"
HOMEPAGE="https://github.com/ROCm/rocm-systems/tree/develop/projects/rocprofiler-sdk"

# the release tarball ships empty external/ dirs for its git submodules
SRC_URI="
	https://github.com/ROCm/rocm-systems/releases/download/therock-${PV}/rocprofiler-sdk.tar.gz -> ${P}.tar.gz
	https://github.com/abseil/abseil-cpp/archive/${ABSEIL_CPP_SHA}.tar.gz -> abseil-cpp-${ABSEIL_CPP_SHA}.tar.gz
	https://github.com/jrmadsen/cereal/archive/${CEREAL_SHA}.tar.gz -> cereal-${CEREAL_SHA}.tar.gz
	https://github.com/serge1/ELFIO/archive/${ELFIO_SHA}.tar.gz -> elfio-${ELFIO_SHA}.tar.gz
	https://github.com/gulrak/filesystem/archive/${FILESYSTEM_SHA}.tar.gz -> filesystem-${FILESYSTEM_SHA}.tar.gz
	https://github.com/fmtlib/fmt/archive/${FMT_SHA}.tar.gz -> fmt-${FMT_SHA}.tar.gz
	https://github.com/ROCm/GOTCHA/archive/${GOTCHA_SHA}.tar.gz -> gotcha-${GOTCHA_SHA}.tar.gz
	https://github.com/nlohmann/json/archive/${JSON_SHA}.tar.gz -> json-${JSON_SHA}.tar.gz
	https://github.com/google/perfetto/archive/${PERFETTO_SHA}.tar.gz -> perfetto-${PERFETTO_SHA}.tar.gz
	https://github.com/jrmadsen/PTL/archive/${PTL_SHA}.tar.gz -> ptl-${PTL_SHA}.tar.gz
	https://github.com/pybind/pybind11/archive/${PYBIND11_SHA}.tar.gz -> pybind11-${PYBIND11_SHA}.tar.gz
	https://github.com/jbeder/yaml-cpp/archive/${YAML_CPP_SHA}.tar.gz -> yaml-cpp-${YAML_CPP_SHA}.tar.gz
	https://rocm-third-party-deps.s3.us-east-2.amazonaws.com/otf2-${OTF2_PV}.tar.gz
"

LICENSE="MIT
	|| ( Apache-2.0 Boost-1.0 )"
SLOT="0/$(ver_cut 1-2)"
KEYWORDS="~amd64"

REQUIRED_USE="${PYTHON_REQUIRED_USE}"

RDEPEND="
	dev-db/sqlite
	dev-libs/elfutils
	dev-util/hip:${SLOT}
	dev-util/rocprofiler-register:${SLOT}
	x11-libs/libdrm
	${PYTHON_DEPS}
"
DEPEND="
	${RDEPEND}
"
BDEPEND="
	>=dev-build/cmake-3.24
	dev-build/make
"

S="${WORKDIR}/rocprofiler-sdk"

src_unpack() {
	unpack ${P}.tar.gz

	local pair name dir
	for pair in abseil-cpp:${ABSEIL_CPP_SHA} cereal:${CEREAL_SHA} elfio:${ELFIO_SHA} \
		filesystem:${FILESYSTEM_SHA} fmt:${FMT_SHA} gotcha:${GOTCHA_SHA} json:${JSON_SHA} \
		perfetto:${PERFETTO_SHA} ptl:${PTL_SHA} pybind11:${PYBIND11_SHA} yaml-cpp:${YAML_CPP_SHA} ; do
		name="${pair%%:*}"
		mkdir -p "${S}/external/${name}" || die
		pushd "${S}/external/${name}" > /dev/null || die
		unpack "${name}-${pair##*:}.tar.gz"
		shopt -s dotglob nullglob
		dir=( * )
		[[ ${#dir[@]} -eq 1 && -d ${dir[0]} ]] || die "unexpected layout in ${name} archive"
		mv "${dir[0]}"/* . && rmdir "${dir[0]}" || die
		shopt -u dotglob nullglob
		popd > /dev/null || die
	done

	mkdir -p "${WORKDIR}/otf2" || die
	pushd "${WORKDIR}/otf2" > /dev/null || die
	unpack otf2-${OTF2_PV}.tar.gz
	popd > /dev/null || die
}

src_prepare() {
	# upstream forces libdir "lib"; honor the eclass-provided libdir instead
	sed -i '/^set(CMAKE_INSTALL_LIBDIR "lib")/d' CMakeLists.txt || die

	# the tools build their library paths from <prefix>/lib; the python
	# site-packages path (lib/pythonX.Y) keeps its original libdir
	sed -i -e 's#{ROCM_DIR}/lib\(64\)\?\(["/]\)#{ROCM_DIR}/'"$(get_libdir)"'\2#g' \
		-e 's#{ROCM_DIR}/lib64/python#{ROCM_DIR}/lib/python#g' \
		source/bin/*.py || die
	# the python modules are installed below <libdir>/pythonX.Y, which is
	# not the site-packages directory on gentoo
	local pysite="$(python_get_sitedir)"
	sed -i \
		-e "s#\${CMAKE_INSTALL_LIBDIR}/python\${Python3_VERSION_MAJOR}\.\${Python3_VERSION_MINOR}/site-packages#${pysite}#g" \
		-e "s#\${CMAKE_INSTALL_LIBDIR}/python3/site-packages#${pysite}#g" \
		source/lib/python/utilities.cmake || die
	cmake_src_prepare
}

src_install() {
	cmake_src_install

	# libgotcha is a runtime dependency of the python rocpd module (found via
	# the default loader path), not a dlopen'ed tool library
	mv "${ED}/usr/$(get_libdir)/${PN}"/libgotcha.so* "${ED}/usr/$(get_libdir)/" || die

	# test suites are installed regardless of ROCPROFILER_BUILD_TESTS
	rm -r "${ED}/usr/share/${PN}/tests" || die
}

src_configure() {
	local mycmakeargs=(
		-DCMAKE_INSTALL_PYTHONDIR="${EPREFIX}/usr/lib/python${EPYTHON#python}/site-packages"
		-DCMAKE_SKIP_INSTALL_RPATH=ON
		# no tests / samples / benchmarks
		-DBUILD_TESTING=OFF
		-DROCPROFILER_BUILD_TESTS=OFF
		-DROCPROFILER_BUILD_SAMPLES=OFF
		-DROCPROFILER_BUILD_BENCHMARK=OFF
		-DROCPROFILER_BUILD_DOCS=OFF
		# use the system sqlite instead of the vendored one
		-DROCPROFILER_BUILD_SQLITE3=OFF
		# single python target, see PYTHON_COMPAT
		-DROCPROFILER_PYTHON_VERSIONS="${EPYTHON#python}"
		# otf2 is fetched by FetchContent at configure time
		-DFETCHCONTENT_FULLY_DISCONNECTED=ON
		-DFETCHCONTENT_SOURCE_DIR_OTF2-SOURCE="${WORKDIR}/otf2/otf2-${OTF2_PV}"
	)
	cmake_src_configure
}
