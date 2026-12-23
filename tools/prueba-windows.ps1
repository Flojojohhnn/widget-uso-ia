# Instala el widget de verdad en Windows, lo abre en cada situación y saca capturas.
# Usa el Claude Code oficial con una sesión FALSA contra el servidor de prueba local.
param([string]$Instalador, [string]$Anterior, [string]$Salida)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $Salida | Out-Null
$Salida = (Resolve-Path $Salida).Path
$mock = Join-Path $PSScriptRoot 'mock'
$datos = Join-Path $env:APPDATA 'UsoIA'
$exe = Join-Path $env:LOCALAPPDATA 'Programs\UsoIA\UsoIA.exe'
$script:fallas = 0
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, UIAutomationClient, UIAutomationTypes
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class U {
  [StructLayout(LayoutKind.Sequential)] public struct R { public int L,T,Ri,B; }
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f,int x,int y,int d,IntPtr e);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string c,string t);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h,out R r);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
}
'@
[U]::SetProcessDPIAware() | Out-Null
function Ver($ok, $que) { if ($ok) { "  bien   $que" } else { $script:fallas++; "  FALLA  $que" } }
function Foto($n) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $i = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  $g = [System.Drawing.Graphics]::FromImage($i); $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
  $i.Save("$Salida\$n.png"); $g.Dispose(); $i.Dispose()
}
function Marco($t = 'Uso IA') { $h = [U]::FindWindow([NullString]::Value, $t); $r = New-Object U+R; [U]::GetWindowRect($h, [ref]$r) | Out-Null; $r }
function Cerrar { if (Test-Path $exe) { Start-Process $exe '--cerrar' -Wait }; Get-Process UsoIA -ErrorAction SilentlyContinue | Stop-Process -Force }
function Sesion($dir) {
  New-Item -ItemType Directory -Force $dir | Out-Null
  $v = [DateTimeOffset]::UtcNow.AddHours(8).ToUnixTimeMilliseconds()
  [IO.File]::WriteAllText("$dir\.credentials.json", '{"claudeAiOauth":{"accessToken":"falso","refreshToken":"falso","expiresAt":' + $v + ',"scopes":["user:inference","user:profile"],"subscriptionType":"pro","rateLimitTier":"default_claude_ai"}}')
}
function Tocar($x, $y) { [U]::SetCursorPos($x, $y) | Out-Null; Start-Sleep -Milliseconds 300; [U]::mouse_event(2,0,0,0,[IntPtr]::Zero); [U]::mouse_event(4,0,0,0,[IntPtr]::Zero) }
# Lo que está escrito en las ventanas del widget, leído como lo haría un lector de pantalla.
function Elementos {
  $id = (Get-Process UsoIA -ErrorAction SilentlyContinue | Select-Object -First 1).Id; if (-not $id) { return }
  $c = New-Object System.Windows.Automation.PropertyCondition ([System.Windows.Automation.AutomationElement]::ProcessIdProperty), $id
  foreach ($v in [System.Windows.Automation.AutomationElement]::RootElement.FindAll('Children', $c)) { $v; $v.FindAll('Descendants', [System.Windows.Automation.Condition]::TrueCondition) }
}
function Textos { Elementos | ForEach-Object { $_.Current.Name } | Where-Object { $_ -and $_ -notmatch '^\W$' } | Select-Object -Unique }
function TocarTexto($t) {
  $e = Elementos | Where-Object { $_.Current.Name -eq $t -and $_.Current.ControlType.ProgrammaticName -match 'MenuItem|RadioButton|Button' } | Select-Object -First 1
  if (-not $e) { Ver $false "encontrar '$t' para tocarlo"; return }
  $b = $e.Current.BoundingRectangle; Tocar ([int]($b.X + $b.Width / 2)) ([int]($b.Y + $b.Height / 2)); Start-Sleep 2
}
function Menu { $r = Marco; [U]::SetCursorPos($r.L + 60, $r.T + 60) | Out-Null; Start-Sleep -Milliseconds 200; [U]::mouse_event(8,0,0,0,[IntPtr]::Zero); [U]::mouse_event(16,0,0,0,[IntPtr]::Zero); Start-Sleep 1 }
function Valor($k) { (Get-Content "$datos\config.json" -Raw | ConvertFrom-Json).$k }
function MismoIdioma($cual, $donde) {
  $t = @(Textos | Where-Object { $_ -notin 'English', 'Español', 'Español ', 'DropDown' }); "  textos: $($t -join ' | ')"
  $ajeno = if ($cual -eq 'en') { '[áéíóúñ¿¡]|\b(queda|usado|hoy|ayer|Semana|Ajustes|Ocultar|Salir|Conectar|Instalar|Ahora|dato|Rinc|Lugar|Fondo|Cuentas)\b' } else { '\b(left|used|today|tomorrow|Week|Settings|Hide|Exit|Connect|Install|Resets|Updated|data|session|Corner|Place|Accounts)\b' }
  $mal = @($t | Where-Object { $_ -match $ajeno }); Ver ($t.Count -gt 2 -and -not $mal) "todo en '$cual' ($donde) $($mal -join ' | ')"
}
$script:conProxy = $true
$puerto = 8900
function Escena($nombre, $modo, $config, $conSesion = $true, $extra = '', $conservar = $false, $seg = 14) {
  "== $nombre"
  Cerrar
  if ($script:srv) { Stop-Process -Id $script:srv.Id -Force -ErrorAction SilentlyContinue }
  if (-not $conservar) { Remove-Item $datos -Recurse -Force -ErrorAction SilentlyContinue; $script:cfg = "$env:TEMP\claude-$nombre"; if ($conSesion) { Sesion $script:cfg } else { New-Item -ItemType Directory -Force $script:cfg | Out-Null } }
  New-Item -ItemType Directory -Force $datos | Out-Null
  if ($config) { [IO.File]::WriteAllText("$datos\config.json", $config) }
  $script:puerto++
  $env:MODE = $modo; $env:PORT = $script:puerto
  $script:srv = Start-Process node 'proxy.js' -WorkingDirectory $mock -PassThru -WindowStyle Hidden
  $env:CLAUDE_CONFIG_DIR = $script:cfg; $env:HTTPS_PROXY = $(if ($script:conProxy) { "http://127.0.0.1:$($script:puerto)" } else { $null }); $env:NODE_EXTRA_CA_CERTS = "$mock\ca.crt"
  Start-Sleep 1
  if ($extra) { Start-Process $exe $extra } else { Start-Process $exe }
  $limite = (Get-Date).AddSeconds($seg)
  do { Start-Sleep -Milliseconds 700 } while ((Get-Date) -lt $limite -and -not (Test-Path "$datos\registro.txt"))
  Start-Sleep 2
  Foto $nombre
}
function Registro { if (Test-Path "$datos\registro.txt") { (Get-Content "$datos\registro.txt" -Raw).Trim() } else { '(sin registro)' } }
$base = '"presentado":true,"gpt":false,"idioma":"en"'
$baseEs = '"presentado":true,"gpt":false,"idioma":"es"'

