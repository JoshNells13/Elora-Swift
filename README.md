# ELORA — Aplikasi Pendamping & Pemantauan Keselamatan Lansia (iOS & watchOS)

**ELORA** adalah aplikasi pendamping keluarga (*caregiver*) berbasis **SwiftUI** untuk memantau kesehatan, lokasi, jadwal perawatan harian, serta merespons kondisi darurat lansia secara *real-time* melalui **iPhone** dan **Apple Watch**.

---

## Navigasi Utama (5 Tab Tanpa Menu *More*)

Aplikasi menggunakan 5 tab utama yang ringkas, lega, dan langsung berakhir di **Profil** (tanpa menu *More*):
1. **Beranda (`FamilyDashboardView`)** — Ringkasan kondisi lansia, tindakan cepat keluarga, status Apple Watch, dan akses langsung ke **Pusat Simulasi**.
2. **Lokasi (`LocationAndSafeJourneyView`)** — Peta posisi lansia, Area Aman (*Safe Zone*), dan Perjalanan Aman (*Safe Journey*).
3. **Darurat (`EmergencyResponseView`)** — Pemantauan SOS aktif, siaga eskalasi multi-pendamping keluarga, dan riwayat penanganan darurat.
4. **Kesehatan (`HealthCareHubView`)** — Pemantauan vital *real-time*, jadwal obat & makan interaktif, serta Kartu Medis Darurat (*Digital Medical ID*).
5. **Profil (`AccountAndBackendSettingsView`)** — Profil pendamping, **Info Keluarga & Kode Undangan Acak**, data lansia & RS rujukan, CRUD alergi/kondisi medis/kontak cadangan, koneksi Apple Watch, serta pengaturan privasi.

---

## Fitur Utama

### 1. Autentikasi, Multi-Pendamping Keluarga & Kode Undangan Acak
- **2 Mode Pendaftaran Fleksibel (`EloraAuthenticationView`)**:
  - **Daftarkan Lansia Baru**: Pendamping utama mendaftarkan profil lansia baru dan otomatis mendapatkan **Kode Undangan Keluarga (Acak)** pada bagian **Info Keluarga** untuk dibagikan ke saudara atau anggota keluarga lain.
  - **Sudah Punya Lansia (Pakai Kode Undangan)**: Anggota keluarga lain tidak perlu mengisi ulang nama lansia saat registrasi—cukup memilih opsi *"Sudah Punya Lansia"* dan menginput kode undangan kosong yang dibagikan dari **Info Keluarga**.
