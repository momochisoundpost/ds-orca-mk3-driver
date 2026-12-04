# AGENTS.md

Canonical maintenance and verification guide for AI coding agents working on `ds-orca-mk3-driver` (`v27.1.0.0`, CalVer year-based versioning with beta builds incremented in the 4th segment).

---

## 1. Project Overview & Verified Hardware Baseline

`ds-orca-mk3-driver` is a native Windows kernel-mode USB Audio Class 2.0 (UAC 2.0) driver stack, dual-architecture ASIO 2.3 COM server, and native Win32 system-tray control panel for the **Dolphin Sound DS-ORCA MK3** (`v27.1.0.0`).

Verified live hardware profile (`docs/hardware-recon.md`):

- **Hardware IDs:** `USB\VID_0D8C&PID_0270&REV_0104` (Audio function `USB\VID_0D8C&PID_0270&MI_00`; HID function `MI_03` / `EP 0x84` remains on inbox `HidUsb.sys`).
- **Bus & Class:** USB 2.0 High-Speed (`125 µs` microframes), IAD composite (`usbccgp.sys`), UAC 2.0 (`01/00/20`, `ac_bcd_adc = 0x0200`).
- **Channels & Streaming:** 2-in / 2-out full duplex:
  - Playback (`IF 1`, `EP 0x03`): **Synchronous Isoch OUT** (`bmAttributes = 0x0D`, no feedback endpoint), Alt 1 16-bit (`wMaxPacketSize = 104`), Alt 2 24-bit packed (`wMaxPacketSize = 156`), up to 192 kHz.
  - Capture (`IF 2`, `EP 0x81`): **Asynchronous Isoch IN** (`bmAttributes = 0x05`), Alt 1 16-bit (`wMaxPacketSize = 104`), Alt 2 24-bit packed (`wMaxPacketSize = 156`), up to 192 kHz.
- **UAC 2.0 Topology Entities:** Clock Sources `CS 0x0D` (Playback) & `CS 0x0F` (Capture); Terminals `IT 0x01`/`0x03`, `OT 0x05`/`0x07`; `MIXER 0x12`; Feature Units `FU 0x09` (Playback), `FU 0x0B` (Capture), `FU 0x11` (Monitor).
- **Target OS:** Windows Vista SP2, Windows 7 (RTM Build 7600 / SP1), Windows 8.1, Windows 10, and Windows 11 (x64 & x86).

---

## 2. Repository Map

