#Requires -Version 5.1
<#
    PgControl - Panel de control del servicio PostgreSQL (Windows)

    Muestra el estado del servicio y permite iniciarlo, detenerlo o reiniciarlo
    sin abrir services.msc.

    Nota: iniciar/detener un servicio de Windows requiere permisos de
    administrador. Al compilarlo con ps2exe se usa -requireAdmin para que
    Windows pida UAC automaticamente al abrirlo.
#>

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# ---------------------------------------------------------------------------
# Boton plano propio: Windows pinta el texto deshabilitado con un gris tan
# oscuro que desaparece sobre el tema oscuro. Este control dibuja el texto
# deshabilitado con un color explicito.
# ---------------------------------------------------------------------------
$buttonSource = @'
using System;
using System.Drawing;
using System.Windows.Forms;

namespace PgControl
{
    public class FlatButton : Button
    {
        public Color BorderColor { get; set; }
        public Color HoverColor { get; set; }
        public Color PressColor { get; set; }
        public Color DisabledTextColor { get; set; }

        private bool hovering;
        private bool pressing;
        private bool blocked;

        public FlatButton()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
            FlatStyle = FlatStyle.Flat;
            BorderColor = Color.FromArgb(58, 61, 66);
            HoverColor = Color.FromArgb(53, 55, 60);
            PressColor = Color.FromArgb(63, 65, 70);
            DisabledTextColor = Color.FromArgb(125, 130, 138);
            BackColor = Color.FromArgb(43, 45, 49);
            ForeColor = Color.FromArgb(230, 230, 230);
            Cursor = Cursors.Hand;
        }

        // Se ve y se comporta como deshabilitado, pero sigue habilitado a nivel
        // de Windows para poder mostrar el puntero de "no permitido".
        public bool Blocked
        {
            get { return blocked; }
            set
            {
                if (blocked == value) { return; }
                blocked = value;
                hovering = false;
                pressing = false;
                TabStop = !value;
                Cursor = value ? Cursors.No : Cursors.Hand;
                Invalidate();
            }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics graphics = e.Graphics;
            Color background = BackColor;
            bool active = Enabled && !blocked;
            if (active)
            {
                if (pressing) { background = PressColor; }
                else if (hovering) { background = HoverColor; }
            }

            using (SolidBrush brush = new SolidBrush(background))
            {
                graphics.FillRectangle(brush, ClientRectangle);
            }

            if (Width > 1 && Height > 1)
            {
                using (Pen pen = new Pen(BorderColor))
                {
                    graphics.DrawRectangle(pen, 0, 0, Width - 1, Height - 1);
                }
            }

            Color textColor = (Enabled && !blocked) ? ForeColor : DisabledTextColor;
            TextRenderer.DrawText(graphics, Text, Font, ClientRectangle, textColor,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis);
        }

        protected override void OnMouseEnter(EventArgs e)
        {
            if (!blocked)
            {
                hovering = true;
                Invalidate();
            }
            base.OnMouseEnter(e);
        }

        protected override void OnMouseLeave(EventArgs e)
        {
            hovering = false;
            pressing = false;
            Invalidate();
            base.OnMouseLeave(e);
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            if (!blocked && e.Button == MouseButtons.Left)
            {
                pressing = true;
                Invalidate();
            }
            base.OnMouseDown(e);
        }

        protected override void OnClick(EventArgs e)
        {
            if (blocked || !Enabled) { return; }
            base.OnClick(e);
        }

        protected override void OnMouseUp(MouseEventArgs e)
        {
            pressing = false;
            Invalidate();
            base.OnMouseUp(e);
        }

        protected override void OnEnabledChanged(EventArgs e)
        {
            Invalidate();
            base.OnEnabledChanged(e);
        }
    }
}
'@

