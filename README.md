# ELORA — Aplikasi Pendamping & Pemantauan Keselamatan Lansia (iOS & watchOS)

**ELORA** adalah aplikasi pendamping keluarga (*caregiver*) berbasis **SwiftUI** untuk memantau kesehatan, lokasi, jadwal perawatan harian, serta merespons kondisi darurat lansia secara real-time melalui **iPhone** dan **Apple Watch**.

---

## Fitur Utama

### 1. Autentikasi & Hak Akses Pendamping
- **Masuk & Daftar Akun Pendamping** (`EloraAuthenticationView`) lengkap dengan validasi input, penanganan error ramah pengguna, serta pesan berhasil/gagal.
- **Relasi Caregiver & Kode Undangan Keluarga:** Data lansia hanya dapat diakses oleh akun yang memiliki relasi pendamping aktif. Pendamping baru dapat bergabung menggunakan kode undangan keluarga.

### 2. Beranda Keluarga (`FamilyDashboardView`)
- **Ringkasan Kondisi Lansia Terpadu:** Menampilkan status terkini lansia yang dipantau beserta navigasi cepat ke seluruh fitur penting.
- **Status Perangkat & Pairing Apple Watch:** Memantau status koneksi Apple Watch beserta sheet pairing menggunakan kode 6 digit yang berotasi otomatis setiap 30 detik.
- **Pusat Notifikasi:** Menampilkan riwayat peringatan kesehatan, pengingat obat, dan alert darurat dalam satu tampilan.

### 3. Lokasi & Perjalanan Aman (`LocationAndSafeJourneyView`)
- **Pemantauan Posisi pada Peta:** Menampilkan lokasi terkini lansia, serta secara otomatis menampilkan label **"Lokasi Terakhir Diketahui"** (bukan *Live*) ketika perangkat sedang offline atau data lokasi sudah usang (*stale*).
- **Area Aman (Safe Zone / Geofencing):** Tambah dan kelola zona aman (seperti rumah atau lingkungan sekitar) untuk memantau pergerakan lansia.
- **Perjalanan Aman (Safe Journey):** Mulai, pantau, dan akhiri pelacakan perjalanan khusus saat lansia bepergian dengan tujuan tertentu.

### 4. Respons Darurat & SOS (`EmergencyResponseView`)
- **Layar & Banner Panggilan SOS Masuk (`EloraSOSRingingCallBannerView`):** Peringatan darurat berprioritas tinggi yang tampil di seluruh tab saat insiden SOS atau jatuh aktif.
- **Siklus Penanganan Darurat (*Acknowledge* vs *Resolve*):** Memisahkan tahap konfirmasi penerima (*Acknowledge*) dari penutupan insiden (*Resolve*) yang mewajibkan catatan penanganan.
- **Eskalasi Berjenjang (*Tiered Escalation*):** Mendukung urutan eskalasi ke pendamping utama, pendamping cadangan, hingga kontak darurat sekitar.
- **Anti-Spam Deduplikasi SOS:** Menekan tombol SOS satu kali maupun berulang kali hanya membuat satu insiden aktif agar tidak menimbulkan spam notifikasi.
- **Riwayat Kejadian Darurat:** Memisahkan daftar insiden **SOS Aktif** dengan **Riwayat** penanganan.

### 5. Hub Kesehatan & Perawatan (`HealthCareHubView`)
- **Smart Health Monitoring:** Pemantauan metrik vital lengkap meliputi **detak jantung**, **SpO₂**, **tingkat stres**, **jam tidur**, **tekanan darah**, **suhu tubuh**, serta penghitung **deteksi jatuh harian**.
- **Manajemen Jadwal Obat (CRUD + Kalender Interaktif):**
  - Tambah, edit, hapus, dan jadwalkan obat berdasarkan tanggal & jam.
  - Status konfirmasi membedakan **Belum Dikonfirmasi**, **Sudah Diminum**, dan **Dilewati**.
  - **Antrean Offline dengan Idempotency Key:** Konfirmasi saat jaringan terputus tetap tersimpan lokal dan disinkronkan aman tanpa duplikasi saat koneksi kembali.
- **Manajemen Jadwal Makan (CRUD + Pengingat):** Catat dan pantau jadwal makan harian lansia.
- **Digital Medical ID & Audit Log:**
  - Informasi medis penting lansia (golongan darah, alergi, riwayat kondisi medis, rumah sakit langganan, dan catatan medis).
  - CRUD **Alergi**, **Riwayat Kondisi Medis**, dan **Kontak Cadangan** (tetangga, rumah sakit, kerabat).
  - **Emergency Access Audit Log:** Setiap akses darurat ke Digital Medical ID tercatat di log audit.

### 6. Profil & Pengaturan (`AccountAndBackendSettingsView`)
- **Manajemen Profil Caregiver & Lansia:** Edit detail profil lansia yang sedang didampingi.
- **Pairing Apple Watch & Kode Undangan Keluarga:** Menghubungkan Apple Watch dengan kode 6 digit serta menautkan akun pendamping lewat kode undangan.
- **Sinkronisasi Backend & Mode Simulasi Offline:** Kontrol sinkronisasi manual dengan backend API (`EloraBackendAPIClient`) serta opsi simulasi gangguan jaringan / Watch offline untuk keperluan uji coba.

### 7. Aplikasi Apple Watch (`EloraWatch Watch App`) & Watch Simulator (`EloraWatchSimulatorView`)
- **Antarmuka Khusus Lansia Berkontras Tinggi:** Tombol besar yang mudah dibaca dan digunakan.
- **Tombol SOS Darurat:** Memicu insiden SOS langsung ke backend & iPhone pendamping.
- **Deteksi Kesehatan:** Mengirim pembacaan sensor vital (detak jantung & SpO₂) secara otomatis maupun manual.
- **Deteksi Jatuh Otomatis:** Mendeteksi kejadian jatuh, mencatat jumlah kejadian jatuh harian yang persisten, dan mengirim peringatan darurat.
- **Sinkronisasi Kode Pairing 6 Digit:** Terhubung dengan iPhone Simulator / perangkat iOS secara cepat.

### 8. Pusat Simulasi & Pengujian (`EloraDevelopmentSimulationView`)
- Tab **Simulasi** bawaan untuk menguji alur end-to-end tanpa perangkat fisik tambahan: simulasi panggilan SOS masuk, gestur tangan, penguji semua notifikasi, simulasi berjalan/pergerakan lokasi, simulasi nilai vital & kejadian jatuh, serta reset data profil lansia.

---

## Struktur Target Xcode

- **`Elora`** — Aplikasi utama iOS (`Elora/ContentView.swift`, `Elora/Features/`, `Elora/Shared/`, `Elora/WatchSimulator/`)
- **`EloraWatch Watch App`** — Aplikasi pendamping watchOS (`EloraWatch Watch App/ContentView.swift`)
- **`EloraTests`** — Suite unit test (`EloraTests/EloraTests.swift`) untuk validasi akses caregiver, kesehatan, lokasi offline, siklus darurat, idempotency offline, audit log, deteksi jatuh, error handling ramah pengguna, dan validasi input.

---

## Catatan Pengaturan Lokal & Privasi

- Secara default, konfigurasi API di [`EloraAPIConfig`](Elora/Shared/EloraProviders.swift) mengarah ke server pengembangan lokal (`http://localhost:8000/api/v1`).
- Pastikan kredensial, token, sertifikat signing, file `.env`, dan folder `xcuserdata/` tidak pernah di-commit ke repositori publik (sudah diatur di `.gitignore`).