- **Akun Masing-Masing & Terhubung ke Apple Watch Bersama**: Setiap anggota keluarga masuk dengan akunnya masing-masing dan sama-sama tersambung ke Apple Watch lansia yang dipantau.
- **Pengalihan Eskalasi Darurat Otomatis**: Ketika pendamping utama (Urutan #1) sedang tidak bisa atau tidak merespons panggilan darurat, peringatan SOS otomatis dialihkan ke pendamping keluarga (Urutan #2) yang siap siaga, lalu berlanjut ke kontak cadangan (tetangga & RS rujukan).

### 2. Beranda Keluarga (`FamilyDashboardView`)
- **Ringkasan Kondisi Lansia Terpadu**: Menampilkan profil singkat lansia, status koneksi sensor Apple Watch, lokasi terkini, ringkasan 6 metrik vital utama, serta jadwal obat dan makan hari ini.
- **Tindakan Cepat Keluarga & Akses Pusat Simulasi**: Tombol cepat **SOS Darurat**, **Butuh Bantuan**, **Cek Kondisi**, serta tombol **Pusat Simulasi** yang membuka simulator uji coba langsung dari Beranda Keluarga.
- **Pusat Notifikasi & Pairing Apple Watch**: Menampilkan riwayat peringatan kesehatan, pengingat obat, dan *alert* darurat, serta *sheet* status perangkat untuk menyambungkan Apple Watch dengan kode 6 digit.

### 3. Lokasi & Perjalanan Aman (`LocationAndSafeJourneyView`)
- **Pemantauan Posisi pada Peta**: Menampilkan lokasi terkini lansia, serta secara otomatis menampilkan label **"Lokasi Terakhir Diketahui"** ketika perangkat sedang *offline* atau data lokasi sudah usang (*stale*).
- **Area Aman (*Safe Zone / Geofencing*)**: Tambah dan kelola zona aman (seperti rumah atau lingkungan sekitar) dengan radius meter untuk memantau pergerakan lansia.
- **Perjalanan Aman (*Safe Journey*)**: Mulai, pantau, dan akhiri pelacakan perjalanan khusus saat lansia bepergian dengan tujuan tertentu.

### 4. Respons Darurat & SOS (`EmergencyResponseView`)
- **Banner Panggilan SOS Masuk (`EloraSOSRingingCallBannerView`)**: Peringatan darurat berprioritas tinggi lengkap dengan dering alarm dan tombol matikan/tangani cepat yang tampil di seluruh halaman saat insiden SOS atau jatuh aktif.
- **Siaga Pendamping Keluarga (*Tiered Escalation*)**: Menampilkan kesiapan pendamping utama (Urutan #1) dan pendamping keluarga (Urutan #2) yang tersambung ke Apple Watch, beserta tombol **Alihkan Eskalasi** apabila pendamping utama tidak merespons.
- **Siklus Penanganan Darurat (*Acknowledge* vs *Resolve*)**: Memisahkan tahap konfirmasi penerima (*Tangani Sekarang*) dari penutupan insiden (*Selesaikan*) yang mencatat laporan penanganan.
- **Pemicu Sensor Gerakan Tangan Lansia**: Mendukung pemicu darurat berbasis gestur tangan (*Goyang Cepat SOS* dan *Kepal 2x Butuh Bantuan*).
- **Pemisahan Tab SOS Aktif & Riwayat**: Memisahkan daftar insiden **SOS & Darurat Aktif** dengan **Riwayat Penanganan**.

### 5. Hub Kesehatan & Perawatan (`HealthCareHubView`)
- **Smart Health Monitoring**: Pemantauan metrik vital lengkap meliputi **Detak Jantung**, **SpO₂**, **Tingkat Stres**, **Jam Tidur**, **Langkah Harian**, serta penghitung **Deteksi Jatuh**.
- **Manajemen Jadwal Obat (CRUD + Kalender Interaktif)**:
  - Tambah, edit, hapus, dan jadwalkan obat berdasarkan hari & jam.
  - Status konfirmasi membedakan **Belum Dikonfirmasi**, **Sudah Diminum**, dan **Dilewati**.
  - **Antrean Offline dengan *Idempotency Key***: Konfirmasi saat jaringan terputus tetap tersimpan lokal dan disinkronkan aman tanpa duplikasi saat koneksi kembali.
- **Manajemen Jadwal Makan & Hidrasi (CRUD + Pengingat)**: Catat dan pantau jadwal makan serta asupan air harian lansia.
- **Digital Medical ID & Audit Log**:
  - Informasi medis penting lansia (golongan darah, alergi, riwayat kondisi medis, rumah sakit rujukan, dokter utama, nomor BPJS/asuransi, dan catatan kritis).
  - **Emergency Access Audit Log**: Setiap akses darurat ke Digital Medical ID tercatat di log audit.

### 6. Profil & Privasi (`AccountAndBackendSettingsView`)
- **Info Keluarga & Kode Undangan Acak**: Menampilkan kode undangan keluarga acak yang dapat disalin atau diacak ulang untuk dibagikan kepada anggota keluarga baru, serta form untuk menghubungkan kode undangan keluarga.
- **Profil & Data Lansia**: Ringkasan data identitas lansia, golongan darah, dan rumah sakit rujukan yang rapi dan mudah diedit.
- **CRUD Medis & Kontak Cadangan**:
  - **Alergi & Riwayat Medis**: Tambah, ubah, dan hapus daftar alergi maupun riwayat penyakit lansia.
  - **Kontak Cadangan Darurat**: Kelola kontak tetangga, kerabat, dan IGD rumah sakit beserta urutan tier eskalasinya.
- **Koneksi Apple Watch & Sinkronisasi**: Pairing Apple Watch 6 digit, pratinjau layar Apple Watch lansia, sinkronisasi data server, dan pengaturan izin lokasi/kesehatan/notifikasi.

### 7. Aplikasi Apple Watch (`EloraWatch Watch App`) & Watch Simulator (`EloraWatchSimulatorView`)
- **Antarmuka Khusus Lansia Berkontras Tinggi**: Tombol besar yang mudah dibaca dan dioperasikan oleh lansia.
- **5 Fitur Utama Watch**:
  1. **Tombol SOS Darurat** — Memicu panggilan SOS prioritas tinggi ke iPhone seluruh pendamping keluarga.
  2. **Tombol Butuh Bantuan** — Mengirim permintaan bantuan pendampingan ke keluarga.
  3. **Sensor Gerakan Tangan** — Deteksi gestur pergelangan tangan untuk SOS atau Butuh Bantuan.
  4. **Deteksi Kesehatan Otomatis** — Mengirim pembacaan sensor vital (detak jantung & SpO₂) secara *real-time*.
  5. **Deteksi Jatuh Otomatis** — Mendeteksi insiden jatuh, mencatat jumlah jatuh harian, dan membunyikan alarm darurat.
- **Kode Pairing 6 Digit Otomatis**: Berotasi setiap 30 detik untuk disambungkan dari aplikasi iPhone.

### 8. Pusat Simulasi & Pengujian (`EloraDevelopmentSimulationView`)
- Dapat diakses langsung melalui tombol **"Pusat Simulasi"** pada **Beranda Keluarga** (`FamilyDashboardView`).
- Menyediakan alat uji *end-to-end* lengkap:
  - Simulasi **Eskalasi Multi-Pendamping** (ketika pendamping utama tidak merespons, dialihkan otomatis ke pendamping keluarga).
  - Simulasi **Panggilan SOS, Butuh Bantuan, Gestur Tangan & Uji Semua Notifikasi**.
  - Simulasi **Pergerakan Jalan Kaki Lansia** (di dalam maupun keluar *Safe Zone*).
  - Simulasi **Sensor Kesehatan *Real-Time*** (Normal, Takikardia & Hipoksia, Bradikardia, Stres Tinggi) dan **Deteksi Jatuh**.

---

## Struktur Target Xcode

- **`Elora`** — Aplikasi utama iOS (`Elora/ContentView.swift`, `Elora/Features/`, `Elora/Shared/`, `Elora/WatchSimulator/`)
- **`EloraWatch Watch App`** — Aplikasi pendamping watchOS (`EloraWatch Watch App/ContentView.swift`, `EloraWatch Watch App/EloraWatchApp.swift`)
- **`EloraTests`** — Suite unit test (`EloraTests/EloraTests.swift`) untuk validasi akses caregiver, kesehatan, lokasi offline, siklus darurat, idempotency offline, audit log, deteksi jatuh, error handling ramah pengguna, dan validasi input.

---

## Catatan Pengaturan Lokal & Privasi

- Secara default, konfigurasi API di [`EloraAPIConfig`](Elora/Shared/EloraProviders.swift) mengarah ke server pengembangan lokal (`http://localhost:8000/api/v1`) dengan dukungan *fallback* lokal yang menjaga profil dan simulasi tetap berjalan mulus meskipun server lokal sedang tidak aktif.
- Pastikan kredensial, token, sertifikat *signing*, file `.env`, dan folder `xcuserdata/` tidak pernah di-*commit* ke repositori publik (sudah diatur di `.gitignore`).
