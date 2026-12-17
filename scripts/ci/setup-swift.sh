#!/bin/bash
set -euo pipefail

version="$1"
release="swift-${version}-RELEASE"
package="${RUNNER_TEMP}/${release}-osx.pkg"
xcodebuild -version
if ! swift --version | grep -F "Swift version ${version} "; then
    curl --fail --location --retry 3 --output "$package" \
        "https://download.swift.org/swift-${version}-release/xcode/${release}/${release}-osx.pkg"
    pkgutil --check-signature "$package"
    sudo installer -pkg "$package" -target /
    export TOOLCHAINS="swift ${version}"
    echo "TOOLCHAINS=$TOOLCHAINS" >> "$GITHUB_ENV"
fi
swift --version | grep -F "Swift version ${version} "
