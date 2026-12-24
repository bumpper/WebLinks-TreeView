#!/usr/bin/env bash
# WebLinks installer for macOS and Linux.
# Windows users: run INSTALL.ps1 in PowerShell instead.
#
# What it does:
#   1. Detects the operating system and package manager.
#   2. Checks the pre-requirements: Git and a web server (Apache or Nginx).
#      WebLinks is a static HTML/JavaScript app, so it needs NO Node.js, PHP or database.
#   3. Offers to install anything missing (latest stable from your package manager),
#      and offers an optional upgrade when a newer stable version is available.
#   4. Downloads the latest WebLinks from GitHub into <web root>/weblinks.
#
# Usage:
#   ./INSTALL.sh [--yes] [--dry-run] [--webroot DIR] [--server apache|nginx]
#
#   --yes          accept all install/upgrade prompts non-interactively
#   --dry-run      show what would happen without changing anything
#   --webroot DIR  override the detected web server document root
#   --server NAME  choose apache or nginx (default: auto-detect; Apache if none)
set -u

REPO_URL="https://github.com/bumpper/WebLinks-TreeView.git"
APP_NAME="WebLinks"
APP_SLUG="weblinks"

DRY_RUN=0
ASSUME_YES=0
WEBROOT_OVERRIDE=""
SERVER_OVERRIDE=""

usage() {
  sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'
}

while [ $# -gt 0 ]; do
  case "$1" in
    -y|--yes) ASSUME_YES=1 ;;
    --dry-run) DRY_RUN=1 ;;
    --webroot)
      shift
      [ $# -gt 0 ] || { echo "Option --webroot needs a directory." >&2; exit 2; }
      WEBROOT_OVERRIDE="$1"
      ;;
    --server)
      shift
      [ $# -gt 0 ] || { echo "Option --server needs apache or nginx." >&2; exit 2; }
      SERVER_OVERRIDE="$1"
      ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1 (try --help)" >&2; exit 2 ;;
  esac
  shift
done

case "$SERVER_OVERRIDE" in
  ""|apache|nginx) ;;
  *) echo "Option --server must be apache or nginx." >&2; exit 2 ;;
esac

if [ -t 1 ]; then
  C_STEP=$'\033[1;36m'; C_OK=$'\033[1;32m'; C_WARN=$'\033[1;33m'; C_ERR=$'\033[1;31m'; C_OFF=$'\033[0m'
else
  C_STEP=""; C_OK=""; C_WARN=""; C_ERR=""; C_OFF=""
fi
step() { printf '\n%s== %s ==%s\n' "$C_STEP" "$*" "$C_OFF"; }
ok()   { printf '%s%s%s\n' "$C_OK" "$*" "$C_OFF"; }
warn() { printf '%s%s%s\n' "$C_WARN" "$*" "$C_OFF"; }
fail() { printf '%s%s%s\n' "$C_ERR" "$*" "$C_OFF" >&2; }

ask_yes_no() {
  # ask_yes_no "Question" Y|N
  q="$1"; def="$2"
  if [ "$ASSUME_YES" = 1 ]; then return 0; fi
  if [ "$DRY_RUN" = 1 ]; then
    printf '  [dry-run] would ask: %s (default %s)\n' "$q" "$def"
    [ "$def" = Y ]
    return
  fi
  while :; do
    if [ "$def" = Y ]; then printf '%s [Y/n] ' "$q"; else printf '%s [y/N] ' "$q"; fi
    IFS= read -r ans || ans=""
    [ -z "$ans" ] && ans="$def"
    case "$ans" in
      y|Y|yes|YES) return 0 ;;
      n|N|no|NO) return 1 ;;
      *) printf 'Please answer y or n.\n' ;;
    esac
  done
}

# ---------------------------------------------------------------- OS detection
UNAME_S="$(uname -s)"
case "$UNAME_S" in
  Darwin) OS="macos" ;;
  Linux)  OS="linux" ;;
  MINGW*|MSYS*|CYGWIN*|Windows_NT)
    fail "This installer is for macOS and Linux. On Windows, run INSTALL.ps1 in PowerShell."
    exit 1
    ;;
  *)
    fail "Unsupported operating system: $UNAME_S"
    exit 1
    ;;
esac

DISTRO_ID="linux"
if [ "$OS" = "linux" ] && [ -r /etc/os-release ]; then
  # shellcheck disable=SC1091
  . /etc/os-release
  DISTRO_ID="${ID:-linux}"
