#!/bin/sh
# Build the complete local release artifact set for every supported platform
# from a clean checkout, into dist/release/.
#
#   ./scripts/package/build-release.sh [version]
#
# Produces, for each of darwin/linux/windows on amd64 and arm64:
#   - a .zip archive (every platform, as requested)
#   - a .tar.gz archive for the unix platforms (matches the GoReleaser layout)
#   - a macOS .dmg per architecture
#   - a Debian .deb and an Arch/Omarchy .pkg.tar.zst via nfpm
#   - a checksums.txt over every artifact
#
# This is the unsigned local path. GoReleaser remains the signing/notarizing
# release path, so the macOS DMGs and the Windows installer it would build are
# unsigned here. Archive names follow the same bvr-cli_<version>_<os>_<arch>
# convention the GitHub releases page uses.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
VERSION=${1:-1.3.0}
OUT=${OUT_DIR:-"$ROOT/dist/release"}
STAGING="$OUT/.staging"

LDFLAGS="-s -w -X github.com/richavery/bvr-cli/internal/version.Version=$VERSION"

rm -rf "$STAGING"
mkdir -p "$OUT" "$STAGING"

license_file=
for candidate in LICENSE LICENSE.md LICENSE.txt; do
	if [ -f "$ROOT/$candidate" ]; then
		license_file="$ROOT/$candidate"
		break
	fi
done
[ -n "$license_file" ] || { echo 'no LICENSE file found' >&2; exit 1; }

# Map Go's arch names onto the spellings the archives use.
archive_arch() {
	case "$1" in
		amd64) echo x86_64 ;;
		arm64) echo arm64 ;;
		386) echo i386 ;;
		*) echo "$1" ;;
	esac
}

archive_os() {
	case "$1" in
		darwin) echo Darwin ;;
		linux) echo Linux ;;
		windows) echo Windows ;;
		*) echo "$1" ;;
	esac
}

build_binary() {
	os=$1
	arch=$2
	dst=$3
	mkdir -p "$(dirname "$dst")"
	GOWORK=off CGO_ENABLED=0 GOEXPERIMENT=greenteagc \
		GOOS="$os" GOARCH="$arch" \
		go build -trimpath -ldflags="$LDFLAGS" -o "$dst" "$ROOT"
	printf 'built %s/%s\n' "$os" "$arch"
}

# --- completions and manpages for the archives and packages ------------------
# nfpm globs literal contents paths, so these have to land where the tracked
# nfpm configs point before packaging runs.
gen_docs() {
	host_bin="$STAGING/bvr-cli-host"
	GOWORK=off CGO_ENABLED=0 GOEXPERIMENT=greenteagc go build -o "$host_bin" "$ROOT"
	mkdir -p "$ROOT/packaging/nfpm/completions" "$ROOT/packaging/nfpm/manpages"
	"$host_bin" completion bash > "$ROOT/packaging/nfpm/completions/bvr-cli.bash"
	"$host_bin" completion zsh > "$ROOT/packaging/nfpm/completions/_bvr-cli"
	"$host_bin" completion fish > "$ROOT/packaging/nfpm/completions/bvr-cli.fish"
	"$host_bin" man | gzip -c > "$ROOT/packaging/nfpm/manpages/bvr-cli.1.gz"
	rm -f "$host_bin"
}

gen_docs

# --- archives ----------------------------------------------------------------
# Lay out a directory matching the GoReleaser archive, then compress it. The
# tree is wrapped in a bvr-cli_<version>_<os>_<arch>/ directory the way
# wrap_in_directory does upstream.
archive() {
	os=$1
	arch=$2
	name="bvr-cli_${VERSION}_$(archive_os "$os")_$(archive_arch "$arch")"
	stage="$STAGING/archive-$os-$arch/$name"
	rm -rf "$STAGING/archive-$os-$arch"
	mkdir -p "$stage/completions" "$stage/manpages"

	bin=bvr-cli
	[ "$os" = windows ] && bin=bvr-cli.exe
	build_binary "$os" "$arch" "$stage/$bin"
	cp "$ROOT/README.md" "$stage/README.md"
	cp "$license_file" "$stage/LICENSE.md"
	cp "$ROOT/packaging/nfpm/completions/bvr-cli.bash" "$stage/completions/"
	cp "$ROOT/packaging/nfpm/completions/_bvr-cli" "$stage/completions/"
	cp "$ROOT/packaging/nfpm/completions/bvr-cli.fish" "$stage/completions/"
	cp "$ROOT/packaging/nfpm/manpages/bvr-cli.1.gz" "$stage/manpages/"

	# Zip every platform; add a tarball for the unix platforms to match the
	# format the release page already serves.
	rm -f "$OUT/$name.zip"
	(
		cd "$STAGING/archive-$os-$arch"
		zip -qr "$OUT/$name.zip" "$name"
	)
	if [ "$os" != windows ]; then
		rm -f "$OUT/$name.tar.gz"
		(
			cd "$STAGING/archive-$os-$arch"
			tar -czf "$OUT/$name.tar.gz" "$name"
		)
	fi
	rm -rf "$STAGING/archive-$os-$arch"
	printf 'archived %s (%s/%s)\n' "$name" "$os" "$arch"
}