# Los avisos de Windows ("se abre al iniciar sesión") taparían el menú justo cuando se lo toca.
New-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications' -Force | Out-Null
Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications' ToastEnabled 0 -Type DWord

"== pantallas del instalador"
foreach ($i in @(@('00a-instalador', ''), @('00b-instalador-es', '/LANG=es'))) {
  if ($i[1]) { Start-Process $Instalador $i[1] } else { Start-Process $Instalador; Start-Sleep 4; Foto '00-instalador-idioma'; [System.Windows.Forms.SendKeys]::SendWait('{ENTER}') }
  Start-Sleep 4; Foto $i[0]
  Get-Process 'UsoIA-Instalador*' -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 1
}

"== instalar"
$p = Start-Process $Instalador '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /TASKS=inicio' -Wait -PassThru
Ver ($p.ExitCode -eq 0) "instalador, código $($p.ExitCode)"; Ver (Test-Path $exe) 'quedó instalado sin administrador'
Ver ((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run').UsoIA -like '*UsoIA.exe*') 'arranca con Windows'

# Recién instalado, sin preferencias: tiene que abrir en inglés
$script:cfg = "$env:TEMP\claude-nuevo"; Sesion $script:cfg
Escena '00c-recien-instalado' 'ok' $null $true '' $true
Ver ((Valor 'idioma') -eq 'en') 'recién instalado abre en inglés'; MismoIdioma 'en' 'recién instalado'
Menu; Foto '00d-menu'; MismoIdioma 'en' 'menú'; TocarTexto 'Español'; Foto '00e-menu-a-espanol'
Ver ((Valor 'idioma') -eq 'es') 'se cambia a español desde el menú'; MismoIdioma 'es' 'después de cambiar'
Start-Process $exe '--cerrar' -Wait; Start-Process $exe '--ajustes'; Start-Sleep 5; Foto '00f-ajustes-es'
Ver ((Valor 'idioma') -eq 'es') 'al reabrir sigue en español'; MismoIdioma 'es' 'ajustes, al reabrir'
TocarTexto 'English'; Foto '00g-ajustes-a-ingles'
Ver ((Valor 'idioma') -eq 'en') 'vuelve a inglés desde los ajustes'; MismoIdioma 'en' 'ajustes abiertos'

Escena '01-flotante' 'ok' "{$base}"
Registro; Ver ((Registro) -like '*Claude: Ok*') 'lee los porcentajes con el Claude Code oficial'
$u = Get-Content "$datos\ultimo-dato.json" -Raw | ConvertFrom-Json
Ver (($u.claude.medidores.usado -join ',') -eq '37,61,84') "porcentajes: $($u.claude.medidores.usado -join ',')"
$r = Marco; $w = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
Ver ($r.Ri -eq $w.Right - 16 -and $r.B -eq $w.Bottom - 16) "abajo a la derecha: $($r.L),$($r.T),$($r.Ri),$($r.B) en $($w.Width)x$($w.Height)"
$pr = Get-Process UsoIA; "  memoria: $([int]($pr.PrivateMemorySize64/1MB)) MB privados, $([int]($pr.WorkingSet64/1MB)) MB en uso; CPU $([math]::Round($pr.CPU,2)) s"
Start-Sleep 10; $c1 = (Get-Process UsoIA).CPU; Start-Sleep 10; $c2 = (Get-Process UsoIA).CPU; "  CPU en reposo: $([math]::Round(($c2-$c1)*10,2)) %"
$secreto = Get-ChildItem $datos -Recurse -File | Select-String -Pattern 'falso|accessToken|Bearer' -List
Ver (-not $secreto) 'no guarda nada de la sesión en sus archivos'

$env:NADA = 1; $t0 = Measure-Command { claude -p '/usage' --output-format stream-json --verbose --safe-mode --no-session-persistence | Out-Null }; "  una consulta tarda $([math]::Round($t0.TotalSeconds,1)) s"

"== arrastrar"
[U]::SetCursorPos($r.L + 60, $r.T + 60) | Out-Null; Start-Sleep -Milliseconds 300; [U]::mouse_event(2,0,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 400
foreach ($i in 1..20) { [U]::SetCursorPos($r.L + 60 - $i * 25, $r.T + 60 - $i * 22) | Out-Null; Start-Sleep -Milliseconds 25 }
[U]::mouse_event(4,0,0,0,[IntPtr]::Zero); Start-Sleep 1
$r2 = Marco; Ver ($r2.L -lt $r.L - 300 -and $r2.T -lt $r.T - 300) "se movió a $($r2.L),$($r2.T)"
Start-Process $exe '--cerrar' -Wait; Start-Process $exe; Start-Sleep 4
$r3 = Marco; Ver ([math]::Abs($r3.L - $r2.L) -le 3 -and [math]::Abs($r3.T - $r2.T) -le 3) "al reabrir vuelve al mismo lugar: $($r3.L),$($r3.T)"
Foto '02-movido'
Menu; Foto '03-menu'
[System.Windows.Forms.SendKeys]::SendWait('{ESC}')

Escena '04-barra-de-tareas' 'ok' "{$base,`"enBarra`":true}"
$r = Marco; $t = New-Object U+R; [U]::GetWindowRect([U]::FindWindow('Shell_TrayWnd', [NullString]::Value), [ref]$t) | Out-Null
Ver ($r.T -ge $t.T -and $r.B -le $t.B) "adentro de la barra: tira $($r.L),$($r.T),$($r.Ri),$($r.B); barra $($t.L),$($t.T),$($t.Ri),$($t.B)"
[U]::SetCursorPos($r.L + 30, $r.T + 12) | Out-Null; Start-Sleep 2; Foto '05-barra-detalle'; [U]::SetCursorPos(5, 5) | Out-Null

Escena '06-ajustes' 'ok' "{$base,`"rincon`":`"arriba-izquierda`"}" $true '--ajustes'
Escena '07-sin-conectar' 'ok' "{$base}" $false
Ver ((Registro) -like '*SinConectar*') 'sin conectar'
$r = Marco; Tocar ($r.L + 60) ($r.B - 32); Start-Sleep 7; Foto '07b-tocar-conectar'
Ver ([bool](Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -like '*auth*login*--claudeai*' })) 'Conectar abre el ingreso oficial de Claude'
Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -like '*auth*login*--claudeai*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Get-Process msedge, chrome, firefox -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
MismoIdioma 'en' 'sin conectar'
Escena '08-sesion-vencida' '401' "{$base,`"tuvoClaude`":true}"
Ver ((Registro) -like '*Vencido*') 'sesión vencida'
MismoIdioma 'en' 'sesión vencida'
Escena '09-sin-dato' '429' "{$base}"
Ver ((Registro) -like '*NoDisponible*') 'el proveedor no da el dato'
Ver (-not (Test-Path "$datos\ultimo-dato.json") -or -not ((Get-Content "$datos\ultimo-dato.json" -Raw) -match 'usado')) 'no inventa porcentajes'

# Dato guardado hace 50 minutos y el proveedor sin responder
$h = [DateTimeOffset]::Now
$viejo = '{"claude":{"plan":"Pro","tomado":"' + $h.AddMinutes(-50).ToString('o') + '","medidores":[{"id":"session","nombre":"Sesión de 5 horas","corto":"5 h","nombreEn":"5-hour session","cortoEn":"5 h","usado":72,"reinicio":"' + $h.AddMinutes(-5).ToString('o') + '"},{"id":"weekly_all","nombre":"Semana","corto":"Sem","nombreEn":"Week","cortoEn":"Wk","usado":93,"reinicio":"' + $h.AddHours(30).ToString('o') + '"}]},"codex":null}'
Cerrar; Remove-Item $datos -Recurse -Force -ErrorAction SilentlyContinue; New-Item -ItemType Directory -Force $datos | Out-Null
[IO.File]::WriteAllText("$datos\ultimo-dato.json", $viejo); $script:cfg = "$env:TEMP\claude-viejo"; Sesion $script:cfg
Escena '10-dato-viejo' '429' "{$base}" $true '' $true
MismoIdioma 'en' 'dato viejo'
$hosts = "$env:SystemRoot\System32\drivers\etc\hosts"; $antes = [IO.File]::ReadAllText($hosts)
[IO.File]::WriteAllText($hosts, $antes + "`r`n127.0.0.1 api.anthropic.com`r`n"); $script:conProxy = $false
Escena '10b-sin-internet' 'ok' "{$base,`"fondo`":0.76}" $true '' $false 30
[IO.File]::WriteAllText($hosts, $antes); $script:conProxy = $true
Ver ((Registro) -like '*SinInternet*') 'sin internet'
Escena '11-gpt-sin-conectar' 'ok' '{"presentado":true,"gpt":true,"escala":1.25,"idioma":"en"}' $true '' $false 25
Registro; Ver ((Registro) -like '*Codex: SinConectar*') 'habla con el Codex oficial'

"== en español"
Escena '16-es-flotante' 'ok' "{$baseEs}"; MismoIdioma 'es' 'flotante'
Menu; Foto '17-es-menu'; MismoIdioma 'es' 'menú'; [System.Windows.Forms.SendKeys]::SendWait('{ESC}')
Escena '18-es-barra' 'ok' "{$baseEs,`"enBarra`":true}"
$r = Marco; [U]::SetCursorPos($r.L + 30, $r.T + 12) | Out-Null; Start-Sleep 2; Foto '18b-es-barra-detalle'; [U]::SetCursorPos(5, 5) | Out-Null
Escena '19-es-sin-dato' '429' "{$baseEs}"; MismoIdioma 'es' 'sin dato'

"== sin Claude Code"
$pathAntes = $env:PATH; $npm = (npm prefix -g).Trim()
Rename-Item "$npm\claude.cmd" 'claude.cmd.x'
$script:conProxy = $false
Escena '12-falta-claude-code' 'ok' "{$base}" $false
Ver ((Registro) -like '*NoInstalado*') 'avisa que falta Claude Code'
$r = Marco; Tocar ($r.L + 60) ($r.B - 32); Start-Sleep 2; Foto '13-instalar-pregunta'
MismoIdioma 'en' 'falta Claude Code'; $q = Marco 'Uso IA: install'; Tocar ($q.Ri - 60) ($q.B - 40)
$oficial = Join-Path $env:USERPROFILE '.local\bin\claude.exe'
$lim = (Get-Date).AddSeconds(75); do { Start-Sleep 2 } while ((Get-Date) -lt $lim -and -not (Test-Path $oficial))
Start-Sleep 6; Foto '14-instalador-oficial'
$solo = Test-Path $oficial
if (-not $solo) { "--- instalador oficial, a mano:"; powershell -NoProfile -ExecutionPolicy Bypass -Command 'irm https://claude.ai/install.ps1 | iex' 2>&1 | Select-Object -First 25 | Out-String }
Ver $solo 'el botón Instalar baja el Claude Code oficial'
Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -like '*claude.ai/install.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Start-Sleep 8; Foto '15-despues-de-instalar'
Ver ((Registro) -like '*SinConectar*') 'y el widget lo encuentra solo, sin reiniciar'
Rename-Item "$npm\claude.cmd.x" 'claude.cmd'

function Instalar($archivo, $extra = '') { $p = Start-Process $archivo "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART $extra" -Wait -PassThru; if ($p.ExitCode) { Ver $false "instalar, código $($p.ExitCode)" } }
function Desinstalar { Cerrar; Start-Process (Join-Path (Split-Path $exe) 'unins000.exe') '/VERYSILENT /SUPPRESSMSGBOXES' -Wait; Start-Sleep 3 }
function Abrir($foto) { Start-Process $exe; Start-Sleep 5; Foto $foto }
$script:conProxy = $true

"== actualizar desde la versión 1.0"
Desinstalar; Instalar $Anterior '/TASKS=inicio'
Ver ((Get-Item $exe).VersionInfo.FileVersion -like '1.0*') "instalada la $((Get-Item $exe).VersionInfo.FileVersion)"
Escena '20-version-1.0' 'ok' '{"presentado":true,"gpt":false,"rincon":"arriba-derecha","dx":40,"dy":50,"libre":false,"escala":1.25,"fondo":0.88,"intervalo":10,"siempreArriba":false}'
$claves = 'enBarra', 'rincon', 'dx', 'dy', 'libre', 'escala', 'fondo', 'intervalo', 'siempreArriba', 'gpt', 'presentado', 'tuvoClaude'
$antes = ($claves | ForEach-Object { "$_=$(Valor $_)" }) -join ' '; "  $antes"
Instalar $Instalador
Ver ((Get-Item $exe).VersionInfo.FileVersion -like '1.1*') "actualizada a la $((Get-Item $exe).VersionInfo.FileVersion)"
Abrir '21-actualizado'
Ver ((($claves | ForEach-Object { "$_=$(Valor $_)" }) -join ' ') -eq $antes) 'conserva todas las preferencias'
Ver ((Valor 'idioma') -eq 'es') 'a quien ya lo tenía le sigue en español'; MismoIdioma 'es' 'actualizado'
Ver ((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run').UsoIA -like '*UsoIA.exe*') 'sigue arrancando con Windows'
Instalar $Instalador '/LANG=en'; Abrir '22-actualizado-a-ingles'
Ver ((Valor 'idioma') -eq 'en' -and (Valor 'rincon') -eq 'arriba-derecha') 'si al actualizar elige inglés, cambia solo el idioma'; MismoIdioma 'en' 'actualizado a inglés'
Instalar $Instalador; Abrir '22b-otra-vez'; Ver ((Valor 'idioma') -eq 'en') 'otra actualización no lo toca'
Desinstalar; Instalar $Instalador '/LANG=es'; Abrir '23-instalado-en-espanol'
Ver ((Valor 'idioma') -eq 'es') 'instalado en español, abre en español'; MismoIdioma 'es' 'instalado en español'

"== actualizar encima y desinstalar"
$p = Start-Process $Instalador '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -Wait -PassThru
Ver ($p.ExitCode -eq 0 -and -not (Get-Process UsoIA -ErrorAction SilentlyContinue)) 'reinstala encima, cerrándolo antes'
Start-Process $exe; Start-Sleep 3
Start-Process (Join-Path (Split-Path $exe) 'unins000.exe') '/VERYSILENT /SUPPRESSMSGBOXES' -Wait; Start-Sleep 3
Ver (-not (Test-Path $exe)) 'se desinstala'; Ver (-not (Test-Path $datos)) 'borra sus datos'
Ver (-not (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run').UsoIA) 'deja de arrancar con Windows'
Stop-Process -Id $script:srv.Id -Force -ErrorAction SilentlyContinue
"FALLAS: $script:fallas"
exit $script:fallas
