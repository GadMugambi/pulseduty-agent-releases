#!/usr/bin/env bash
# Installs the latest PulseDuty Infrastructure Agent release from GitHub and registers it as a
# launchd daemon.
#
# Usage:
#   sudo bash install.sh
#   sudo bash install.sh --api-secret "your-secret-key"
#   sudo bash install.sh --api-secret "your-secret-key" --port 8080 --listen 127.0.0.1
#   sudo bash install.sh --api-secret "your-secret-key" \
#                        --install-dir /usr/local/bin       \
#                        --service-name com.pulseduty.agent
#
# Options:
#   --api-secret   <string>   Authentication key for the PulseDuty Infrastructure Agent API  (prompted if omitted; Enter generates one)
#   --port         <int>      Port the server listens on              (default: 59232)
#   --listen       <address>  IP address the server binds to          (default: 0.0.0.0)
#   --install-dir  <path>     Directory to install the binary         (default: /usr/local/bin)
#   --service-name <name>     launchd label and plist name            (default: com.pulseduty.agent)

set -euo pipefail

step()    { echo -e "\n\033[0;36m==> $*\033[0m"; }
success() { echo -e "    \033[0;32m$*\033[0m"; }
warn()    { echo -e "    \033[0;33mWARNING: $*\033[0m"; }
die()     { echo -e "\n\033[0;31mERROR: $*\033[0m" >&2; exit 1; }

if [[ $EUID -ne 0 ]]; then
    die "This script must be run as root (sudo)."
fi

API_SECRET=""
PORT=59232
LISTEN="0.0.0.0"
INSTALL_DIR="/usr/local/bin"
SERVICE_NAME="com.pulseduty.agent"
PLIST_DIR="/Library/LaunchDaemons"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --api-secret)   API_SECRET="$2";   shift 2 ;;
        --port)         PORT="$2";         shift 2 ;;
        --listen)       LISTEN="$2";       shift 2 ;;
        --install-dir)  INSTALL_DIR="$2";  shift 2 ;;
        --service-name) SERVICE_NAME="$2"; shift 2 ;;
        *) die "Unknown option: $1" ;;
    esac
done

step "Detecting system architecture"

MACHINE=$(uname -m)
case "$MACHINE" in
    x86_64) ARCH="amd64" ;;
    arm64|aarch64) ARCH="arm64" ;;
    *) die "Unsupported architecture: $MACHINE" ;;
esac

success "Architecture: $ARCH"

step "Fetching latest release information from GitHub"

