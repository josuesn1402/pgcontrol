# Política de seguridad

## Versiones con soporte

Se da soporte a la última versión publicada. Versiones anteriores no reciben
parches.

| Versión | Soporte |
|---|---|
| 1.x | Sí |

## Cómo reportar una vulnerabilidad

**No abras un issue público.** Usa la pestaña **Security** del repositorio y la
opción **Report a vulnerability** (GitHub Private Vulnerability Reporting).

Incluye:

- Versión de PgControl y de Windows.
- Pasos para reproducir el problema.
- Impacto que crees que tiene.
- Si quieres, una propuesta de corrección.

Se intenta responder en un plazo de 7 días. Si el reporte se confirma, se
publica la corrección en la siguiente versión y se acredita al autor si lo
desea.

## Alcance

PgControl es una herramienta local de escritorio. Solo interactúa con el
Service Control Manager de Windows:

- Lee el estado de los servicios con `Get-Service`.
- Inicia, detiene o reinicia servicios con `Start-Service`, `Stop-Service` y
  `Restart-Service`.
- No abre conexiones de red.
- No lee, escribe ni envía datos de las bases de datos.
- No guarda credenciales ni configuración.

Dentro del alcance:

- Escalada de privilegios a partir del manifiesto `requireAdministrator`.
- Ejecución de comandos o rutas no previstas por los datos del sistema.
- Manipulación del ejecutable o del `.ico` que carga al iniciar.

Fuera del alcance:

- Detener un servicio y perder datos o conexiones activas: es el
  comportamiento esperado de la herramienta.
- Problemas de `ps2exe` o de PowerShell que afecten a cualquier script
  compilado, salvo que PgControl los agrave.
- Avisos de SmartScreen por no estar firmado digitalmente.
