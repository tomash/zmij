#!/bin/sh
# Refresh vendor/raylib-bindings from a raylib-bindings branch: only its Ruby
# sources and license, not the prebuilt libraries the repository carries.
#   tools/update-bindings.sh [repo-url] [branch]
set -e
url=${1:-https://github.com/tomash/raylib-bindings.git}
branch=${2:-fix/color-set-u32}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git clone -q --depth 1 --filter=blob:none --sparse -b "$branch" "$url" "$tmp/rb"
git -C "$tmp/rb" sparse-checkout set --no-cone '/lib/*.rb' '/LICENSE.txt'
dest=$(dirname "$0")/../vendor/raylib-bindings
rm -f "$dest"/lib/*.rb
mkdir -p "$dest/lib"
cp "$tmp"/rb/lib/*.rb "$dest/lib/"
cp "$tmp/rb/LICENSE.txt" "$dest/"
echo "$url $branch $(git -C "$tmp/rb" rev-parse HEAD)" > "$dest/REVISION"
cat "$dest/REVISION"
