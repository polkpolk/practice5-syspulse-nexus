#!/usr/bin/env bash
set -euo pipefail

version=$(sed -nE 's/^const Version = "([0-9]+\.[0-9]+\.[0-9]+)"$/\1/p' main.go)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ $(dist/syspulse --version) == "syspulse $version" ]]

root="build/syspulse_${version}"
package="dist/syspulse_${version}_amd64.deb"
install -d -m 0755 "$root/DEBIAN" "$root/usr/bin"
install -m 0755 dist/syspulse "$root/usr/bin/syspulse"
cat > "$root/DEBIAN/control" <<EOF
Package: syspulse
Version: $version
Section: utils
Priority: optional
Architecture: amd64
Maintainer: DevOps Team <devops@example.com>
Description: Lightweight CLI tool for a system health snapshot
 Reads /proc and reports uptime, load average and memory info.
Depends: libc6 (>= 2.17)
EOF
chmod 0644 "$root/DEBIAN/control"
export SOURCE_DATE_EPOCH=1704067200
dpkg-deb --build --root-owner-group "$root" "$package"
dpkg-deb -I "$package"
dpkg-deb -c "$package" | tee dist/contents.txt
grep -E '^-rwxr-xr-x root/root .* \./usr/bin/syspulse$' dist/contents.txt
sha256sum "$package"
printf '%s\n' "$version" > dist/version.txt
