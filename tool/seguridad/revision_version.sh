#!/usr/bin/env bash
# C16 (Cap. VII, R02). Revisión de cada versión antes de entregarla: corre los
# chequeos de seguridad de R02 sobre un APK y dice PASA o FALLA por cada uno.
#
# Uso, en el Git Bash del Windows, con las rutas completas porque aapt2,
# apksigner y adb no están en el PATH:
#   AAPT2=.../build-tools/37.0.0/aapt2.exe \
#   APKSIGNER=.../build-tools/37.0.0/apksigner.bat \
#   ADB=.../platform-tools/adb.exe \
#   bash tool/seguridad/revision_version.sh ruta/al/app.apk [--solo-estatico]
#
# Estático (solo lee el APK): copia de seguridad, reglas de extracción, que no
# sea depurable y la firma. Dinámico (contra el emulador o teléfono que tenga
# instalado ESE APK, con pausas porque una persona inicia y cierra sesión):
# copia de seguridad con 0 entradas, registro de Flutter vacío y caché y
# preferencias sin datos del usuario tras cerrar sesión.
set -u
export MSYS_NO_PATHCONV=1   # Git Bash cambia /data/... por C:/Program Files/Git/data/...

APK="${1:?uso: revision_version.sh <apk> [--solo-estatico]}"
SOLO_ESTATICO="${2:-}"
: "${AAPT2:?falta AAPT2 con la ruta completa de aapt2}"
: "${APKSIGNER:?falta APKSIGNER con la ruta completa de apksigner}"
ADB="${ADB:-adb}"
PYTHON="${PYTHON:-python3}"
PAQUETE="com.example.ulima_plus"
DATOS="/data/data/$PAQUETE"
fallas=0

resultado() {   # resultado "nombre" codigo "detalle"
  if [ "$2" -eq 0 ]; then
    echo "PASA   $1"
  else
    echo "FALLA  $1 -- $3"
    fallas=$((fallas + 1))
  fi
}

[ -f "$APK" ] || { echo "No existe $APK"; exit 2; }
echo "APK: $APK"
echo "SHA-256: $(sha256sum "$APK" | cut -d' ' -f1)"
"$AAPT2" dump badging "$APK" | grep -m1 '^package:' || true

# ---------------------------------------------------------------- estático
MANIFIESTO="$("$AAPT2" dump xmltree "$APK" --file AndroidManifest.xml)"

# allowBackup debe existir y valer false. Si falta, el valor por defecto es true.
linea="$(printf '%s\n' "$MANIFIESTO" | grep 'allowBackup' || true)"
if printf '%s' "$linea" | grep -Eq '=(false|\(type 0x12\)0x0)$'; then
  resultado "manifiesto: allowBackup=false" 0
else
  resultado "manifiesto: allowBackup=false" 1 "${linea:-allowBackup no está declarado}"
fi

if printf '%s\n' "$MANIFIESTO" | grep -q 'dataExtractionRules'; then
  resultado "manifiesto: dataExtractionRules" 0
else
  resultado "manifiesto: dataExtractionRules" 1 "sin reglas de extracción de datos"
fi

linea="$(printf '%s\n' "$MANIFIESTO" | grep 'debuggable' || true)"
if printf '%s' "$linea" | grep -Eq '=(true|\(type 0x12\)0xffffffff)$'; then
  resultado "manifiesto: no depurable" 1 "$linea"
else
  resultado "manifiesto: no depurable" 0
fi

# La firma de publicación no puede ser la de depuración compartida del repo.
CERTIFICADOS="$("$APKSIGNER" verify --print-certs "$APK" 2>&1 || true)"
dn="$(printf '%s\n' "$CERTIFICADOS" | grep -m1 'certificate DN' || true)"
echo "$dn"
if [ -z "$dn" ]; then
  resultado "firma: certificado de publicación" 1 "apksigner no verificó el APK"
elif printf '%s' "$dn" | grep -q 'CN=Android Debug'; then
  resultado "firma: certificado de publicación" 1 "$dn"
else
  resultado "firma: certificado de publicación" 0
fi

# ---------------------------------------------------------------- dinámico
if [ "$SOLO_ESTATICO" != "--solo-estatico" ]; then
  "$ADB" get-state >/dev/null 2>&1 || { echo "No hay dispositivo en adb. Use --solo-estatico."; exit 2; }
  "$ADB" shell pm list packages | grep -q "$PAQUETE" || { echo "$PAQUETE no está instalado."; exit 2; }

  echo
  read -r -p "Inicie sesión como alumno, abra Horario y pulse Enter: " _
  "$ADB" logcat -c
  read -r -p "Abra Horario (el lunes 7 de diciembre, si puede) y pulse Enter: " _
  lineas="$("$ADB" logcat -d -s flutter | grep -vc '^---------' || true)"
  if [ "${lineas:-0}" -eq 0 ]; then
    resultado "registro: logcat -s flutter vacío" 0
  else
    resultado "registro: logcat -s flutter vacío" 1 "$lineas líneas con la etiqueta flutter"
  fi

  # Copia de seguridad sin superusuario y con la sesión activa.
  "$ADB" unroot >/dev/null 2>&1 || true
  "$ADB" wait-for-device
  TMPAB="$(mktemp -u).ab"
  echo "Si aparece el diálogo de copia de seguridad en el teléfono, acéptelo."
  "$ADB" backup -f "$TMPAB" -noapk "$PAQUETE" || true
  entradas="$("$PYTHON" -I - "$TMPAB" <<'PY'
import sys, zlib, io, tarfile
d = open(sys.argv[1], 'rb').read()
i = 0
for _ in range(4):
    i = d.index(b'\n', i) + 1
try:
    t = zlib.decompress(d[i:])
except zlib.error:
    print(0); sys.exit(0)
print(len(tarfile.open(fileobj=io.BytesIO(t)).getnames()))
PY
)"
  rm -f "$TMPAB"
  if [ "${entradas:-1}" -eq 0 ]; then
    resultado "copia de seguridad: 0 entradas con la sesión activa" 0
  else
    resultado "copia de seguridad: 0 entradas con la sesión activa" 1 "$entradas entradas"
  fi

  echo
  read -r -p "Cierre la sesión desde Perfil y pulse Enter: " _
  "$ADB" root >/dev/null 2>&1 || true
  "$ADB" wait-for-device
  cache="$("$ADB" shell "ls -A $DATOS/cache 2>/dev/null" | tr -d '\r' | grep -c . || true)"
  if [ "${cache:-1}" -eq 0 ]; then
    resultado "cierre de sesión: caché vacía" 0
  else
    resultado "cierre de sesión: caché vacía" 1 "$cache entradas en cache/"
  fi
  claves="$("$ADB" shell "cat $DATOS/shared_prefs/*.xml 2>/dev/null" | tr -d '\r' \
    | grep -cE 'user_setups_v1|user_statuses_v1|session_code|currentStudentId|notas_estudiante_' || true)"
  if [ "${claves:-1}" -eq 0 ]; then
    resultado "cierre de sesión: shared_prefs sin datos del usuario" 0
  else
    resultado "cierre de sesión: shared_prefs sin datos del usuario" 1 "$claves coincidencias"
  fi
fi

echo
if [ "$fallas" -eq 0 ]; then echo "RESULTADO: PASA"; else echo "RESULTADO: FALLA ($fallas chequeos)"; fi
[ "$fallas" -eq 0 ]
