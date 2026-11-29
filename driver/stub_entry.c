#include "driver/driver.h"

/*
 * Temporary Task 3 entry stub (Pre-Flight Ruling 5):
 * Referenced only to validate the pure-WDM build and Windows 8.1 x64 PE import gate.
 * Task 4 removes this file and supplies the real PortCls DriverEntry in adapter.cpp.
 */
volatile PVOID g_DsOrcaStubKeepAlive[8] = {
    (PVOID)(ULONG_PTR)&DsOrcaUsbInit,
    (PVOID)(ULONG_PTR)&DsOrcaUsbCleanup,
    (PVOID)(ULONG_PTR)&DsOrcaUsbStart,
    (PVOID)(ULONG_PTR)&DsOrcaUsbStopAndDrain,
    (PVOID)(ULONG_PTR)&DsOrcaUsbAcquireStream,
    (PVOID)(ULONG_PTR)&DsOrcaUsbReleaseStream,
    (PVOID)(ULONG_PTR)&DsOrcaUsbSetSampleRate,
    (PVOID)(ULONG_PTR)&DsOrcaUsbSetFeatureControl
};

static VOID DsOrcaStubUnload(
    _In_ PDRIVER_OBJECT DriverObject
    )
{
    UNREFERENCED_PARAMETER(DriverObject);
}

NTSTATUS DriverEntry(
    _In_ PDRIVER_OBJECT DriverObject,
    _In_ PUNICODE_STRING RegistryPath
    )
{
    UNREFERENCED_PARAMETER(RegistryPath);

    ExInitializeDriverRuntime(DrvRtPoolNxOptIn);

    if (DriverObject == NULL || g_DsOrcaStubKeepAlive[0] == NULL) {
        return STATUS_INVALID_PARAMETER;
    }

    DriverObject->DriverUnload = DsOrcaStubUnload;
    return STATUS_SUCCESS;
}
