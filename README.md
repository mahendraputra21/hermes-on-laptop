# Hermes on Laptop

Setup Hermes Agent + 9Router di laptop Windows sebagai bot Telegram khusus (gateway).

```powershell
.\install.ps1
.\hc.ps1 laptop <API_KEY_9ROUTER>
.\ht.ps1 <TOKEN_BOT_TELEGRAM>
```

---

Berikut panduan lengkap *step-by-step* dari awal hingga akhir untuk membuat bot Telegram khusus laptop, menghubungkannya ke **9Router** dan **Hermes Agent** di Windows, serta memasukkannya ke grup Forum Telegram yang sudah ada:

---

### Tahap 1: Konfigurasi 9Router & Gemini API di Laptop

Karena `install.ps1` sudah kamu jalankan, layanan **9Router** otomatis sudah menyala di *background* setiap kali kamu membuka PowerShell atau CMD.

1. Buka browser di laptopmu dan akses **`http://localhost:20128`**.
2. Masukkan password default: **`123456`**.
3. Masuk ke menu **Providers**:
* Pilih **Google / Gemini**.
* Tempelkan **Gemini API Key** milikmu dari Google AI Studio, lalu simpan.


4. Masuk ke menu **Combos**:
* Klik **Create Combo**.
* Isi nama combo persis: **`laptop`**
* Pilih model Gemini (misal: `gemini-2.0-flash`), lalu simpan.


5. Masuk ke menu **API Keys**:
* Klik **Generate API Key**.
* Salin (*copy*) API Key yang muncul (berawalan **`9r-...`**).



*Verifikasi:* Token `9r-...` sudah tersimpan di *clipboard*.

---

### Tahap 2: Hubungkan Hermes Laptop ke 9Router (`hc.ps1`)

1. Buka jendela **PowerShell** dan arahkan ke folder kerjamu (`hermes-on-laptop` atau `$env:USERPROFILE\hermes-native`):
```powershell
cd "$env:USERPROFILE\hermes-native"

```


2. Jalankan skrip `hc.ps1` dengan mengganti `<API_KEY_9ROUTER>` menggunakan token `9r-...` dari Tahap 1:
```powershell
.\hc.ps1 laptop <API_KEY_9ROUTER>

```



*Verifikasi:* Muncul pesan hijau `[OK] Konfigurasi 9Router diperbarui (Combo: laptop)`.

---

### Tahap 3: Buat Bot Telegram Baru Khusus Laptop

1. Buka aplikasi **Telegram** (di HP atau Telegram Desktop), lalu cari akun resmi **`@BotFather`**.
2. Kirim perintah:
```text
/newbot

```


3. Masukkan **Nama Tampilan** bot (contoh: `Hermes Laptop`).
4. Masukkan **Username** bot yang unik dan wajib berakhiran `bot` (contoh: `hermes_laptop_dewa_bot`).
5. Salin **HTTP API Token** baru yang diberikan oleh `@BotFather` (format: `123456789:ABCdefGHIjklMNOpqrSTUvwxYZ`).

*Verifikasi:* Token bot baru sudah tersimpan di *clipboard*.

---

### Tahap 4: Hubungkan Hermes Laptop ke Bot Telegram Baru (`ht.ps1`)

1. Kembali ke jendela **PowerShell** di folder `$env:USERPROFILE\hermes-native`.
2. Jalankan skrip `ht.ps1` dengan mengganti `<TOKEN_BOT_LAPTOP>` menggunakan token dari `@BotFather`:
```powershell
.\ht.ps1 <TOKEN_BOT_LAPTOP>

```


3. Saat muncul pertanyaan *User ID Telegram untuk whitelist*, tekan **`Enter`** (atau masukkan User ID-mu jika ingin membatasi akses hanya untuk akunmu).

*Verifikasi:* Muncul pesan `[OK] Token Telegram berhasil disimpan` diikuti `Menjalankan ulang Hermes Gateway...`.

---

### Tahap 5: Masukkan Bot Laptop ke Grup Forum & Jadikan Admin

