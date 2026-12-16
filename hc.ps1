# hc.ps1 - Konfigurasi Hermes ke 9Router (UTF-8 tanpa BOM & Restart Gateway Bersih)
param(
    [Parameter(Mandatory=$true, Position=0)]
    [string]$ComboName,

    [Parameter(Mandatory=$true, Position=1)]
    [string]$ApiKey
)

$ErrorActionPreference = "Stop"

$WorkDir   = "$env:USERPROFILE\hermes-native"
$HermesDir = "$env:USERPROFILE\.hermes"
$EnvFile   = "$HermesDir\.env"
$LogDir    = "$HermesDir\logs"
$HermesExe = "$WorkDir\venv\Scripts\hermes.exe"

New-Item -ItemType Directory -Force -Path $HermesDir, $LogDir | Out-Null

function Write-Utf8NoBomLines {
    param(
        [string]$FilePath,
        [string[]]$Lines
    )
    [System.IO.File]::WriteAllLines($FilePath, $Lines, [System.Text.UTF8Encoding]::new($false))
}

function Set-EnvValue {
    param(
        [string]$FilePath,
        [string]$Key,
        [string]$Value
    )
    $rawLines = if (Test-Path $FilePath) {
        [System.IO.File]::ReadAllLines($FilePath, [System.Text.UTF8Encoding]::new($false))
    } else {
        @()
    }

    $lines = New-Object System.Collections.Generic.List[string]
    $found = $false
    $pattern = "^\s*$([regex]::Escape($Key))\s*="

    foreach ($line in $rawLines) {
        if ($line -match $pattern) {
            if (-not $found) {
                $lines.Add("$Key=$Value")
                $found = $true
            }
        } else {
            $lines.Add($line)
        }
    }

    if (-not $found) {
        $lines.Add("$Key=$Value")
    }

    Write-Utf8NoBomLines -FilePath $FilePath -Lines $lines.ToArray()
}

$CleanCombo = $ComboName.Trim()
$CleanKey   = $ApiKey.Trim()

Set-EnvValue -FilePath $EnvFile -Key "OPENAI_API_BASE" -Value "http://localhost:20128/v1"
Set-EnvValue -FilePath $EnvFile -Key "OPENAI_BASE_URL" -Value "http://localhost:20128/v1"
Set-EnvValue -FilePath $EnvFile -Key "HERMES_MODEL" -Value $CleanCombo
Set-EnvValue -FilePath $EnvFile -Key "OPENAI_API_KEY" -Value $CleanKey

Write-Host "[OK] Konfigurasi 9Router diperbarui ke $EnvFile (Combo: $CleanCombo, UTF-8 tanpa BOM)." -ForegroundColor Green

# Restart proses Hermes Gateway jika sedang berjalan agar model & API key baru terbaca
$RunningGateway = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
    ($_.Name -like "*hermes*" -or $_.Name -like "*python*") -and
    ($_.CommandLine -like "*gateway*" -or $_.ExecutablePath -like "$WorkDir*")
}

if ($RunningGateway) {
    Write-Host "Merestart Hermes Gateway agar konfigurasi 9Router baru aktif..." -ForegroundColor Yellow
    foreach ($proc in $RunningGateway) {
        Stop-Process -Id $proc.ProcessId -Force -ErrorAction SilentlyContinue
    }
    Start-Sleep -Seconds 1

    # Cek apakah TELEGRAM_BOT_TOKEN sudah terisi sebelum menyalakan ulang gateway di latar belakang
    $envLines = [System.IO.File]::ReadAllLines($EnvFile, [System.Text.UTF8Encoding]::new($false))
    $HasToken = $false
    foreach ($line in $envLines) {
        if ($line -match "^\s*([^#=]+?)\s*=\s*(.*?)\s*$") {
            $k = $matches[1]
            $v = $matches[2]
            [Environment]::SetEnvironmentVariable($k, $v, "Process")
            if ($k -eq "TELEGRAM_BOT_TOKEN" -and -not [string]::IsNullOrWhiteSpace($v)) {
                $HasToken = $true
            }
        }
    }

    if ($HasToken -and (Test-Path $HermesExe)) {
        Start-Process -FilePath $HermesExe `
            -ArgumentList "gateway" `
            -WorkingDirectory $WorkDir `
            -RedirectStandardOutput "$LogDir\gateway.log" `
            -RedirectStandardError "$LogDir\gateway.err.log" `
            -WindowStyle Hidden
        Write-Host "[OK] Hermes Gateway dinyalakan ulang dengan konfigurasi baru." -ForegroundColor Green
    } else {
        Write-Host "[INFO] Gateway dihentikan. Jalankan '.\ht.ps1 <TOKEN_BOT_TELEGRAM>' untuk mengisi token dan menyalakan gateway." -ForegroundColor Cyan
    }
} else {
    Write-Host "[INFO] Gateway belum berjalan. Konfigurasi siap dipakai saat gateway atau CLI dijalankan." -ForegroundColor Cyan
}