| Directory | Key Files | Role |
|---|---|---|
| `shared/` | `dsorca_ioctl.h`, `dsorca_panel_ipc.h` | WOW64-safe kernel/user IOCTLs, shared-memory header (`DSORCA_SHARED_HEADER`), device interface GUIDs, and tray-panel/ASIO registry & window-message IPC constants. |
| `core/` | `uac2_desc.c/.h`, `cadence.c/.h`, `pcm24.c/.h`, `mixer_src.c/.h` | Pure C11 integer-only UAC 2.0 descriptor parser, microframe cadence accumulator, 24-bit packed PCM conversion + saturating add, and fixed-point SRC + drift FIFO + stereo mixer. |
| `driver/` | `adapter.cpp`, `asio_iface.cpp`, `wavert.cpp`, `topology.cpp`, `usb_uac2.c`, `usb_isoch.c`, `driver.h`, `build_driver.cmd`, `ds_orca_uac2.vcxproj` | Pure WDM + PortCls WaveRT dual-arch kernel driver (`x64` & `x86` `ds_orca_uac2.sys`) with unified isochronous URB ring (`6`/`8` URBs), WDM+ASIO mixer, and `\asio` + `\ctrl` interfaces. |
| `asio/` | `ds_orca_asio.cpp`, `ds_orca_asio.def`, `iasio_clean.h`, `control_panel.cpp/.h/.rc`, `resource.h`, `build_asio.cmd`, `ds_orca_asio.vcxproj` | Dual-arch (x64 & x86) ASIO 2.3 COM DLLs (`ds_orca_asio64.dll`, `ds_orca_asio32.dll`, CLSID `{4D9C2E81-5B74-4A12-9F3C-8E2D1A60B472}`) and embedded modal fallback dialog. |
| `panel/` | `ds_orca_panel.cpp`, `panel_backend.cpp/.h`, `panel_ui.cpp/.h/.rc/.manifest`, `volume_endpoint.cpp/.h`, `resource.h`, `build_panel.cmd` | Native Win32 5-tab system-tray control panel (`x64` & `x86` `ds_orca_panel.exe`) using non-exclusive `\ctrl` telemetry/Safe Mode and Core Audio endpoint volume sync. |
| `pkg/` | `ds_orca_uac2.inf`, `install.bat`, `uninstall.bat` | Multi-arch PnP INF (`DriverVer = 12/04/2026,27.1.0.0`, `NTx86,NTamd64`) and elevated offline arch-aware Windows Vista+ install/uninstall scripts. |
| `scripts/` | `build_dist.ps1`, `toolchain_env.cmd`, `fetch_ci_kits.py` | MSVC/WDK toolchain environment setup (`x64`/`x86`/`km`/`km_x64`/`km_x86`), CI WDK kit fetcher, and end-to-end build, test, Vista `6.0` PE32/PE32+ audit, `InfVerif`/`Inf2Cat`, and offline dual-cert SHA-1 + SHA-256 test-signing pipeline. |
| `tools/` | `uac2_probe.py`, `check_win81_imports.py` | Local Windows UAC 2.0 descriptor/KS/WASAPI probe (`--self-test`, `--list`, `--vid`, `--pid`, `--check-compat`, `--report`; full standalone cross-platform profiler spun off to [`momochisoundpost/usb-audio-probe`](https://github.com/momochisoundpost/usb-audio-probe)) and static Windows Vista (`6.0`) PE32/PE32+ kernel & `--usermode` PE validator. |
| `tests/` | `test_core.c`, `asio_host_test.cpp`, `wasapi_player.cpp`, `build_vm_tools.cmd`, `vm_verify.ps1` | Core C11 unit tests (`test_core64`/`32`), x64/x86 ASIO compliance host (`asio_host_test64`/`32`), WASAPI players (`wasapi_player64`/`32`), and PowerShell 2.0+ Windows 7–11 (x64/x86) VM verification harness. |
| `docs/` | `hardware-recon.md`, `verification-report.md`, `PORTING_PROMPT.md` | Hardware descriptor recon report, VM verification report, and gated AI hardware-porting prompt. |

---

## 3. Build, Test & Audit Commands

### Toolchain Requirement

`scripts\toolchain_env.cmd` and `scripts\build_dist.ps1` require a local WDK + MSVC toolchain layout (`kits\` and `vs\`, SDK/WDK `10.0.26100.0` for `km_x64`/user-mode/packaging tools, WDK `10.0.22621.0` `km\x86` for 32-bit kernel builds, MSVC `14.44.35207`). They search:
1. `%DSORCA_TOOLCHAIN%` (environment variable override, if set)
2. `.tools\toolchain` at the repository root
3. `..\..\.tools\toolchain` (parent repo root when running inside a `.worktrees\<name>` worktree)

### Full Build, Test, Audit & Offline Packaging

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build_dist.ps1
```

This script executes the full offline pipeline:
1. Builds `x64` & `Win32` (`x86`) `ds_orca_uac2.sys` (`driver\build_driver.cmd`), `ds_orca_asio64.dll` / `ds_orca_asio32.dll` + `asio_host_test64.exe` / `asio_host_test32.exe` (`asio\build_asio.cmd`), `x64` & `Win32` `ds_orca_panel.exe` (`panel\build_panel.cmd`), `wasapi_player64.exe` / `wasapi_player32.exe` (`tests\build_vm_tools.cmd`), and `test_core64.exe` / `test_core32.exe`.
2. Runs automated unit and self-tests:
   - `build\test_core64.exe` and `build\test_core32.exe`
   - `build\asio_host_test64.exe --unit --dll build\x64\Release\ds_orca_asio64.dll`
   - `build\asio_host_test32.exe --unit --dll build\Win32\Release\ds_orca_asio32.dll`
   - `build\wasapi_player64.exe --self-test` and `build\wasapi_player32.exe --self-test`
   - `build\x64\Release\ds_orca_panel.exe --self-test` and `build\Win32\Release\ds_orca_panel.exe --self-test`
3. Runs `python tools\check_win81_imports.py --self-test`, audits both `build\x64\Release\ds_orca_uac2.sys` and `build\Win32\Release\ds_orca_uac2.sys` (`--verbose`, `<= 6.0`), and audits all 8 user-mode DLLs/EXEs (`--usermode`, `<= 6.0`).
4. Generates/reuses `build\cert\ds_orca_test_root_sha1.{pfx,cer}` (SHA-1) and `build\cert\ds_orca_test_root.{pfx,cer}` (SHA-256) without modifying `LocalMachine\Root`, dual-signs all 6 staged PE binaries (SHA-1 primary + SHA-256 appended), runs `InfVerif` + `Inf2Cat` (`/os:Vista_X86,Vista_X64,7_X86,7_X64,6_3_X86,6_3_X64,10_X86,10_X64`), dual-signs `ds_orca_uac2.cat`, verifies all PE dual signatures + `.cat` primary/nested `SignedCms` + catalog membership offline, and outputs the 12-file bundle in `dist\ds-orca-mk3-driver\` (with `x64\` and `x86\` subfolders).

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
- **Static Windows 7 (`6.1`) x64/x86 PE import & subsystem audit:**
  ```powershell
  python tools/check_win81_imports.py --self-test
  python tools/check_win81_imports.py build\x64\Release\ds_orca_uac2.sys
  python tools/check_win81_imports.py build\Win32\Release\ds_orca_uac2.sys
  python tools/check_win81_imports.py --usermode build\x64\Release\ds_orca_panel.exe
  ```
- **Target/VM elevated verification harness (requires Test-Signing on x64 & connected hardware; run native 64-bit PowerShell on x64):**
  ```powershell
  powershell -ExecutionPolicy Bypass -File tests\vm_verify.ps1 -NonInteractive
  ```

---

## 4. Hard Architecture & ABI Invariants (Do Not Violate)

1. **Pure WDM + PortCls WaveRT for Windows Vista SP2+ (`driver/`):**
   - Both `x64` and `x86` `ds_orca_uac2.sys` compile against `NTDDI_VISTA` (`NTDDI_VERSION=0x06000000`, `_WIN32_WINNT=0x0600`, `/SUBSYSTEM:NATIVE,6.00`, `/DPOOL_NX_OPTIN=1`) and link only `ntoskrnl.lib`, `hal.lib`, `portcls.lib`, `usbd.lib`, and `BufferOverflowK.lib`.
   - **Never hardcode `NonPagedPoolNx`, `MdlMappingNoExecute`, or `BufferOverflowFastFailK.lib`:** Always use `NonPagedPool` and `ExDefaultMdlProtection` with `ExInitializeDriverRuntime(DrvRtPoolNxOptIn)` in `DriverEntry` so Windows 8.1/10/11 retain NX pool/MDL hardening while Windows Vista SP2 / 7 fall back safely.
   - **Zero KMDF (`Wdf*`) dependency**, **no Windows 7+/8+/10+ kernel imports** (such as `PcUnregisterAdapterPowerManagement`, `KeQueryUnbiasedInterruptTime`, `ExAllocatePool2`, `ExAllocatePoolWithTagPriority`, `PoFx*`, `IoGetActivityIdIrp`, `KeQueryUnbiasedInterruptTimePrecise`, or `USBD_CreateHandle`), **no `IoIs32bitProcess` import on x86** (use `DsOrcaIs32BitClient`), and **no static `ChangeWindowMessageFilterEx` import in user-mode** (resolve dynamically with Vista `ChangeWindowMessageFilter` fallback). `tools/check_win81_imports.py` must pass (`<= 6.0`) on both x64 and x86 `.sys` and all `--usermode` binaries after every change.
2. **Pure C11 Integer-Only `core/`:**
   - `core/uac2_desc.c`, `core/cadence.c`, `core/pcm24.c`, and `core/mixer_src.c` compile as pure C11 (`/TC /std:c11`), use integer/fixed-point arithmetic only (no floating point in kernel), and include no Windows headers (`_KERNEL_MODE` selects kernel integer typedefs) so they compile identically in `ds_orca_uac2.sys` (x64 & x86) and `test_core64/32.exe`.
3. **WOW64-Safe Shared Kernel/User ABI (`shared/dsorca_ioctl.h`):**
   - Structs shared across x64/x86 `ds_orca_uac2.sys`, 64-bit `ds_orca_asio64.dll`, 32-bit `ds_orca_asio32.dll`, and x64/x86 `ds_orca_panel.exe` use fixed-width fields (`uint32_t`, `uint64_t`, `WCHAR`), explicit 64-bit handles/addresses (`uint64_t event_handle`, `uint64_t shared_base`), and compile-time `sizeof` assertions (`dsorca_chk_*_size`).
   - Any ABI change must preserve WOW64 layout/alignment and update the compile-time `sizeof` checks and all kernel/ASIO/panel consumers together.
4. **Non-Exclusive `\ctrl` vs. Exclusive `\asio` Ownership:**
   - `GUID_DEVINTERFACE_DSORCA_CONTROL` (`\ctrl`, `DSORCA_CTRL_FILE_MAGIC`) is non-exclusive (`CtrlOpenCount`) for panel telemetry, Safe Mode (`IOCTL_DSORCA_SET_SAFE_MODE`), and xrun reset (`IOCTL_DSORCA_RESET_XRUNS`).
   - `GUID_DEVINTERFACE_DSORCA_ASIO` (`\asio`, `DSORCA_ASIO_FILE_MAGIC`) enforces exclusive single-DAW ownership (`ClientOpen` interlocked lock; second open gets `STATUS_DEVICE_BUSY`).
   - Never open `\asio` from `ds_orca_panel.exe` or block a DAW from the control panel.
5. **PnP Removal, Vetoed Removal & Surprise-Removal Safety:**
   - Kernel (`driver/adapter.cpp`): `DsOrcaPnpDispatch` must handle `IRP_MN_QUERY_REMOVE_DEVICE` (returns `STATUS_DEVICE_BUSY` while an ASIO client is open), `IRP_MN_STOP_DEVICE` (resource-rebalance stop: notifies ASIO, drains URBs via `DsOrcaUsbStopAndDrain`, calls `DsOrcaDisableAsioInterface` to disable both `\asio` and `\ctrl`, calls `DsOrcaUsbCleanup`, and does **not** set `UsbEngine.DeviceRemoved`), and `IRP_MN_SURPRISE_REMOVAL` / `IRP_MN_REMOVE_DEVICE` (sets `UsbEngine.DeviceRemoved`, notifies ASIO via `DsOrcaAsioNotifySurpriseRemoval`, drains the isochronous URB rings via `DsOrcaUsbStopAndDrain`, calls `DsOrcaDisableAsioInterface` to disable both `\asio` and `\ctrl`, and `IRP_MN_REMOVE_DEVICE` unregisters power management/device extension and releases the initial `AddDevice` `DsOrcaDevExtRelease` reference) without leaking handles or bugchecking.
   - Panel (`panel/ds_orca_panel.cpp`): `WM_DEVICECHANGE` sets `removeHoldUntilTick` on `DBT_DEVICEQUERYREMOVE` / `DBT_DEVICEREMOVEPENDING` / `DBT_DEVICEREMOVECOMPLETE` and immediately disconnects the `\ctrl` handle so removal is never blocked, then clears `removeHoldUntilTick` on vetoed removal (`DBT_DEVICEQUERYREMOVEFAILED`) or `DBT_DEVICEARRIVAL` to reconnect cleanly.
6. **Version Bumping for In-Place Upgrades:**
   - Whenever releasing or testing an upgraded driver package, bump `DriverVer` in `pkg/ds_orca_uac2.inf`, `DSORCA_DRIVER_VERSION_PACKED` in `shared/dsorca_ioctl.h` (used directly by `driver/asio_iface.cpp`), the matching assertion in `tests/test_core.c`, `version` in `panel/panel_ui.manifest`, and the `Version ...` string in `panel/panel_ui.cpp` so `pnputil` upgrades existing installations in place and panel diagnostics report the matching version.

---

## 5. AI + Human-in-the-Loop Maintenance Protocol

### Autonomous Agent Verification

Before handing off any code or packaging change, agents must run and report:
- `powershell -ExecutionPolicy Bypass -File scripts\build_dist.ps1` (covers x64 & x86 builds, `test_core64/32`, `asio_host_test64/32 --unit`, `wasapi_player64/32 --self-test`, `x64`/`Win32` `ds_orca_panel --self-test`, `check_win81_imports.py` kernel & `--usermode` audits, `InfVerif`, `Inf2Cat`, offline dual-cert SHA-1 + SHA-256 signing & `SignedCms` verification, and the 12-file `dist\ds-orca-mk3-driver\` check)
- `python tools/uac2_probe.py --self-test` (whenever `tools/uac2_probe.py` or descriptor handling is touched)

### Mandatory Human-in-the-Loop Testing

Automated builds and unit tests **do not** prove real-time USB audio correctness. Agents must stop, summarize what automated checks passed, and ask the human user to validate on physical hardware and/or a test VM for any change affecting runtime audio, USB, PnP, ASIO, panel, or installer behavior:

- **Windows Vista SP2 & Unpatched Windows 7 RTM (Build 7600) / SP1 (x64 & x86):** Verify `install.bat`, Device Manager (`MI_00 -> ds_orca_uac2`, no Code 52), WASAPI + ASIO (`44.1–192 kHz`), panel launch/volume/Safe Mode, sleep/resume reconnect, and USB 2.0 EHCI vs. third-party USB 3.0 xHCI behavior.
- **Real USB hardware listening:** Check for clicks, pops, glitches, distortion, channel swaps, or clock drift across `44.1`–`192 kHz`.
- **DAW session testing:** Verify in real DAWs (e.g., **FL Studio 21** on Windows Vista SP2 x64, **Pro Tools 10** & **ACID Pro 7** on Windows 7 x86, **Pro Tools 12.5** on Windows 8.1 x64, **Nuendo 14** on Windows 10/11 x64, **REAPER**, **Ableton Live**, **Adobe Audition**) including buffer-size changes (`64`–`2048`) and `IASIO::controlPanel()`.
- **Hot-unplug / surprise removal & sleep/resume:** Unplug and replug mid-stream while both a DAW and `ds_orca_panel.exe` are open.
- **Multi-client mismatched sample rates:** Play browser/WASAPI audio concurrently with an active ASIO session at a different sample rate (e.g., `48 kHz` WASAPI + `44.1 kHz` / `96 kHz` ASIO) to stress the kernel integer SRC + drift FIFO.
- **Ryzen / hybrid CPU Safe Mode stress:** Toggle Safe Mode (`6` vs. `8` URBs) under low-buffer load.
- **Test-signed install, upgrade, and uninstall:** Run `install.bat` / `uninstall.bat` or `tests/vm_verify.ps1` on physical Windows or a Windows 7/8.1/10/11 VM (with `bcdedit /set testsigning on` on x64 and Driver Verifier where applicable).

### Hardware Porting & Reverse Engineering Requests

If the user asks to reverse-engineer or port this driver stack to another USB audio interface, read and follow `docs/PORTING_PROMPT.md` before modifying any code. For full cross-platform UAC 1.0/2.0/3.0 hardware profiling and AI-ready dossiers, use the dedicated spun-off tool **[`momochisoundpost/usb-audio-probe`](https://github.com/momochisoundpost/usb-audio-probe)** (spun off from `tools/uac2_probe.py`), and run the UAC 2.0 Synchronous-OUT compatibility gate (`tools/uac2_probe.py --check-compat` on Windows or `usb-audio-probe`) with the target hardware physically plugged in first.
