# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

# submodule commits pinned by rocm-systems at tag therock-10.1
FMT_SHA=123913715afeb8a437e6388b4473fcc4753e1c9a
GLOG_SHA=7b134a5c82c0c0b5698bb6bf7a835b230c5638e4

inherit cmake

DESCRIPTION="Registration library for the ROCm profiler (used by rocprofv3 attach and roctx)"
HOMEPAGE="https://github.com/ROCm/rocm-systems/tree/develop/projects/rocprofiler-register"

# the release tarball ships empty external/ dirs for its git submodules
SRC_URI="
	https://github.com/ROCm/rocm-systems/releases/download/therock-${PV}/rocprofiler-register.tar.gz -> ${P}.tar.gz
	https://github.com/fmtlib/fmt/archive/${FMT_SHA}.tar.gz -> fmt-${FMT_SHA}.tar.gz
	https://github.com/google/glog/archive/${GLOG_SHA}.tar.gz -> glog-${GLOG_SHA}.tar.gz
"

LICENSE="MIT"
SLOT="0/$(ver_cut 1-2)"
KEYWORDS="~amd64"

S="${WORKDIR}/rocprofiler-register"

src_unpack() {
	unpack ${P}.tar.gz

	local pair name dir
	for pair in fmt:${FMT_SHA} glog:${GLOG_SHA} ; do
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
}

src_prepare() {
	# upstream forces libdir "lib"; honor the eclass-provided libdir instead
	sed -i '/^set(CMAKE_INSTALL_LIBDIR "lib")/d' CMakeLists.txt || die
	cmake_src_prepare
}

src_configure() {
	local mycmakeargs=(
		# no tests / samples
		-DBUILD_TESTING=OFF
		-DROCPROFILER_REGISTER_BUILD_TESTS=OFF
		-DROCPROFILER_REGISTER_BUILD_SAMPLES=OFF
	)
	cmake_src_configure
}

src_install() {
	cmake_src_install

	# test sources are installed regardless of ROCPROFILER_REGISTER_BUILD_TESTS
	rm -r "${ED}/usr/share/${PN}/tests" || die
}
