# DS-ORCA MK3 Windows 7 (RTM / SP1) x64 Support — Short Design

**Date:** 2026-12-02  
**Branch:** `win7-support`  
**Size:** Small change  
**Status:** Draft (awaiting approval)

---

## Intent & Why

Extend the existing DS-ORCA MK3 driver stack backward to **Windows 7 x64 — including unpatched Windows 7 RTM (Build 7600, no SP1 and no SHA-2 updates required)** — while keeping runtime behavior on Windows 8.1, 10, and 11 x64 identical to `v1.2.0`.

## Goals, Non-Goals & Anti-Goals

- **Goals:**
  - Ship a single unified offline package (`dist\ds-orca-mk3-driver\`) that installs and runs identically across Windows 7 RTM/SP1, Windows 8.1, Windows 10, and Windows 11 (x64).
  - Preserve full audio, WaveRT, ASIO (64-bit + 32-bit WOW64), mixer/SRC, Safe Mode, and tray control panel parity with `v1.2.0`.
  - Keep NX non-paged pool and NX MDL mapping active at runtime on Windows 8.1/10/11 via `POOL_NX_OPTIN=1` while falling back safely on Windows 7.
  - Enforce the Windows 7 (`6.1`) binary/import ceiling automatically in `scripts\build_dist.ps1`.
- **Non-Goals:**
  - 32-bit Windows 7 x86 kernel driver (`ds_orca_uac2.sys` remains x64; 32-bit WOW64 ASIO `ds_orca_asio32.dll` remains supported).
  - Bumping the release version to `1.3.0` yet (version stays at `1.2.0` / `1.2.0.0` until the maintainer explicitly requests a public release bump).
  - Changing any USB/audio DSP, mixer, or IOCTL ABI behavior.
- **Anti-Goals:**
  - Regressing NX pool/MDL protections or breaking signature verification on Windows 8.1/10/11.
  - Breaking unpatched Windows 7 RTM (Build 7600) by leaving SHA-256-only signatures, `NonPagedPoolNx`, `MdlMappingNoExecute`, `BufferOverflowFastFailK.lib`, or subsystem `6.03` in any shipped binary.

## Constraints

- **No version bump yet:** Keep `DriverVer = 12/01/2026,1.2.0.0` in `pkg/ds_orca_uac2.inf`, `DSORCA_DRIVER_VERSION_PACKED = 0x00010200u` in `shared/dsorca_ioctl.h`, and `Version 1.2.0` in `panel/panel_ui.cpp` until release time.
- **Zero KMDF & pure C11 `core/`:** Preserve all existing WDM/PortCls, WOW64 ABI, and `\ctrl` vs. `\asio` ownership invariants from `AGENTS.md`.
- **Offline airgapped builds:** All certificate generation, dual-signing, and verification in `scripts/build_dist.ps1` must stay 100% offline without modifying the build host's `LocalMachine\Root` store.

## Approaches Considered

1. **Approach 1 (Selected): Single Unified Bundle with Dual-Cert Dual-Signing**
   - Compile one Win7-compatible binary set (`0x0601` / subsystem `6.01`, runtime NX opt-in, `BufferOverflowK.lib`, static `/MT` CRT).
   - Generate one cross-OS catalog via `Inf2Cat /os:7_X64,6_3_X64,10_X64` (v1 SHA-1 member hashes).
   - Dual-sign every PE (`.sys`, `.dll`, `.exe`) and `.cat`: Primary `/fd SHA1` with a SHA-1 test root (`ds_orca_test_root_sha1.{pfx,cer}`) for unpatched Win7 RTM `ci.dll`, plus Appended `/as /fd SHA256` with the existing SHA-256 test root (`ds_orca_test_root.{pfx,cer}`) for Win8.1/10/11.
   - *Why picked:* Single release bundle for all users, zero code divergence, and identical runtime NX behavior on Windows 8.1+.
   - *Trade-off:* Adds `ds_orca_test_root_sha1.cer` as a 10th file in `dist\ds-orca-mk3-driver\` and switches the catalog to v1 member hashes (requires live verification on both Win7 RTM and Win10/11).
2. **Approach 2 (Rejected): Single Binary Build, Split Packages (`win7` + `win81-win11`)**
   - Keeps the existing 9-file SHA-256 v2 catalog untouched for Win8.1+, with a separate SHA-1 Win7 bundle.
   - *Why rejected:* Forces maintaining, testing, and distributing two release packages for identical binaries.

## Technical Design

### 1. Kernel Driver (`driver/`)
- **Runtime NX Pool Opt-In:** Keep `/DPOOL_NX_OPTIN=1` and `ExInitializeDriverRuntime(DrvRtPoolNxOptIn)` in `driver/adapter.cpp:833`, and replace all 8 hardcoded `NonPagedPoolNx` uses with `NonPagedPool` (which expands to `ExDefaultNonPagedPoolType`: `NonPagedPoolExecute` on Win7, `NonPagedPoolNx` on Win8+):
  - `driver/driver.h:26` (`DsOrcaAllocNonPaged`)
  - `driver/adapter.cpp:27` (`operator new`: pass `poolType` directly instead of forcing `NonPagedPoolNx`), lines `645`, `658`, `817`
  - `driver/topology.cpp:941`
  - `driver/wavert.cpp:1910`, `1975`
- **Runtime NX MDL Opt-In:** In `driver/asio_iface.cpp:90`, change `NormalPagePriority | MdlMappingNoExecute` to `NormalPagePriority | ExDefaultMdlProtection` (`0` on Win7, `MdlMappingNoExecute` on Win8+).
- **Stack-Cookie Runtime Library:** Replace `BufferOverflowFastFailK.lib` with `BufferOverflowK.lib` in `driver/build_driver.cmd` and `driver/ds_orca_uac2.vcxproj` (Win7 lacks `__fastfail` / `int 0x29`).
- **OS Target & Subsystem:** Lower `_WIN32_WINNT` / `NTDDI_VERSION` / `/SUBSYSTEM:NATIVE` from `0x0603` / `0x06030000` / `6.03` to `0x0601` / `0x06010000` / `6.01` in `driver/build_driver.cmd` and `driver/ds_orca_uac2.vcxproj` (`<TargetVersion>Windows7</TargetVersion>`).

### 2. User-Mode Binaries (`asio/`, `panel/`, `tests/`)
- Lower `/D_WIN32_WINNT=0x0603 /DNTDDI_VERSION=0x06030000` and `/SUBSYSTEM:WINDOWS,6.03` (and `CONSOLE,6.03`) to `0x0601` / `0x06010000` / `6.01` in:
  - `asio/build_asio.cmd` and `asio/ds_orca_asio.vcxproj`
  - `panel/build_panel.cmd`
  - `tests/build_vm_tools.cmd`
- Keep `/MT` static CRT linking (already verified zero Win8+ static imports; avoids SP1/KB2999226 UCRT dependency on Win7 RTM).
- Update `panel/panel_ui.cpp:353` OS label from `Windows 8.1 / 10 / 11 (x64)` to `Windows 7 / 8.1 / 10 / 11 (x64)` while leaving `Version 1.2.0` unchanged.

### 3. Static PE Audit (`tools/check_win81_imports.py`)
- Keep the existing script path so tooling references stay intact, and lower the enforced OS/subsystem ceiling from `6.3` to `6.1` (`NTDDI_WIN7`).
- Add Windows 8+ kernel exports to `FORBIDDEN_SYMBOLS` (e.g., `ExAllocatePoolWithTagPriority`, `MmAllocateContiguousNodeMemory`, `PoFxRegisterDevice`, `PoFxUnregisterDevice`, `PoFxActivateComponent`, `PoFxIdleComponent`, `PoFxCompleteIdleState`), and update `--self-test` to verify `6.1` pass and `6.2`/`6.3` subsystem rejection.
- Add optional user-mode PE subsystem verification (or check in `build_dist.ps1`) so `ds_orca_asio64.dll`, `ds_orca_asio32.dll`, and `ds_orca_panel.exe` are also gated at `<= 6.1`.

### 4. Dual-Cert Dual-Signing, Packaging & Installer (`scripts/build_dist.ps1`, `pkg/`, `tests/vm_verify.ps1`)
- **Certificates (`build\cert\`):** Reuse/generate both `ds_orca_test_root_sha1.{pfx,cer}` (`-HashAlgorithm SHA1`, `CN=DS-ORCA MK3 Test Root (SHA-1)`) and `ds_orca_test_root.{pfx,cer}` (`-HashAlgorithm SHA256`, `CN=DS-ORCA MK3 Test Root`). Clean up `CurrentUser\My` temporary cert keys as today.
- **Catalog:** Change `Inf2Cat` target to `/os:7_X64,6_3_X64,10_X64`.
- **Dual-Signing:** Sign every staged PE (`ds_orca_uac2.sys`, `ds_orca_asio64.dll`, `ds_orca_asio32.dll`, `ds_orca_panel.exe`) **before** `Inf2Cat`, and sign `ds_orca_uac2.cat` **after** `Inf2Cat`, in two passes:
  1. `signtool sign /fd SHA1 /f ds_orca_test_root_sha1.pfx /p ds-orca-test <file>`
  2. `signtool sign /as /fd SHA256 /f ds_orca_test_root.pfx /p ds-orca-test <file>`
- **Offline Verification:** Update `Verify-OfflineSignature` to check **both** signatures via `signtool verify /pa /all /v` (Primary #0 SHA-1 chaining to SHA-1 root, Appended #1 SHA-256 chaining to SHA-256 root, zero hash/corruption errors) plus catalog verification of `.inf` and `.sys`.
- **Bundle Deliverables (10 files):** Update expected deliverable checks in `scripts/build_dist.ps1` and `tests/vm_verify.ps1` to include `ds_orca_test_root_sha1.cer`.
- **Installer (`pkg/install.bat`):** Require `ds_orca_test_root_sha1.cer`, import both `ds_orca_test_root_sha1.cer` and `ds_orca_test_root.cer` into `LocalMachine\Root` and `LocalMachine\TrustedPublisher`, and update the Test Signing warning banner to mention `Windows 7/8.1/10/11`.
- **VM Harness (`tests/vm_verify.ps1`):** Replace bare `$PSScriptRoot` fallback with PowerShell 2.0-compatible `Split-Path -Parent $MyInvocation.MyCommand.Path` so it runs on vanilla Windows 7 RTM (PowerShell 2.0) as well as Windows 8.1/10/11.

## Left to the Builder

- Exact PowerShell regex/parsing details in `Verify-OfflineSignature` for dual-signature `signtool verify /pa /all /v` output.
- Exact organization of unit test cases in `tools/check_win81_imports.py --self-test` and whether user-mode subsystem checks live as a `--usermode` flag on `check_win81_imports.py` or directly in `build_dist.ps1`.
- Keeping `AGENTS.md` / READMEs untouched until the user asks to prepare the `1.3.0` public release (only code/build/audit/packaging/test harness changes on this pass).

## Verification Plan

- **Automated (host):** `powershell -ExecutionPolicy Bypass -File scripts\build_dist.ps1` (all builds, `test_core64/32`, `asio_host_test64/32 --unit`, `wasapi_player64 --self-test`, `ds_orca_panel --self-test`, `check_win81_imports.py --self-test` + PE audit, `InfVerif`, `Inf2Cat /os:7_X64,6_3_X64,10_X64`, offline dual-signature verification, 10-file `dist/` check).
- **Human-in-the-loop (required before public `1.3.0` release):**
  - Unpatched Windows 7 RTM (Build 7600) x64 VM/machine: `install.bat`, Device Manager (`MI_00 -> ds_orca_uac2`, no Code 52), WASAPI + ASIO 64/32-bit playback & capture across `44.1–192 kHz`, panel launch/volume/Safe Mode, surprise unplug/replug, sleep/resume, and EHCI vs. vendor xHCI testing.
  - Regression check on Windows 8.1 and Windows 10/11 x64: confirm dual-signed v1 catalog installs cleanly and behaves identically to `v1.2.0`.
