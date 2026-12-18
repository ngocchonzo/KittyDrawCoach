#!/bin/sh
# Xcode launches this for Debug runs on the iPhone Simulator.
set -eu
backend_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
case "${PLATFORM_NAME:-iphonesimulator}" in
  iphonesimulator) ;;
  *) exit 0 ;;
esac
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if curl --silent --fail --max-time 2 http://127.0.0.1:8787/health >/dev/null; then
  exit 0
fi
if ! command -v node >/dev/null; then
  echo "Install Node.js 22.13 or later to run Community locally."
  exit 0
fi
mkdir -p "$backend_dir/data"
nohup node "$backend_dir/server.mjs" --sample </dev/null >>"$backend_dir/data/server.log" 2>&1 &
