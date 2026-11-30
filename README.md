# DS-ORCA MK3 Native Windows Driver (`odm`)

An open-source, native Windows kernel-mode USB Audio Class 2.0 (UAC2) and ASIO 2.3 driver stack for the **Dolphin Sound DS-ORCA MK3** (`USB\VID_0D8C&PID_0270`)—bringing full-duplex studio audio, **Windows 8.1 (64-bit)** compatibility, and zero-workaround **multi-client audio** to Windows 8.1, 10, and 11.

> **Status:** Active development. See the [design specification](docs/superpowers/specs/2026-11-29-ds-orca-mk3-driver-design.md) and [implementation plan](docs/superpowers/plans/2026-11-29-ds-orca-mk3-driver.md).

---

## Why This Project Exists

The Dolphin Sound DS-ORCA MK3 is a class-compliant 2-in/2-out USB 2.0 High-Speed audio interface built on C-Media silicon (`VID_0D8C&PID_0270`). It works plug-and-play on macOS Core Audio, but runs into two problems on Windows:

1. **No Windows 8.1 support:** Windows 8.1 predates Microsoft's inbox `usbaudio2.sys` driver (added in Windows 10 v1703), so the interface is unrecognized on Windows 8.1.
2. **No native ASIO / multi-client playback on Windows 10/11:** Microsoft's generic `usbaudio2.sys` provides WDM/WASAPI endpoints without native ASIO. Using Pro Tools or other DAWs requires wrappers like ASIO4ALL, which add overhead and exclusively lock the hardware—silencing browsers, sample library players, and system audio while your DAW is open.

This project replaces the generic class driver on Windows with a dedicated native driver stack so the DS-ORCA MK3 behaves like a standard studio audio interface.

---

## Key Features & Goals

- **Windows 8.1, 10 & 11 (64-bit) support:** Pure **WDM + PortCls WaveRT** kernel driver (`ds_orca_uac2.sys`) compiled against the Windows 8.1 ABI (`NTDDI_WINBLUE`) with **zero KMDF runtime dependency**.
- **Native ASIO 2.3 (x64 & x86):** Dual-architecture COM DLLs (`ds_orca_asio64.dll` and `ds_orca_asio32.dll`) tuned for **Pro Tools 12.5 (64-bit)** and 32-bit audio hosts, exposing 2-in/2-out `ASIOSTInt32LSB` (24-bit MSB-aligned) channels and power-of-two buffers (`64`–`2048` samples).
- **True multi-client audio at any sample rate:** A single unified kernel streaming engine owns the USB pipes and mixes Windows WDM/WASAPI Shared Mode audio into the active ASIO output—including an integer fixed-point kernel resampler when Windows and your DAW run at different sample rates.
- **Native Win32 System-Tray Control Panel (`ds_orca_panel.exe`):** 5-tab notification-area control panel (`Status`, `Buffer Settings`, `Volume`, `Info`, `About`) modeled after Thesycon TUSBAudio with Focusrite-style active DAW telemetry (`\ctrl` non-exclusive kernel interface), quick-switch tray menu, real kernel **Safe Mode** USB buffering headroom, Windows Core Audio volume sync (`Speakers` & `Line`), and seamless `IASIO::controlPanel()` handoff (with embedded modal fallback if standalone).
- **Airgap-friendly offline deployment:** Self-contained 9-file SHA-256 test-signed installer bundle (`install.bat` / `uninstall.bat` + local test root `.cer`) requiring zero internet access on studio machines.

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
  Pro Tools 12.5 / DAW                    Windows Apps (Browsers, Sample Players)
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
               ds_orca_uac2.sys Unified Kernel Mixer & SRC
              (Saturating Mix + Fixed-Point Resampler + FIFO)
                                 │
              High-Speed USB 2.0 Isochronous URB Ring
               EP 0x03 (Sync OUT)  │  EP 0x81 (Async IN)
                                 ▼
                    DS-ORCA MK3 (MI_00 Audio)
```

---

## Repository Layout

```text
odm/
├── LICENSE        # MIT License
├── docs/          # Design spec, implementation plan, hardware recon & test reports
├── shared/        # WOW64-safe kernel/user IOCTL, shared-memory ABI & panel IPC headers
├── core/          # Pure C11 integer-only UAC2 parser, cadence, 24-bit PCM & SRC mixer
├── driver/        # Pure WDM + PortCls WaveRT kernel driver (ds_orca_uac2.sys)
├── asio/          # Dual-arch (x64/x86) ASIO 2.3 COM DLLs & modal fallback control panel
├── panel/         # Native Win32 5-tab system-tray control panel (ds_orca_panel.exe)
├── pkg/           # INF, offline Windows 8.1+ install/uninstall scripts
├── scripts/       # Build, static Win8.1 PE import audit & test-signing bundle scripts
├── tools/         # Live UAC2 descriptor/WASAPI recon probe & PE import validator
└── tests/         # Core C11 unit tests, x64/x86 ASIO compliance host & VM verify scripts
```

---

## Installation & Windows Test-Signing Notice

64-bit Windows requires kernel-mode `.sys` drivers to be either EV/WHQL-signed or test-signed on a machine with Test-Signing enabled:

```powershell
# Run once from an elevated prompt on the target test/studio machine, then reboot:
bcdedit /set testsigning on
```

Once built, the offline distribution bundle (`dist/ds-orca-mk3-driver/`) is self-contained for airgapped systems (`install.bat` installs the local test root certificate into `Root` + `TrustedPublisher`, stages the driver via `pnputil`, registers `ds_orca_asio64.dll` and `ds_orca_asio32.dll`, installs `ds_orca_panel.exe` to `%ProgramFiles%\DS-ORCA MK3\` with Run autostart, and starts the tray utility unless `--no-launch` is passed; `uninstall.bat` cleanly stops `ds_orca_panel.exe` before removing the autostart entry, ASIO DLLs, and Driver Store package).

---

## License

Released under the **MIT License**. See [LICENSE](LICENSE) for full terms.

---

## Disclaimer

This is an independent open-source hardware enablement project and is not affiliated with, endorsed by, or supported by Dolphin Sound, C-Media Electronics, Avid Technology, or Steinberg Media Technologies.
