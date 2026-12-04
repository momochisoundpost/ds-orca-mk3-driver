<p align="center">
  <strong>🇮🇩 Bahasa Indonesia</strong> | <a href="README.en.md">🇬🇧 English</a>
</p>

# Driver Windows Native & Control Panel — Dolphin Sound DS-ORCA MK3

[![Build & Package Driver](https://github.com/momochisoundpost/ds-orca-mk3-driver/actions/workflows/build-driver.yml/badge.svg?branch=main)](https://github.com/momochisoundpost/ds-orca-mk3-driver/actions/workflows/build-driver.yml)

> **⬇️ Download Driver Terbaru (`v27.1` — Auto-Build CI):** [**Download Langsung (`ds-orca-mk3-driver-latest-win32-win64.zip`)**](https://github.com/momochisoundpost/ds-orca-mk3-driver/releases/download/latest-build/ds-orca-mk3-driver-latest-win32-win64.zip) | [Semua Rilis](https://github.com/momochisoundpost/ds-orca-mk3-driver/releases)  
> *(Mendukung resmi **Windows Vista SP2, Windows 7 RTM/SP1, 8.1, 10 32-bit & 64-bit, dan 11**)*  
> **Sudah Dites Stabil:** **FL Studio 21** (Windows Vista SP2 x64), **Pro Tools 10** & **ACID Pro 7** (Windows 7 32-bit), **Pro Tools 12.5** (Windows 8.1 x64), **Nuendo 14** (Windows 10 x64), **REAPER**, **Ableton Live**, & **Adobe Audition**

Driver *open-source* buatan komunitas untuk **Dolphin Sound DS-ORCA MK3** (`USB\VID_0D8C&PID_0270`) di **Windows Vista SP2, Windows 7 (RTM / SP1), 8.1, 10 (32-bit dan 64-bit), dan 11**.

Dirancang khusus untuk kebutuhan *home recording* supaya DS-ORCA MK3 bisa langsung dipakai rekaman dan *mixing* layaknya *audio interface* studio profesional — **dengan ASIO native, multi-client audio, dan Control Panel di System Tray, tanpa perlu ASIO4ALL atau Voicemeeter**.

---

## Kenapa Proyek Ini Dibuat?

Dolphin Sound DS-ORCA MK3 menggunakan *chip* USB Audio Class 2.0 (2-in / 2-out, sampai 24-bit / 192 kHz) yang langsung *plug-and-play* di macOS, tetapi menemui dua kendala besar di Windows:

1. **Tidak terdeteksi di Windows Vista, Windows 7 & Windows 8.1:** Windows Vista, Windows 7, dan Windows 8.1 belum memiliki driver bawaan `usbaudio2.sys` (baru ada di Windows 10 v1703), sehingga PC/laptop lawas — termasuk Windows Vista SP2 maupun Windows 7 32-bit sekalipun — tidak bisa memakai soundcard ini.
2. **Tidak ada ASIO Native & rebutan suara di Windows 10/11:** Driver bawaan Windows hanya menyediakan WDM/WASAPI tanpa ASIO native. Memakai ASIO4ALL sering membuat suara Windows lain (browser, YouTube, pemutar sampel) mati total saat DAW sedang terbuka.

Proyek ini menghadirkan driver Windows native lengkap + ASIO 2.3 + Control Panel ringan yang menggantikan driver generik tersebut.

---

## Fitur Utama

- **Jalan di Windows Vista SP2, Windows 7 (RTM Build 7600 / SP1), 8.1, 10 (32-bit dan 64-bit), dan 11:** Termasuk Windows Vista SP2 dan Windows 7 RTM polos tanpa update SHA-2! Driver kernel (`x64` & `x86`, PE ceiling `6.0`) memakai *runtime NX opt-in* (`POOL_NX_OPTIN=1`) sehingga tetap aman di Vista SP2 / Windows 7 sambil mempertahankan proteksi memori NX penuh di Windows 8.1 / 10 / 11.
- **ASIO Native (64-bit & 32-bit):** Mendukung DAW 64-bit maupun 32-bit (termasuk WOW64 di Windows 64-bit dan native 32-bit di Windows x86) — sudah dites stabil di **FL Studio 21** (Windows Vista SP2 x64), **Pro Tools 10** & **ACID Pro 7** (Windows 7 32-bit), **Pro Tools 12.5**, **Nuendo 14**, **REAPER**, **Ableton Live**, dan **Adobe Audition** dengan *sample rate* `44.1 / 48 / 96 kHz` (hingga `192 kHz`) dan *buffer size* `64`–`2048` samples.
- **Multi-Client Audio (DAW & Suara Windows Bunyi Barengan):** Buka DAW sambil memutar referensi di YouTube, Spotify, atau mengecek sampel di Explorer tanpa rebutan *soundcard* — meskipun *sample rate* Windows dan DAW berbeda.
- **Control Panel di System Tray (`ds_orca_panel.exe`, native x64 & x86):**
  - 5 tab rapi bergaya utility audio profesional: **Status**, **Buffer Settings**, **Volume**, **Info**, dan **About**.
  - Menampilkan **nama DAW yang sedang aktif** (contoh: `ASIO: ProTools.exe`) langsung di *tooltip* ikon taskbar, menu klik kanan, dan jendela Control Panel.
  - Pengaturan **Preferred Buffer Size** dan **Safe Mode** (menambah cadangan *buffer* USB dari `6` menjadi `8` URB saat proyek mulai berat), serta tetap menjaga menu *Playback Engine* di Pro Tools bisa diubah bebas tanpa perlu *reload* sesi.
  - Tab **Volume** sinkron langsung dengan volume Windows untuk Output (`Speakers`, L+R terkunci seimbang) dan Input (`Line`).
  - Klik **Setup → Hardware…** di DAW langsung membuka dan memfokuskan Control Panel ini.
- **Bisa Install Full Offline (Dual-Signed SHA-1 + SHA-256):** Paket rilis sudah lengkap (12 file dalam 1 folder dengan subfolder `x64\` dan `x86\`) dan di-compile static CRT (`/MT`) tanpa butuh internet, SP1, `.NET`, atau *runtime* tambahan — aman untuk PC studio *airgapped*.

---

## Cara Install (Offline)

> **Catatan Penting (Test-Signing):** Karena ini driver *open-source* komunitas gratis (bukan driver komersial bertanda tangan berbayar Microsoft/WHQL), **Windows 64-bit** perlu mengaktifkan **Test-Signing Mode** dulu agar mau memuat driver. *(Pada Windows Vista / 7 32-bit umumnya tidak mewajibkan KMCS x64, namun tetap jalankan `install.bat` sebagai Administrator agar sertifikat SHA-1 & SHA-256 terpasang rapi tanpa prompt).*

1. *(Khusus Windows 64-bit)* Buka **Command Prompt (Run as Administrator)**, jalankan perintah berikut (PC akan *restart* sekali):
   ```cmd
   bcdedit /set testsigning on
   shutdown /r /t 0
   ```
2. Download [**`ds-orca-mk3-driver-latest-win32-win64.zip`**](https://github.com/momochisoundpost/ds-orca-mk3-driver/releases/download/latest-build/ds-orca-mk3-driver-latest-win32-win64.zip) *(atau versi rilis tertentu di [Halaman Releases](https://github.com/momochisoundpost/ds-orca-mk3-driver/releases))*, lalu ekstrak ke folder lokal (misalnya `C:\ds-orca-mk3-driver`).
   - *Tips buat PC studio tanpa internet (offline):* Kamu bisa download file `.zip`-nya lewat HP lalu transfer via kabel data, atau *copy* dulu ke flashdisk dari komputer lain, baru pindahkan ke folder lokal di PC studio.
3. Colokkan **DS-ORCA MK3** ke port USB, lalu klik kanan **`install.bat`** → **Run as Administrator**. Script otomatis mendeteksi Windows 64-bit atau 32-bit, mengimpor sertifikat root SHA-1 & SHA-256, memasang driver kernel yang sesuai, mendaftarkan ASIO, dan memasang Control Panel.
4. Selesai! Ikon **DS-ORCA MK3 Control Panel** otomatis muncul di pojok kanan bawah taskbar, dan di DAW tinggal pilih **DS-ORCA MK3** sebagai *Playback Engine / ASIO Device*.

### Cara Uninstall
Klik kanan **`uninstall.bat`** → **Run as Administrator**. Script akan menutup tray Control Panel, menghapus *autostart*, melepas registrasi ASIO, dan membersihkan paket driver dari Windows secara otomatis (mendukung Windows 64-bit maupun 32-bit).

---

## Tips Stabilitas & Workarounds

- **Pengguna Windows Vista & Windows 7 (Port USB 2.0 vs USB 3.0):**
  - Windows Vista dan Windows 7 belum memiliki dukungan resmi/driver USB 3.0 (xHCI) bawaan dan bergantung pada driver vendor pihak ketiga (Intel/AMD/ASMedia/Renesas) yang kualitas transfer *isochronous*-nya bervariasi. Jika mengalami *jitter* atau putus-putus di port USB 3.0, coba pindahkan ke port **USB 2.0 (EHCI)** atau aktifkan **Safe Mode**.
- **Pengguna CPU Chiplet / Hybrid (AMD Ryzen & Intel Core Ultra series):**
  - Aktifkan **Safe Mode** di tab *Buffer Settings* (atau lewat klik kanan ikon Control Panel di taskbar) jika suara terasa putus-putus atau *kresek*.
  - Sebagai saran tambahan, coba matikan fitur **Hyper-Threading / SMT** di BIOS/UEFI — terutama pada prosesor yang memisahkan *Performance Core* (P-core) dan *Efficiency Core* (E-core).
- **Buffer Size di bawah 256 samples / Sample Rate di atas 48 kHz:**
  - Atur **Processor Scheduling** Windows ke **Background Services** (*Control Panel → System → Advanced system settings → Performance Settings → Advanced → Adjust for best performance of: **Background services***) agar penjadwalan audio *real-time* lebih stabil.
- **Penggunaan CPU di Ableton Live pada *buffer size* rendah:**
  - Di **Ableton Live**, penggunaan CPU yang lebih tinggi saat menjalankan sesi di *buffer size* rendah adalah hal normal pada mode *real-time* ASIO. Naikkan *buffer size* (misalnya ke `256`–`512 samples`) atau aktifkan **Safe Mode** saat proyek mulai padat.
- **Pengguna Virtual Machine (VM):**
  - Jika menjalankan driver ini di dalam VM, usahakan lakukan **PCIe passthrough** langsung untuk kartu/kontroller USB khusus (bukan USB passthrough emulasi biasa) dan aktifkan fitur **CPU pinning** untuk meminimalkan *stutter* atau *jitter* USB.
- ***"Kok suaranya masih terasa gede sebelah?"***
  - Mulai `v1.2.0`, volume output kiri dan kanan sudah dikunci 100% seimbang di driver/hardware. Jika masih terasa gede sebelah, silakan kalibrasi speaker monitor Anda menggunakan **SPL meter** dan atur knob volume secara manual — atau periksa kuping Anda ke **dokter THT terdekat**.

### Rule of Thumb Buffer Size (Audio Post-Production Film / TV)

Sebagai panduan praktis untuk alur kerja *post-production* film/TV (seperti di **momochisoundpost**):

| Buffer Size | Tahap Pekerjaan |
|---|---|
| **64 / 128 samples** | Dialog editing, *foley recording*, dan ADR |
| **128 / 256 samples** | Editing umum (*general editorial*) dan *scoring* dengan plugin ringan *(untuk library berat seperti Kontakt dengan banyak track, disarankan langsung **512 samples**)* |
| **512 samples** | Premix & Final Mix |
| **1024 samples** | Proses *bounce* / *print* |

---

## Untuk Developer (Build dari Source)

Repository ini berisi seluruh *source code* driver kernel (x64 & x86), DLL ASIO (x64 & x86), tray Control Panel (x64 & x86), *unit test*, dan script *packaging*:

```text
ds-orca-mk3-driver/
├── LICENSE        # Lisensi MIT
├── docs/          # Spesifikasi desain, rencana implementasi, hardware recon & laporan uji
├── shared/        # Header ABI IOCTL, shared memory & IPC panel (x64/x86)
├── core/          # Parser UAC2, cadence, PCM 24-bit & mixer/SRC integer C11
├── driver/        # Kernel driver WDM + PortCls WaveRT dual-arch (x64 & x86 ds_orca_uac2.sys)
├── asio/          # COM DLL ASIO 2.3 dual-arch (ds_orca_asio64/32.dll)
├── panel/         # Utility Win32 System-Tray 5-tab dual-arch (x64 & x86 ds_orca_panel.exe)
├── pkg/           # INF multi-arch (v27.1.0.0, NTx86+NTamd64), install.bat & uninstall.bat offline
├── scripts/       # Script build (WDK 26100 + 22621 km\x86), audit PE Vista 6.0 & dual-signing (build_dist.ps1)
├── tools/         # Probe UAC2 lokal (uac2_probe.py) & validator PE Vista 6.0 (PE32 + PE32+, --usermode)
└── tests/         # Unit test C11, host compliance ASIO, WASAPI player & harness uji VM (PS 2.0+)
```

Untuk membangun, mengaudit, dan menandatangani ganda (SHA-1 + SHA-256) paket lengkap 12 file ke `dist\ds-orca-mk3-driver\`:
```powershell
powershell -ExecutionPolicy Bypass -File scripts\build_dist.ps1
```

Lihat [README.en.md](README.en.md) untuk dokumentasi arsitektur teknis lengkap dalam bahasa Inggris.

---

## Reverse Engineering & Porting ke Audio Interface Lain (dengan AI Agent)

Ingin melakukan *reverse engineering* perangkat USB audio lain atau mem-porting driver ini menggunakan *AI coding agent* (Claude Code, Codex, Cursor, Windsurf, Antigravity, Gemini CLI, dll.)?

- **Tool Reverse Engineering & Profiling Khusus ([`momochisoundpost/usb-audio-probe`](https://github.com/momochisoundpost/usb-audio-probe)):** Tool *hardware profiler* lintas-platform (Linux & Windows) yang di-*spin off* dari `tools/uac2_probe.py` di repo ini — mendukung UAC 1.0, UAC 2.0, dan UAC 3.0 lengkap dengan analisis *sync model*/*quirk*, *read-only EP0 probing*, deteksi chipset/DSD/HID, dan *dossier* Markdown + JSON siap pakai untuk AI agent.
- **Panduan Porting & Gate Kompatibilitas:** Gunakan panduan di [`docs/PORTING_PROMPT.md`](docs/PORTING_PROMPT.md) dan [`AGENTS.md`](AGENTS.md). `tools/uac2_probe.py` tetap tersedia di dalam repo ini untuk cek cepat `--check-compat` langsung di Windows.
- **Prasyarat:** *Audio interface* target **wajib terpasang secara fisik** saat proses *profiling* & porting berlangsung, bersama Python 3, *toolchain* lokal WDK/MSVC (`10.0.26100.0` + `10.0.22621.0` `km\x86` + MSVC), serta Windows Test-Signing (`bcdedit /set testsigning on` pada x64) untuk verifikasi akhir di perangkat asli.
- **Ringkasan kompatibilitas:** Cocok untuk *interface* **USB 2.0 High-Speed UAC 2.0 Synchronous-OUT** (termasuk model dengan jumlah *channel* lebih banyak). Tahap pemeriksaan kompatibilitas akan **otomatis berhenti** jika perangkat memakai **UAC 1.0**, bukan USB High-Speed, atau **Asynchronous-OUT dengan *feedback endpoint*** agar AI agent tidak memaksakan arsitektur yang tidak cocok.
- **Kontribusi ke repository:** Jika perangkat hasil porting berperilaku identik dengan DS-ORCA MK3 (`compatible_same`) dan sudah lolos uji langsung di DAW, kamu dipersilakan mengirim laporan *recon* (`docs/recon-<model>.md`) dan *hardware ID* INF-nya kembali ke repository ini lewat PR atau issue.

Prompt pembuka singkat (atau salin prompt lengkapnya dari [`docs/PORTING_PROMPT.md`](docs/PORTING_PROMPT.md)):

```text
Baca AGENTS.md dan ikuti docs/PORTING_PROMPT.md langkah demi langkah untuk mem-porting driver ini ke audio interface USB saya yang terpasang.
Gunakan https://github.com/momochisoundpost/usb-audio-probe (atau tools/uac2_probe.py --check-compat di repo ini) untuk cek kompatibilitas UAC 2.0 Synchronous-OUT dulu, dan langsung berhenti jika tidak kompatibel.
```

---

## Dukung Proyek Ini

Kalau driver ini membantu kerjaan rekaman atau *mixing* kamu, kamu bisa ikut mendukung pengembangan, *maintenance*, dan peningkatan stabilitas driver ini lewat Saweria:

☕ **[Dukung via Saweria (saweria.co/bukancaitlyn)](https://saweria.co/bukancaitlyn)**

---

## Lisensi & Disclaimer

Dirilis dengan **Lisensi MIT** — gratis dan bebas dipakai, dimodifikasi, serta dibagikan. Lihat [LICENSE](LICENSE).

Proyek ini adalah proyek *open-source* independen dan tidak berafiliasi dengan, didukung oleh, atau disponsori oleh Dolphin Sound, C-Media Electronics, Avid Technology, maupun Steinberg Media Technologies. *ASIO is a registered trademark of Steinberg Media Technologies GmbH.*
