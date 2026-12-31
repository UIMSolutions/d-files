#!/bin/sh
# Optional: builds d-files as a flatpak and installs it for the current user.
#   scripts/install-flatpak.sh            build and install
#   flatpak uninstall --user org.uim.dfiles   remove it again
# Needs flatpak, flatpak-builder and the flathub remote.
set -eu
cd "$(dirname "$0")/.."
for tool in flatpak flatpak-builder; do
    command -v "$tool" >/dev/null || { echo "missing: $tool" >&2; exit 1; }
done
flatpak-builder --user --install --install-deps-from=flathub --force-clean \
    --state-dir=.flatpak-builder .flatpak-builder/app packaging/flatpak/org.uim.dfiles.yml
echo "Start: flatpak run org.uim.dfiles"
