#ifndef RR1_GHIDRA_DEFS_H
#define RR1_GHIDRA_DEFS_H

#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
#include <string.h>
#include <stdlib.h>
#include <stdio.h>
#include <ctype.h>
#include <time.h>
#include <stdarg.h>
#include "hal.h"

typedef uint8_t undefined;
typedef uint8_t undefined1;
typedef uint16_t undefined2;
typedef uint32_t undefined3;
typedef uint32_t undefined4;
typedef uint8_t byte;
typedef uint16_t ushort;
typedef uint32_t uint;
typedef int32_t int3;
typedef uint32_t uint3;
typedef uint64_t ulonglong;
typedef int64_t longlong;
typedef uint32_t gptr_t;
typedef int32_t INT_PTR;
typedef uint32_t UINT_PTR;
typedef uint32_t SIZE_T;
typedef uint32_t PLONG;
typedef uint32_t LPOVERLAPPED;
typedef uint32_t LPSECURITY_ATTRIBUTES;
typedef uint32_t LPTIMECAPS;

typedef uint32_t BOOL;
typedef uint8_t BYTE;
typedef uint16_t WORD;
typedef uint32_t DWORD;
typedef uint32_t UINT;
typedef int32_t LONG;
typedef int32_t INT;
typedef uint16_t ATOM;
typedef uint32_t MMRESULT;
typedef uint32_t COLORREF;
typedef uint32_t WPARAM;
typedef int32_t LPARAM;
typedef int32_t LRESULT;
typedef uint32_t HWND;
typedef uint32_t HDC;
typedef uint32_t HMODULE;
typedef uint32_t HINSTANCE;
typedef uint32_t HGLOBAL;
typedef uint32_t HRSRC;
typedef uint32_t HBITMAP;
typedef uint32_t HPALETTE;
typedef uint32_t HWAVEOUT;
typedef uint32_t HMENU;
typedef uint32_t HICON;
typedef uint32_t HCURSOR;
typedef uint32_t HBRUSH;
typedef uint32_t HGDIOBJ;
typedef uint32_t HANDLE;
typedef uint32_t FARPROC;
typedef uint32_t LPVOID;
typedef uint32_t LPCVOID;
typedef uint32_t LPSTR;
typedef uint32_t LPCSTR;
typedef uint32_t LPBYTE;
typedef uint32_t LPRECT;
typedef uint32_t LPPOINT;
typedef uint32_t LPMSG;
typedef uint32_t LPWAVEHDR;
typedef uint32_t LPCWAVEFORMATEX;
typedef uint32_t LPPALETTEENTRY;
typedef uint32_t LPPAINTSTRUCT;
typedef uint32_t LPOSVERSIONINFOA;
typedef uint32_t LPSYSTEMTIME;
typedef uint32_t PVOID;
typedef uint32_t PEXCEPTION_RECORD;
typedef char CHAR;
typedef uint32_t code;

#define CONCAT11(hi_val, lo_val) ((((uint16_t)(uint8_t)(hi_val)) << 8) | ((uint16_t)(uint8_t)(lo_val)))
#define CONCAT12(hi_val, lo_val) ((((uint32_t)(uint8_t)(hi_val)) << 16) | ((uint32_t)(uint16_t)(lo_val)))
#define CONCAT22(hi_val, lo_val) ((((uint32_t)(uint16_t)(hi_val)) << 16) | ((uint32_t)(uint16_t)(lo_val)))
#define CONCAT31(hi_val, lo_val) ((((uint32_t)(hi_val)) << 8) | ((uint32_t)(uint8_t)(lo_val)))

#define G_U8(va)  (*(uint8_t *)hal_guest_to_host((uint32_t)(va)))
#define G_S8(va)  (*(int8_t *)hal_guest_to_host((uint32_t)(va)))
#define G_U16(va) (*(uint16_t *)hal_guest_to_host((uint32_t)(va)))
#define G_S16(va) (*(int16_t *)hal_guest_to_host((uint32_t)(va)))
#define G_U32(va) (*(uint32_t *)hal_guest_to_host((uint32_t)(va)))
#define G_S32(va) (*(int32_t *)hal_guest_to_host((uint32_t)(va)))
#define G_CHAR(va) (*(char *)hal_guest_to_host((uint32_t)(va)))

