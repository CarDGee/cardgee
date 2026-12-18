# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

# CarDGee Overlay

DISTUTILS_EXT=1
DISTUTILS_USE_PEP517=standalone
PYTHON_COMPAT=( python3_{13..14} )

inherit distutils-r1 git-r3 virtualx

DESCRIPTION="A full-featured, hackable tiling window manager written in Python"
HOMEPAGE="
	https://qtile.org/
	https://github.com/qtile/qtile/
	https://github.com/Gurjaka/qtile/tree/animations-wlroots
	https://github.com/qtile/qtile/pull/5963
"
# Default: upstream master. With USE=animations src_unpack switches to
# Gurjaka's animations-wlroots branch (qtile PR 5963).
EGIT_REPO_URI="https://github.com/qtile/qtile.git"
EGIT_BRANCH="master"

LICENSE="MIT"
SLOT="0"
IUSE="animations pulseaudio wayland"
REQUIRED_USE="animations? ( wayland )"

DEPEND="
	>=dev-python/cairocffi-1.7.0[${PYTHON_USEDEP}]
	>=dev-python/cffi-1.1.0:=[${PYTHON_USEDEP}]
	wayland? (
		dev-libs/libinput:=
		dev-libs/wayland
		gui-libs/wlroots:0.20
	)
"
RDEPEND="
	${DEPEND}
	dev-python/dbus-fast[${PYTHON_USEDEP}]
	dev-python/pygobject[${PYTHON_USEDEP}]
	>=dev-python/xcffib-1.14.0[${PYTHON_USEDEP}]
	x11-libs/cairo[X,xcb(+)]
	x11-libs/libnotify[introspection]
	x11-libs/pango
	pulseaudio? (
		dev-python/pulsectl-asyncio[${PYTHON_USEDEP}]
		media-libs/libpulse
	)
"
DEPEND+="
	wayland? (
		dev-libs/wayland-protocols
	)
"
BDEPEND="
	dev-python/setuptools[${PYTHON_USEDEP}]
	dev-python/setuptools-scm[${PYTHON_USEDEP}]
	test? (
		dev-python/isort[${PYTHON_USEDEP}]
		dev-python/libcst[${PYTHON_USEDEP}]
		media-gfx/imagemagick[X]
		x11-base/xorg-server[xephyr,xvfb]
		x11-terms/xterm
	)
	wayland? (
		dev-util/wayland-scanner
	)
"

EPYTEST_PLUGINS=( anyio pytest-{asyncio,httpbin,timeout} )
EPYTEST_RERUNS=5
: ${EPYTEST_TIMEOUT:=180}
distutils_enable_tests pytest

src_unpack() {
	if use animations; then
		EGIT_REPO_URI="https://github.com/Gurjaka/qtile.git"
		EGIT_BRANCH="animations-wlroots"
	fi
	git-r3_src_unpack
}

python_prepare_all() {
	distutils-r1_python_prepare_all

	mkdir bin || die
}

src_compile() {
	local -x CFFI_TMPDIR=${T}
	# git-r3 does not export .git, so setuptools-scm can't detect the version
	local -x SETUPTOOLS_SCM_PRETEND_VERSION="0.38.0.dev0+g${EGIT_VERSION:0:8}$(usev animations .animations)"
	local DISTUTILS_CONFIG_SETTINGS_JSON="{\"backend\": \"$(usex wayland wayland x11)\"}"
	distutils-r1_src_compile
}

src_test() {
	virtx distutils-r1_src_test
}

python_test() {
	local EPYTEST_DESELECT=(
		# mypy stuff
		test/test_check.py
		test/migrate/test_check_migrations.py

		# TODO
		test/shell_scripts/test_repl_server.py::test_repl_server_executes_code
	)

	cd "${BUILD_DIR}/install$(python_get_sitedir)" || die
	cp -R "${S}/test" . || die

	local -x TZ=UTC
	nonfatal epytest --backend=x11 $(usev wayland '--backend=wayland')
	local ret=${?}
	rm -rf test || die

	[[ ${ret} -eq 0 ]] || die -n "Tests failed with ${EPYTHON}"
}

python_install_all() {
	local DOCS=( CHANGELOG README.rst )
	distutils-r1_python_install_all

	insinto /usr/share/xsessions
	doins resources/qtile.desktop

	insinto /usr/share/wayland-sessions
	doins resources/qtile-wayland.desktop

	exeinto /etc/X11/Sessions
	newexe "${FILESDIR}"/qtile-session-r1 qtile
}

pkg_postinst() {
	if use animations; then
		elog "Window animations are disabled by default. To enable them, add this"
		elog "to ~/.config/qtile/config.py, replacing any existing wl_animation line:"
		elog
		elog "  from libqtile.config import Animation, WaylandAnimations"
		elog "  wl_animation = WaylandAnimations()"
		elog
		elog "Then run 'qtile check' and reload with:"
		elog "  qtile cmd-obj -o cmd -f reload_config"
		elog
		elog "That uses 200ms out_cubic for everything. To tune each type:"
		elog
		elog "  wl_animation = WaylandAnimations("
		elog "      default=Animation(duration=200, ease=\"out_cubic\"),"
		elog "      slide=Animation(duration=300, ease=\"in_out_cubic\"),  # switching groups"
		elog "      spawn=Animation(duration=150, ease=\"out_quart\"),     # open, move, resize"
		elog "      kill=Animation(duration=200, ease=\"in_quad\"),        # closing"
		elog "      dropdown=Animation(duration=250, ease=\"out_back\"),   # scratchpads"
		elog "  )"
		elog
		elog "Any type you leave out uses default. Available easings, each prefixed"
		elog "with in_, out_ or in_out_:"
		elog "  sine quad cubic quart quint expo circ back elastic bounce"
		elog
		elog "To disable them again, set wl_animation = None"
		elog
		elog
		elog "This is a CarDGee overlay ebuild"
		elog "A collection of ebuilds for my own personal use, that are not available on the portage tree."
		elog "There is no support whatsoever, but if you find a bug, please file an issue."
	fi
}