for os in darwin linux windows; do
	for arch in amd64 arm64; do
		archive "$os" "$arch"
	done
done

# --- macOS disk images -------------------------------------------------------
# hdiutil can only lay down a volume for the host platform, so each
# architecture gets its own image and both mount natively on either Mac.
dmg() {
	arch=$1
	stage="$STAGING/dmg-$arch"
	rm -rf "$stage"
	mkdir -p "$stage"
	build_binary darwin "$arch" "$stage/bvr-cli"
	cp "$ROOT/README.md" "$stage/README.txt"
	cp "$license_file" "$stage/LICENSE.txt"
	dmg_out="$OUT/bvr-cli_${VERSION}_darwin_${arch}.dmg"
	rm -f "$dmg_out"
	hdiutil create -quiet -volname "BVR CLI $VERSION" -srcfolder "$stage" \
		-ov -format UDZO "$dmg_out"
	rm -rf "$stage"
	printf 'packaged %s\n' "$dmg_out"
}

if command -v hdiutil >/dev/null 2>&1; then
	dmg arm64
	dmg amd64
else
	printf 'skipping DMGs: hdiutil not available\n' >&2
fi

# --- Linux system packages ---------------------------------------------------
# The nfpm configs are tracked templates; nfpm expands ${VARS} from the
# environment itself, so the version never has to be edited into a file.
linux_package() {
	format=$1
	arch=$2
	case "$format" in
		deb)
			BVR_DEB_ARCH=$arch
			export BVR_DEB_ARCH
			config=packaging/nfpm/deb.yaml
			;;
		archlinux)
			case "$arch" in
				amd64) BVR_ARCH_ARCH=x86_64 ;;
				arm64) BVR_ARCH_ARCH=aarch64 ;;
				*) printf 'unhandled arch %s\n' "$arch" >&2; return 1 ;;
			esac
			export BVR_ARCH_ARCH
			config=packaging/nfpm/archlinux.yaml
			;;
		*) printf 'unknown format %s\n' "$format" >&2; return 1 ;;
	esac

	bin="$ROOT/dist/pkg-staging/bvr-cli"
	rm -rf "$ROOT/dist/pkg-staging"
	build_binary linux "$arch" "$bin"
	export BVR_VERSION="$VERSION"

	(
		cd "$ROOT"
		nfpm package -f "$config" -p "$format" -t "$OUT"
	)

	# Rename the Debian artifact to the platform-suffixed name the release page
	# uses; nfpm names it bvr-cli_<version>_<arch>.deb.
	case "$format" in
		deb) mv -f "$OUT/bvr-cli_${VERSION}_${arch}.deb" "$OUT/bvr-cli_${VERSION}_linux_${arch}.deb" 2>/dev/null || true ;;
	esac
	rm -rf "$(dirname "$bin")"
	printf 'packaged %s/%s\n' "$format" "$arch"
}

if command -v nfpm >/dev/null 2>&1; then
	linux_package deb amd64
	linux_package deb arm64
	linux_package archlinux amd64
	linux_package archlinux arm64
else
	printf 'skipping deb/archlinux: nfpm not available\n' >&2
fi

# --- checksums ---------------------------------------------------------------
(
	cd "$OUT"
	rm -f checksums.txt
	# Only hash top-level artifacts; skip the staging directory.
	for f in *; do
		[ -f "$f" ] || continue
		[ "$f" = checksums.txt ] && continue
		shasum -a 256 "$f"
	done > checksums.txt
)
printf 'wrote %s\n' "$OUT/checksums.txt"

rm -rf "$STAGING"

printf '\nRelease artifacts for %s in %s:\n' "$VERSION" "$OUT"
ls -1 "$OUT"
