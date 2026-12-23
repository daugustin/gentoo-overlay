#!/usr/bin/env bash
# Build the self-contained Linux artifact for media-gfx/comfy-desktop.
#
# Comfy Desktop is an Electron + Vue app managed with pnpm. A from-source
# build needs the network in every step: pnpm fetches ~1 GB of packages, the
# electron package downloads its runtime zip in postinstall, and
# electron-builder's install-app-deps downloads Electron's headers to rebuild
# node-pty. So the build runs here, once per version, and the ebuild only
# installs the result.
#
# What differs from upstream's own Linux .deb / AppImage (built by ToDesktop):
#   * Built from the git tag by electron-builder (--dir), no ToDesktop.
#   * No bundled bootstrap Python. Upstream ships a python-build-standalone
#     CPython + pygit2 + uv under resources/bootstrap-python to run
#     lib/git_operations.py and to create the template search venv; the
#     ebuild points resources/bootstrap-python/bin/{python3,uv} at the
#     system interpreter (with dev-python/pygit2) and dev-python/uv instead.
#   * Foreign-platform binaries (7zip-bin for mac/win/arm, node-pty
#     prebuilds for other OSes) are pruned.
#
# The build runs in a throwaway rootless podman container with the Node
# version from upstream's .nvmrc, so the host only needs podman, tar and xz.
#
# Usage: bash comfy-desktop-mkdist.sh [version]   (default version below)
# Output: comfy-desktop-<version>-dist.tar.xz in the current directory
#         (upload to https://files.hossie.de/gentoo/)
set -euo pipefail

PV_DEFAULT="1.4.0"
NODE_IMAGE="docker.io/library/node:24.22.3-bookworm"
PNPM_VERSION="10.28.1"

if [[ ${1:-} != --inner ]]; then
	PV="${1:-${PV_DEFAULT}}"
	OUTDIR="${PWD}"
	SELF="$(readlink -f "${BASH_SOURCE[0]}")"
	exec podman run --rm \
		--userns=keep-id \
		-e HOME=/tmp/home \
		-v "${SELF}:/mkdist.sh:ro,Z" \
		-v "${OUTDIR}:/out:Z" \
		"${NODE_IMAGE}" \
		bash /mkdist.sh --inner "${PV}"
fi

PV="${2:?version}"
P="comfy-desktop-${PV}"
WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT
SRC="${WORK}/src"
mkdir -p "${HOME}"

echo ">>> Cloning Comfy-Desktop v${PV}"
git clone --depth 1 --branch "v${PV}" \
	https://github.com/Comfy-Org/Comfy-Desktop.git "${SRC}"
cd "${SRC}"
COMMIT="$(git rev-parse HEAD)"

[[ $(node -p 'require("./package.json").version') == "${PV}" ]] \
	|| { echo "package.json version != ${PV}" >&2; exit 1; }

echo ">>> pnpm ${PNPM_VERSION} install (downloads Electron, rebuilds node-pty)"
npm install -g --prefix "${HOME}/.npm-global" "pnpm@${PNPM_VERSION}"
export PATH="${HOME}/.npm-global/bin:${PATH}"
export HUSKY=0
pnpm install --frozen-lockfile

echo ">>> electron-vite build"
pnpm exec electron-vite build

echo ">>> Dropping the bootstrap-python extraResource (system pygit2 instead)"
node - <<'NODE'
const fs = require('fs')
const YAML = require('yaml')
const doc = YAML.parse(fs.readFileSync('electron-builder.yml', 'utf8'))
const before = doc.linux.extraResources.length
doc.linux.extraResources = doc.linux.extraResources.filter(
  (r) => !String(r.from).startsWith('bootstrap-python/'))
if (doc.linux.extraResources.length !== before - 1) {
  throw new Error('bootstrap-python extraResource not found exactly once')
}
fs.writeFileSync('electron-builder.yml', YAML.stringify(doc))
NODE

echo ">>> electron-builder --linux dir"
pnpm exec electron-builder --linux dir --x64 --publish never

APP="${SRC}/dist/linux-unpacked"
[[ -x ${APP}/comfyui-desktop-2 && -f ${APP}/resources/app.asar \
	&& -f ${APP}/resources/lib/git_operations.py \
	&& -s ${APP}/resources/lib/fta-sidecar.pyz ]] \
	|| { echo "unexpected linux-unpacked layout" >&2; exit 1; }
[[ ! -e ${APP}/resources/bootstrap-python ]] \
	|| { echo "bootstrap-python was still bundled" >&2; exit 1; }

echo ">>> Pruning foreign-platform binaries"
UNPACKED="${APP}/resources/app.asar.unpacked/node_modules"
# 7zip-bin ships mac/win/linux-{arm,arm64,ia32} binaries; keep linux/x64.
for d in "${UNPACKED}"/7zip-bin/{mac,win} \
	"${UNPACKED}"/7zip-bin/linux/{arm,arm64,ia32}; do
	[[ -e ${d} ]] && rm -r "${d}"
done
[[ -x ${UNPACKED}/7zip-bin/linux/x64/7za ]] \
	|| { echo "7zip-bin linux/x64/7za missing" >&2; exit 1; }
# node-pty is rebuilt from source for Electron's ABI (build/Release); its
# N-API prebuilds for other platforms are dead weight and trip QA.
if [[ -d ${UNPACKED}/node-pty/prebuilds ]]; then
	find "${UNPACKED}/node-pty/prebuilds" -mindepth 1 -maxdepth 1 \
		! -name linux-x64 -exec rm -r {} +
fi
# Build intermediates of the node-pty rebuild.
find "${UNPACKED}/node-pty" -type d -name obj.target -prune -exec rm -r {} +
find "${UNPACKED}/node-pty" -type d \( -name deps -o -name third_party \) \
	-prune -exec rm -r {} +

echo ">>> Staging ${P}"
STAGE="${WORK}/${P}"
mkdir -p "${STAGE}"
cp -a "${APP}" "${STAGE}/app"
cp assets/Comfy_Logo_x512.png "${STAGE}/comfy-desktop.png"
cp LICENSE "${STAGE}/LICENSE"
cat > "${STAGE}/BUILD-INFO" <<EOF
version=${PV}
commit=${COMMIT}
node=$(node --version)
pnpm=${PNPM_VERSION}
electron=$(node -p 'require("electron/package.json").version')
EOF

echo ">>> Packing"
tar -C "${WORK}" --owner=0 --group=0 --numeric-owner --sort=name \
	-cJf "/out/${P}-dist.tar.xz" "${P}"
ls -l "/out/${P}-dist.tar.xz"
cat "${STAGE}/BUILD-INFO"
