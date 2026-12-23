#!/usr/bin/env bash
# Verifies the official Claude Desktop .deb and converts it to a Fedora RPM.
#   curl -fsSL https://claude.frondev.com | bash
#   claude-rpm.sh          build and install with dnf (asks for sudo if needed); same as --install
#   claude-rpm.sh --build  only build the RPM and print its path
# Does nothing if the installed version is current. FORCE=1 rebuilds and reinstalls anyway.
set -euo pipefail
# Everything is inside main: if `curl | bash` is cut off, a partial script never runs.
main() {
export LC_ALL=C
BASE=https://downloads.claude.ai/claude-desktop
REPO=$BASE/apt/stable
FPR=31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE   # code.claude.com/docs/en/desktop-linux
CACHE=${CLAUDE_RPM_CACHE:-${XDG_CACHE_HOME:-${HOME:-/root}/.cache}/claude-rpm}
[[ $(uname -m) == x86_64 ]] || { echo "Only x86_64 is supported" >&2; exit 1; }
DEPS="gtk3 libnotify nss xdg-utils at-spi2-core libdrm mesa-libgbm libxcb libsecret libXtst libuuid pipewire-libs xdg-desktop-portal glib2"
SUDO=(); ((EUID)) && SUDO=(sudo -p 'sudo password for installation: ')
# Installs missing packages from the normal repos (signature checks on); with --build it only lists them.
need() {
  local p miss=()
  for p in "$@"; do rpm -q --whatprovides "$p" >/dev/null 2>&1 || miss+=("$p"); done
  ((${#miss[@]})) || return 0
  [[ $MODE == --install ]] || { echo "Missing packages: sudo dnf install ${miss[*]}" >&2; exit 1; }
  auth
  run "Installing missing packages (${#miss[@]})" "${SUDO[@]}" dnf -y install "${miss[@]}"
}
# Asks for the password before the live line starts; turns the live line off if sudo does not cache it.
auth() {
  ((EUID)) && [[ -n $TTY ]] || return 0
  sudo -n true 2>/dev/null || "${SUDO[@]}" -v
  sudo -n true 2>/dev/null || TTY=
}

# --- Display: one live line on a terminal, plain lines per step otherwise ---
# live: loops until run stops it. Draws the bar from the size of the WATCH file or dnf's [n/m] counter.
live() {
  local f=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏) i=0 t0=${EPOCHREALTIME/./} us s n m j bar info
  printf '\033[?25l\033[?7l'
  while kill -0 "$$" 2>/dev/null; do
    us=$((${EPOCHREALTIME/./} - t0)); s=$((us / 1000000)); n=0; m=0
    if [[ -n $WATCH ]]; then
      n=$(stat -c %s "$WATCH" 2>/dev/null) || n=0
      m=$SIZE; info="$((n / 1000000))/$((m / 1000000)) MB"
      ((s)) && info+="  $((n / us)) MB/s"   # bytes/µs = MB/s
    elif [[ $(tail -c 600 "$LOG" 2>/dev/null | tr -d '\0') =~ .*\[\ *([0-9]+)/([0-9]+)\] ]]; then
      n=${BASH_REMATCH[1]}; m=${BASH_REMATCH[2]}; info="$n/$m"
    fi
    if ((m)); then
      bar=; for ((j = 0; j < 20; j++)); do (((j + 1) * m <= n * 20)) && bar+=█ || bar+=░; done
      printf -v info '%s %3d%%  %s' "$bar" $((n * 100 / m)) "$info"
    else
      printf -v info '%d:%02d' $((s / 60)) $((s % 60))
    fi
    printf '\r\033[K%s [%d/%d] %s  %s' "${f[i++ % 10]}" "$N" "$TOTAL" "$STEP" "$info"
    sleep 0.1
  done
}
# run TEXT COMMAND...: runs the command in the foreground, output goes to the log (cleanup shows it on failure).
run() {
  STEP=$1; shift
  if [[ -n $TTY ]]; then live >&3 & SPIN=$!; else echo "  [$N/$TOTAL] $STEP..." >&3; fi
  "$@" >"$LOG" 2>&1 </dev/null
  stop; STEP=
}
stop() {
  [[ -n $SPIN ]] || return 0
  kill "$SPIN" 2>/dev/null || :; wait "$SPIN" 2>/dev/null || :; SPIN=
  printf '\r\033[K\033[?7h\033[?25h' >&3
}
ok() { echo "✓ [$N/$TOTAL] $1" >&3; N=$((N + 1)); }
cleanup() {
  local rc=$?
  stop
  if ((rc == 130)); then echo "Cancelled." >&3
  elif ((rc)) && [[ -n $STEP ]]; then echo "✗ [$N/$TOTAL] $STEP" >&3; tail -n 30 "$LOG" >&3; fi
  rm -rf -- "$T"
}
MODE=${1:---install}
[[ $MODE == --install || $MODE == --build ]] || { echo "Usage: claude-rpm [--install | --build]" >&2; exit 2; }
command -v dnf >/dev/null || { echo "dnf not found; this script is for Fedora" >&2; exit 1; }
TTY=; [[ -t 2 ]] && TTY=1
N=1; TOTAL=5; [[ $MODE == --install ]] || TOTAL=4
STEP=; SPIN=; WATCH=; SIZE=0
mkdir -p "$CACHE"; T=$(mktemp -d "$CACHE/build.XXXXXX"); LOG=$T/log; : >"$LOG"
exec 3>&2; trap cleanup EXIT; trap 'exit 130' INT
get() { curl -fsSL --retry 3 --connect-timeout 15 "$1" -o "$2"; }
die() { echo "ERROR: $*" >&2; exit 1; }

need rpm-build binutils gnupg2 tar xz gawk findutils
ok "Required tools ready"

# Signature -> Packages -> .deb chain
verify() {
get "$BASE/key.asc" "$T/key.asc"
get "$REPO/dists/stable/Release" "$T/Release"
get "$REPO/dists/stable/Release.gpg" "$T/Release.gpg"
get "$REPO/dists/stable/main/binary-amd64/Packages" "$T/Packages"
mkdir -m700 "$T/gpg"
gpg --homedir "$T/gpg" --batch -q --import "$T/key.asc" 2>/dev/null
st=$(gpg --homedir "$T/gpg" --batch --status-fd 1 --verify "$T/Release.gpg" "$T/Release" 2>/dev/null) || die "invalid Release signature"
grep -q "^\[GNUPG:\] VALIDSIG $FPR " <<<"$st" || die "signature is not from the expected key"
until_=$(sed -n 's/^Valid-Until: //p' "$T/Release")
[[ -z $until_ || $(date -d "$until_" +%s) -gt $(date +%s) ]] || die "repository index has expired"
want=$(awk '/^SHA256:/{f=1;next} /^[^ ]/{f=0} f&&$3=="main/binary-amd64/Packages"{print $1}' "$T/Release")
echo "$want  $T/Packages" | sha256sum -c --quiet || die "Packages checksum mismatch"

read -r VER FILE SHA SIZE < <(awk -v RS= -F'\n' '{p=v=f=s=z=""; for(i=1;i<=NF;i++){split($i,a,": ");
  if(a[1]=="Package")p=a[2]; if(a[1]=="Version")v=a[2]; if(a[1]=="Filename")f=a[2]; if(a[1]=="SHA256")s=a[2]; if(a[1]=="Size")z=a[2]}
  if(p=="claude-desktop")print v,f,s,z}' "$T/Packages" | sort -V | tail -1)
[[ $VER =~ ^[0-9][0-9.]*$ && $SHA =~ ^[0-9a-f]{64}$ && $SIZE =~ ^[1-9][0-9]*$ ]] || die "unexpected version info: $VER"
}
run "Checking latest version and signature" verify
ok "Signature verified, latest version is $VER"
CUR=$(rpm -q --qf '%{VERSION}' claude-desktop 2>/dev/null) || CUR=0
if [[ -z ${FORCE:-} && $(printf '%s\n' "$CUR" "$VER" | sort -V | tail -1) == "$CUR" ]]; then
  echo "Already up to date: $CUR"; exit 0; fi
DEB=$CACHE/claude-desktop_$VER.deb
fetch() {
echo "$SHA  $DEB" | sha256sum -c --status 2>/dev/null || get "$REPO/$FILE" "$DEB"
echo "$SHA  $DEB" | sha256sum -c --quiet || { rm -f "$DEB"; die ".deb checksum mismatch"; }
}
WATCH=$DEB; run "Downloading" fetch; WATCH=
ok "Downloaded and verified ($((SIZE / 1000000)) MB)"

# Build the RPM (Debian's postinst script is deliberately not run)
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
run "Building RPM" rpmbuild -bb --quiet --define "_topdir $T/rb" --define "_rpmdir $CACHE" "$T/c.spec"
RPM=$CACHE/x86_64/claude-desktop-$VER-1.local.x86_64.rpm
ok "RPM ready"

if [[ $MODE == --install ]]; then
  need $DEPS
  # The RPM is local and unsigned (its source was verified above); with all repos disabled,
  # the signature check is skipped for this file only.
  auth
  # dnf does not reinstall the same package with "install" (FORCE=1).
  act=install; [[ $(rpm -q claude-desktop) != "claude-desktop-$VER-1.local.x86_64" ]] || act=reinstall
  run "Installing Claude Desktop" "${SUDO[@]}" dnf -y "$act" --nogpgcheck --disablerepo='*' "$RPM"
  find "$CACHE" -maxdepth 2 -type f \( -name 'claude-desktop_*.deb' -o -name 'claude-desktop-*.rpm' \) ! -name "*$VER*" -delete
  ok "Claude Desktop $VER installed"
else
  echo "Ready: $RPM"
fi
}
main "$@"
