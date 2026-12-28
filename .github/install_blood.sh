#!/bin/sh
# Installs Blood in a workflow, with the official installer from the same release. The installer
# checks what it downloads against the release's checksums.
set -eu
curl -fsSL --retry 3 -o "$RUNNER_TEMP/install.sh" \
    "https://raw.githubusercontent.com/anomalyco/blood/v$BLOOD_VERSION/tools/install/install.sh"
sh "$RUNNER_TEMP/install.sh" --version "$BLOOD_VERSION"
echo "$HOME/.blood/bin" >> "$GITHUB_PATH"
