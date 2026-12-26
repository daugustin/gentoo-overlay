# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit go-module systemd

DESCRIPTION="Hot-swap between multiple LLM inference servers with OpenAI-compatible API"
HOMEPAGE="https://github.com/mostlygeek/llama-swap"
SRC_URI="
	https://github.com/mostlygeek/llama-swap/archive/v${PV}.tar.gz -> ${P}.tar.gz
	https://files.hossie.de/gentoo/distfiles/${P}-vendor.tar.xz
"

LICENSE="MIT"
# Dependent licenses (vendor/ and the embedded UI bundle)
LICENSE+=" Apache-2.0 BSD BSD-2 ISC"
SLOT="0"
KEYWORDS="~amd64"
IUSE="ui"

BDEPEND="
	>=dev-lang/go-1.27.3
	ui? ( >=net-libs/nodejs-22.12[npm] )
"

src_compile() {
	local tags=embed_src

	if use ui; then
		# vite writes into internal/server/ui_dist, embedded via embed_ui
		pushd ui >/dev/null || die
		npm run build || die "npm build failed"
		popd >/dev/null || die
		tags+=",embed_ui"
	fi

	# Same as upstream's "make src": copy the non-test Go/TS/Svelte source
	# into _src for the Help agent's code__* tools (embed_src build tag).
	# Unlike upstream, skip vendor/ so dependencies are not embedded.
	local srcdir=internal/mcptools/sourcecode/_src
	mkdir -p "${srcdir}" || die
	find . \
		\( -name node_modules -o -path ./vendor -o -path "./${srcdir}" \) -prune -o \
		-type f \( \( -name '*.go' ! -name '*_test.go' \) -o \
		\( -path './ui/*' \( \( -name '*.ts' ! -name '*.test.ts' \) \
		-o -name '*.svelte' \) \) \) -print0 \
		| tar -cf - --null -T - | tar -xf - -C "${srcdir}"
	assert "copying embedded source failed"

	local commit build_date
	commit=$(head -c 7 .git-commit) || die
	build_date=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

	ego build \
		-tags "${tags}" \
		-ldflags "
			-X main.version=v${PV}
			-X main.commit=${commit}
			-X main.date=${build_date}
		" \
		-o llama-swap .
}

src_install() {
	dobin llama-swap

	# the root config.example.yaml is only a pointer to docs/
	dodoc README.md CHANGELOG.md docs/config.example.yaml
	docompress -x /usr/share/doc/${PF}/config.example.yaml

	systemd_douserunit "${FILESDIR}"/llama-swap.service
}

pkg_postinst() {
	elog "To run llama-swap as a systemd user service:"
	elog "  mkdir -p ~/.config/llama-swap"
	elog "  cp ${EROOT}/usr/share/doc/${PF}/config.example.yaml \\"
	elog "    ~/.config/llama-swap/config.yaml"
	elog "  systemctl --user enable --now llama-swap.service"
	elog
	elog "It listens on 127.0.0.1:8080 by default. To change the config path,"
	elog "listen address or add options, set LLAMA_SWAP_CONFIG,"
	elog "LLAMA_SWAP_LISTEN or LLAMA_SWAP_ARGS in"
	elog "~/.config/llama-swap/llama-swap.env"
}
