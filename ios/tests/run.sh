#!/bin/sh
# 電腦測試：Linux 用 GNUstep，macOS 用系統 Foundation
cd "$(dirname "$0")" || exit 1
out=$(mktemp -d)
if [ "$(uname)" = Darwin ]; then
  clang -fobjc-arc -framework Foundation test_core.m ../RDCore.m ../RDUber.m ../uber/UPCore.m ../uber/UPParse.m ../uber/UPRoute.m -o "$out/t" && "$out/t"
else
  clang $(gnustep-config --objc-flags | sed 's/-MMD//; s/-MP//; s/-fgnu-runtime//') \
    -I"$(gcc -print-file-name=include)" test_core.m ../RDCore.m ../RDUber.m ../uber/UPCore.m ../uber/UPParse.m ../uber/UPRoute.m -o "$out/t" $(gnustep-config --base-libs) -lm && "$out/t"
fi
