#!/usr/bin/env bash
# Resmî Claude Desktop .deb'ini doğrular ve Fedora RPM'ine çevirir.
#   curl -fsSL https://claude.frondev.com | bash
#   claude-rpm.sh          üret ve dnf ile kur (gerekirse sudo sorar); --install ile aynı
#   claude-rpm.sh --build  yalnızca RPM'i üret, yolunu yazdır
# Kurulu sürüm zaten güncelse hiçbir şey yapmaz. FORCE=1 ile yine de üretir.
set -euo pipefail
# Her şey main içinde: `curl | bash` yarıda kesilirse eksik betik çalışmaz.
main() {
export LC_ALL=C
BASE=https://downloads.claude.ai/claude-desktop
REPO=$BASE/apt/stable
FPR=31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE   # code.claude.com/docs/en/desktop-linux
CACHE=${CLAUDE_RPM_CACHE:-${XDG_CACHE_HOME:-${HOME:-/root}/.cache}/claude-rpm}
[[ $(uname -m) == x86_64 ]] || { echo "Yalnızca x86_64" >&2; exit 1; }
DEPS="gtk3 libnotify nss xdg-utils at-spi2-core libdrm mesa-libgbm libxcb libsecret libXtst libuuid pipewire-libs xdg-desktop-portal glib2"
SUDO=(); ((EUID)) && SUDO=(sudo)
# Eksik paketleri normal depolardan (imza kontrolü açık) kurar; --build ile yalnızca söyler.
need() {
  local p miss=()
  for p in "$@"; do rpm -q --whatprovides "$p" >/dev/null 2>&1 || miss+=("$p"); done
  ((${#miss[@]})) || return 0
  [[ $MODE == --install ]] || { echo "Eksik paketler: sudo dnf install ${miss[*]}" >&2; exit 1; }
  "${SUDO[@]}" dnf -y install "${miss[@]}"
}
MODE=${1:---install}
[[ $MODE == --install || $MODE == --build ]] || { echo "Kullanım: claude-rpm [--install | --build]" >&2; exit 2; }
command -v dnf >/dev/null || { echo "dnf bulunamadı; betik Fedora içindir" >&2; exit 1; }
need rpm-build binutils gnupg2 tar xz gawk findutils
mkdir -p "$CACHE"; T=$(mktemp -d "$CACHE/build.XXXXXX"); trap 'rm -rf -- "$T"' EXIT
get() { curl -fsSL --retry 3 --connect-timeout 15 "$1" -o "$2"; }
die() { echo "HATA: $*" >&2; exit 1; }

# 1) İmza -> Packages -> .deb zinciri
get "$BASE/key.asc" "$T/key.asc"
get "$REPO/dists/stable/Release" "$T/Release"
get "$REPO/dists/stable/Release.gpg" "$T/Release.gpg"
get "$REPO/dists/stable/main/binary-amd64/Packages" "$T/Packages"
mkdir -m700 "$T/gpg"
gpg --homedir "$T/gpg" --batch -q --import "$T/key.asc" 2>/dev/null
st=$(gpg --homedir "$T/gpg" --batch --status-fd 1 --verify "$T/Release.gpg" "$T/Release" 2>/dev/null) || die "Release imzası geçersiz"
grep -q "^\[GNUPG:\] VALIDSIG $FPR " <<<"$st" || die "imza beklenen anahtardan değil"
until_=$(sed -n 's/^Valid-Until: //p' "$T/Release")
[[ -z $until_ || $(date -d "$until_" +%s) -gt $(date +%s) ]] || die "depo dizininin süresi dolmuş"
want=$(awk '/^SHA256:/{f=1;next} /^[^ ]/{f=0} f&&$3=="main/binary-amd64/Packages"{print $1}' "$T/Release")
echo "$want  $T/Packages" | sha256sum -c --quiet || die "Packages özeti tutmuyor"

read -r VER FILE SHA < <(awk -v RS= -F'\n' '{p=v=f=s=""; for(i=1;i<=NF;i++){split($i,a,": ");
  if(a[1]=="Package")p=a[2]; if(a[1]=="Version")v=a[2]; if(a[1]=="Filename")f=a[2]; if(a[1]=="SHA256")s=a[2]}
  if(p=="claude-desktop")print v,f,s}' "$T/Packages" | sort -V | tail -1)
[[ $VER =~ ^[0-9][0-9.]*$ && $SHA =~ ^[0-9a-f]{64}$ ]] || die "beklenmeyen sürüm bilgisi: $VER"
CUR=$(rpm -q --qf '%{VERSION}' claude-desktop 2>/dev/null) || CUR=0
if [[ -z ${FORCE:-} && $(printf '%s\n' "$CUR" "$VER" | sort -V | tail -1) == "$CUR" ]]; then
  echo "Güncel: $CUR"; exit 0; fi
DEB=$CACHE/claude-desktop_$VER.deb
echo "$SHA  $DEB" | sha256sum -c --status 2>/dev/null || get "$REPO/$FILE" "$DEB"
echo "$SHA  $DEB" | sha256sum -c --quiet || { rm -f "$DEB"; die ".deb özeti tutmuyor"; }

# 2) RPM üretimi (Debian'ın postinst betiği bilerek çalıştırılmaz)
cat > "$T/c.spec" <<SPEC
%global debug_package %{nil}
%global __os_install_post %{nil}
%global _build_id_links none
%global _binary_payload w3T0.zstdio
Name: claude-desktop
Version: $VER
Release: 1.local
Summary: Claude Desktop (repackaged from the official .deb)
License: Proprietary
URL: https://claude.ai
AutoReqProv: no
Requires: $DEPS
Recommends: qemu-system-x86-core edk2-ovmf virtiofsd bubblewrap socat libayatana-appindicator-gtk3
%description
Official Claude Desktop Linux build, locally repackaged for Fedora.
%install
mkdir -p %{buildroot}
ar p "$DEB" data.tar.xz | tar -xJ --no-same-owner -C %{buildroot}
cd %{buildroot}
rm -rf usr/share/lintian
R=usr/lib/claude-desktop/resources
install -Dm644 \$R/gnome-search-provider/com.anthropic.Claude.search-provider.ini usr/share/gnome-shell/search-providers/com.anthropic.Claude.search-provider.ini
install -Dm644 \$R/gnome-search-provider/com.anthropic.Claude.SearchProvider.service usr/share/dbus-1/services/com.anthropic.Claude.SearchProvider.service
install -Dm644 \$R/linux-mime/com.anthropic.Claude.xml usr/share/mime/packages/com.anthropic.Claude.xml
find usr ! -type d ! -path 'usr/lib/claude-desktop/*' -printf '"/%%p"\n' > $T/files
%files -f $T/files
%defattr(-,root,root,-)
/usr/lib/claude-desktop
SPEC
rpmbuild -bb --quiet --define "_topdir $T/rb" --define "_rpmdir $CACHE" "$T/c.spec" >"$T/log" 2>&1 || { tail -30 "$T/log" >&2; die "rpmbuild"; }
RPM=$CACHE/x86_64/claude-desktop-$VER-1.local.x86_64.rpm
echo "Hazır: $RPM"

if [[ $MODE == --install ]]; then
  need $DEPS
  # RPM yerel ve imzasız (kaynağı yukarıda doğrulandı); depolar kapalı olduğundan
  # imza kontrolü yalnızca bu dosya için atlanır.
  "${SUDO[@]}" dnf -y install --nogpgcheck --disablerepo='*' "$RPM"
  find "$CACHE" -maxdepth 2 -type f \( -name 'claude-desktop_*.deb' -o -name 'claude-desktop-*.rpm' \) ! -name "*$VER*" -delete
fi
}
main "$@"
