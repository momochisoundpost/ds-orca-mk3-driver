<p align="center">
  <a href="README.md">🇮🇩 Bahasa Indonesia</a> | <strong>🇬🇧 English</strong>
</p>

# DS-ORCA MK3 Native Windows Driver & Control Panel

[![Build & Package Driver](https://github.com/momochisoundpost/ds-orca-mk3-driver/actions/workflows/build-driver.yml/badge.svg?branch=main)](https://github.com/momochisoundpost/ds-orca-mk3-driver/actions/workflows/build-driver.yml)

> **⬇️ Latest Driver Download (`v27.1` — Auto-Built via CI):** [**Direct Download (`ds-orca-mk3-driver-latest-win32-win64.zip`)**](https://github.com/momochisoundpost/ds-orca-mk3-driver/releases/download/latest-build/ds-orca-mk3-driver-latest-win32-win64.zip) | [All Releases](https://github.com/momochisoundpost/ds-orca-mk3-driver/releases)  
> *(Official **Windows Vista SP2, Windows 7 RTM/SP1, 8.1, 10 32-bit & 64-bit, and 11** support)*  
> **Verified Stable:** **FL Studio 21** (Windows Vista SP2 x64), **Pro Tools 10** & **ACID Pro 7** (Windows 7 32-bit), **Pro Tools 12.5** (Windows 8.1 x64), **Nuendo 14** (Windows 10 x64), **REAPER**, **Ableton Live**, & **Adobe Audition**

An open-source, native Windows kernel-mode USB Audio Class 2.0 (UAC2) driver, dual-architecture ASIO 2.3 stack, and native Win32 system-tray control panel for the **Dolphin Sound DS-ORCA MK3** (`USB\VID_0D8C&PID_0270`) — bringing full-duplex studio audio, **Windows Vista SP2, Windows 7 (RTM / SP1) & Windows 8.1** support, **32-bit (x86) + 64-bit (x64)** builds, and zero-workaround **multi-client audio** to Windows Vista SP2, 7, 8.1, 10, and 11.

---

## Why This Project Exists

The Dolphin Sound DS-ORCA MK3 is a class-compliant 2-in/2-out USB 2.0 High-Speed audio interface built on C-Media silicon (`VID_0D8C&PID_0270`). It works plug-and-play on macOS Core Audio, but runs into two issues on Windows:

1. **Previously no Windows Vista, Windows 7 & Windows 8.1 support:** Windows Vista, Windows 7, and Windows 8.1 predate Microsoft's inbox `usbaudio2.sys` driver (added in Windows 10 v1703), leaving older Windows Vista/7/8.1 PCs and 32-bit workstations unable to use the interface.
2. **No native ASIO / multi-client playback on Windows 10/11:** Microsoft's generic `usbaudio2.sys` provides WDM/WASAPI endpoints without native ASIO. Wrappers like ASIO4ALL exclusively lock the device, silencing browsers, media players, and sample browsers whenever a DAW is open.

This project replaces the generic class driver on Windows with a dedicated native driver stack and lightweight system-tray control panel.

---

## Key Features

- **Windows Vista SP2, Windows 7 (RTM Build 7600 / SP1), 8.1, 10 (32-bit & 64-bit), and 11 support:** Pure **WDM + PortCls WaveRT** kernel drivers (`x64\ds_orca_uac2.sys` and `x86\ds_orca_uac2.sys`, `DriverVer = 27.1.0.0`) compiled against the Windows Vista ABI (`NTDDI_VISTA` / `6.00`, `BufferOverflowK.lib`) with **zero KMDF runtime dependency** and `POOL_NX_OPTIN=1` runtime NX pool/MDL opt-in (keeping full NX hardening on Windows 8.1/10/11 while running safely on Windows Vista SP2 and unpatched Windows 7 RTM).
- **Native ASIO 2.3 (x64 & x86):** Dual-architecture COM DLLs (`ds_orca_asio64.dll` and `ds_orca_asio32.dll`, static `/MT` CRT) verified stable with **FL Studio 21** (Windows Vista SP2 x64), **Pro Tools 10** & **ACID Pro 7** (Windows 7 32-bit), **Pro Tools 12.5**, **Nuendo 14**, **REAPER**, **Ableton Live**, and **Adobe Audition**, supporting 64-bit DAWs, 32-bit WOW64 DAWs on x64, and native 32-bit DAWs on x86 Windows with 2-in/2-out `ASIOSTInt32LSB` (24-bit MSB-aligned) channels and power-of-two buffers (`64`–`2048` samples).
- **True multi-client audio at any sample rate:** A unified kernel streaming engine owns the USB pipes and mixes Windows WDM/WASAPI Shared Mode audio into the active ASIO output — including an integer fixed-point kernel resampler when Windows and your DAW run at different sample rates.
- **Native Win32 System-Tray Control Panel (`x64` & `x86` `ds_orca_panel.exe`):**
  - 5-tab notification-area utility (**Status**, **Buffer Settings**, **Volume**, **Info**, **About**) linked with `/MT` static CRT — zero `.NET`, Universal CRT (KB2999226), or WebView2 runtime dependencies even on Windows Vista SP2 and unpatched Windows 7 RTM.
  - Non-exclusive kernel `\ctrl` telemetry interface displays active DAW process name (e.g., `ASIO: ProTools.exe`) in the tray tooltip, tray menu, and panel without contending with open DAWs.
  - Real kernel **Safe Mode** (expands USB isochronous ring depth from 6 to 8 URBs within the 10 ms WaveRT period) and Option B buffer-size sync that keeps Pro Tools' *Playback Engine* dropdown unlocked.
  - Hardware-backed **Volume** tab synced with Windows Core Audio (`Speakers` stereo-locked L+R Master/Mute on `FU 0x09`; `Line` Master/Mute on `FU 0x0B`).
  - Seamless `IASIO::controlPanel()` handoff (DAW *Hardware Setup* focuses/launches the tray panel, with embedded modal fallback if standalone).
- **Airgap-friendly offline deployment (Dual-Signed SHA-1 + SHA-256):** Self-contained 12-file dual-signed bundle (`install.bat` / `uninstall.bat`, multi-arch `NTx86,NTamd64` INF, `x64\` & `x86\` subfolders, plus SHA-1 and SHA-256 test root `.cer` files) requiring zero internet access on studio machines.

---

## Verified Hardware Profile

Captured from the live USB descriptors of `USB\VID_0D8C&PID_0270&REV_0104`:

| Property | Observed Hardware Spec |
|---|---|
| **USB IDs** | `VID_0D8C` (C-Media Electronics, Inc.), `PID_0270`, `REV_0104` |
| **USB Speed & Mode** | USB 2.0 High-Speed (`125 µs` microframes), IAD composite (`usbccgp.sys`) |
| **Audio Function (`MI_00`)** | UAC 2.0 (`01/00/20`), Interfaces 0–2 |
| **Playback (`IF 1`, `EP 0x03`)** | 2ch Stereo FL/FR, **Synchronous Isoch OUT** (no feedback endpoint), 16-bit (`Alt 1`, mps `104`) / 24-bit packed (`Alt 2`, mps `156`), up to 192 kHz |
| **Capture (`IF 2`, `EP 0x81`)** | 2ch Stereo FL/FR, **Asynchronous Isoch IN**, 16-bit (`Alt 1`, mps `104`) / 24-bit packed (`Alt 2`, mps `156`), up to 192 kHz |
| **Clock Sources** | `CS 0x0D` (Playback, SOF-synced programmable) & `CS 0x0F` (Capture, free-running programmable) |
| **Hardware Topology** | `IT 0x01`/`0x03`, `OT 0x05`/`0x07`, `MIXER 0x12`, Feature Units `0x09`/`0x0B`/`0x11` (hardware analog direct monitor/loopback) |
| **HID Function (`MI_03`)** | `EP 0x84` Interrupt IN — left untouched on Windows inbox `HidUsb.sys` |

---

## Architecture Overview

```text
  Pro Tools 12.5 / Nuendo 14 / DAW        Windows Apps (Browsers, Sample Players)
          │                                                 │
    IASIO COM DLL                                    WASAPI / WDM Audio
 (ds_orca_asio64/32.dll)                         (Windows Audio Engine)
          │                                                 │
   Shared MDL + KEVENT    Tray Control Panel         PortCls Cyclic WaveRT
   (GUID_DEVINTERFACE_    (ds_orca_panel.exe)    (Speakers / Line Endpoints
      DSORCA_ASIO)                │                    + Topology Miniport)
          │              Non-Exclusive \ctrl                │
          │               (Telemetry/SafeMode)              │
          └───────────────────────┬─────────────────────────┘
                                  ▼
         ds_orca_uac2.sys (x64 / x86) Unified Kernel Mixer & SRC
               (Saturating Mix + Fixed-Point Resampler + FIFO)
                                  │
              High-Speed USB 2.0 Isochronous URB Ring (6 / 8 URBs)
               EP 0x03 (Sync OUT)  │  EP 0x81 (Async IN)
                                  ▼
                    DS-ORCA MK3 (MI_00 Audio)
```

---

## Installation & Windows Test-Signing Notice

64-bit Windows requires kernel-mode `.sys` drivers to be either EV/WHQL-signed or test-signed on a machine with Test-Signing enabled *(native 32-bit Windows Vista/7 does not enforce x64 KMCS, though running `install.bat` as Administrator still installs both test root certificates to avoid unsigned-driver prompts)*:

1. *(64-bit Windows)* Run once from an elevated Command Prompt on the target machine, then reboot:
   ```cmd
   bcdedit /set testsigning on
   shutdown /r /t 0
   ```
2. Download [`ds-orca-mk3-driver-latest-win32-win64.zip`](https://github.com/momochisoundpost/ds-orca-mk3-driver/releases/download/latest-build/ds-orca-mk3-driver-latest-win32-win64.zip) *(or a tagged release from the [Releases page](https://github.com/momochisoundpost/ds-orca-mk3-driver/releases))* and extract it to a local folder (e.g., `C:\ds-orca-mk3-driver`).
   - *Offline / airgapped studio tip:* If your studio PC is intentionally disconnected from the internet for stability, you can download the `.zip` on your phone and transfer it over USB cable, or copy it via a USB flash drive first before extracting locally.
3. Plug in the DS-ORCA MK3 and run `install.bat` **as Administrator** (auto-detects x64 vs. x86 Windows, imports `ds_orca_test_root_sha1.cer` & `ds_orca_test_root.cer`, installs multi-arch `ds_orca_uac2.inf` v27.1.0.0, registers `ds_orca_asio64.dll` + `ds_orca_asio32.dll` on x64 or `ds_orca_asio32.dll` on x86, installs the native `ds_orca_panel.exe` to `%ProgramFiles%\DS-ORCA MK3\` with Run autostart, and starts the tray utility minimized).
4. To uninstall completely, run `uninstall.bat` **as Administrator**.

---

## Stability Tips & Workarounds

- **Windows Vista & Windows 7 Users (USB 2.0 EHCI vs. USB 3.0 xHCI):**
  - Windows Vista and Windows 7 predate official inbox USB 3.0 (xHCI) support and rely on third-party vendor xHCI drivers (Intel, AMD, ASMedia, Renesas), whose High-Speed isochronous behavior varies. If you notice jitter or dropouts on a USB 3.0 port, move the interface to a native **USB 2.0 (EHCI)** port or enable **Safe Mode**.
- **AMD Ryzen & Intel Core Ultra (Chiplet / Hybrid CPUs):**
  - Enable **Safe Mode** in the **Buffer Settings** tab (or from the tray right-click menu) if you experience dropouts or crackling.
  - As an additional BIOS/UEFI recommendation, consider disabling **Hyper-Threading / SMT**, especially on hybrid CPUs with separate Performance (P-core) and Efficiency (E-core) clusters.
- **Buffer sizes below 256 samples / Sample rates above 48 kHz:**
  - Set Windows **Processor Scheduling** to **Background Services** (*System Properties → Advanced → Performance Settings → Advanced → Adjust for best performance of: **Background services***) for better real-time audio stability.
- **Ableton Live CPU usage at low buffer sizes:**
  - **Ableton Live** works cleanly with this driver; higher CPU utilization when running sessions at low buffer sizes is normal real-time ASIO behavior. Increase buffer size (e.g., `256`–`512 samples`) or enable **Safe Mode** for heavier projects.
- **Virtual Machine (VM) Users:**
  - For best stability inside a VM, pass through a dedicated **PCIe USB controller card** directly (rather than emulated USB device passthrough) and enable **CPU pinning**.
- ***"Why does one side still sound louder?"***
  - As of `v1.2.0`, Left and Right hardware output levels are locked 1:1 in the driver. If one side still sounds louder, calibrate your studio monitors using an **SPL meter** and adjust the monitor volume knobs manually — or visit your nearest **ENT specialist** to get your ears checked.

### Buffer Size Rule of Thumb (Film / TV Audio Post-Production)

Practical starting points for film/TV audio post-production workflows (as used at **momochisoundpost**):

| Buffer Size | Workflow Stage |
|---|---|
| **64 / 128 samples** | Dialogue editing, foley recording, and ADR |
| **128 / 256 samples** | General editorial and scoring with lightweight plugins *(for heavy sample libraries like Kontakt across many tracks, jump straight to **512 samples**)* |
| **512 samples** | Premix & Final Mix |
| **1024 samples** | Bounce / stem print |

---

## Repository Layout & Building from Source

```text
ds-orca-mk3-driver/
├── LICENSE        # MIT License
├── README.md      # Indonesian homepage README
├── README.en.md   # English README (this file)
├── docs/          # Design specs, implementation plans, hardware recon & test reports
├── shared/        # WOW64-safe kernel/user IOCTL, shared-memory ABI & panel IPC headers
├── core/          # Pure C11 integer-only UAC2 parser, cadence, 24-bit PCM & SRC mixer
├── driver/        # Pure WDM + PortCls WaveRT dual-arch kernel driver (x64 & x86 ds_orca_uac2.sys)
├── asio/          # Dual-arch (x64/x86) ASIO 2.3 COM DLLs & modal fallback control panel
├── panel/         # Native Win32 5-tab system-tray control panel (x64 & x86 ds_orca_panel.exe)
├── pkg/           # Multi-arch INF (v27.1.0.0, NTx86+NTamd64), offline Vista+ install/uninstall scripts
├── scripts/       # Build (WDK 26100 + 22621 km\x86), Vista 6.0 PE audit & dual-signing bundle scripts
├── tools/         # Local UAC2 probe (uac2_probe.py) & Vista 6.0 PE32/PE32+ import validator
└── tests/         # Core C11 unit tests, x64/x86 ASIO host, WASAPI players & PS 2.0+ VM verify script
```

Build, audit, test, and package the complete 12-file dual-signed bundle into `dist\ds-orca-mk3-driver\`:
```powershell
powershell -ExecutionPolicy Bypass -File scripts\build_dist.ps1
```

---

## Reverse Engineering & Porting to Another Audio Interface (AI Agent Prompt)

Want to reverse-engineer a USB audio interface or adapt this driver stack using an AI coding agent (Claude Code, Codex, Cursor, Windsurf, Antigravity, Gemini CLI, etc.)?

- **Dedicated Hardware Profiler ([`momochisoundpost/usb-audio-probe`](https://github.com/momochisoundpost/usb-audio-probe)):** A standalone cross-platform (Linux & Windows) USB Audio Class **1.0 / 2.0 / 3.0** profiler spun off from `tools/uac2_probe.py` in this repo — featuring full descriptor/topology parsing, sync-model & chipset quirk analysis, read-only EP0 entity probing, DSD/HID/DFU detection, and AI-ready Markdown + JSON dossiers.
- **Porting Guide & Compatibility Gate:** See [`docs/PORTING_PROMPT.md`](docs/PORTING_PROMPT.md) and [`AGENTS.md`](AGENTS.md). `tools/uac2_probe.py` remains in-repo for quick local Windows `--check-compat` gating.
- **Prerequisites:** Your target audio interface **must be physically plugged in** during profiling and porting, with Python 3, the local WDK/MSVC toolchain (`10.0.26100.0` + `10.0.22621.0` `km\x86` + MSVC), and Windows Test-Signing (`bcdedit /set testsigning on` on x64) ready for final hardware verification.
- **Compatibility at a glance:** Built for **USB 2.0 High-Speed UAC 2.0 Synchronous-OUT** interfaces (including models with extra channels). The live compatibility gate automatically **stops** for **UAC 1.0**, non-High-Speed USB, or **Asynchronous-OUT with an explicit feedback endpoint** devices so an AI agent will not force an incompatible architecture.
- **Contributing back:** If your interface behaves identically to DS-ORCA MK3 (`compatible_same`) and passes physical DAW/hardware verification, you are welcome to contribute its `docs/recon-<model>.md` report and INF hardware ID back to this repository via PR or issue.

Quick starter prompt (or copy the full prompt from [`docs/PORTING_PROMPT.md`](docs/PORTING_PROMPT.md)):

```text
Read AGENTS.md and follow docs/PORTING_PROMPT.md step by step to port this driver stack to my connected USB audio interface.
Use https://github.com/momochisoundpost/usb-audio-probe (or tools/uac2_probe.py --check-compat in this repo) to check UAC 2.0 Synchronous-OUT compatibility first, and stop immediately if incompatible.
```

---

## Support This Project

If this driver helps your studio or home-recording setup, consider supporting ongoing maintenance and stability improvements via Saweria:

☕ **[Support via Saweria (saweria.co/bukancaitlyn)](https://saweria.co/bukancaitlyn)**

---

## License & Disclaimer

Released under the **MIT License**. See [LICENSE](LICENSE) for full terms.

This is an independent open-source hardware enablement project and is not affiliated with, endorsed by, or supported by Dolphin Sound, C-Media Electronics, Avid Technology, or Steinberg Media Technologies. *ASIO is a registered trademark of Steinberg Media Technologies GmbH.*
