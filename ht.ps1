# ht.ps1 - Konfigurasi Integrasi Bot Telegram (UTF-8 tanpa BOM & Restart Gateway Bersih)
param(
    [Parameter(Mandatory=$true, Position=0)]
    [string]$BotToken
)

$ErrorActionPreference = "Stop"

$WorkDir   = "$env:USERPROFILE\hermes-native"
$HermesDir = "$env:USERPROFILE\.hermes"
$EnvFile   = "$HermesDir\.env"
$LogDir    = "$HermesDir\logs"
$HermesExe = "$WorkDir\venv\Scripts\hermes.exe"

New-Item -ItemType Directory -Force -Path $HermesDir, $LogDir | Out-Null

$UserId = Read-Host "Masukkan User ID Telegram Anda untuk whitelist (Tekan [Enter] untuk lewati)"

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
            # Baris duplikat dengan key yang sama dilewati agar tidak menimpa secara ambigu
        } else {
            $lines.Add($line)
        }
    }

    if (-not $found) {
        $lines.Add("$Key=$Value")
    }

    Write-Utf8NoBomLines -FilePath $FilePath -Lines $lines.ToArray()
}

$CleanToken = $BotToken.Trim()
Set-EnvValue -FilePath $EnvFile -Key "TELEGRAM_BOT_TOKEN" -Value $CleanToken

if (-not [string]::IsNullOrWhiteSpace($UserId)) {
    Set-EnvValue -FilePath $EnvFile -Key "TELEGRAM_ALLOWED_USERS" -Value $UserId.Trim()
}

Write-Host "[OK] Token Telegram berhasil disimpan ke $EnvFile (UTF-8 tanpa BOM)." -ForegroundColor Green

# Hentikan semua proses gateway lama (wrapper hermes.exe maupun python.exe gateway)
Write-Host "Menghentikan proses Hermes Gateway lama..." -ForegroundColor Yellow
Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
    ($_.Name -like "*hermes*" -or $_.Name -like "*python*") -and
    ($_.CommandLine -like "*gateway*" -or $_.ExecutablePath -like "$WorkDir*")
} | ForEach-Object {
    Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
}

# Bersihkan variabel token sisa di environment sesi aktif agar membaca ulang dari .env
Remove-Item Env:TELEGRAM_BOT_TOKEN -ErrorAction SilentlyContinue

if (-not [string]::IsNullOrWhiteSpace($CleanToken) -and (Test-Path $HermesExe)) {
    # Muat variabel .env ke proses sesi ini
    $envLines = [System.IO.File]::ReadAllLines($EnvFile, [System.Text.UTF8Encoding]::new($false))
    foreach ($line in $envLines) {
        if ($line -match "^\s*([^#=]+?)\s*=\s*(.*?)\s*$") {
            [Environment]::SetEnvironmentVariable($matches[1], $matches[2], "Process")
        }
    }

    Write-Host "Menjalankan ulang Hermes Gateway..." -ForegroundColor Cyan
    Start-Process -FilePath $HermesExe `
        -ArgumentList "gateway" `
        -WorkingDirectory $WorkDir `
        -RedirectStandardOutput "$LogDir\gateway.log" `
        -RedirectStandardError "$LogDir\gateway.err.log" `
        -WindowStyle Hidden

    Start-Sleep -Seconds 2
    Write-Host "[OK] Hermes Gateway berjalan di latar belakang. Cek log di $LogDir\gateway.err.log" -ForegroundColor Green
} else {
    Write-Host "Jalankan '.\venv\Scripts\Activate.ps1' lalu 'hermes gateway run --replace' untuk memulai bot." -ForegroundColor Yellow
}