1. Buka **Grup Forum Telegram** tempat bot HP-mu sudah tergabung.
2. Ketuk **Nama Grup** di bagian atas -> pilih **Add Members** (*Tambah Anggota*).
3. Cari username bot baru tadi (`@hermes_laptop_dewa_bot`), lalu tambahkan ke dalam grup.
4. Buka daftar **Members** (*Anggota*) grup -> klik kanan (di Desktop) atau tekan lama (di HP) pada nama bot laptop -> pilih **Promote to Admin** (*Jadikan Admin*).
*(Catatan: Status Admin wajib diberikan agar bot memiliki izin membaca pesan di dalam topik forum).*

*Verifikasi:* Bot laptop tampil dengan label **Admin** di daftar anggota grup.

---

### Tahap 6: Uji Coba & Cara Pemakaian Sehari-hari

1. **Tes Chat Pribadi (DM):** Buka *direct message* ke `@hermes_laptop_dewa_bot` di Telegram dan kirim pesan *"Halo Hermes Laptop, tes koneksi!"*. Pastikan bot membalas dalam beberapa detik.
2. **Tes di Topik Grup:**
* Masuk ke salah satu topik di grupmu (misal `#Coding` atau `#Research`).
* Jika **hanya laptop yang menyala** (Termux di HP mati), kirim pesan seperti biasa—bot laptop akan langsung merespons.
* Jika **HP dan laptop menyala bersamaan**, awali pesan dengan *mention* agar tidak saling bertabrakan (contoh: `@hermes_laptop_dewa_bot bantu buatkan query SQL ini`).



### Cek Log Jika Terjadi Kendala

Jika bot belum membalas setelah Tahap 6, jalankan perintah ini di PowerShell untuk melihat pesan error terakhir:

```powershell
Get-Content "$env:USERPROFILE\.hermes\logs\gateway.log" -Tail 20
Get-Content "$env:USERPROFILE\.hermes\logs\9router.log" -Tail 20

```

---

## Tahap 7: Uninstall (Hapus Semua)

Jalankan di **PowerShell**, urut dari atas. Semua perintah aman diulang — tidak error kalau targetnya sudah tidak ada.

**1. Matikan proses yang berjalan**

```powershell
Get-CimInstance Win32_Process | Where-Object {
    $_.CommandLine -like "*hermes*" -or $_.CommandLine -like "*9router*"
} | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
```

**2. Hapus hook auto-start dari profil PowerShell**

```powershell
$p = $PROFILE
(Get-Content $p) | Where-Object { $_ -notmatch 'hermes-native\\autostart\.ps1' } | Set-Content $p
Remove-Item "$env:USERPROFILE\hermes-native\autostart.ps1" -Force -ErrorAction SilentlyContinue
```

**3. Uninstall paket 9Router**

```powershell
npm uninstall -g 9router
```

**4. Backup data Hermes dulu (disarankan)**

Folder `.hermes` berisi riwayat chat, memory, skill, dan token bot. Kalau mau disimpan:

```powershell
Copy-Item "$env:USERPROFILE\.hermes" "$env:USERPROFILE\hermes-backup-$(Get-Date -Format yyyyMMdd)" -Recurse
```

**5. Hapus folder**

```powershell
Remove-Item "$env:USERPROFILE\hermes-native" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item "$env:USERPROFILE\.hermes" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item "$env:USERPROFILE\.9router" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item "$env:USERPROFILE\AppData\Roaming\9router" -Recurse -Force -ErrorAction SilentlyContinue
```

**6. Hapus bot Telegram (opsional)**

Chat `@BotFather` -> `/deletebot` -> pilih bot laptop. Bot mati permanen dan token tidak bisa dipakai lagi.

*Verifikasi:* buka PowerShell baru — tidak ada output `[AutoStart]`; `Test-Path "$env:USERPROFILE\hermes-native"` menghasilkan `False`.

> Catatan: langkah 5 menghapus `.hermes\.env` yang berisi API key 9Router dan token Telegram. Kalau nanti install ulang, Tahap 2 dan Tahap 5 harus dijalankan lagi.