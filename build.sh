#!/bin/bash

# chmod +x build.sh
# -e  : salir si un comando falla (salvo en if/while/...)
# -o pipefail : si falla algo en un pipeline, el pipeline falla
set -e -o pipefail

# -----------------------------
# Medición de tiempo de ejecución
# -----------------------------
START_TIME=$(date +%s)

finish() {
  local exit_code=$?
  local END_TIME
  local ELAPSED
  local MINUTES
  local SECONDS

  END_TIME=$(date +%s)
  ELAPSED=$((END_TIME - START_TIME))
  MINUTES=$((ELAPSED / 60))
  SECONDS=$((ELAPSED % 60))

  echo "⏱ Tiempo total de ejecución: ${MINUTES} min ${SECONDS} s (código de salida: ${exit_code})"
}

trap finish EXIT

LOG_FILE="android_build.log"
: > "$LOG_FILE"   # Vaciar el log al inicio

cd "$(dirname "$0")"

# -----------------------------
# Detectar si es primera ejecución
# Uso: ./build.sh first
# -----------------------------
FIRST_RUN=false
if [[ "$1" == "first" || "$1" == "--first" ]]; then
  FIRST_RUN=true
fi

echo "🚀 Iniciando limpieza del proyecto..."

# Eliminar carpetas node_modules y platforms
rm -rf node_modules
rm -rf cordova-plugin-moodleapp/node_modules
rm -rf platforms
rm -rf plugins

echo "✅ Carpetas eliminadas."

#Instalar dependencias
echo "📦 Instalando dependencias..."
npm install

# ------------------------------------------------------------------
# BLOQUE SOLO PARA LA PRIMERA EJECUCIÓN (o compilación completa)
# ------------------------------------------------------------------
if $FIRST_RUN; then
  echo "▶️ Iniciando 'npm run start' para comprobar la compilación inicial..."
  START_LOG="start_dev.log"
  : > "$START_LOG"

  # Lanzamos npm run start en segundo plano
  npm run start >"$START_LOG" 2>&1 &
  START_PID=$!

  echo "⌛ Esperando a que aparezca 'Compiled successfully' en los logs de desarrollo..."

  COMPILED=false
  # Esperamos hasta ~2 minutos (60 * 2s); ajusta si necesitas más tiempo
  for i in {1..60}; do
    # Si ya vemos la frase, damos por buena la compilación
    if grep -q "Compiled successfully" "$START_LOG"; then
      COMPILED=true
      break
    fi

    # Si el proceso murió antes de tiempo, algo fue mal
    if ! kill -0 "$START_PID" 2>/dev/null; then
      echo "❌ 'npm run start' terminó antes de compilar correctamente. Revisa el log: $START_LOG"
      exit 1
    fi

    sleep 2
  done

  if ! $COMPILED; then
    echo "❌ No se detectó 'Compiled successfully' en los logs tras esperar un tiempo razonable."
    echo "   Revisa el log: $START_LOG"
    kill "$START_PID" 2>/dev/null || true
    exit 1
  fi

  echo "✅ Frontend compilado correctamente. Deteniendo 'npm run start'..."
  kill "$START_PID" 2>/dev/null || true

  echo "🌐 Actualizando lenguajes..."
  # Si falla la actualización de idiomas, mostramos aviso pero seguimos
  if ! npm run lang:update-langpacks; then
    echo "⚠️ Error al actualizar los paquetes de idiomas (npm run lang:update-langpacks)."
    echo "   Revisa este comando manualmente más tarde."
  fi

  echo "🗑️ Limpiando archivos de idioma (dejando solo es.js y en.js)..."
  if [ -d src/assets/lang ]; then
    # Borra todo excepto es.js y en.js
    find src/assets/lang -type f ! -name 'es.json' ! -name 'en.json' -delete
  else
    echo "ℹ️ La carpeta src/assets/lang no existe, se omite la limpieza de idiomas."
  fi

  echo "🎨 Generando recursos de Ionic..."
  # Si falla npx ionic cordova resources, mostramos aviso pero NO detenemos todo el build
  if ! npx ionic cordova resources; then
    echo "⚠️ Falló la generación de recursos de Ionic (npx ionic cordova resources)."
    echo "   La compilación continuará, pero revisa este comando más tarde."
  fi
fi

# ------------------------------------------------------------------
# COMPILACIÓN ANDROID CON REINTENTOS Y LECTURA DE LOG
# ------------------------------------------------------------------
echo "📱 Compilando APK para Android (primer intento)..."

# Primer intento: volcamos salida al log
if npm run prod:android 2>&1 | tee -a "$LOG_FILE"; then
  echo "✅ Compilación exitosa al primer intento."
else
  # Si el fallo es porque no hay dispositivos/emuladores, tratamos la compilación como exitosa
  if grep -qi "ERR_NO_TARGET: No target devices/emulators available" "$LOG_FILE"; then
    echo "⚠️ No se encontraron dispositivos/emuladores Android."
    echo "   El APK se ha compilado correctamente; solo falló la ejecución automática (native-run)."
    echo "   Se considera la compilación como EXITOSA."
  else
    echo "⚠️ Falló la compilación (npm run prod:android). Ejecutando npm ci y reintentando..."

    npm ci

    echo "📱 Compilando APK para Android (segundo intento)..."
    if npm run prod:android 2>&1 | tee -a "$LOG_FILE"; then
      echo "✅ Compilación exitosa después de npm ci."
    else
      # Revisamos si el error fue por memoria (heap out of memory de Node)
      if grep -qi "heap out of memory" "$LOG_FILE"; then
        echo "⚠️ Detectado error de memoria. Reintentando con más memoria..."
        export NODE_OPTIONS="--max-old-space-size=4096"

        npm ci

        echo "📱 Compilando APK para Android (tercer intento, con más memoria)..."
        if npm run prod:android; then
          echo "✅ Compilación exitosa después de aumentar la memoria."
        else
          echo "❌ La compilación falló incluso después de aumentar la memoria."
          echo "   Revisa el log en: $LOG_FILE"
          exit 1
        fi
      else
        echo "❌ La compilación falló. Revisa el log en: $LOG_FILE"
        echo "   Si el problema es que no hay un emulador o dispositivo conectado,"
        echo "   asegúrate de usar un comando de 'build' en lugar de 'run'."
        exit 1
      fi
    fi
  fi
fi

# Sonido de macOS (opcional)
afplay /System/Library/Sounds/Glass.aiff || true

echo "✅ Proceso completado con éxito."