typedef struct __attribute__((packed)) tagRECT {
    int32_t left;
    int32_t top;
    int32_t right;
    int32_t bottom;
} tagRECT;

typedef struct __attribute__((packed)) tagPOINT {
    int32_t x;
    int32_t y;
} tagPOINT;

typedef struct __attribute__((packed)) tagMSG {
    uint32_t hwnd;
    uint32_t message;
    uint32_t wParam;
    int32_t lParam;
    uint32_t time;
    tagPOINT pt;
} tagMSG;

typedef struct __attribute__((packed)) WNDCLASSEXA {
    uint32_t cbSize;
    uint32_t style;
    uint32_t lpfnWndProc;
    int32_t cbClsExtra;
    int32_t cbWndExtra;
    uint32_t hInstance;
    uint32_t hIcon;
    uint32_t hCursor;
    uint32_t hbrBackground;
    uint32_t lpszMenuName;
    uint32_t lpszClassName;
    uint32_t hIconSm;
} WNDCLASSEXA;

typedef struct __attribute__((packed)) _OSVERSIONINFOA {
    uint32_t dwOSVersionInfoSize;
    uint32_t dwMajorVersion;
    uint32_t dwMinorVersion;
    uint32_t dwBuildNumber;
    uint32_t dwPlatformId;
    char szCSDVersion[128];
} _OSVERSIONINFOA;

typedef struct __attribute__((packed)) _SYSTEMTIME {
    uint16_t wYear;
    uint16_t wMonth;
    uint16_t wDayOfWeek;
    uint16_t wDay;
    uint16_t wHour;
    uint16_t wMinute;
    uint16_t wSecond;
    uint16_t wMilliseconds;
} _SYSTEMTIME;

typedef struct __attribute__((packed)) tagPAINTSTRUCT {
    uint32_t hdc;
    int32_t fErase;
    tagRECT rcPaint;
    int32_t fRestore;
    int32_t fIncUpdate;
    uint8_t rgbReserved[32];
} tagPAINTSTRUCT;

typedef struct __attribute__((packed)) tagPALETTEENTRY {
    uint8_t peRed;
    uint8_t peGreen;
    uint8_t peBlue;
    uint8_t peFlags;
} tagPALETTEENTRY;

typedef tagPALETTEENTRY PALETTEENTRY;
typedef tagRECT RECT;
typedef tagPOINT POINT;
typedef tagMSG MSG;
typedef tagPAINTSTRUCT PAINTSTRUCT;

typedef struct __attribute__((packed)) tagLOGPALETTE {
    uint16_t palVersion;
    uint16_t palNumEntries;
    tagPALETTEENTRY palPalEntry[256];
} tagLOGPALETTE;

typedef tagLOGPALETTE LOGPALETTE;
typedef uint32_t LPLOGPALETTE;

uint32_t rr32_call_indirect_0(uint32_t fn_va);
uint32_t rr32_call_indirect_1(uint32_t fn_va, uint32_t arg1);
uint32_t rr32_call_indirect_2(uint32_t fn_va, uint32_t arg1, uint32_t arg2);
uint32_t rr32_call_indirect_3(uint32_t fn_va, uint32_t arg1, uint32_t arg2, uint32_t arg3);
uint32_t rr32_call_indirect_4(uint32_t fn_va, uint32_t arg1, uint32_t arg2, uint32_t arg3, uint32_t arg4);
uint32_t rr32_call_indirect_5(uint32_t fn_va, uint32_t arg1, uint32_t arg2, uint32_t arg3, uint32_t arg4, uint32_t arg5);
uint32_t rr32_call_indirect_6(uint32_t fn_va, uint32_t arg1, uint32_t arg2, uint32_t arg3, uint32_t arg4, uint32_t arg5, uint32_t arg6);
uint32_t rr32_call_indirect_8(uint32_t fn_va, uint32_t arg1, uint32_t arg2, uint32_t arg3, uint32_t arg4, uint32_t arg5, uint32_t arg6, uint32_t arg7, uint32_t arg8);

#endif
