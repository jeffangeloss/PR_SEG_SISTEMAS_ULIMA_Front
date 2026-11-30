#!/usr/bin/env bash
# C18 (Cap. VII, R03). Compila la versión de publicación del laboratorio con el
# código Dart ofuscado y los símbolos fuera del APK. Es el único comando que se
# usa para compilar el APK tratado.
#
# Variables obligatorias:
#   API_BASE_URL  dirección de la API, con https (la exige C26)
#   APP_VERSION   X.Y.Z, debe coincidir con la versión de pubspec.yaml
#   SIMBOLOS_DIR  carpeta para --split-debug-info, fuera del repositorio
# Variable opcional:
#   EXTRA_DEFINES  más --dart-define, por ejemplo
#                  "--dart-define=AVISO_VERSION_FUENTE=https://10.0.2.2:8443/lab/version.json"
#
# Requiere android/key.properties (C21).
set -euo pipefail
: "${API_BASE_URL:?}" "${APP_VERSION:?}" "${SIMBOLOS_DIR:?}"
grep -q "^version: ${APP_VERSION}+" pubspec.yaml || { echo "APP_VERSION no coincide con pubspec.yaml"; exit 1; }
# shellcheck disable=SC2086  # EXTRA_DEFINES lleva varios argumentos a propósito
flutter build apk --release --obfuscate --split-debug-info="$SIMBOLOS_DIR" \
  --dart-define=API_BASE_URL="$API_BASE_URL" --dart-define=APP_VERSION="$APP_VERSION" ${EXTRA_DEFINES:-}
APK=build/app/outputs/flutter-apk/app-release.apk
# Sin -q: con pipefail, un grep -q que cierra la tubería hace que unzip termine
# por SIGPIPE y el if no detectaría los símbolos.
if unzip -l "$APK" | grep '\.symbols' >/dev/null; then echo "símbolos dentro del APK"; exit 1; fi
sha256sum "$APK"
