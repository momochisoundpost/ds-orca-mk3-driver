#pragma once

#if defined(_KERNEL_MODE)
#include <ntddk.h>
#include <devioctl.h>
#include <guiddef.h>
#include <stddef.h>
#if !defined(_STDINT) && !defined(DSORCA_KM_STDINT_DEFINED)
#define DSORCA_KM_STDINT_DEFINED 1
typedef signed char        int8_t;
typedef short              int16_t;
typedef int                int32_t;
typedef long long          int64_t;
typedef unsigned char      uint8_t;
typedef unsigned short     uint16_t;
typedef unsigned int       uint32_t;
typedef unsigned long long uint64_t;
#endif
#else
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#include <winioctl.h>
#include <guiddef.h>
#include <stddef.h>
#include <stdint.h>
#endif

/* {7A4E2C11-9B3D-4E8A-A15C-3D8F206B9E41} */
DEFINE_GUID(GUID_DEVINTERFACE_DSORCA_ASIO,
    0x7A4E2C11u, 0x9B3Du, 0x4E8Au,
    0xA1u, 0x5Cu, 0x3Du, 0x8Fu, 0x20u, 0x6Bu, 0x9Eu, 0x41u);

#ifdef __cplusplus
extern "C" {
#endif

#define DSORCA_ASIO_REF_STRING        L"asio"
#define DSORCA_ASIO_DEVICE_SUFFIX     L"\\asio"

#define DSORCA_MAX_SAMPLE_RATES       8u
#define DSORCA_NUM_IN_CHANNELS        2u
#define DSORCA_NUM_OUT_CHANNELS       2u
#define DSORCA_NUM_HALF_BUFFERS       2u
#define DSORCA_TOTAL_PLANES           8u

#define DSORCA_MIN_BUFFER_SAMPLES     64u
#define DSORCA_MAX_BUFFER_SAMPLES     2048u
#define DSORCA_DEFAULT_BUFFER_SAMPLES 256u

#define DSORCA_PLANE_IN(ch, half)     (((ch) * 2u) + (half))
#define DSORCA_PLANE_OUT(ch, half)    (4u + ((ch) * 2u) + (half))

#define DSORCA_IOCTL_DEVICE_TYPE      FILE_DEVICE_UNKNOWN

#define IOCTL_DSORCA_GET_CAPS         CTL_CODE(DSORCA_IOCTL_DEVICE_TYPE, 0x800, METHOD_BUFFERED, FILE_ANY_ACCESS)
#define IOCTL_DSORCA_SET_SAMPLE_RATE  CTL_CODE(DSORCA_IOCTL_DEVICE_TYPE, 0x801, METHOD_BUFFERED, FILE_ANY_ACCESS)
#define IOCTL_DSORCA_PREPARE_BUFFERS  CTL_CODE(DSORCA_IOCTL_DEVICE_TYPE, 0x802, METHOD_BUFFERED, FILE_ANY_ACCESS)
#define IOCTL_DSORCA_START            CTL_CODE(DSORCA_IOCTL_DEVICE_TYPE, 0x803, METHOD_BUFFERED, FILE_ANY_ACCESS)
#define IOCTL_DSORCA_STOP             CTL_CODE(DSORCA_IOCTL_DEVICE_TYPE, 0x804, METHOD_BUFFERED, FILE_ANY_ACCESS)
#define IOCTL_DSORCA_RELEASE_BUFFERS  CTL_CODE(DSORCA_IOCTL_DEVICE_TYPE, 0x805, METHOD_BUFFERED, FILE_ANY_ACCESS)
#define IOCTL_DSORCA_GET_STATUS       CTL_CODE(DSORCA_IOCTL_DEVICE_TYPE, 0x806, METHOD_BUFFERED, FILE_ANY_ACCESS)

typedef struct _DSORCA_CAPS {
    uint32_t num_sample_rates;
    uint32_t sample_rates[DSORCA_MAX_SAMPLE_RATES];
    uint32_t input_channels;
    uint32_t output_channels;
    uint32_t min_buffer_samples;
    uint32_t max_buffer_samples;
    uint32_t preferred_buffer_samples;
    int32_t  buffer_granularity;
    uint32_t input_latency_samples;
    uint32_t output_latency_samples;
} DSORCA_CAPS;

typedef struct _DSORCA_SET_RATE_REQ {
    uint32_t sample_rate;
} DSORCA_SET_RATE_REQ;

typedef struct _DSORCA_PREPARE_REQ {
    uint64_t event_handle;
    uint32_t buffer_samples;
    uint32_t flags;
} DSORCA_PREPARE_REQ;

typedef struct _DSORCA_PREPARE_RESP {
    uint64_t shared_base;
    uint32_t mapped_bytes;
    uint32_t planes_offset;
    uint32_t plane_bytes;
    uint32_t buffer_samples;
} DSORCA_PREPARE_RESP;

/*
 * Followed immediately at offset sizeof(DSORCA_SHARED_HEADER) (64 bytes) by
 * 8 contiguous int32_t channel-half planes of buffer_samples frames each:
 *   in[0][0], in[0][1], in[1][0], in[1][1],
 *   out[0][0], out[0][1], out[1][0], out[1][1]
 */
typedef struct _DSORCA_SHARED_HEADER {
    uint64_t sample_position;
    uint64_t qpc_timestamp;
    uint32_t active_buffer_index;
    uint32_t device_alive;
    uint32_t xrun_count;
    uint32_t buffer_samples;
    uint32_t reserved[8];
} DSORCA_SHARED_HEADER;

typedef struct _DSORCA_STATUS {
    uint32_t connected;
    uint32_t streaming;
    uint32_t sample_rate;
    uint32_t buffer_samples;
    uint32_t xrun_count;
    uint32_t wavert_active;
    uint64_t sample_position;
} DSORCA_STATUS;

typedef char dsorca_chk_caps_size[sizeof(DSORCA_CAPS) == 68 ? 1 : -1];
typedef char dsorca_chk_rate_size[sizeof(DSORCA_SET_RATE_REQ) == 4 ? 1 : -1];
typedef char dsorca_chk_preq_size[sizeof(DSORCA_PREPARE_REQ) == 16 ? 1 : -1];
typedef char dsorca_chk_presp_size[sizeof(DSORCA_PREPARE_RESP) == 24 ? 1 : -1];
typedef char dsorca_chk_hdr_size[sizeof(DSORCA_SHARED_HEADER) == 64 ? 1 : -1];
typedef char dsorca_chk_status_size[sizeof(DSORCA_STATUS) == 32 ? 1 : -1];

#ifdef __cplusplus
}
#endif
