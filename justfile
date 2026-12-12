# Update all packages across dnf, flatpak, and snap
default: update

# Run all updates
update: update-dnf update-flatpak
    @echo "✅ All updates complete!"

# Check for available updates across all package managers + firmware
check: check-dnf check-flatpak check-firmware
    @echo "✅ Update check complete!"

# Update system packages via dnf
update-dnf:
    @echo "📦 Updating dnf packages..."
    sudo dnf upgrade -y

# Update Flatpak apps
update-flatpak:
    @echo "📦 Updating Flatpak apps..."
    flatpak update -y

# Update Snap packages
update-snap:
    @echo "📦 Updating Snap packages..."
    sudo snap refresh

# Update firmware via fwupd
update-firmware:
    @echo "🔧 Updating firmware..."
    sudo fwupdmgr update

# Check for available dnf updates
check-dnf:
    @echo "📦 Available dnf updates:"
    dnf check-update --refresh || true

# Check for available Flatpak updates
check-flatpak:
    @echo "📦 Available Flatpak updates:"
    flatpak remote-ls --updates

# Check for available Snap updates
check-snap:
    @echo "📦 Available Snap updates:"
    snap refresh --list

# Check for available firmware updates
check-firmware:
    @echo "🔧 Available firmware updates:"
    fwupdmgr get-updates || true

# Install the latest tidal-hifi RPM from GitHub
update-tidal-hifi:
    #!/usr/bin/env bash
    set -euo pipefail
    echo "🎵 Fetching latest tidal-hifi release..."
    rpm_url=$(curl -sL https://api.github.com/repos/Mastermindzh/tidal-hifi/releases/latest \
        | grep -oP '"browser_download_url"\s*:\s*"\K[^"]+\.x86_64\.rpm')
    echo "⬇️  Downloading $rpm_url"
    tmp=$(mktemp --suffix=.rpm)
    curl -L -o "$tmp" "$rpm_url"
    echo "📦 Installing..."
    sudo dnf install -y "$tmp"
    rm -f "$tmp"
    echo "✅ tidal-hifi updated!"

# Install the latest Proton-GE and update the GE-Proton Latest entry in Steam
update-proton-ge:
    #!/usr/bin/env bash
    set -euo pipefail
    tools_dir="$HOME/.steam/steam/compatibilitytools.d"
    mkdir -p "$tools_dir"
    exec 9>"$tools_dir/.update-proton-ge.lock"
    flock 9

    echo "🎮 Fetching latest Proton-GE release..."
    release=$(curl -fsSL https://api.github.com/repos/GloriousEggroll/proton-ge-custom/releases/latest)
    release_tag=$(jq -er '.tag_name' <<< "$release")
    if [[ ! $release_tag =~ ^GE-Proton[0-9][A-Za-z0-9._-]*$ ]]; then
        echo "Unexpected Proton-GE release tag: $release_tag" >&2
        exit 1
    fi
    build="$release_tag-x86_64"

    work_dir=$(mktemp -d "$tools_dir/.update-proton-ge.XXXXXXXX")
    trap 'rm -rf -- "$work_dir"' EXIT
    cd "$work_dir"

    is_proton_build() {
        [[ -x "$1/proton" && -x "$1/files/bin/wine" &&
           -f "$1/compatibilitytool.vdf" && -f "$1/toolmanifest.vdf" ]]
    }

    if is_proton_build "$tools_dir/$build"; then
        echo "📦 $build is already installed."
    else
        tarball_name="$build.tar.gz"
        checksum_name="$build.sha512sum"
        tarball_url=$(jq -er --arg name "$tarball_name" '.assets[] | select(.name == $name) | .browser_download_url' <<< "$release")
        checksum_url=$(jq -er --arg name "$checksum_name" '.assets[] | select(.name == $name) | .browser_download_url' <<< "$release")
        echo "⬇️  Downloading $tarball_name..."
        curl -fL --no-progress-meter -o "$tarball_name" "$tarball_url"
        curl -fsSL -o "$checksum_name" "$checksum_url"
        echo "🔍 Verifying checksum..."
        sha512sum -c --strict "$checksum_name"
        echo "📦 Extracting $build..."
        tar -xf "$tarball_name"
        if ! is_proton_build "$build"; then
            echo "Invalid Proton-GE build in $tarball_name" >&2
            exit 1
        fi
        mv -T -- "$build" "$tools_dir/$build"
    fi

    # Steam keeps the internal tool name even when its installation path changes.
    cat > GE-Proton-Latest.vdf <<EOF
    "compatibilitytools"
    {
        "compat_tools"
        {
            "GE-Proton-Latest"
            {
                "install_path" "$build"
                "display_name" "GE-Proton Latest"
                "from_oslist" "windows"
                "to_oslist" "linux"
            }
        }
    }
    EOF
    mv -T -- GE-Proton-Latest.vdf "$tools_dir/GE-Proton-Latest.vdf"

    echo "🧹 Keeping $build and up to two previous Proton-GE builds..."
    find "$tools_dir" -mindepth 1 -maxdepth 1 -type d -name 'GE-Proton[0-9]*' ! -name "$build" -printf '%T@ %p\0' \
        | sort -z -nr | cut -z -d' ' -f2- | tail -z -n +3 | xargs -0r rm -rf --
    echo "✅ GE-Proton Latest points to $build. Restart Steam to load the updated entry."
