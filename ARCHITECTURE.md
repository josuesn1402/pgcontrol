# Arquitectura

PgControl es un único script de PowerShell que arma una interfaz WinForms y se
compila a un `.exe` con `ps2exe`. No tiene dependencias externas en tiempo de
ejecución más allá de Windows PowerShell 5.1 y .NET Framework.

## Ejecución

```text
PgControl.exe
   │
   ├─ 1. ¿Corre como administrador?  ── no ──> relanza con UAC y sale
   │                                            (solo si es .ps1; el .exe
   │                                             ya lleva el manifiesto)
   ├─ 2. Detecta servicios de bases de datos
   ├─ 3. Arma la ventana, aplica el tema y carga el ícono
   ├─ 4. ShowDialog() → bucle de mensajes de Windows
   │        └─ Timer cada 2 s → refresca estado y botones
   └─ 5. Acción del usuario → Set-Busy → Start/Stop/Restart → refresca
```

## Componentes

| Componente | Rol |
|---|---|
| `PgControl.ps1` | Todo el programa: detección, interfaz, lógica y temas. |
| `compilar.ps1` | Invoca `Invoke-PS2EXE` con manifiesto admin, ícono y metadatos. |
| `generar-icono.ps1` | Dibuja el ícono con GDI+ y arma el `.ico` multi-tamaño. |
| `icono.svg` | Fuente vectorial del mismo dibujo. |
| `PgControl.ico` | Ícono embebido en el `.exe`. |

## Detección de servicios

Se enumeran todos los servicios con `Get-Service` y se filtran por nombre y por
nombre visible. El producto se decide con `Get-ProductLabel`, en este orden:

| Producto | Condición |
|---|---|
| PostgreSQL | nombre `postgresql*` o descripción con "PostgreSQL" |
| SQL Server | nombre `MSSQLSERVER` o `MSSQL$*` |
| MariaDB | nombre `mariadb*`, `wampmariadb*` o descripción con "MariaDB" |
| MySQL | nombre `mysql*`, `wampmysqld*` o descripción con "MySQL" |

En SQL Server se exige el nombre del motor porque los servicios auxiliares
(`SQLAgent$*`, `SQLBrowser`, `SQLWriter`, `SQLTELEMETRY*`) también empiezan con
"SQL Server" en su descripción.

Los resultados se ordenan por prioridad de producto y nombre, y se guardan en
una lista donde el índice del desplegable coincide con el índice de la lista.
No se usa `DataSource`/`DisplayMember` para no depender del enlace de datos.

La lista se arma **al iniciar**: si instalas un motor nuevo, hay que reabrir el
programa.

## Interfaz

Ventana fija de 430×212 px, sin maximizar. Layout manual con `SetBounds`.

### Temas

Dos paletas en un hashtable (`dark` y `light`) con las mismas claves:
`FormBg`, `Control`, `Text`, `TextSoft`, `Border`, `Hover`, `Pressed`,
`DisabledText`, `Running`, `Stopped`, `Pending`. `Apply-Theme` recorre los
controles y aplica la paleta; no hay colores sueltos en el resto del código.

La barra de título oscura se logra con `DwmSetWindowAttribute`
(`DWMWA_USE_IMMERSIVE_DARK_MODE` = 20, con 19 como respaldo para Windows 10
anteriores a 2004).

### FlatButton

Los botones son un control propio en C# (`PgControl.FlatButton`) compilado en
tiempo de ejecución con `Add-Type`. Existe por dos motivos:

1. Windows dibuja el texto deshabilitado con `GrayText` mezclado con el fondo,
   lo que sobre un tema oscuro queda casi negro.
2. Un control con `Enabled = false` no recibe mensajes del mouse, así que
   tampoco puede mostrar su propio cursor.

Por eso el botón no se deshabilita: se marca `Blocked`. Se ve atenuado, ignora
el clic (`OnClick` no llama a `base`), sale del orden de tabulación y muestra
`Cursors.No`. El control sigue habilitado a nivel de Windows, que es lo que
permite el cursor.

Si `Add-Type` falla, el script cae en botones estándar con `FlatAppearance`
(perdiendo el cursor y el color del texto deshabilitado, pero funcionando).

### Estado y acciones

`Update-View` se ejecuta al iniciar, cada 2 segundos y al cambiar de servicio.
Lee el estado real del servicio (no lo cachea) y ajusta texto, color y botones.
Mientras una acción está en curso, `$script:busy` bloquea los refrescos para que
el estado "pendiente" no se pise con lecturas intermedias.

Las acciones se ejecutan en el hilo de la interfaz; Windows se encarga de
esperar (`Start-Service` y compañía bloquean hasta que el servicio cambia de
estado). Un `catch` muestra el error en un `MessageBox` con la etiqueta que
corresponde.

## Compilación

```powershell
Invoke-PS2EXE -InputFile PgControl.ps1 -OutputFile PgControl.exe `
    -icon PgControl.ico -title PgControl -requireAdmin -noConsole
```

- `-requireAdmin` embebe un manifiesto `requireAdministrator`: Windows pide UAC
  al abrir y el proceso arranca elevado.
- `-noConsole` genera un ejecutable de ventana, sin ventana de consola.
- El script queda embebido en el `.exe`; `PgControl.ps1` no se necesita en
  tiempo de ejecución.

`ps2exe` no es una dependencia del programa, solo de la compilación.

## Ícono

Windows no acepta SVG como ícono de ejecutable. `generar-icono.ps1` dibuja el
mismo diseño del SVG con GDI+ y escribe un `.ico` con imágenes PNG en 16, 20,
24, 32, 48, 64, 128 y 256 px, armando el contenedor ICO a mano con
`BinaryWriter`.

La ventana carga el ícono desde `PgControl.ico` si está junto al ejecutable; si
no (por ejemplo, copiaste solo el `.exe`), lo extrae de sus propios recursos con
`ExtractAssociatedIcon`.

## Limitaciones conocidas

- Solo Windows: usa WinForms, DWM y el Service Control Manager.
- Requiere administrador para cualquier acción; sin UAC solo puede mostrar el
  estado.
- El tema no se guarda entre sesiones.
- La lista de servicios se arma al iniciar.
- El `.exe` no está firmado: SmartScreen puede advertir en equipos nuevos.
- Nombre fijo `PgControl` para la extracción del ícono propio; si se renombra
  el ejecutable, se usa el ícono desde el `.ico` si está presente.
