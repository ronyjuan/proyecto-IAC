#!/usr/bin/env bash
# Instala las dependencias de las Lambdas dentro de cada carpeta.
# Ejecutar antes de `terraform plan/apply`.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PYTHON="${PYTHON:-python3}"

for fn in inventory close; do
  echo "Instalando dependencias en $ROOT/lambda/$fn"
  (cd "$ROOT/lambda/$fn" && "$PYTHON" -m pip install --upgrade --target . -r requirements.txt)
done

echo "Listo. Ya puedes ejecutar terraform plan."
