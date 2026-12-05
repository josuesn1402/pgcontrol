# Recompila PgControl.exe a partir de PgControl.ps1
# Ejecutar con:  powershell -ExecutionPolicy Bypass -File .\compilar.ps1

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

if (-not (Get-Module -ListAvailable ps2exe)) {
    throw 'Falta el modulo ps2exe. Instalarlo con: Install-Module ps2exe -Scope CurrentUser'
}

Import-Module ps2exe -ErrorAction Stop

Invoke-PS2EXE `
    -InputFile (Join-Path $here 'PgControl.ps1') `
    -OutputFile (Join-Path $here 'PgControl.exe') `
    -icon (Join-Path $here 'PgControl.ico') `
    -title 'PgControl' `
    -description 'Panel de control del servicio PostgreSQL' `
    -product 'PgControl' `
    -company 'Local' `
    -version '1.0.0.0' `
    -requireAdmin `
    -noConsole

Write-Host 'PgControl.exe generado correctamente.' -ForegroundColor Green
