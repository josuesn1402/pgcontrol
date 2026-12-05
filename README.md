# PgControl

Panel mínimo para ver el estado de los servicios **PostgreSQL**, **SQL Server**,
**MySQL** y **MariaDB** en Windows, e iniciarlos, detenerlos o reiniciarlos sin
abrir `services.msc`.

## Uso

Doble clic en **`PgControl.exe`** → Windows pide permisos de administrador
(UAC) → aparece la ventana con el estado actual.

- **Iniciar** — arranca el servicio.
- **Detener** — lo detiene (corta todas las conexiones activas).
- **Reiniciar** — stop + start.
- **Modo claro / Modo oscuro** — alterna el tema. Abre en oscuro por defecto,
  con la barra de título oscura (DWM). La elección vale solo para esa sesión.
- El estado se refresca cada 2 segundos y los botones se habilitan o
  deshabilitan según corresponda.

El desplegable lista todos los servicios detectados como
`Producto - nombre_del_servicio`, ordenados PostgreSQL → SQL Server → MySQL →
MariaDB. La detección combina el nombre del servicio y su nombre visible:

| Producto | Se detecta con |
|---|---|
| PostgreSQL | nombre `postgresql*` o descripción con "PostgreSQL" |
| SQL Server | nombre `MSSQLSERVER` o `MSSQL$INSTANCIA` |
| MySQL | nombre `mysql*`, `wampmysqld*` o descripción con "MySQL" |
| MariaDB | nombre `mariadb*`, `wampmariadb*` o descripción con "MariaDB" |

En SQL Server se detecta **solo** el motor: los servicios auxiliares
(`SQLAgent$*`, `SQLBrowser`, `SQLWriter`, `SQLTELEMETRY*`) quedan fuera, aunque
su descripción también empiece con "SQL Server".

En MySQL, MariaDB y PostgreSQL la detección por nombre visible permite incluir
instalaciones de WAMP y servicios con nombres personalizados, siempre que la
descripción mencione el motor. Si instalas otra versión, aparece sola al abrir
el programa.

## Archivos

| Archivo | Qué es |
|---|---|
| `PgControl.exe` | El programa compilado. Es lo único que necesitas. |
| `PgControl.ps1` | Código fuente (PowerShell + WinForms). |
| `compilar.ps1` | Vuelve a generar el `.exe` desde el `.ps1`. |
| `icono.svg` | Fuente editable del ícono. |
| `PgControl.ico` | Ícono multi-tamaño que usa el `.exe`. |
| `generar-icono.ps1` | Regenera el `.ico` con la misma geometría que el SVG. |

## Ícono

`icono.svg` es un dibujo propio (cilindro de base de datos sobre un cuadrado
redondeado) creado para este programa: no usa assets de terceros, así que no
hay problema de licencias.

Windows necesita un `.ico` para el ejecutable, así que `generar-icono.ps1`
dibuja el mismo diseño con GDI+ y lo empaqueta en `PgControl.ico` con tamaños
16, 20, 24, 32, 48, 64, 128 y 256 px.

```powershell
powershell -ExecutionPolicy Bypass -File .\generar-icono.ps1
```

## Requisitos

- Windows 10 u 11.
- PowerShell 5.1 y .NET Framework 4.8 (vienen con el sistema).
- El módulo `ps2exe`, solo si quieres recompilar el `.exe`.

## Editar y recompilar

1. Editar `PgControl.ps1`.
2. Ejecutar:

```powershell
powershell -ExecutionPolicy Bypass -File .\compilar.ps1
```

Requiere el módulo `ps2exe`:

```powershell
Install-Module ps2exe -Scope CurrentUser
```

## Notas

- El `.exe` compila el script con un manifiesto `requireAdministrator`, por eso
  pide UAC. Sin esos permisos Windows no permite iniciar ni detener servicios.
- Detener una base corta **todas** sus conexiones: cualquier aplicación que
  esté usando ese motor deja de funcionar mientras el servicio esté detenido.
- Si quieres que un servicio arranque solo al encender la PC, cambia su tipo de
  inicio (por ejemplo, `sc.exe config <nombre-del-servicio> start= auto`).
- El `.exe` no está firmado digitalmente. Si lo mueves a otra PC y Windows
  muestra un aviso de SmartScreen, es normal: elige "Más información" →
  "Ejecutar de todas formas".

## Documentación

- [ARCHITECTURE.md](ARCHITECTURE.md) — cómo funciona por dentro y por qué.
- [CHANGELOG.md](CHANGELOG.md) — historial de versiones.
- [SECURITY.md](SECURITY.md) — cómo reportar una vulnerabilidad.
- [CONTRIBUTING.md](CONTRIBUTING.md) — cómo compilar y enviar cambios.

## Licencia

Distribuido bajo licencia [MIT](LICENSE).