fi

PKG="none"
if [ "$OS" = "macos" ]; then
  if command -v brew >/dev/null 2>&1; then PKG="brew"; fi
else
  for cand in apt-get dnf yum pacman zypper; do
    if command -v "$cand" >/dev/null 2>&1; then
      case "$cand" in
        apt-get) PKG="apt" ;;
        dnf) PKG="dnf" ;;
        yum) PKG="yum" ;;
        pacman) PKG="pacman" ;;
        zypper) PKG="zypper" ;;
      esac
      break
    fi
  done
fi

if [ "$(id -u)" -eq 0 ]; then
  SUDO=()
else
  SUDO=()
  if command -v sudo >/dev/null 2>&1; then SUDO=(sudo); fi
fi

as_root() {
  if [ "$DRY_RUN" = 1 ]; then
    printf '  [dry-run] would run: %s%s\n' "${SUDO[*]:+${SUDO[*]} }" "$*"
    return 0
  fi
  if [ "${#SUDO[@]}" -gt 0 ]; then
    "${SUDO[@]}" "$@"
  else
    "$@"
  fi
}

# -------------------------------------------------------- package manager glue
pkg_name_for_cmd() {
  # Map a logical requirement (git) to the package name.
  case "$1" in
    git) echo git ;;
  esac
}

server_pkg() {
  # server_pkg apache|nginx -> package name for this system
  case "$PKG:$1" in
    apt:apache) echo "apache2" ;;
    dnf:apache|yum:apache|zypper:apache) echo "httpd" ;;
    pacman:apache) echo "apache" ;;
    brew:apache) echo "httpd" ;;
    brew:nginx) echo "nginx" ;;
    *:nginx) echo "nginx" ;;
    *) echo "$1" ;;
  esac
}

pkg_installed() {
  p="$1"
  case "$PKG" in
    apt) dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q "install ok installed" ;;
    dnf|yum|zypper) rpm -q "$p" >/dev/null 2>&1 ;;
    pacman) pacman -Q "$p" >/dev/null 2>&1 ;;
    brew) brew list --versions "$p" >/dev/null 2>&1 ;;
    *) return 1 ;;
  esac
}

pkg_version() {
  p="$1"
  case "$PKG" in
    apt) dpkg-query -W -f='${Version}' "$p" 2>/dev/null ;;
    dnf|yum|zypper) rpm -q --qf '%{VERSION}-%{RELEASE}' "$p" 2>/dev/null ;;
    pacman) pacman -Q "$p" 2>/dev/null | awk '{print $2}' ;;
    brew) brew list --versions "$p" 2>/dev/null | awk '{print $2}' ;;
    *) echo "" ;;
  esac
}

pkg_newer_version() {
  # Prints the newer stable version (or "newer") and returns 0 when an upgrade is available.
  p="$1"
  case "$PKG" in
    apt)
      inst="$(pkg_version "$p")"
      [ -n "$inst" ] || return 1
      cand="$(apt-cache policy "$p" 2>/dev/null | awk '/Candidate:/{print $2; exit}')"
      [ -n "$cand" ] && [ "$cand" != "(none)" ] || return 1
      if dpkg --compare-versions "$cand" gt "$inst" 2>/dev/null; then
        echo "$cand"; return 0
      fi
      return 1
      ;;
    dnf|yum)
      "$PKG" -q check-update "$p" >/dev/null 2>&1
      if [ $? -eq 100 ]; then echo "newer"; return 0; fi
      return 1
      ;;
    pacman)
      out="$(pacman -Qu "$p" 2>/dev/null)" || return 1
      [ -n "$out" ] || return 1
      echo "$out" | awk '{print $4}' | head -n 1 | grep . || echo "newer"
      return 0
      ;;
    zypper)
      if zypper --non-interactive --quiet list-updates 2>/dev/null | grep -q "| $p "; then
        echo "newer"; return 0
      fi
      return 1
      ;;
    brew)
      if brew outdated 2>/dev/null | awk '{print $1}' | grep -qx "$p"; then
        echo "newer"; return 0
      fi
      return 1
      ;;
    *) return 1 ;;
  esac
}

pkg_install() {
  p="$1"
  case "$PKG" in
    apt)
      as_root env DEBIAN_FRONTEND=noninteractive apt-get update -qq
      as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y "$p"
      ;;
    dnf) as_root dnf install -y "$p" ;;
    yum) as_root yum install -y "$p" ;;
    pacman) as_root pacman -S --needed --noconfirm "$p" ;;
    zypper) as_root zypper --non-interactive install "$p" ;;
    brew) brew install "$p" ;;
    *) return 1 ;;
  esac
}

