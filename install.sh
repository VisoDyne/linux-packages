#!/bin/sh
# Adds the signed VisoDyne package repository and installs VisoDyne Battery Monitor.
#   wget -qO- https://packages.visodyne.com/install.sh | sudo sh
# Updates then come from apt/dnf. Safe to run again.
set -eu
url="https://packages.visodyne.com"
pkg=visodyne-battery-monitor

die() { echo "VisoDyne installer: $*" >&2; exit 1; }
unsupported() {
  die "${PRETTY_NAME:-this system} is not supported by the package repository. Download the AppImage or tar.gz from https://visodyne.com instead."
}

[ "$(id -u)" -eq 0 ] || die "run as root: wget -qO- $url/install.sh | sudo sh"
if command -v curl >/dev/null 2>&1; then
  dl() { curl -fsSL "$url/$1" -o "$2"; }
elif command -v wget >/dev/null 2>&1; then
  dl() { wget -qO "$2" "$url/$1"; }
else
  die "install curl or wget first"
fi
[ -r /etc/os-release ] || die "cannot detect the Linux distribution"
. /etc/os-release
[ "$(uname -m)" = x86_64 ] || unsupported

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

if command -v apt-get >/dev/null 2>&1; then
  codename="${UBUNTU_CODENAME:-${VERSION_CODENAME:-}}"
  [ -n "$codename" ] && dl "apt/visodyne-$codename.sources" "$tmp/sources" 2>/dev/null || unsupported
  dl visodyne-archive-keyring.gpg "$tmp/keyring"
  dl apt/visodyne.pref "$tmp/pref"
  install -d -m 0755 /etc/apt/keyrings
  install -m 0644 "$tmp/keyring" /etc/apt/keyrings/visodyne-archive-keyring.gpg
  install -m 0644 "$tmp/sources" /etc/apt/sources.list.d/visodyne.sources
  install -m 0644 "$tmp/pref" /etc/apt/preferences.d/visodyne.pref
  apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -y "$pkg"
elif command -v dnf >/dev/null 2>&1; then
  if [ "${ID:-}" = fedora ]; then family=fedora; else family=el; fi
  ver="${VERSION_ID%%.*}"
  dl "rpm/$family/$ver/x86_64/repodata/repomd.xml" "$tmp/repomd.xml" 2>/dev/null || unsupported
  if [ "$family" = el ]; then
    # Dependencies come from EPEL. Alma/Rocky ship epel-release; RHEL needs the URL.
    dnf install -y epel-release || dnf install -y "https://dl.fedoraproject.org/pub/epel/epel-release-latest-$ver.noarch.rpm"
  fi
  dl "rpm/visodyne-$family.repo" "$tmp/repo"
  install -m 0644 "$tmp/repo" /etc/yum.repos.d/visodyne.repo
  dnf install -y "$pkg"
else
  unsupported
fi
echo "VisoDyne Battery Monitor installed. Updates come with your normal system updates."
