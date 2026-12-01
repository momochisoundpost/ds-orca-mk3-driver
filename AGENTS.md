# AGENTS.md

Canonical maintenance and verification guide for AI coding agents working on `ds-orca-mk3-driver` (`v1.1.0`).

---

## 1. Project Overview & Verified Hardware Baseline

`ds-orca-mk3-driver` is a native Windows kernel-mode USB Audio Class 2.0 (UAC 2.0) driver stack, dual-architecture ASIO 2.3 COM server, and native Win32 system-tray control panel for the **Dolphin Sound DS-ORCA MK3** (`v1.1.0`).

Verified live hardware profile (`docs/hardware-recon.md`):

- **Hardware IDs:** `USB\VID_0D8C&PID_0270&REV_0104` (Audio function `USB\VID_0D8C&PID_0270&MI_00`; HID function `MI_03` / `EP 0x84` remains on inbox `HidUsb.sys`).
- **Bus & Class:** USB 2.0 High-Speed (`125 µs` microframes), IAD composite (`usbccgp.sys`), UAC 2.0 (`01/00/20`, `ac_bcd_adc = 0x0200`).
- **Channels & Streaming:** 2-in / 2-out full duplex:
  - Playback (`IF 1`, `EP 0x03`): **Synchronous Isoch OUT** (`bmAttributes = 0x0D`, no feedback endpoint), Alt 1 16-bit (`wMaxPacketSize = 104`), Alt 2 24-bit packed (`wMaxPacketSize = 156`), up to 192 kHz.
  - Capture (`IF 2`, `EP 0x81`): **Asynchronous Isoch IN** (`bmAttributes = 0x05`), Alt 1 16-bit (`wMaxPacketSize = 104`), Alt 2 24-bit packed (`wMaxPacketSize = 156`), up to 192 kHz.
- **UAC 2.0 Topology Entities:** Clock Sources `CS 0x0D` (Playback) & `CS 0x0F` (Capture); Terminals `IT 0x01`/`0x03`, `OT 0x05`/`0x07`; `MIXER 0x12`; Feature Units `FU 0x09` (Playback), `FU 0x0B` (Capture), `FU 0x11` (Monitor).
- **Target OS:** Windows 8.1, Windows 10, and Windows 11 (x64).

---

## 2. Repository Map

| Directory | Key Files | Role |
|---|---|---|
| `shared/` | `dsorca_ioctl.h`, `dsorca_panel_ipc.h` | WOW64-safe kernel/user IOCTLs, shared-memory header (`DSORCA_SHARED_HEADER`), device interface GUIDs, and tray-panel/ASIO registry & window-message IPC constants. |
| `core/` | `uac2_desc.c/.h`, `cadence.c/.h`, `pcm24.c/.h`, `mixer_src.c/.h` | Pure C11 integer-only UAC 2.0 descriptor parser, microframe cadence accumulator, 24-bit packed PCM conversion + saturating add, and fixed-point SRC + drift FIFO + stereo mixer. |
| `driver/` | `adapter.cpp`, `asio_iface.cpp`, `wavert.cpp`, `topology.cpp`, `usb_uac2.c`, `usb_isoch.c`, `driver.h`, `build_driver.cmd`, `ds_orca_uac2.vcxproj` | Pure WDM + PortCls WaveRT kernel driver (`ds_orca_uac2.sys`, x64) with unified isochronous URB ring (`6`/`10` URBs), WDM+ASIO mixer, and `\asio` + `\ctrl` interfaces. |
| `asio/` | `ds_orca_asio.cpp`, `ds_orca_asio.def`, `iasio_clean.h`, `control_panel.cpp/.h/.rc`, `resource.h`, `build_asio.cmd`, `ds_orca_asio.vcxproj` | Dual-arch (x64 & x86) ASIO 2.3 COM DLLs (`ds_orca_asio64.dll`, `ds_orca_asio32.dll`, CLSID `{4D9C2E81-5B74-4A12-9F3C-8E2D1A60B472}`) and embedded modal fallback dialog. |
| `panel/` | `ds_orca_panel.cpp`, `panel_backend.cpp/.h`, `panel_ui.cpp/.h/.rc/.manifest`, `volume_endpoint.cpp/.h`, `resource.h`, `build_panel.cmd` | Native Win32 5-tab system-tray control panel (`ds_orca_panel.exe`) using non-exclusive `\ctrl` telemetry/Safe Mode and Core Audio endpoint volume sync. |
| `pkg/` | `ds_orca_uac2.inf`, `install.bat`, `uninstall.bat` | PnP INF (`DriverVer = 11/29/2026,1.1.0.0`) and elevated offline Windows 8.1+ install/uninstall scripts. |
| `scripts/` | `build_dist.ps1`, `toolchain_env.cmd` | MSVC/WDK toolchain environment setup (`x64`/`x86`/`km`) and end-to-end build, test, Win 8.1 PE audit, `InfVerif`/`Inf2Cat`, and offline SHA-256 test-signing pipeline. |
| `tools/` | `uac2_probe.py`, `check_win81_imports.py` | Live USB/UAC 2.0 descriptor, KS, WASAPI, and WinUSB probe (`--self-test`, `--list`, `--vid`, `--pid`, `--check-compat`, `--report`) and static Windows 8.1 x64 PE import/subsystem validator. |
| `tests/` | `test_core.c`, `asio_host_test.cpp`, `wasapi_player.cpp`, `build_vm_tools.cmd`, `vm_verify.ps1` | Core C11 unit tests (`test_core64`/`32`), x64/x86 ASIO compliance host (`asio_host_test64`/`32`), WASAPI player/self-test (`wasapi_player64`), and Windows 8.1 x64 VM verification harness. |
| `docs/` | `hardware-recon.md`, `verification-report.md`, `PORTING_PROMPT.md` | Hardware descriptor recon report, Windows 8.1 VM verification report, and gated AI hardware-porting prompt. |

