# Instala las dependencias de las Lambdas dentro de cada carpeta.
# Ejecutar antes de `terraform plan/apply` (o cada vez que cambie requirements.txt).

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

# Usa el Python que tengas en PATH (3.12 recomendado).
$python = "python"

foreach ($fn in @("inventory", "close")) {
    $dir = Join-Path $root "lambda/$fn"
    Write-Host "Instalando dependencias en $dir"
    Push-Location $dir
    & $python -m pip install --upgrade --target . -r requirements.txt
    Pop-Location
}

Write-Host "Listo. Ya puedes ejecutar terraform plan."