pkg_upgrade() {
  p="$1"
  case "$PKG" in
    apt) as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y --only-upgrade "$p" ;;
    dnf) as_root dnf upgrade -y "$p" ;;
    yum) as_root yum upgrade -y "$p" ;;
    pacman) as_root pacman -S --noconfirm "$p" ;;
    zypper) as_root zypper --non-interactive update "$p" ;;
    brew) brew upgrade "$p" ;;
    *) return 1 ;;
  esac
}

# ----------------------------------------------------------- web server helpers
have_apache() {
  if [ "$OS" = "macos" ]; then
    [ -x /usr/sbin/httpd ] && return 0
  fi
  command -v apache2 >/dev/null 2>&1 && return 0
  command -v httpd >/dev/null 2>&1 && return 0
  [ -x /usr/sbin/apache2 ] && return 0
  [ -x /usr/sbin/httpd ] && return 0
  return 1
}

have_nginx() {
  command -v nginx >/dev/null 2>&1
}

service_for() {
  # Service name for systemctl / apachectl
  case "$PKG:$1" in
    apt:apache) echo "apache2" ;;
    brew:apache) echo "httpd" ;;
    *:apache) echo "httpd" ;;
    *:nginx) echo "nginx" ;;
  esac
}

detect_webroot() {
  srv="$1"
  if [ -n "$WEBROOT_OVERRIDE" ]; then echo "$WEBROOT_OVERRIDE"; return; fi
  if [ "$OS" = "macos" ]; then
    if [ "$srv" = "nginx" ]; then
      for d in /opt/homebrew/var/www /usr/local/var/www; do
        [ -d "$d" ] && { echo "$d"; return; }
      done
      if [ -d /opt/homebrew ]; then echo /opt/homebrew/var/www; else echo /usr/local/var/www; fi
    else
      echo "/Library/WebServer/Documents"
    fi
    return
  fi
  if [ "$srv" = "nginx" ]; then
    case "$DISTRO_ID" in
      arch|manjaro|fedora|rhel|centos|rocky|almalinux) echo "/usr/share/nginx/html" ;;
      opensuse*|sles) echo "/srv/www/htdocs" ;;
      *) if [ -d /var/www/html ]; then echo "/var/www/html"; elif [ -d /usr/share/nginx/html ]; then echo "/usr/share/nginx/html"; else echo "/var/www/html"; fi ;;
    esac
  else
    case "$DISTRO_ID" in
      arch|manjaro) echo "/srv/http" ;;
      opensuse*|sles) echo "/srv/www/htdocs" ;;
      *) echo "/var/www/html" ;;
    esac
  fi
}

# ------------------------------------------------------------------- checks
check_git() {
  step "Checking Git"
  if command -v git >/dev/null 2>&1 && git --version >/dev/null 2>&1; then
    ok "Git is installed: $(git --version)"
    if [ "$PKG" = "none" ] || ! pkg_installed git; then
      if [ "$OS" = "macos" ]; then
        printf 'macOS provides Git through the Command Line Tools; it is updated with macOS, so no separate upgrade is offered here.\n'
      else
        printf 'Git was installed outside the detected package manager, so a newer version cannot be checked automatically.\n'
      fi
      return 0
    fi
    if newer="$(pkg_newer_version git)"; then
      printf 'A newer stable Git is available: %s (installed: %s).\n' "$newer" "$(pkg_version git)"
      if ask_yes_no "Would you like to upgrade Git? This is optional." N; then
        if pkg_upgrade git; then ok "Git upgraded: $(git --version)"; else warn "Git upgrade failed; continuing with the installed version."; fi
      else
        printf 'Keeping the installed Git version.\n'
      fi
    else
      ok "Git is at the latest stable version available from your package manager."
    fi
    return 0
  fi

  printf 'Git is not installed. It is required to download WebLinks from GitHub.\n'
  if [ "$PKG" = "none" ]; then
    fail "No supported package manager (apt, dnf, yum, pacman, zypper, Homebrew) was found. Install Git manually, then rerun this installer."
    exit 1
  fi
  if ask_yes_no "Would you like to install the latest stable Git now?" Y; then
    if ! pkg_install git; then fail "Git installation failed. Install Git and rerun this installer."; exit 1; fi
    if ! command -v git >/dev/null 2>&1 || ! git --version >/dev/null 2>&1; then
      fail "Git was installed but is not available on PATH yet. Open a new terminal and rerun this installer."
      exit 1
    fi
    ok "Git installed: $(git --version)"
  else
    fail "Git is required to continue. Install Git and rerun this installer."
    exit 1
  fi
}

