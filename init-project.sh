#!/bin/bash

# 1. Validar que se haya enviado la versión de Node como argumento
if [ -z "$1" ]; then
  echo "❌ Error: Debes indicar la versión de Node.js que deseas usar."
  echo "💡 Uso correcto: ./init-project.sh <version_de_node>"
  exit 1
fi

NODE_VERSION=$1

echo "🚀 Iniciando configuración del proyecto..."

# 2. Inicializar repositorio Git, agregar archivos y hacer el primer commit
echo "📦 Configurando Git..."
git init
git add .
git commit -m "first commit"

# 3. Dar permisos al archivo build.sh
# Agregamos una validación por si el archivo aún no existe
if [ -f "build.sh" ]; then
  chmod +x build.sh
  echo "✅ Permisos de ejecución añadidos a build.sh"
else
  echo "⚠️ Aviso: No se encontró el archivo 'build.sh' en este directorio. Saltando este paso."
fi

# 4. Cargar NVM y seleccionar la versión de Node
echo "🟢 Configurando entorno de Node.js..."
export NVM_DIR="$HOME/.nvm"

# Cargar la función nvm en el script actual
if [ -s "$NVM_DIR/nvm.sh" ]; then
  source "$NVM_DIR/nvm.sh"
  
  # Opcional: Instalar la versión si no existe, y luego usarla
  # nvm install "$NODE_VERSION" 
  nvm use "$NODE_VERSION"
else
  echo "❌ Error: No se pudo cargar NVM. Verifica que esté instalado en $NVM_DIR"
fi

echo "🎉 ¡Listo! Proyecto inicializado."