---

## 3. Build, Test & Audit Commands

### Toolchain Requirement

`scripts\toolchain_env.cmd` and `scripts\build_dist.ps1` require a local WDK + MSVC toolchain layout (`kits\` and `vs\`, SDK/WDK `10.0.26100.0`, MSVC `14.44.35207`). They search:
1. `%DSORCA_TOOLCHAIN%` (environment variable override, if set)
2. `.tools\toolchain` at the repository root
3. `..\..\.tools\toolchain` (parent repo root when running inside a `.worktrees\<name>` worktree)

### Full Build, Test, Audit & Offline Packaging

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build_dist.ps1
```

This script executes the full offline pipeline:
1. Builds `ds_orca_uac2.sys` (`driver\build_driver.cmd`), `ds_orca_asio64.dll` / `ds_orca_asio32.dll` + `asio_host_test64.exe` / `asio_host_test32.exe` (`asio\build_asio.cmd`), `ds_orca_panel.exe` (`panel\build_panel.cmd`), `wasapi_player64.exe` (`tests\build_vm_tools.cmd`), and `test_core64.exe` / `test_core32.exe`.
2. Runs automated unit and self-tests:
   - `build\test_core64.exe` and `build\test_core32.exe`
   - `build\asio_host_test64.exe --unit --dll build\x64\Release\ds_orca_asio64.dll`
   - `build\asio_host_test32.exe --unit --dll build\Win32\Release\ds_orca_asio32.dll`
   - `build\wasapi_player64.exe --self-test`
   - `build\x64\Release\ds_orca_panel.exe --self-test`
3. Audits `build\x64\Release\ds_orca_uac2.sys` via `python tools\check_win81_imports.py --verbose`.
4. Generates/reuses `build\cert\ds_orca_test_root.{pfx,cer}` without modifying `LocalMachine\Root`, signs PE binaries, runs `InfVerif` + `Inf2Cat` (`/os:6_3_X64,10_X64`), signs `ds_orca_uac2.cat`, verifies all signatures offline, and outputs the 9-file bundle in `dist\ds-orca-mk3-driver\`.

### Standalone Probe, Audit & VM Commands

- **UAC2 probe unit tests (no hardware needed):**
  ```powershell
  python tools/uac2_probe.py --self-test
  ```
- **List connected USB Audio devices & compatibility verdicts:**
  ```powershell
  python tools/uac2_probe.py --list
  ```
- **Check UAC 2.0 porting compatibility for a specific VID/PID:**
  ```powershell
  python tools/uac2_probe.py --vid 0xXXXX --pid 0xYYYY --check-compat
  ```
- **Generate live hardware recon report (defaults to `0x0D8C`/`0x0270`):**
  ```powershell
  python tools/uac2_probe.py --vid 0xXXXX --pid 0xYYYY --report docs\recon-report.md
  ```
- **Static Windows 8.1 x64 PE import & subsystem audit:**
  ```powershell
  python tools/check_win81_imports.py build\x64\Release\ds_orca_uac2.sys
  ```
- **Target/VM elevated verification harness (requires Test-Signing & connected hardware):**
  ```powershell
  powershell -ExecutionPolicy Bypass -File tests\vm_verify.ps1 -NonInteractive
  ```

---

## 4. Hard Architecture & ABI Invariants (Do Not Violate)

1. **Pure WDM + PortCls WaveRT for Windows 8.1 (`driver/`):**
   - `ds_orca_uac2.sys` compiles against `NTDDI_WINBLUE` (`NTDDI_VERSION=0x06030000`, `_WIN32_WINNT=0x0603`, `/SUBSYSTEM:NATIVE,6.03`) and links only `ntoskrnl.lib`, `hal.lib`, `portcls.lib`, `usbd.lib`, and `BufferOverflowFastFailK.lib`.
   - **Zero KMDF (`Wdf*`) dependency** and **no Windows 10+ kernel imports** (such as `ExAllocatePool2`, `IoGetActivityIdIrp`, `KeQueryUnbiasedInterruptTimePrecise`, or `USBD_CreateHandle`). `tools/check_win81_imports.py` must pass after every kernel change.
2. **Pure C11 Integer-Only `core/`:**
   - `core/uac2_desc.c`, `core/cadence.c`, `core/pcm24.c`, and `core/mixer_src.c` compile as pure C11 (`/TC /std:c11`), use integer/fixed-point arithmetic only (no floating point in kernel), and include no Windows headers (`_KERNEL_MODE` selects kernel integer typedefs) so they compile identically in `ds_orca_uac2.sys` and `test_core64/32.exe`.
3. **WOW64-Safe Shared Kernel/User ABI (`shared/dsorca_ioctl.h`):**
   - Structs shared across 64-bit `ds_orca_uac2.sys`, 64-bit `ds_orca_asio64.dll`, 32-bit `ds_orca_asio32.dll`, and `ds_orca_panel.exe` use fixed-width fields (`uint32_t`, `uint64_t`, `WCHAR`), explicit 64-bit handles/addresses (`uint64_t event_handle`, `uint64_t shared_base`), and compile-time `sizeof` assertions (`dsorca_chk_*_size`).
   - Any ABI change must preserve WOW64 layout/alignment and update the compile-time `sizeof` checks and all kernel/ASIO/panel consumers together.
4. **Non-Exclusive `\ctrl` vs. Exclusive `\asio` Ownership:**
   - `GUID_DEVINTERFACE_DSORCA_CONTROL` (`\ctrl`, `DSORCA_CTRL_FILE_MAGIC`) is non-exclusive (`CtrlOpenCount`) for panel telemetry, Safe Mode (`IOCTL_DSORCA_SET_SAFE_MODE`), and xrun reset (`IOCTL_DSORCA_RESET_XRUNS`).
   - `GUID_DEVINTERFACE_DSORCA_ASIO` (`\asio`, `DSORCA_ASIO_FILE_MAGIC`) enforces exclusive single-DAW ownership (`ClientOpen` interlocked lock; second open gets `STATUS_DEVICE_BUSY`).
   - Never open `\asio` from `ds_orca_panel.exe` or block a DAW from the control panel.
5. **PnP Removal, Vetoed Removal & Surprise-Removal Safety:**
   - Kernel (`driver/adapter.cpp`): `DsOrcaPnpDispatch` must handle `IRP_MN_QUERY_REMOVE_DEVICE` (returns `STATUS_DEVICE_BUSY` while an ASIO client is open), `IRP_MN_STOP_DEVICE` (resource-rebalance stop: notifies ASIO, drains URBs via `DsOrcaUsbStopAndDrain`, calls `DsOrcaDisableAsioInterface` to disable both `\asio` and `\ctrl`, calls `DsOrcaUsbCleanup`, and does **not** set `UsbEngine.DeviceRemoved`), and `IRP_MN_SURPRISE_REMOVAL` / `IRP_MN_REMOVE_DEVICE` (sets `UsbEngine.DeviceRemoved`, notifies ASIO via `DsOrcaAsioNotifySurpriseRemoval`, drains the isochronous URB rings via `DsOrcaUsbStopAndDrain`, calls `DsOrcaDisableAsioInterface` to disable both `\asio` and `\ctrl`, and `IRP_MN_REMOVE_DEVICE` unregisters power management/device extension and releases the initial `AddDevice` `DsOrcaDevExtRelease` reference) without leaking handles or bugchecking.
   - Panel (`panel/ds_orca_panel.cpp`): `WM_DEVICECHANGE` sets `removeHoldUntilTick` on `DBT_DEVICEQUERYREMOVE` / `DBT_DEVICEREMOVEPENDING` / `DBT_DEVICEREMOVECOMPLETE` and immediately disconnects the `\ctrl` handle so removal is never blocked, then clears `removeHoldUntilTick` on vetoed removal (`DBT_DEVICEQUERYREMOVEFAILED`) or `DBT_DEVICEARRIVAL` to reconnect cleanly.
6. **Version Bumping for In-Place Upgrades:**
   - Whenever releasing or testing an upgraded driver package, bump `DriverVer` in `pkg/ds_orca_uac2.inf` and `DSORCA_DRIVER_VERSION_PACKED` in `shared/dsorca_ioctl.h` (and also update the `0x00010100u` literal in `driver/asio_iface.cpp` and the `Version 1.1.0` string in `panel/panel_ui.cpp`) so `pnputil` upgrades existing installations in place and panel diagnostics report the matching version.

---

## 5. AI + Human-in-the-Loop Maintenance Protocol

### Autonomous Agent Verification

Before handing off any code or packaging change, agents must run and report:
- `powershell -ExecutionPolicy Bypass -File scripts\build_dist.ps1` (covers all builds, `test_core64/32`, `asio_host_test64/32 --unit`, `wasapi_player64 --self-test`, `ds_orca_panel --self-test`, `check_win81_imports.py`, `InfVerif`, `Inf2Cat`, `signtool` verify, and the 9-file `dist\ds-orca-mk3-driver\` check)
- `python tools/uac2_probe.py --self-test` (whenever `tools/uac2_probe.py` or descriptor handling is touched)

### Mandatory Human-in-the-Loop Testing

Automated builds and unit tests **do not** prove real-time USB audio correctness. Agents must stop, summarize what automated checks passed, and ask the human user to validate on physical hardware and/or a test VM for any change affecting runtime audio, USB, PnP, ASIO, panel, or installer behavior:

- **Real USB hardware listening:** Check for clicks, pops, glitches, distortion, channel swaps, or clock drift across `44.1`–`192 kHz`.
- **DAW session testing:** Verify in real DAWs (e.g., **Pro Tools 12.5** on Windows 8.1 x64, **Nuendo 14** on Windows 10/11 x64, **FL Studio**, **REAPER**, **Ableton Live**) including buffer-size changes (`64`–`2048`) and `IASIO::controlPanel()`.
- **Hot-unplug / surprise removal & sleep/resume:** Unplug and replug mid-stream while both a DAW and `ds_orca_panel.exe` are open.
- **Multi-client mismatched sample rates:** Play browser/WASAPI audio concurrently with an active ASIO session at a different sample rate (e.g., `48 kHz` WASAPI + `44.1 kHz` / `96 kHz` ASIO) to stress the kernel integer SRC + drift FIFO.
- **Ryzen / hybrid CPU Safe Mode stress:** Toggle Safe Mode (`6` vs. `10` URBs) under low-buffer load.
- **Test-signed install, upgrade, and uninstall:** Run `install.bat` / `uninstall.bat` or `tests/vm_verify.ps1` on physical Windows or a Windows 8.1/10/11 VM (with `bcdedit /set testsigning on` and Driver Verifier where applicable).

### Hardware Porting Requests

If the user asks to port this driver stack to another USB audio interface, read and follow `docs/PORTING_PROMPT.md` before modifying any code. The porting workflow requires the target hardware to be physically plugged in and runs the `tools/uac2_probe.py` UAC 2.0 Synchronous-OUT compatibility gate first.
