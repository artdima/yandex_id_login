#!/usr/bin/env bash
# One-time project scaffold from the Flutter plugin template.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ -f pubspec.yaml ]; then
  echo "pubspec.yaml already exists - scaffold refused."
  exit 2
fi

flutter --version
flutter create \
  --template=plugin \
  --platforms=android,ios \
  --org ru.artdima \
  --project-name yandex_id_login \
  .
