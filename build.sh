#!/usr/bin/env bash
# Compatibility entry point for Vercel projects configured with `bash build.sh`.
set -euo pipefail
exec bash scripts/vercel-build.sh
