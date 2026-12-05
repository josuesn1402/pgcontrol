# Contribuir

Proyecto pequeño y de alcance acotado: se agradecen correcciones de errores y
mejoras de usabilidad, no rediseños completos. Antes de un cambio grande, abre
un issue para conversarlo.

## Entorno

- Windows 10 u 11.
- PowerShell 5.1 (viene con el sistema).
- Módulo `ps2exe`, solo para recompilar:

```powershell
Install-Module ps2exe -Scope CurrentUser
```

## Flujo

1. Editar `PgControl.ps1` (o `generar-icono.ps1` si es del ícono).
2. Probar desde el script, sin compilar:

```powershell
powershell -ExecutionPolicy Bypass -File .\PgControl.ps1
```

3. Recompilar el ejecutable:

```powershell
powershell -ExecutionPolicy Bypass -File .\compilar.ps1
```

## Estilo

- Sin punto y coma al final de las líneas.
- Indentación de 4 espacios.
- Textos de la interfaz en español y sin tildes (el script se mantiene en
  ASCII para que Windows PowerShell 5.1 lo lea igual en cualquier equipo).
- Los colores van en las paletas de `$themes`, no sueltos en los controles.

## Commits

[Conventional Commits](https://www.conventionalcommits.org/es/v1.0.0/) en
minúsculas y sin punto final:

```text
fix: corregir deteccion de instancias nombradas de sql server
feat: agregar atajo para abrir services.msc
```

## Seguridad

No abras issues públicos para vulnerabilidades: sigue [SECURITY.md](SECURITY.md).