RELEASE_JSON=$(curl -fsSL \
    -H "Accept: application/vnd.github+json" \
    https://api.github.com/repos/GadMugambi/pulseduty-agent-releases/releases/latest)

VERSION=$(grep -m1 '"tag_name"' <<< "$RELEASE_JSON" | cut -d'"' -f4)
VERSION_NUM=${VERSION#v}

success "Latest version: $VERSION"

# Resolve exactly one release asset by its complete filename.
resolve_asset_url() {
    local asset_name="$1"

    printf '%s\n' "$RELEASE_JSON" | awk -F '"' -v asset="$asset_name" '
        $2 == "browser_download_url" {
            url = $4
            count_parts = split(url, parts, "/")

            if (parts[count_parts] == asset) {
                matches++
                result = url
            }
        }
        END {
            if (matches != 1) exit 1
            print result
        }
    '
}

step "Resolving download URL"

ASSET_NAME="pulseduty-agent_${VERSION_NUM}_darwin_${ARCH}.tar.gz"
DOWNLOAD_URL=$(resolve_asset_url "$ASSET_NAME" || true)

if [[ -z "$DOWNLOAD_URL" ]]; then
    die "Missing or duplicate asset '$ASSET_NAME' in the latest release. Check https://github.com/GadMugambi/pulseduty-agent-releases/releases/latest for available assets."
fi

success "Download URL: $DOWNLOAD_URL"

step "Downloading archive"

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

ARCHIVE_PATH="$TMP_DIR/$ASSET_NAME"
curl -fsSL --output "$ARCHIVE_PATH" "$DOWNLOAD_URL"
success "Saved to: $ARCHIVE_PATH"

# Verify the downloaded archive before extracting or installing it.
step "Verifying archive SHA-256 checksum"

CHECKSUM_URL=$(resolve_asset_url "checksums.txt") \
    || die "Missing or duplicate checksums.txt release asset."

CHECKSUM_PATH="$TMP_DIR/checksums.txt"
curl -fsSL --output "$CHECKSUM_PATH" "$CHECKSUM_URL" \
    || die "Could not download checksums.txt."

# Require exactly one valid checksum for the exact archive filename.
EXPECTED_SHA256=$(awk -v asset="$ASSET_NAME" '
    $2 == asset {
        count++
        if (NF == 2 && length($1) == 64 && $1 ~ /^[0-9a-fA-F]+$/) {
            hash = tolower($1)
            valid++
        }
    }
    END {
        if (count != 1 || valid != 1) exit 1
        print hash
    }
' "$CHECKSUM_PATH") \
    || die "Missing, duplicate or invalid SHA-256 checksum for $ASSET_NAME."

command -v shasum >/dev/null 2>&1 \
    || die "shasum is required to verify the release archive."

ACTUAL_SHA256=$(shasum -a 256 "$ARCHIVE_PATH" | awk '{print tolower($1)}') \
    || die "Could not calculate the archive SHA-256 checksum."

if [[ "$ACTUAL_SHA256" != "$EXPECTED_SHA256" ]]; then
    die "SHA-256 checksum mismatch for $ASSET_NAME. Installation aborted."
fi

success "SHA-256 checksum verified."

step "Extracting archive"

EXTRACT_DIR="$TMP_DIR/extracted"
mkdir -p "$EXTRACT_DIR"
tar -xzf "$ARCHIVE_PATH" -C "$EXTRACT_DIR"

BINARY_PATH=$(find "$EXTRACT_DIR" -type f -name pulseduty-agent | head -n1)
if [[ -z "$BINARY_PATH" ]]; then
    die "pulseduty-agent binary not found in the extracted archive."
fi

success "Binary found: $BINARY_PATH"

step "Installing to $INSTALL_DIR"

mkdir -p "$INSTALL_DIR"

INSTALL_PATH="$INSTALL_DIR/pulseduty-agent"
install -m 0755 "$BINARY_PATH" "$INSTALL_PATH"
success "Binary installed: $INSTALL_PATH"

PLIST_FILE="$PLIST_DIR/${SERVICE_NAME}.plist"
CONFIG_DIR="/etc/pulseduty-agent"
SECRET_FILE="${CONFIG_DIR}/${SERVICE_NAME}.secret"
SECRET_GENERATED=false

step "Configuration"

# On a reinstall or upgrade, keep the secret PulseDuty already uses: first from the
# root-only secret file, then from a plist written by an older installer.
if [[ -z "$API_SECRET" && -f "$SECRET_FILE" ]]; then
    # A file edited by hand may end in CRLF; $(...) drops only the LF.
    API_SECRET=$(cat "$SECRET_FILE")
    API_SECRET=${API_SECRET%$'\r'}
    [[ -n "$API_SECRET" ]] && success "Keeping the existing API secret from $SECRET_FILE"
fi
if [[ -z "$API_SECRET" && -f "$PLIST_FILE" ]]; then
    API_SECRET=$(/usr/libexec/PlistBuddy -c "Print :EnvironmentVariables:API_SECRET" "$PLIST_FILE" 2>/dev/null || true)
    [[ -n "$API_SECRET" ]] && success "Keeping the existing API secret from $PLIST_FILE"
fi

# When the script is piped into bash, stdin is the script itself, so read from the terminal.
if [[ -z "$API_SECRET" ]] && { : </dev/tty; } 2>/dev/null; then
    read -rsp "Enter API_SECRET, or press Enter to generate a random one: " API_SECRET </dev/tty
    echo
fi

if [[ -z "$API_SECRET" ]]; then
    API_SECRET=$(head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n')
    SECRET_GENERATED=true
    success "Generated a random API secret."
fi

if [[ "$API_SECRET" == *$'\n'* ]]; then
    die "API_SECRET must not contain a newline."
fi
if (( ${#API_SECRET} < 16 )); then
    warn "API_SECRET is shorter than 16 characters and may be easy to guess."
fi

# Only root can read the secret; PulseDuty Infrastructure Agent reads it through API_SECRET_FILE.
install -d -m 0700 -o root -g wheel "$CONFIG_DIR"
(umask 077 && printf '%s' "$API_SECRET" > "$SECRET_FILE")
chmod 0600 "$SECRET_FILE"
chown root:wheel "$SECRET_FILE"
success "API secret stored in $SECRET_FILE (readable by root only)"

STDOUT_LOG="/var/log/${SERVICE_NAME}.log"
STDERR_LOG="/var/log/${SERVICE_NAME}.error.log"

step "Writing launchd plist"

mkdir -p "$PLIST_DIR"
touch "$STDOUT_LOG" "$STDERR_LOG"
chmod 0644 "$STDOUT_LOG" "$STDERR_LOG"

cat > "$PLIST_FILE" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>${SERVICE_NAME}</string>

    <key>ProgramArguments</key>
    <array>
        <string>${INSTALL_PATH}</string>
    </array>

    <key>WorkingDirectory</key>
    <string>${INSTALL_DIR}</string>

    <key>RunAtLoad</key>
    <true/>

    <key>KeepAlive</key>
    <true/>

    <key>EnvironmentVariables</key>
    <dict>
        <key>API_SECRET_FILE</key>
        <string>${SECRET_FILE}</string>
        <key>PORT</key>
        <string>${PORT}</string>
        <key>LISTEN</key>
        <string>${LISTEN}</string>
        <key>GIN_MODE</key>
        <string>release</string>
    </dict>

    <key>StandardOutPath</key>
    <string>${STDOUT_LOG}</string>

    <key>StandardErrorPath</key>
    <string>${STDERR_LOG}</string>
</dict>
</plist>
EOF

chown root:wheel "$PLIST_FILE"
chmod 0644 "$PLIST_FILE"
success "Plist written: $PLIST_FILE"

step "Loading service '$SERVICE_NAME'"

launchctl unload "$PLIST_FILE" 2>/dev/null || true
launchctl load "$PLIST_FILE"
launchctl start "$SERVICE_NAME"

if grep -q "$SERVICE_NAME" <<< "$(launchctl list)"; then
    success "Service is loaded."
else
    warn "Service did not load cleanly. Check logs at: $STDERR_LOG"
fi

echo ""
echo "================================================="
echo "  PulseDuty Infrastructure Agent $VERSION installed successfully!"
echo "================================================="
echo ""
echo "  Install path  : $INSTALL_PATH"
echo "  Service name  : $SERVICE_NAME"
echo "  Listen address: $LISTEN"
echo "  Port          : $PORT"
echo "  Plist path    : $PLIST_FILE"
echo "  Secret file   : $SECRET_FILE"
echo ""
# Print a generated secret only to a terminal, not into the logs of an unattended run.
if [[ "$SECRET_GENERATED" == true && -t 1 ]]; then
    echo "  API secret (enter this in PulseDuty when you add the server):"
    echo "    $API_SECRET"
    echo ""
fi
echo "  Show the API secret later with: sudo cat $SECRET_FILE"
echo ""
echo "  Useful commands:"
echo "    sudo launchctl load $PLIST_FILE"
echo "    sudo launchctl start $SERVICE_NAME"
echo "    sudo launchctl list | grep $SERVICE_NAME"
echo "    tail -f $STDOUT_LOG"
echo "    tail -f $STDERR_LOG"
echo ""
HEALTH_HOST="$LISTEN"
case "$HEALTH_HOST" in
    ""|0.0.0.0) HEALTH_HOST="127.0.0.1" ;;
    ::) HEALTH_HOST="[::1]" ;;
    *:*) HEALTH_HOST="[$HEALTH_HOST]" ;;
esac
echo "  Health check:"
echo "    curl http://$HEALTH_HOST:$PORT/health"
echo ""
