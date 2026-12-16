# install.ps1 - Optimized Windows Native Installer & Safe Auto-Start
$ErrorActionPreference = "Stop"

Write-Host "=== Memulai Instalasi Optimasi Hermes on Laptop ===" -ForegroundColor Cyan

# 1. Siapkan direktori kerja & folder log
$WorkDir   = "$env:USERPROFILE\hermes-native"
$HermesDir = "$env:USERPROFILE\.hermes"
$LogDir    = "$HermesDir\logs"
New-Item -ItemType Directory -Force -Path $WorkDir, $LogDir | Out-Null

# Salin hc.ps1 dan ht.ps1 dari folder asal ke WorkDir
if (Test-Path "$PSScriptRoot\hc.ps1") { Copy-Item "$PSScriptRoot\hc.ps1" "$WorkDir\hc.ps1" -Force }
if (Test-Path "$PSScriptRoot\ht.ps1") { Copy-Item "$PSScriptRoot\ht.ps1" "$WorkDir\ht.ps1" -Force }

# 2. Install 9Router dengan mengizinkan postinstall script
Write-Host "[1/4] Menginstal 9Router..." -ForegroundColor Yellow
npm install -g --allow-scripts=9router 9router

# 3. Buat Python Virtual Environment & Install Hermes Agent
Write-Host "[2/4] Menyiapkan Python venv & menginstal Hermes Agent..." -ForegroundColor Yellow
Set-Location $WorkDir
python -m venv venv
& "$WorkDir\venv\Scripts\pip.exe" install hermes-agent

# 4. Inisialisasi file .env default (UTF-8 TANPA BOM)
Write-Host "[3/4] Menyiapkan konfigurasi .env..." -ForegroundColor Yellow
$EnvFile = "$HermesDir\.env"
$envLines = @(
    "OPENAI_API_BASE=http://localhost:20128/v1",
    "OPENAI_BASE_URL=http://localhost:20128/v1",
    "OPENAI_API_KEY=",
    "HERMES_MODEL=laptop",
    "TELEGRAM_BOT_TOKEN=",
    "TELEGRAM_ALLOWED_USERS="
)
[System.IO.File]::WriteAllLines($EnvFile, $envLines, [System.Text.UTF8Encoding]::new($false))

# 5. Buat skrip autostart.ps1 (Cek proses akurat & skip gateway jika token kosong)
Write-Host "[4/4] Membuat & mendaftarkan Safe Auto-Start..." -ForegroundColor Yellow
$AutoStartFile = "$WorkDir\autostart.ps1"
$autoStartCode = @'
$HermesDir = "$env:USERPROFILE\.hermes"
$EnvFile   = "$HermesDir\.env"
$LogDir    = "$HermesDir\logs"
$LockFile  = "$HermesDir\autostart.lock"
$HermesExe = "$env:USERPROFILE\hermes-native\venv\Scripts\hermes.exe"

if (-not (Test-Path $LogDir)) { New-Item -ItemType Directory -Force -Path $LogDir | Out-Null }

# Cegah race condition jika beberapa terminal dibuka dalam jeda < 5 detik
if (Test-Path $LockFile) {
    if (((Get-Date) - (Get-Item $LockFile).LastWriteTime).TotalSeconds -lt 5) { return }
}
New-Item -ItemType File -Path $LockFile -Force | Out-Null

# 1. Jalankan 9Router langsung via node.exe jika port 20128 belum dipakai
$9RouterPort = Get-NetTCPConnection -LocalPort 20128 -State Listen -ErrorAction SilentlyContinue
$9RouterProc = Get-CimInstance Win32_Process -Filter "Name = 'node.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -like "*9router*" }

if (-not $9RouterPort -and -not $9RouterProc) {
    $npmPrefix = (npm prefix -g 2>$null).Trim()
    $9RouterJs = Join-Path $npmPrefix "node_modules\9router\bin\9router.js"
    if (-not (Test-Path $9RouterJs)) {
        $pkgPath = Join-Path $npmPrefix "node_modules\9router\package.json"
        if (Test-Path $pkgPath) {
            $pkg = Get-Content $pkgPath | ConvertFrom-Json
            $binRel = if ($pkg.bin -is [string]) { $pkg.bin } else { $pkg.bin.'9router' }
            $9RouterJs = Join-Path $npmPrefix "node_modules\9router\$binRel"
        }
    }
    if (Test-Path $9RouterJs) {
        Start-Process -FilePath "node.exe" -ArgumentList "`"$9RouterJs`"" -RedirectStandardOutput "$LogDir\9router.log" -RedirectStandardError "$LogDir\9router.err.log" -WindowStyle Hidden
        Write-Host "[AutoStart] 9Router aktif (:20128)" -ForegroundColor Cyan
    }
}

# 2. Jalankan Hermes Gateway hanya jika token sudah diisi & belum berjalan
$HasToken = $false
if (Test-Path $EnvFile) {
    Get-Content $EnvFile | ForEach-Object {
        if ($_ -match "^\s*([^#=]+?)\s*=\s*(.*?)\s*$") {
            $k = $matches[1]
            $v = $matches[2]
            [Environment]::SetEnvironmentVariable($k, $v, "Process")
            if ($k -eq "TELEGRAM_BOT_TOKEN" -and -not [string]::IsNullOrWhiteSpace($v)) {
                $HasToken = $true
            }
        }
    }
}

$ExistingGateway = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
    ($_.Name -like "*hermes*" -or $_.Name -like "*python*") -and $_.CommandLine -like "*gateway*"
}

if ($HasToken -and -not $ExistingGateway -and (Test-Path $HermesExe)) {
    Start-Process -FilePath $HermesExe -ArgumentList "gateway" -WorkingDirectory "$env:USERPROFILE\hermes-native" -RedirectStandardOutput "$LogDir\gateway.log" -RedirectStandardError "$LogDir\gateway.err.log" -WindowStyle Hidden
    Write-Host "[AutoStart] Hermes Gateway aktif" -ForegroundColor Green
}
'@
[System.IO.File]::WriteAllLines($AutoStartFile, ($autoStartCode -split "`r?`n"), [System.Text.UTF8Encoding]::new($false))

# 6. Daftarkan hanya ke PowerShell Profile & hapus CMD AutoRun jika ada
if (-not (Test-Path $PROFILE)) {
    New-Item -ItemType File -Path $PROFILE -Force | Out-Null
}
$PsHook = '. "$env:USERPROFILE\hermes-native\autostart.ps1"'
if (-not (Select-String -Path $PROFILE -Pattern "autostart.ps1" -Quiet)) {
    Add-Content -Path $PROFILE -Value "`n# Auto-start Hermes & 9Router`n$PsHook"
}
Remove-ItemProperty -Path "HKCU:\Software\Microsoft\Command Processor" -Name "AutoRun" -ErrorAction SilentlyContinue

# Jalankan autostart (hanya menyalakan 9Router dulu karena token Telegram masih kosong)
. $AutoStartFile

Write-Host "`n=== Instalasi Optimasi Selesai! ===" -ForegroundColor Green
Write-Host "1. Buka browser: http://localhost:20128 (pass: 123456) -> Setup API Provider & Combo 'laptop'"
Write-Host "2. Jalankan: .\hc.ps1 laptop <API_KEY_9ROUTER>"
Write-Host "3. Jalankan: .\ht.ps1 <TOKEN_BOT_TELEGRAM_BARU>"