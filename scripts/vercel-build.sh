#!/bin/bash
# Builds the web version of the app on Vercel from the code in this repository.
set -euo pipefail
git clone -q --depth 1 -b stable https://github.com/flutter/flutter.git /tmp/flutter
export PATH="$PATH:/tmp/flutter/bin"
git config --global --add safe.directory /tmp/flutter
flutter config --enable-web
flutter create . --platforms=web --project-name pamodzi_tenant
flutter pub get
flutter build web --release --dart-define=API_URL=https://pamodzi-pms.vercel.app
mkdir -p public
rm -rf public/*
cp -R build/web/. public/
npm run build
