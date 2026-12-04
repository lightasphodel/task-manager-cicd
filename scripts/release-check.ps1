<#
  Проверка релиз-кандидата (индивидуальное задание № 5, часть 2).
  Один и тот же скрипт вызывается:
    - в Jenkins (этап "Main only: Release Candidate", Windows PowerShell 5.1);
    - в GitHub Actions (Job main-release-candidate, PowerShell 7 / pwsh).
  Что делает:
    1) проверяет, что JAR существует;
    2) считает SHA-256 и сохраняет его в файл *.sha256;
    3) запускает приложение на отдельном порту и выполняет smoke test REST API:
       GET /api/tasks -> 200, POST /api/tasks -> 201, GET /api/tasks -> 200;
    4) останавливает приложение;
    5) пишет release-info.txt (ветка, коммит, сборка, хеш, результат).
  Сообщения в консоль на английском: так они одинаково читаются в журналах Jenkins и GitHub.
#>
param(
    [Parameter(Mandatory = $true)] [string] $JarPath,
    [string] $OutDir  = 'release-candidate',
    [int]    $Port    = 18080,
    [string] $Branch  = 'unknown',
    [string] $Commit  = 'unknown',
    [string] $BuildId = 'local',
    [int]    $TimeoutSec = 90
)

$ErrorActionPreference = 'Stop'

# --- 1. JAR -------------------------------------------------------------
if (-not (Test-Path -LiteralPath $JarPath)) {
    throw "JAR not found: $JarPath"
}
$jar = Get-Item -LiteralPath $JarPath
Write-Host "JAR: $($jar.FullName) ($($jar.Length) bytes)"

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$out = (Resolve-Path -LiteralPath $OutDir).Path

# --- 2. SHA-256 ---------------------------------------------------------
$hash = (Get-FileHash -LiteralPath $jar.FullName -Algorithm SHA256).Hash
Write-Host "SHA-256: $hash"
Copy-Item -LiteralPath $jar.FullName -Destination $out -Force
"$hash  $($jar.Name)" | Out-File -FilePath (Join-Path $out "$($jar.Name).sha256") -Encoding ascii

# --- 3. Smoke test ------------------------------------------------------
# java из JAVA_HOME, если он задан (GitHub: setup-java), иначе из PATH (Jenkins Agent).
$java = 'java'
if ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME 'bin\java.exe'))) {
    $java = Join-Path $env:JAVA_HOME 'bin\java.exe'
}
$appOut = Join-Path $out 'app-stdout.log'
$appErr = Join-Path $out 'app-stderr.log'
$base   = "http://localhost:$Port/api/tasks"

Write-Host "Starting application on port $Port ..."
$proc = Start-Process -FilePath $java `
    -ArgumentList @('-jar', "`"$($jar.FullName)`"", "--server.port=$Port") `
    -RedirectStandardOutput $appOut -RedirectStandardError $appErr `
    -NoNewWindow -PassThru

$smoke = 'FAILED'
try {
    # Ожидание готовности: опрос GET /api/tasks раз в 2 секунды.
    $ready = $false
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        if ($proc.HasExited) {
            throw "Application exited early with code $($proc.ExitCode). See $appOut"
        }
        try {
            $r = Invoke-WebRequest -Uri $base -UseBasicParsing -TimeoutSec 5
            if ($r.StatusCode -eq 200) { $ready = $true; break }
        } catch {
            Start-Sleep -Seconds 2
        }
    }
    if (-not $ready) { throw "Application is not ready after $TimeoutSec s" }
    Write-Host "GET  /api/tasks -> 200 (application is ready)"

    # Создание задачи: ожидается 201 Created.
    $body = '{"title":"CI smoke task","description":"release candidate check","priority":"HIGH"}'
    $post = Invoke-WebRequest -Uri $base -Method Post -Body $body `
        -ContentType 'application/json' -UseBasicParsing -TimeoutSec 10
    if ($post.StatusCode -ne 201) { throw "POST /api/tasks returned $($post.StatusCode), expected 201" }
    Write-Host "POST /api/tasks -> 201"

    # Список задач должен содержать созданную задачу.
    $list = Invoke-WebRequest -Uri $base -UseBasicParsing -TimeoutSec 10
    if ($list.Content -notmatch 'CI smoke task') { throw 'Created task is absent in GET /api/tasks' }
    Write-Host "GET  /api/tasks -> 200, created task found"

    $smoke = 'PASSED'
}
finally {
    if (-not $proc.HasExited) {
        Stop-Process -Id $proc.Id -Force
        Write-Host "Application stopped (PID $($proc.Id))"
    }
    # --- 4. release-info.txt (пишется и при ошибке smoke test) ----------
    @(
        "Release candidate check"
        "CI build      : $BuildId"
        "Branch        : $Branch"
        "Commit        : $Commit"
        "JAR           : $($jar.Name)"
        "Size, bytes   : $($jar.Length)"
        "SHA-256       : $hash"
        "Smoke test    : $smoke (port $Port)"
        "Checked at    : $((Get-Date).ToString('yyyy-MM-dd HH:mm:ss zzz'))"
    ) | Out-File -FilePath (Join-Path $out 'release-info.txt') -Encoding utf8
    Get-Content (Join-Path $out 'release-info.txt') | ForEach-Object { Write-Host $_ }
}

if ($smoke -ne 'PASSED') { exit 1 }
Write-Host 'Release candidate check PASSED'
