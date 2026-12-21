# Reinstall and start OrbitLink backend service. Must run elevated.
$ErrorActionPreference = 'Continue'
$log = 'E:\DeepSeekwork\orbitlink_service_fix.log'
$dir = 'E:\gitthut\OrbitLink\resources\OrbitLink'
$exe = Join-Path $dir 'V2rayNService.exe'

function L($m) {
  $line = '[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $m
  Add-Content -Path $log -Value $line -Encoding UTF8
  Write-Host $line
}

Set-Content -Path $log -Value '' -Encoding UTF8
L '=== OrbitLink service repair start ==='
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$isAdmin = (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
L ("User=$($id.Name) IsAdmin=$isAdmin")
if (-not $isAdmin) { L 'not admin, exit'; exit 2 }

L ("exe exists: " + (Test-Path $exe))
if (-not (Test-Path $exe)) { L 'V2rayNService.exe missing'; exit 3 }

$q = & sc.exe query OrbitLinkService 2>&1
L ('before sc query: ' + (($q | Out-String).Trim() -replace "`r?`n", ' | '))

L 'running V2rayNService.exe --install-service'
$p = Start-Process -FilePath $exe -ArgumentList '--install-service' -WorkingDirectory $dir -WindowStyle Hidden -Wait -PassThru
L ("install exit code=$($p.ExitCode)")
Start-Sleep -Seconds 5

$q = & sc.exe query OrbitLinkService 2>&1
L ('after sc query: ' + (($q | Out-String).Trim() -replace "`r?`n", ' | '))

$svc = Get-Service -Name OrbitLinkService -ErrorAction SilentlyContinue
if (-not $svc) {
  L 'service missing, fallback sc create'
  $c = & sc.exe create OrbitLinkService binPath= "`"$exe`"" start= auto DisplayName= "OrbitLink Backend Service" 2>&1
  L ('sc create: ' + (($c | Out-String).Trim() -replace "`r?`n", ' | '))
}
$s = & sc.exe start OrbitLinkService 2>&1
L ('sc start: ' + (($s | Out-String).Trim() -replace "`r?`n", ' | '))
Start-Sleep -Seconds 4

$svc = Get-Service -Name OrbitLinkService -ErrorAction SilentlyContinue
L ("service status=$($svc.Status) StartType=$($svc.StartType)")

$port = (Get-Content (Join-Path $dir '.grpc-port') -ErrorAction SilentlyContinue | Select-Object -First 1)
L ("port file=$port")
if ($port) {
  $t = Test-NetConnection -ComputerName 127.0.0.1 -Port ([int]$port) -WarningAction SilentlyContinue
  L ("port $port reachable=$($t.TcpTestSucceeded)")
}
L '=== OrbitLink service repair end ==='