SERVER=""
check_server() {
  step "Checking web server"
  printf 'WebLinks is a static HTML/JavaScript app: it needs a web server to serve it, but no Node.js, PHP or database.\n'

  if [ -n "$SERVER_OVERRIDE" ]; then
    SERVER="$SERVER_OVERRIDE"
    if [ "$SERVER" = "apache" ] && ! have_apache; then
      printf 'Apache was requested but is not installed.\n'
      if [ "$PKG" = "none" ]; then fail "No supported package manager found; install Apache manually and rerun."; exit 1; fi
      if ask_yes_no "Would you like to install the latest stable Apache httpd now?" Y; then
        pkg_install "$(server_pkg apache)" || { fail "Apache installation failed."; exit 1; }
        if [ "$DRY_RUN" != 1 ] && ! have_apache; then fail "Apache was installed but was not found on PATH. Open a new terminal and rerun."; exit 1; fi
        ok "Apache installed."
        start_new_server apache
      else
        fail "A web server is required. Install Apache and rerun this installer."; exit 1
      fi
    elif [ "$SERVER" = "nginx" ] && ! have_nginx; then
      printf 'Nginx was requested but is not installed.\n'
      if [ "$PKG" = "none" ]; then fail "No supported package manager found; install Nginx manually and rerun."; exit 1; fi
      if ask_yes_no "Would you like to install the latest stable Nginx now?" Y; then
        pkg_install nginx || { fail "Nginx installation failed."; exit 1; }
        if [ "$DRY_RUN" != 1 ] && ! have_nginx; then fail "Nginx was installed but was not found on PATH. Open a new terminal and rerun."; exit 1; fi
        ok "Nginx installed."
        start_new_server nginx
      else
        fail "A web server is required. Install Nginx and rerun this installer."; exit 1
      fi
    fi
  else
    if have_apache; then
      SERVER="apache"
    elif have_nginx; then
      SERVER="nginx"
    else
      printf 'No web server (Apache or Nginx) was found. WebLinks needs one to be reachable in a browser.\n'
      if [ "$PKG" = "none" ]; then
        fail "No supported package manager was found. Install Apache or Nginx manually and rerun this installer."
        exit 1
      fi
      if ask_yes_no "Would you like to install the latest stable Apache web server now?" Y; then
        pkg_install "$(server_pkg apache)" || { fail "Apache installation failed."; exit 1; }
        if [ "$DRY_RUN" != 1 ] && ! have_apache; then fail "Apache was installed but was not found on PATH. Open a new terminal and rerun."; exit 1; fi
        ok "Apache installed."
        SERVER="apache"
        start_new_server apache
      elif have_nginx; then
        SERVER="nginx"
      else
        fail "A web server is required to host WebLinks. Install Apache or Nginx and rerun this installer."
        exit 1
      fi
    fi
  fi

  ok "Using web server: $SERVER"

  # Check for a newer stable version (skip macOS built-in Apache, which ships with the OS).
  if [ "$OS" = "macos" ] && [ "$SERVER" = "apache" ] && [ "$PKG" != "brew" ]; then
    printf 'Apache on macOS is the built-in server (/usr/sbin/httpd); it is updated with macOS, so no separate upgrade is checked.\n'
    return 0
  fi
  spkg="$(server_pkg "$SERVER")"
  if [ "$PKG" = "none" ] || ! pkg_installed "$spkg"; then
    printf 'Could not check for a newer %s through the package manager (installed outside it); keeping it as is.\n' "$SERVER"
    return 0
  fi
  if newer="$(pkg_newer_version "$spkg")"; then
    printf 'A newer stable %s is available: %s (installed: %s).\n' "$SERVER" "$newer" "$(pkg_version "$spkg")"
    if ask_yes_no "Would you like to upgrade $SERVER? This is optional." N; then
      if pkg_upgrade "$spkg"; then ok "$SERVER upgraded."; else warn "$SERVER upgrade failed; continuing with the installed version."; fi
    else
      printf 'Keeping the installed %s version.\n' "$SERVER"
    fi
  else
    ok "$SERVER is up to date with the latest stable version available from your package manager."
  fi
}

