#!/usr/bin/env bash
# Checks a packager zip: the addon folder at the root with its files, no dev paths, the TOC version stamped.
set -euo pipefail
zip=${1:?usage: check_package.sh <zip>}
list=$(unzip -Z1 "$zip")
fail=0
need() { grep -qx "$1" <<<"$list" || { echo "missing: $1"; fail=1; }; }
for f in MCPPal.toc Media/engraved/mcp.tga CREDITS.txt LICENSE; do need "MCPPal/$f"; done
for bad in '^MCPPal/src/' '(^|/)tests/' '(^|/)art/' '(^|/)tools/' '^MCPPal/docs/' '^MCPPal/Makefile$' '^MCPPal/\.'; do
    if grep -qE "$bad" <<<"$list"; then echo "unexpected: $(grep -E "$bad" <<<"$list" | head -3)"; fail=1; fi
done
ver=$(basename "$zip" .zip); ver=${ver#MCPPal-}; ver=${ver%-forever} # the packager adds the client flavour
v=$(unzip -p "$zip" MCPPal/MCPPal.toc | tr -d '\r' | sed -n 's/^## Version: //p')
[ "$v" = "$ver" ] || { echo "MCPPal.toc Version '$v' != zip version '$ver'"; fail=1; }
[ $fail -eq 0 ] && echo "package ok: $zip"
exit $fail
