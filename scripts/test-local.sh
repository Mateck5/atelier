#!/bin/sh
# Runs the logic tests in a Linux container. The Mac build in GitHub Actions is the full check.
cd "$(dirname "$0")/.." && docker run --rm -v "$PWD/Kit:/kit" -v wardrobe-swift:/build -w /kit swift:6.2 swift test --scratch-path /build "$@" 2>&1