$script:customButtons = $true
if (-not ('PgControl.FlatButton' -as [type])) {
    try {
        Add-Type -TypeDefinition $buttonSource -ReferencedAssemblies 'System.Windows.Forms', 'System.Drawing' -ErrorAction Stop
    } catch {
        $script:customButtons = $false
    }
}

function New-ActionButton {
    if ($script:customButtons) { return New-Object PgControl.FlatButton }
    return New-Object System.Windows.Forms.Button
}

# ---------------------------------------------------------------------------
# Elevacion (solo cuando se ejecuta como .ps1; el .exe ya lleva manifest admin)
# ---------------------------------------------------------------------------
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
$isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin -and $PSCommandPath) {
    try {
        $shell = (Get-Process -Id $PID).Path
        Start-Process -FilePath $shell -Verb RunAs -ArgumentList @(
            '-NoProfile'
            '-ExecutionPolicy', 'Bypass'
            '-File', "`"$PSCommandPath`""
        )
    } catch {
        [System.Windows.Forms.MessageBox]::Show(
            "Este programa necesita permisos de administrador para iniciar o detener el servicio.",
            'PgControl', 'OK', 'Warning'
        ) | Out-Null
    }
    exit
}

# ---------------------------------------------------------------------------
# Deteccion de servicios de base de datos (PostgreSQL, SQL Server, MySQL y MariaDB)
# ---------------------------------------------------------------------------
function Get-ProductLabel($service) {
    $name = $service.Name
    $display = $service.DisplayName

    if ($name -like 'postgresql*' -or $display -match 'PostgreSQL') { return 'PostgreSQL' }
    if ($name -eq 'MSSQLSERVER' -or $name -like 'mssql$*') { return 'SQL Server' }
    if ($name -like 'mariadb*' -or $name -like 'wampmariadb*' -or $display -match 'MariaDB') { return 'MariaDB' }
    if ($name -like 'mysql*' -or $name -like 'wampmysqld*' -or $display -match 'MySQL') { return 'MySQL' }
    return 'Base de datos'
}

$productPriority = @{
    'PostgreSQL'     = 0
    'SQL Server'     = 1
    'MySQL'          = 2
    'MariaDB'        = 3
    'Base de datos'  = 4
}

$targets = @(
    Get-Service -ErrorAction SilentlyContinue |
        Where-Object {
            $_.Name -like 'postgresql*' -or
            $_.Name -eq 'MSSQLSERVER' -or
            $_.Name -like 'mssql$*' -or
            $_.Name -like 'mysql*' -or
            $_.Name -like 'mariadb*' -or
            $_.Name -like 'wampmysqld*' -or
            $_.Name -like 'wampmariadb*' -or
            $_.DisplayName -match 'PostgreSQL|MySQL|MariaDB'
        } |
        ForEach-Object {
            [PSCustomObject]@{
                Name    = $_.Name
                Product = Get-ProductLabel $_
            }
        } |
        Sort-Object @{ Expression = { $productPriority[$_.Product] } }, Name
)

if ($targets.Count -eq 0) {
    [System.Windows.Forms.MessageBox]::Show(
        'No se encontro ningun servicio de PostgreSQL, SQL Server, MySQL ni MariaDB instalado como servicio de Windows.',
        'PgControl', 'OK', 'Warning'
    ) | Out-Null
    exit
}

# ---------------------------------------------------------------------------
# Paletas de color
# ---------------------------------------------------------------------------
$themes = @{
    dark = @{
        FormBg      = [System.Drawing.Color]::FromArgb(30, 31, 34)
        Control     = [System.Drawing.Color]::FromArgb(43, 45, 49)
        Text        = [System.Drawing.Color]::FromArgb(230, 230, 230)
        TextSoft    = [System.Drawing.Color]::FromArgb(154, 160, 166)
        Border      = [System.Drawing.Color]::FromArgb(58, 61, 66)
        Hover       = [System.Drawing.Color]::FromArgb(53, 55, 60)
        Pressed     = [System.Drawing.Color]::FromArgb(63, 65, 70)
        DisabledText = [System.Drawing.Color]::FromArgb(142, 148, 156)
        Running     = [System.Drawing.Color]::FromArgb(74, 222, 128)
        Stopped     = [System.Drawing.Color]::FromArgb(248, 113, 113)
        Pending     = [System.Drawing.Color]::FromArgb(251, 191, 36)
    }
    light = @{
        FormBg      = [System.Drawing.Color]::FromArgb(250, 250, 250)
        Control     = [System.Drawing.Color]::FromArgb(255, 255, 255)
        Text        = [System.Drawing.Color]::FromArgb(32, 32, 32)
        TextSoft    = [System.Drawing.Color]::FromArgb(90, 90, 90)
        Border      = [System.Drawing.Color]::FromArgb(200, 200, 200)
        Hover       = [System.Drawing.Color]::FromArgb(236, 236, 236)
        Pressed     = [System.Drawing.Color]::FromArgb(222, 222, 222)
        DisabledText = [System.Drawing.Color]::FromArgb(128, 128, 128)
        Running     = [System.Drawing.Color]::FromArgb(22, 138, 74)
        Stopped     = [System.Drawing.Color]::FromArgb(190, 45, 45)
        Pending     = [System.Drawing.Color]::FromArgb(176, 120, 20)
    }
}

$script:themeName = 'dark'

# ---------------------------------------------------------------------------
# Icono de la ventana
# ---------------------------------------------------------------------------
function Get-LocalIconPath {
    if (-not $PSCommandPath) { return $null }
    $candidate = Join-Path (Split-Path -Parent $PSCommandPath) 'PgControl.ico'
    if (Test-Path -LiteralPath $candidate) { return $candidate }
    return $null
}

function Get-EmbeddedIcon {
    try {
        $executable = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
        if ([System.IO.Path]::GetFileNameWithoutExtension($executable) -ine 'PgControl') { return $null }
        return [System.Drawing.Icon]::ExtractAssociatedIcon($executable)
    } catch {
        return $null
    }
}

# ---------------------------------------------------------------------------
# Interfaz
# ---------------------------------------------------------------------------
[System.Windows.Forms.Application]::EnableVisualStyles()

$form = New-Object System.Windows.Forms.Form
$form.Text = 'PgControl - Servicios de base de datos'
$form.ClientSize = New-Object System.Drawing.Size(430, 212)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.MinimizeBox = $true
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9)

$iconPath = Get-LocalIconPath
if ($iconPath) {
    try { $form.Icon = New-Object System.Drawing.Icon((Resolve-Path -LiteralPath $iconPath).Path) } catch { $null = $_ }
} else {
    $embeddedIcon = Get-EmbeddedIcon
    if ($embeddedIcon) { $form.Icon = $embeddedIcon }
}

$labelService = New-Object System.Windows.Forms.Label
$labelService.Text = 'Servicio'
$labelService.SetBounds(16, 12, 398, 18)
$form.Controls.Add($labelService)

$combo = New-Object System.Windows.Forms.ComboBox
$combo.SetBounds(16, 31, 398, 24)
$combo.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
$form.Controls.Add($combo)

$labelStatus = New-Object System.Windows.Forms.Label
$labelStatus.SetBounds(16, 64, 398, 30)
$labelStatus.Font = New-Object System.Drawing.Font('Segoe UI', 16, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($labelStatus)

$labelDetail = New-Object System.Windows.Forms.Label
$labelDetail.SetBounds(16, 98, 398, 18)
$form.Controls.Add($labelDetail)

$buttonStart = New-ActionButton
$buttonStart.Text = 'Iniciar'
$buttonStart.SetBounds(16, 128, 128, 38)
$form.Controls.Add($buttonStart)

$buttonStop = New-ActionButton
$buttonStop.Text = 'Detener'
$buttonStop.SetBounds(152, 128, 128, 38)
$form.Controls.Add($buttonStop)

$buttonRestart = New-ActionButton
$buttonRestart.Text = 'Reiniciar'
$buttonRestart.SetBounds(288, 128, 126, 38)
$form.Controls.Add($buttonRestart)

$labelFooter = New-Object System.Windows.Forms.Label
$labelFooter.Text = 'Requiere permisos de administrador'
$labelFooter.SetBounds(16, 178, 290, 24)
$labelFooter.Font = New-Object System.Drawing.Font('Segoe UI', 8)
$labelFooter.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
$form.Controls.Add($labelFooter)

$buttonTheme = New-ActionButton
$buttonTheme.SetBounds(320, 176, 94, 26)
$buttonTheme.Font = New-Object System.Drawing.Font('Segoe UI', 8)
$form.Controls.Add($buttonTheme)

foreach ($target in $targets) {
    [void]$combo.Items.Add(('{0} - {1}' -f $target.Product, $target.Name))
}
$combo.SelectedIndex = 0

# ---------------------------------------------------------------------------
# Barra de titulo oscura (DWM)
# ---------------------------------------------------------------------------
try {
    Add-Type -Namespace Native -Name DwmApi -MemberDefinition @'
[DllImport("dwmapi.dll", PreserveSig = true)]
public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attribute, ref int value, int size);
'@ -ErrorAction Stop
}
catch {
    $null = $_
}

function Set-DarkTitleBar([IntPtr]$handle, [bool]$dark) {
    if (-not ('Native.DwmApi' -as [type])) { return }
    $value = if ($dark) { 1 } else { 0 }
    foreach ($attribute in 20, 19) {
        try {
            if ([Native.DwmApi]::DwmSetWindowAttribute($handle, $attribute, [ref]$value, 4) -eq 0) { return }
        } catch {
            $null = $_
        }
    }
}

# ---------------------------------------------------------------------------
# Logica
# ---------------------------------------------------------------------------
$script:busy = $false

function Set-Busy([bool]$value) {
    $script:busy = $value
    $form.UseWaitCursor = $value
    $combo.Enabled = -not $value
    $form.Refresh()
}

function Set-ButtonState($button, [bool]$available) {
    if ($script:customButtons) {
        $button.Blocked = -not $available
    } else {
        $button.Enabled = $available
        $button.Cursor = if ($available) { [System.Windows.Forms.Cursors]::Hand } else { [System.Windows.Forms.Cursors]::Default }
    }
}

function Get-SelectedTarget {
    $index = $combo.SelectedIndex
    if ($index -lt 0 -or $index -ge $targets.Count) { return $null }
    return $targets[$index]
}

function Get-StartTypeLabel($startType) {
    switch ([string]$startType) {
        'Automatic' { return 'Automatico' }
        'Manual'    { return 'Manual' }
        'Disabled'  { return 'Deshabilitado' }
        'Boot'      { return 'Arranque' }
        'System'    { return 'Sistema' }
        default     { return [string]$startType }
    }
}

function Update-View {
    if ($script:busy) { return }

    $theme = $themes[$script:themeName]

    $target = Get-SelectedTarget
    if (-not $target) { return }

    $svc = Get-Service -Name $target.Name -ErrorAction SilentlyContinue
    if (-not $svc) {
        $labelStatus.Text = 'Servicio no encontrado'
        $labelStatus.ForeColor = $theme.Stopped
        $labelDetail.Text = ''
        return
    }

    $status = $svc.Status
    $running = $status -eq 'Running'
    $pending = $status -in @('StartPending', 'StopPending', 'ContinuePending', 'PausePending')

    switch ($status) {
        'Running'      { $labelStatus.Text = 'EN EJECUCION';  $labelStatus.ForeColor = $theme.Running }
        'Stopped'      { $labelStatus.Text = 'DETENIDO';      $labelStatus.ForeColor = $theme.Stopped }
        'StartPending' { $labelStatus.Text = 'INICIANDO...';  $labelStatus.ForeColor = $theme.Pending }
        'StopPending'  { $labelStatus.Text = 'DETENIENDO...'; $labelStatus.ForeColor = $theme.Pending }
        default        { $labelStatus.Text = $status.ToString().ToUpper(); $labelStatus.ForeColor = $theme.Pending }
    }

    $labelDetail.Text = "{0} | Inicio: {1} | Estado: {2}" -f $target.Product, (Get-StartTypeLabel $svc.StartType), $status

    Set-ButtonState $buttonStart (-not $running -and -not $pending)
    Set-ButtonState $buttonStop $running
    Set-ButtonState $buttonRestart ($running -and -not $pending)
}

function Apply-Theme([string]$name) {
    $theme = $themes[$name]
    $script:themeName = $name

    $form.BackColor = $theme.FormBg
    $form.ForeColor = $theme.Text

    foreach ($label in @($labelService, $labelDetail, $labelFooter)) {
        $label.BackColor = [System.Drawing.Color]::Transparent
        $label.ForeColor = $theme.TextSoft
    }

    $labelStatus.BackColor = [System.Drawing.Color]::Transparent
    $labelStatus.ForeColor = $theme.Text

    foreach ($button in @($buttonStart, $buttonStop, $buttonRestart, $buttonTheme)) {
        $button.BackColor = $theme.Control
        $button.ForeColor = $theme.Text
        if ($script:customButtons) {
            $button.BorderColor = $theme.Border
            $button.HoverColor = $theme.Hover
            $button.PressColor = $theme.Pressed
            $button.DisabledTextColor = $theme.DisabledText
        } else {
            $button.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
            $button.UseVisualStyleBackColor = $false
            $button.FlatAppearance.BorderColor = $theme.Border
            $button.FlatAppearance.MouseOverBackColor = $theme.Hover
            $button.FlatAppearance.MouseDownBackColor = $theme.Pressed
        }
        $button.Invalidate()
    }

    $combo.BackColor = $theme.Control
    $combo.ForeColor = $theme.Text
    $combo.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat

    $buttonTheme.Text = if ($name -eq 'dark') { 'Modo claro' } else { 'Modo oscuro' }

    Set-DarkTitleBar $form.Handle ($name -eq 'dark')
    Update-View
}

function Invoke-ServiceAction([scriptblock]$action, [string]$actionLabel) {
    if ($script:busy) { return }

    $target = Get-SelectedTarget
    if (-not $target) { return }

    $name = $target.Name
    if (-not $name) { return }

    Set-Busy $true
    try {
        & $action $name
    } catch {
        [System.Windows.Forms.MessageBox]::Show(
            "No se pudo $actionLabel el servicio '$name'.`r`n`r`n$($_.Exception.Message)",
            'PgControl', 'OK', 'Error'
        ) | Out-Null
    } finally {
        Set-Busy $false
        Start-Sleep -Milliseconds 400
        Update-View
    }
}

$buttonStart.Add_Click({
    Invoke-ServiceAction {
        param($name)
        Start-Service -Name $name -ErrorAction Stop
    } 'iniciar'
})

$buttonStop.Add_Click({
    Invoke-ServiceAction {
        param($name)
        Stop-Service -Name $name -Force -ErrorAction Stop
    } 'detener'
})

$buttonRestart.Add_Click({
    Invoke-ServiceAction {
        param($name)
        Restart-Service -Name $name -Force -ErrorAction Stop
    } 'reiniciar'
})

$buttonTheme.Add_Click({
    $next = if ($script:themeName -eq 'dark') { 'light' } else { 'dark' }
    Apply-Theme $next
})

$combo.Add_SelectedIndexChanged({ Update-View })

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 2000
$timer.Add_Tick({ Update-View })
$timer.Start()

Apply-Theme 'dark'
[void]$form.ShowDialog()