start_new_server() {
  srv="$1"
  if [ "$OS" = "linux" ] && command -v systemctl >/dev/null 2>&1; then
    svc="$(service_for "$srv")"
    if ask_yes_no "Would you like to start $srv now and enable it at boot?" Y; then
      as_root systemctl enable --now "$svc" || warn "Could not start $svc automatically; start it manually when ready."
    fi
  fi
}

install_app() {
  step "Downloading the latest $APP_NAME from GitHub"
  tmp="$(mktemp -d 2>/dev/null || mktemp -d -t weblinks-install)"
  trap 'rm -rf "$tmp"' EXIT

  if [ "$DRY_RUN" = 1 ]; then
    printf '  [dry-run] would run: git clone --depth 1 %s %s/WebLinks\n' "$REPO_URL" "$tmp"
    printf '  [dry-run] would read VERSION from the clone\n'
    version="(latest from GitHub)"
  else
    if ! git clone --depth 1 "$REPO_URL" "$tmp/WebLinks"; then
      fail "Could not download $APP_NAME from $REPO_URL. Check your internet connection and try again."
      exit 1
    fi
    version="(unknown)"
    if [ -f "$tmp/WebLinks/VERSION" ]; then
      version="$(tr -d '\r\n' < "$tmp/WebLinks/VERSION")"
    fi
  fi

  webroot="$(detect_webroot "$SERVER")"
  target="${webroot%/}/$APP_SLUG"

  step "Installing $APP_NAME $version into $target"
  if [ "$DRY_RUN" = 1 ]; then
    printf '  [dry-run] would create %s and copy the app files there (without .git/.vs)\n' "$target"
    return 0
  fi
  as_root mkdir -p "$target" || { fail "Could not create $target."; exit 1; }
  if command -v rsync >/dev/null 2>&1; then
    as_root rsync -a --delete --exclude '.git' --exclude '.vs' "$tmp/WebLinks/" "$target/" || { fail "Could not copy the app files into $target."; exit 1; }
  else
    as_root rm -rf "$target" && as_root mkdir -p "$target" || { fail "Could not prepare $target."; exit 1; }
    ( cd "$tmp/WebLinks" && tar --exclude='.git' --exclude='.vs' -cf - . ) | as_root tar -xf - -C "$target" || { fail "Could not copy the app files into $target."; exit 1; }
  fi
  as_root chmod -R a+rX "$target" || true

  # Confirm what actually landed in the web directory.
  if [ -f "$target/VERSION" ]; then
    version="$(tr -d '\r\n' < "$target/VERSION")"
  fi
  ok "Installed $APP_NAME $version into $target"
  INSTALLED_VERSION="$version"
}

finish() {
  svc_note=""
  if [ "$OS" = "linux" ]; then
    svc_note="If the page does not load, make sure $SERVER is running (for example: sudo systemctl start $(service_for "$SERVER"))."
  else
    if [ "$SERVER" = "apache" ]; then
      svc_note="If the page does not load, start Apache (for example: sudo apachectl start)."
    else
      svc_note="If the page does not load, make sure Nginx is running (for example: brew services start nginx)."
    fi
  fi
  webroot="$(detect_webroot "$SERVER")"
  printf '\n'
  if [ "$DRY_RUN" = 1 ]; then
    ok "Dry run complete - no changes were made."
  else
    ok "=================================================="
    ok " $APP_NAME installation is complete!"
    ok "=================================================="
  fi
  printf ' Version : %s\n' "${INSTALLED_VERSION:-$version}"
  printf ' Folder  : %s/%s\n' "${webroot%/}" "$APP_SLUG"
  printf ' Web URL : http://localhost/%s/\n' "$APP_SLUG"
  printf ' Help    : http://localhost/%s/help.html\n' "$APP_SLUG"
  printf ' Android : http://localhost/%s/weblinks.apk\n' "$APP_SLUG"
  printf ' %s\n' "$svc_note"
  printf ' Future web updates are live automatically; re-run this installer to update a local copy.\n'
}

# ---------------------------------------------------------------------- main
printf '%s installer (%s)\n' "$APP_NAME" "$OS$([ "$OS" = linux ] && printf ' / %s' "$DISTRO_ID")"
printf 'Package manager: %s%s\n' "$PKG" "$([ "$DRY_RUN" = 1 ] && printf '  (dry run)')"

check_git
check_server
install_app
finish
