#pragma once

#ifdef __cplusplus
extern "C" {
#endif

#include <ntddk.h>
#include <usb.h>
#include <usbioctl.h>
#include <usbdlib.h>

#include "core/uac2_desc.h"
#include "core/cadence.h"
#include "core/pcm24.h"

#define DSORCA_POOL_TAG              'acrO'

static __inline PVOID DsOrcaAllocNonPaged(
    _In_ SIZE_T NumberOfBytes
    )
{
#pragma warning(push)
#pragma warning(disable : 4996)
    return ExAllocatePoolWithTag(NonPagedPoolNx, NumberOfBytes, DSORCA_POOL_TAG);
#pragma warning(pop)
}

#define DSORCA_URB_RING_DEPTH        6u
#define DSORCA_UFRAMES_PER_URB       8u
#define DSORCA_MAX_UFRAME_BYTES      156u
#define DSORCA_MAX_FRAMES_PER_UFRAME 26u
#define DSORCA_MAX_SUPPORTED_RATES   8u
#define DSORCA_DEFAULT_SAMPLE_RATE   48000u

#define DSORCA_UAC2_REQ_CUR                  0x01u
#define DSORCA_UAC2_REQ_RANGE                0x02u
#define DSORCA_UAC2_CS_SAM_FREQ_CONTROL      0x01u
#define DSORCA_UAC2_CS_CLOCK_VALID_CONTROL   0x02u
#define DSORCA_UAC2_FU_MUTE_CONTROL          0x01u
#define DSORCA_UAC2_FU_VOLUME_CONTROL        0x02u

typedef VOID (*PFN_DSORCA_MIXER_PULL_OUT)(
    _In_ PVOID Context,
    _Out_writes_(Frames * 2) INT32* OutInterleavedFrames,
    _In_ ULONG Frames
    );

typedef VOID (*PFN_DSORCA_MIXER_PUSH_IN)(
    _In_ PVOID Context,
    _In_reads_(Frames * 2) const INT32* InInterleavedFrames,
    _In_ ULONG Frames
    );

typedef struct _DSORCA_USB_ENGINE DSORCA_USB_ENGINE, *PDSORCA_USB_ENGINE;

typedef struct _DSORCA_ISOCH_URB_CTX {
    PDSORCA_USB_ENGINE Engine;
    PIRP               Irp;
    PURB               Urb;
    PUCHAR             Buffer;
    ULONG              BufferBytes;
    ULONG              UrbSize;
    ULONG              SlotIndex;
    BOOLEAN            IsIn;
    ULONG              SyncChainCount;
    KSPIN_LOCK         Lock;
    volatile LONG      InFlight;
    INT32              ScratchFrames[DSORCA_UFRAMES_PER_URB * DSORCA_MAX_FRAMES_PER_UFRAME * 2u];
} DSORCA_ISOCH_URB_CTX, *PDSORCA_ISOCH_URB_CTX;

struct _DSORCA_USB_ENGINE {
    PDEVICE_OBJECT                Pdo;
    PDEVICE_OBJECT                LowerDo;

    PUSB_CONFIGURATION_DESCRIPTOR ConfigDesc;
    ULONG                         ConfigDescLength;
    USBD_CONFIGURATION_HANDLE     ConfigurationHandle;

    DSORCA_UAC2_DESC              Desc;
    ULONG                         SupportedRates[DSORCA_MAX_SUPPORTED_RATES];
    ULONG                         NumSupportedRates;
    ULONG                         ActiveSampleRate;
    BOOLEAN                       ClockConfigured;

    USBD_PIPE_HANDLE              PbPipeHandle;
    ULONG                         PbMaxPacketSize;
    USBD_PIPE_HANDLE              CapPipeHandle;
    ULONG                         CapMaxPacketSize;
    BOOLEAN                       InterfacesSelected;

    KMUTEX                        ControlMutex;
    KSPIN_LOCK                    OutCadenceLock;
    DSORCA_CADENCE                OutCadence;

    EX_RUNDOWN_REF                IsochRundown;
    KEVENT                        AllUrbsCompletedEvent;
    volatile LONG                 Stopping;
    volatile LONG                 IsochRunning;
    volatile LONG                 DeviceRemoved;
    volatile LONG                 PendingUrbCount;

    BOOLEAN                       AsioActive;
    ULONG                         WaveRtStreamCount;

    PFN_DSORCA_MIXER_PULL_OUT     PullCb;
    PFN_DSORCA_MIXER_PUSH_IN      PushCb;
    PVOID                         MixerContext;

    volatile LONG64               PlaybackFrames;
    volatile LONG64               CaptureFrames;
    volatile LONG                 XrunCount;

    DSORCA_ISOCH_URB_CTX          OutRing[DSORCA_URB_RING_DEPTH];
    DSORCA_ISOCH_URB_CTX          InRing[DSORCA_URB_RING_DEPTH];
};

NTSTATUS DsOrcaUsbInit(
    _In_ PDEVICE_OBJECT Pdo,
    _In_ PDEVICE_OBJECT LowerDo,
    _Out_ PDSORCA_USB_ENGINE Engine
    );

VOID DsOrcaUsbCleanup(
    _Inout_ PDSORCA_USB_ENGINE Engine
    );

NTSTATUS DsOrcaUsbStart(
    _Inout_ PDSORCA_USB_ENGINE Engine,
    _In_opt_ PFN_DSORCA_MIXER_PULL_OUT PullCb,
    _In_opt_ PFN_DSORCA_MIXER_PUSH_IN PushCb,
    _In_opt_ PVOID MixerContext
    );

VOID DsOrcaUsbStopAndDrain(
    _Inout_ PDSORCA_USB_ENGINE Engine
    );

NTSTATUS DsOrcaUsbAcquireStream(
    _Inout_ PDSORCA_USB_ENGINE Engine,
    _In_ ULONG RequestedRate,
    _In_ BOOLEAN IsAsio
    );

VOID DsOrcaUsbReleaseStream(
    _Inout_ PDSORCA_USB_ENGINE Engine,
    _In_ BOOLEAN IsAsio
    );

NTSTATUS DsOrcaUsbSetSampleRate(
    _Inout_ PDSORCA_USB_ENGINE Engine,
    _In_ ULONG SampleRate
    );

NTSTATUS DsOrcaUsbSetFeatureControl(
    _Inout_ PDSORCA_USB_ENGINE Engine,
    _In_ UCHAR UnitId,
    _In_ UCHAR ControlSelector,
    _In_ UCHAR Channel,
    _Inout_updates_bytes_(Length) PVOID Buffer,
    _In_ USHORT Length,
    _In_ BOOLEAN Set
    );

NTSTATUS DsOrcaUsbControlRequest(
    _Inout_ PDSORCA_USB_ENGINE Engine,
    _In_ UCHAR Request,
    _In_ UCHAR UnitId,
    _In_ UCHAR ControlSelector,
    _In_ UCHAR Channel,
    _Inout_updates_bytes_(*Length) PVOID Buffer,
    _Inout_ PUSHORT Length,
    _In_ BOOLEAN Set
    );

/* Internal shared helpers between usb_uac2.c and usb_isoch.c */
NTSTATUS DsOrcaUsbSubmitUrbSync(
    _In_ PDEVICE_OBJECT LowerDo,
    _Inout_ PURB Urb,
    _In_ ULONG TimeoutMs
    );

NTSTATUS DsOrcaUsbSelectAltSettingLocked(
    _Inout_ PDSORCA_USB_ENGINE Engine,
    _In_ UCHAR InterfaceNumber,
    _In_ UCHAR AlternateSetting,
    _In_ UCHAR ExpectedEndpoint,
    _Out_opt_ USBD_PIPE_HANDLE* OutPipeHandle,
    _Out_opt_ PULONG OutMaxPacketSize
    );

NTSTATUS DsOrcaUsbResetPipeLocked(
    _Inout_ PDSORCA_USB_ENGINE Engine,
    _In_ USBD_PIPE_HANDLE PipeHandle
    );

NTSTATUS DsOrcaUsbEnsureStreamingLocked(
    _Inout_ PDSORCA_USB_ENGINE Engine
    );

NTSTATUS DsOrcaIsochStartLocked(
    _Inout_ PDSORCA_USB_ENGINE Engine
    );

VOID DsOrcaIsochStopAndDrainLocked(
    _Inout_ PDSORCA_USB_ENGINE Engine
    );

#ifdef __cplusplus
}
#endif
