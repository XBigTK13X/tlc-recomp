#ifndef RR1_HAL_WIN32_BRIDGE_H
#define RR1_HAL_WIN32_BRIDGE_H

#include "ghidra_defs.h"

#define HAL_WING_HMODULE 0x00001000U
#define HAL_WING_PROC_BASE 0x00490000U
#define HAL_MAIN_HWND 0x00002001U
#define HAL_MAIN_HDC 0x00003001U
#define HAL_MAIN_HPAL 0x00004001U

static inline uint32_t hal_bridge_strcasecmp(const char *lhs, const char *rhs) {
    if (lhs == NULL || rhs == NULL) {
        return 1;
    }
    while (*lhs != '\0' && *rhs != '\0') {
        int ch_l = tolower((unsigned char)*lhs);
        int ch_r = tolower((unsigned char)*rhs);
        if (ch_l != ch_r) {
            return (uint32_t)(ch_l - ch_r);
        }
        lhs++;
        rhs++;
    }
    return (uint32_t)(tolower((unsigned char)*lhs) - tolower((unsigned char)*rhs));
}

static inline HMODULE LoadLibraryA(LPCSTR lpLibFileName) {
    const char *name = (const char *)hal_guest_to_host(lpLibFileName);
    if (name == NULL) {
        return 0;
    }
    if (hal_bridge_strcasecmp(name, "WING32.DLL") == 0 || hal_bridge_strcasecmp(name, "WING32") == 0) {
        return HAL_WING_HMODULE;
    }
    uint32_t slot = hal_win32_load_library(name);
    return slot ? (0x00001100U + slot) : 0;
}

static inline BOOL FreeLibrary(HMODULE hLibModule) {
    if (hLibModule == HAL_WING_HMODULE) {
        return 1;
    }
    if (hLibModule > 0x00001100U) {
        return hal_win32_free_library(hLibModule - 0x00001100U);
    }
    return 1;
}

static inline FARPROC GetProcAddress(HMODULE hModule, LPCSTR lpProcName) {
    if (hModule == HAL_WING_HMODULE) {
        return HAL_WING_PROC_BASE + (lpProcName & 0xFFFFU);
    }
    return 0;
}

static inline HRSRC FindResourceA(HMODULE hModule, LPCSTR lpName, LPCSTR lpType) {
    uint32_t slot = (hModule > 0x00001100U) ? (hModule - 0x00001100U) : hModule;
    return hal_win32_find_resource(slot, lpName & 0xFFFFU, lpType & 0xFFFFU);
}

static inline HGLOBAL LoadResource(HMODULE hModule, HRSRC hResInfo) {
    uint32_t slot = (hModule > 0x00001100U) ? (hModule - 0x00001100U) : hModule;
    return hal_win32_load_resource(slot, hResInfo);
}

static inline LPVOID LockResource(HGLOBAL hResData) {
    if (hResData >= HAL_HEAP_BASE && hResData < HAL_HEAP_BASE + HAL_HEAP_SIZE) {
        return hResData;
    }
    return hal_win32_lock_resource(hResData);
}

static inline BOOL FreeResource(HGLOBAL hResData) {
    (void)hResData;
    return 0;
}

static inline HGLOBAL GlobalAlloc(UINT uFlags, uint32_t dwBytes) {
    (void)uFlags;
    return hal_guest_alloc(dwBytes);
}

static inline LPVOID GlobalLock(HGLOBAL hMem) {
    return hMem;
}

static inline BOOL GlobalUnlock(HGLOBAL hMem) {
    (void)hMem;
    return 0;
}

static inline HGLOBAL GlobalFree(HGLOBAL hMem) {
    hal_guest_free(hMem);
    return 0;
}

static inline HANDLE CreateFileA(LPCSTR lpFileName, DWORD dwDesiredAccess, DWORD dwShareMode,
                                 uint32_t lpSecurityAttributes, DWORD dwCreationDisposition,
                                 DWORD dwFlagsAndAttributes, HANDLE hTemplateFile) {
    (void)dwShareMode;
    (void)lpSecurityAttributes;
    (void)dwFlagsAndAttributes;
    (void)hTemplateFile;
    const char *path = (const char *)hal_guest_to_host(lpFileName);
    if (path == NULL) {
        return 0xFFFFFFFFU;
    }
    const char *mode = "rb";
    if ((dwDesiredAccess & 0x40000000U) != 0) {
        mode = (dwCreationDisposition == 2) ? "wb" : "r+b";
    }
    uint32_t fh = hal_crt_fopen(path, mode);
    if (fh == 0 && (dwDesiredAccess & 0x40000000U) != 0) {
        fh = hal_crt_fopen(path, "wb");
    }
    return fh ? fh : 0xFFFFFFFFU;
}

static inline BOOL ReadFile(HANDLE hFile, LPVOID lpBuffer, DWORD nNumberOfBytesToRead,
                            uint32_t lpNumberOfBytesRead, uint32_t lpOverlapped) {
    (void)lpOverlapped;
    if (hFile == 0 || hFile == 0xFFFFFFFFU) {
        return 0;
    }
    uint32_t got = hal_crt_fread(lpBuffer, 1, nNumberOfBytesToRead, hFile);
    if (lpNumberOfBytesRead != 0) {
        G_U32(lpNumberOfBytesRead) = got;
    }
    return 1;
}

static inline DWORD SetFilePointer(HANDLE hFile, LONG lDistanceToMove, uint32_t lpDistanceToMoveHigh,
                                   DWORD dwMoveMethod) {
    (void)lpDistanceToMoveHigh;
    if (hFile == 0 || hFile == 0xFFFFFFFFU) {
        return 0xFFFFFFFFU;
    }
    if (hal_crt_fseek(hFile, lDistanceToMove, (int32_t)dwMoveMethod) != 0) {
        return 0xFFFFFFFFU;
    }
    return (DWORD)lDistanceToMove;
}

static inline BOOL CloseHandle(HANDLE hObject) {
    if (hObject != 0 && hObject != 0xFFFFFFFFU) {
        hal_crt_fclose(hObject);
    }
    return 1;
}

static inline ATOM RegisterClassExA(uint32_t lpWndClassEx) {
    WNDCLASSEXA *wc = (WNDCLASSEXA *)hal_guest_to_host(lpWndClassEx);
    if (wc != NULL) {
        hal_set_wndproc(wc->lpfnWndProc);
    }
    return 1;
}

static inline BOOL UnregisterClassA(LPCSTR lpClassName, HINSTANCE hInstance) {
    (void)lpClassName;
    (void)hInstance;
    return 1;
}

static inline HWND CreateWindowExA(DWORD dwExStyle, LPCSTR lpClassName, LPCSTR lpWindowName,
                                   DWORD dwStyle, int32_t pos_x, int32_t pos_y,
                                   int32_t width, int32_t height, HWND hWndParent,
                                   HMENU hMenu, HINSTANCE hInstance, LPVOID lpParam) {
    (void)dwExStyle;
    (void)lpClassName;
    (void)lpWindowName;
    (void)dwStyle;
    (void)pos_x;
    (void)pos_y;
    (void)width;
    (void)height;
    (void)hWndParent;
    (void)hMenu;
    (void)hInstance;
    (void)lpParam;
    return HAL_MAIN_HWND;
}

static inline BOOL DestroyWindow(HWND hWnd) { (void)hWnd; return 1; }
static inline BOOL ShowWindow(HWND hWnd, int32_t nCmdShow) { (void)hWnd; (void)nCmdShow; return 1; }
static inline BOOL UpdateWindow(HWND hWnd) { (void)hWnd; return 1; }
static inline BOOL InvalidateRect(HWND hWnd, LPRECT lpRect, BOOL bErase) { (void)hWnd; (void)lpRect; (void)bErase; return 1; }
static inline BOOL SetWindowPos(HWND hWnd, HWND hWndAfter, int32_t pos_x, int32_t pos_y, int32_t cx, int32_t cy, UINT uFlags) {
    (void)hWnd; (void)hWndAfter; (void)pos_x; (void)pos_y; (void)cx; (void)cy; (void)uFlags;
    return 1;
}
static inline HWND FindWindowA(LPCSTR lpClassName, LPCSTR lpWindowName) { (void)lpClassName; (void)lpWindowName; return 0; }
static inline HWND GetDesktopWindow(void) { return HAL_MAIN_HWND; }
static inline BOOL IsIconic(HWND hWnd) { (void)hWnd; return 0; }
static inline BOOL SetForegroundWindow(HWND hWnd) { (void)hWnd; return 1; }
static inline HWND SetActiveWindow(HWND hWnd) { (void)hWnd; return hWnd; }
static inline BOOL GetWindowRect(HWND hWnd, LPRECT lpRect) {
    (void)hWnd;
    tagRECT *rect = (tagRECT *)hal_guest_to_host(lpRect);
    if (rect != NULL) {
        rect->left = 0;
        rect->top = 0;
        rect->right = HAL_SCREEN_WIDTH;
        rect->bottom = HAL_SCREEN_HEIGHT;
    }
    return 1;
}

static inline BOOL SetRect(LPRECT lpRect, int32_t left, int32_t top, int32_t right, int32_t bottom) {
    tagRECT *rect = (tagRECT *)hal_guest_to_host(lpRect);
    if (rect != NULL) {
        rect->left = left;
        rect->top = top;
        rect->right = right;
        rect->bottom = bottom;
    }
    return 1;
}

static inline BOOL IntersectRect(LPRECT lpDst, LPRECT lpSrc1, LPRECT lpSrc2) {
    tagRECT *dst = (tagRECT *)hal_guest_to_host(lpDst);
    tagRECT *src1 = (tagRECT *)hal_guest_to_host(lpSrc1);
    tagRECT *src2 = (tagRECT *)hal_guest_to_host(lpSrc2);
    if (dst == NULL || src1 == NULL || src2 == NULL) {
        return 0;
    }
    int32_t left = src1->left > src2->left ? src1->left : src2->left;
    int32_t top = src1->top > src2->top ? src1->top : src2->top;
    int32_t right = src1->right < src2->right ? src1->right : src2->right;
    int32_t bottom = src1->bottom < src2->bottom ? src1->bottom : src2->bottom;
    if (left < right && top < bottom) {
        dst->left = left;
        dst->top = top;
        dst->right = right;
        dst->bottom = bottom;
        return 1;
    }
    dst->left = 0;
    dst->top = 0;
    dst->right = 0;
    dst->bottom = 0;
    return 0;
}

static inline BOOL PeekMessageA(LPMSG lpMsg, HWND hWnd, UINT wMin, UINT wMax, UINT wRemove) {
    return (BOOL)hal_win32_peek_message(lpMsg, hWnd, wMin, wMax, wRemove);
}

static inline BOOL TranslateMessage(LPMSG lpMsg) {
    (void)lpMsg;
    return 1;
}

static inline LRESULT DispatchMessageA(LPMSG lpMsg) {
    tagMSG *msg = (tagMSG *)hal_guest_to_host(lpMsg);
    uint32_t wndproc = hal_get_wndproc();
    if (msg != NULL && wndproc != 0) {
        return (LRESULT)rr32_call_indirect_4(wndproc, msg->hwnd, msg->message, msg->wParam, (uint32_t)msg->lParam);
    }
    return 0;
}

static inline LRESULT DefWindowProcA(HWND hWnd, UINT Msg, WPARAM wParam, LPARAM lParam) {
    (void)hWnd; (void)Msg; (void)wParam; (void)lParam;
    return 0;
}

static inline BOOL PostMessageA(HWND hWnd, UINT Msg, WPARAM wParam, LPARAM lParam) {
    (void)hWnd; (void)wParam; (void)lParam;
    if (Msg == HAL_WM_QUIT) {
        hal_request_quit();
    }
    return 1;
}

static inline void PostQuitMessage(int32_t nExitCode) {
    (void)nExitCode;
    hal_request_quit();
}

static inline HDC GetDC(HWND hWnd) { (void)hWnd; return HAL_MAIN_HDC; }
static inline int32_t ReleaseDC(HWND hWnd, HDC hDC) { (void)hWnd; (void)hDC; return 1; }
static inline HDC BeginPaint(HWND hWnd, LPPAINTSTRUCT lpPaint) {
    (void)hWnd;
    tagPAINTSTRUCT *ps = (tagPAINTSTRUCT *)hal_guest_to_host(lpPaint);
    if (ps != NULL) {
        memset(ps, 0, sizeof(*ps));
        ps->hdc = HAL_MAIN_HDC;
        ps->rcPaint.right = HAL_SCREEN_WIDTH;
        ps->rcPaint.bottom = HAL_SCREEN_HEIGHT;
    }
    return HAL_MAIN_HDC;
}
static inline BOOL EndPaint(HWND hWnd, LPPAINTSTRUCT lpPaint) { (void)hWnd; (void)lpPaint; return 1; }
static inline BOOL FillRect(HDC hDC, LPRECT lpRect, HBRUSH hbr) { (void)hDC; (void)lpRect; (void)hbr; return 1; }
static inline HGDIOBJ GetStockObject(int32_t obj_idx) { (void)obj_idx; return 1; }
static inline HGDIOBJ SelectObject(HDC hDC, HGDIOBJ hObj) { (void)hDC; return hObj; }
static inline BOOL DeleteObject(HGDIOBJ hObj) { (void)hObj; return 1; }
static inline BOOL DeleteDC(HDC hDC) { (void)hDC; return 1; }

static inline HPALETTE CreatePalette(uint32_t lpLogPal) {
    uint8_t *raw = (uint8_t *)hal_guest_to_host(lpLogPal);
    if (raw != NULL) {
        uint16_t count = (uint16_t)raw[2] | ((uint16_t)raw[3] << 8);
        hal_set_palette_entries(0, count, lpLogPal + 4);
    }
    return HAL_MAIN_HPAL;
}

static inline HPALETTE SelectPalette(HDC hDC, HPALETTE hPal, BOOL bForceBkgd) {
    (void)hDC; (void)bForceBkgd;
    return hPal ? hPal : HAL_MAIN_HPAL;
}

static inline UINT RealizePalette(HDC hDC) { (void)hDC; return 236; }

static inline UINT SetPaletteEntries(HPALETTE hPal, UINT iStart, UINT cEntries, LPPALETTEENTRY lpPe) {
    (void)hPal;
    hal_set_palette_entries(iStart, cEntries, lpPe);
    return cEntries;
}

static inline UINT GetSystemPaletteEntries(HDC hDC, UINT iStart, UINT cEntries, LPPALETTEENTRY lpPe) {
    (void)hDC;
    uint8_t *out = (uint8_t *)hal_guest_to_host(lpPe);
    const uint32_t *pal = hal_get_palette_rgba();
    if (out != NULL) {
        for (uint32_t ii = 0; ii < cEntries && (iStart + ii) < 256; ii++) {
            uint32_t rgba = pal[iStart + ii];
            out[ii * 4 + 0] = (uint8_t)(rgba & 0xFFU);
            out[ii * 4 + 1] = (uint8_t)((rgba >> 8) & 0xFFU);
            out[ii * 4 + 2] = (uint8_t)((rgba >> 16) & 0xFFU);
            out[ii * 4 + 3] = 0;
        }
    }
    return cEntries;
}

static inline UINT GetSystemPaletteUse(HDC hDC) { (void)hDC; return 1; }

static inline int32_t GetDeviceCaps(HDC hDC, int32_t index) {
    (void)hDC;
    if (index == 12) return 8;
    if (index == 14) return 1;
    if (index == 38) return 0x0100;
    if (index == 104) return 256;
    if (index == 106) return 20;
    return 0;
}

static inline int32_t GetSystemMetrics(int32_t nIndex) {
    if (nIndex == 0) return HAL_SCREEN_WIDTH;
    if (nIndex == 1) return HAL_SCREEN_HEIGHT;
    return 0;
}

static inline HICON LoadIconA(HINSTANCE hInst, LPCSTR lpIconName) { (void)hInst; (void)lpIconName; return 1; }
static inline HCURSOR LoadCursorA(HINSTANCE hInst, LPCSTR lpCursorName) { (void)hInst; (void)lpCursorName; return 1; }
static inline HCURSOR SetCursor(HCURSOR hCursor) { return hCursor; }
static inline BOOL GetCursorPos(LPPOINT lpPoint) {
    tagPOINT *pt = (tagPOINT *)hal_guest_to_host(lpPoint);
    if (pt != NULL) {
        int32_t cx = 0;
        int32_t cy = 0;
        hal_get_cursor_pos(&cx, &cy);
        pt->x = cx;
        pt->y = cy;
    }
    return 1;
}
static inline BOOL ScreenToClient(HWND hWnd, LPPOINT lpPoint) { (void)hWnd; (void)lpPoint; return 1; }
static inline int16_t GetAsyncKeyState(int32_t vKey) { (void)vKey; return 0; }

static inline HMENU CreateMenu(void) { return 1; }
static inline BOOL DestroyMenu(HMENU hMenu) { (void)hMenu; return 1; }
static inline BOOL SetMenu(HWND hWnd, HMENU hMenu) { (void)hWnd; (void)hMenu; return 1; }
static inline BOOL DrawMenuBar(HWND hWnd) { (void)hWnd; return 1; }
static inline HMENU GetSystemMenu(HWND hWnd, BOOL bRevert) { (void)hWnd; (void)bRevert; return 1; }
static inline BOOL DeleteMenu(HMENU hMenu, UINT uPos, UINT uFlags) { (void)hMenu; (void)uPos; (void)uFlags; return 1; }
static inline BOOL EnableMenuItem(HMENU hMenu, UINT uId, UINT uEnable) { (void)hMenu; (void)uId; (void)uEnable; return 0; }
static inline BOOL InsertMenuA(HMENU hMenu, UINT uPos, UINT uFlags, uint32_t uIdNew, LPCSTR lpNew) {
    (void)hMenu; (void)uPos; (void)uFlags; (void)uIdNew; (void)lpNew;
    return 1;
}

static inline int32_t MessageBoxA(HWND hWnd, LPCSTR lpText, LPCSTR lpCaption, UINT uType) {
    (void)hWnd; (void)lpText; (void)lpCaption; (void)uType;
    return 1;
}
static inline int32_t DialogBoxParamA(HINSTANCE hInst, LPCSTR lpTmpl, HWND hParent, uint32_t lpFunc, LPARAM dwInit) {
    (void)hInst; (void)lpTmpl; (void)hParent; (void)lpFunc; (void)dwInit;
    return 0;
}
static inline BOOL EndDialog(HWND hDlg, int32_t nResult) { (void)hDlg; (void)nResult; return 1; }
static inline UINT GetDlgItemTextA(HWND hDlg, int32_t nId, LPSTR lpStr, int32_t nMax) {
    (void)hDlg; (void)nId; (void)lpStr; (void)nMax;
    return 0;
}
static inline BOOL SetDlgItemTextA(HWND hDlg, int32_t nId, LPCSTR lpStr) {
    (void)hDlg; (void)nId; (void)lpStr;
    return 1;
}

static inline HMODULE GetModuleHandleA(LPCSTR lpModuleName) { (void)lpModuleName; return 0x00400000U; }
static inline UINT SetErrorMode(UINT uMode) { return uMode; }
static inline DWORD GetVersion(void) { return 0xC0000004U; }
static inline BOOL GetVersionExA(LPOSVERSIONINFOA lpVersionInfo) {
    _OSVERSIONINFOA *info = (_OSVERSIONINFOA *)hal_guest_to_host(lpVersionInfo);
    if (info != NULL) {
        info->dwMajorVersion = 4;
        info->dwMinorVersion = 0;
        info->dwBuildNumber = 950;
        info->dwPlatformId = 1;
        info->szCSDVersion[0] = '\0';
    }
    return 1;
}
static inline UINT GetDriveTypeA(LPCSTR lpRootPathName) { (void)lpRootPathName; return 5; }
static inline UINT GetWindowsDirectoryA(LPSTR lpBuffer, UINT uSize) {
    char *dst = (char *)hal_guest_to_host(lpBuffer);
    if (dst != NULL && uSize > 2) {
        dst[0] = '.';
        dst[1] = '\0';
        return 1;
    }
    return 0;
}
static inline UINT GetPrivateProfileIntA(LPCSTR lpApp, LPCSTR lpKey, int32_t nDefault, LPCSTR lpFile) {
    (void)lpApp; (void)lpFile;
    const char *key = (const char *)hal_guest_to_host(lpKey);
    if (key != NULL && hal_bridge_strcasecmp(key, "Graphics") == 0) {
        return 1U;
    }
    return (UINT)nDefault;
}
static inline DWORD GetPrivateProfileStringA(LPCSTR lpApp, LPCSTR lpKey, LPCSTR lpDefault,
                                             LPSTR lpRet, DWORD nSize, LPCSTR lpFile) {
    (void)lpApp; (void)lpKey; (void)lpFile;
    const char *def_str = (const char *)hal_guest_to_host(lpDefault);
    char *dst = (char *)hal_guest_to_host(lpRet);
    if (dst == NULL || nSize == 0) {
        return 0;
    }
    if (def_str == NULL) {
        dst[0] = '\0';
        return 0;
    }
    size_t len = strlen(def_str);
    if (len >= nSize) {
        len = nSize - 1;
    }
    memcpy(dst, def_str, len);
    dst[len] = '\0';
    return (DWORD)len;
}
static inline BOOL WritePrivateProfileStringA(LPCSTR lpApp, LPCSTR lpKey, LPCSTR lpStr, LPCSTR lpFile) {
    (void)lpApp; (void)lpKey; (void)lpStr; (void)lpFile;
    return 1;
}

static inline DWORD timeGetTime(void) { return hal_get_tick_count(); }
static inline MMRESULT timeBeginPeriod(UINT uPeriod) { (void)uPeriod; return 0; }
static inline MMRESULT timeEndPeriod(UINT uPeriod) { (void)uPeriod; return 0; }
static inline MMRESULT timeGetDevCaps(uint32_t ptc, UINT cbtc) {
    (void)cbtc;
    uint32_t *caps = (uint32_t *)hal_guest_to_host(ptc);
    if (caps != NULL) {
        caps[0] = 1;
        caps[1] = 1000;
    }
    return 0;
}
static inline MMRESULT timeKillEvent(UINT uTimerID) { (void)uTimerID; return 0; }

static inline UINT waveOutGetNumDevs(void) { return 1; }
static inline MMRESULT waveOutOpen(uint32_t phwo, UINT uDeviceID, LPCWAVEFORMATEX pwfx,
                                   DWORD dwCallback, DWORD dwInstance, DWORD fdwOpen) {
    return hal_win32_wave_out_open(phwo, uDeviceID, pwfx, dwCallback, dwInstance, fdwOpen);
}
static inline MMRESULT waveOutPrepareHeader(HWAVEOUT hwo, LPWAVEHDR pwh, UINT cbwh) {
    return hal_win32_wave_out_prepare_header(hwo, pwh, cbwh);
}
static inline MMRESULT waveOutWrite(HWAVEOUT hwo, LPWAVEHDR pwh, UINT cbwh) {
    return hal_win32_wave_out_write(hwo, pwh, cbwh);
}
static inline MMRESULT waveOutReset(HWAVEOUT hwo) {
    return hal_win32_wave_out_reset(hwo);
}
static inline MMRESULT waveOutUnprepareHeader(HWAVEOUT hwo, LPWAVEHDR pwh, UINT cbwh) {
    return hal_win32_wave_out_unprepare_header(hwo, pwh, cbwh);
}
static inline MMRESULT waveOutClose(HWAVEOUT hwo) {
    return hal_win32_wave_out_close(hwo);
}
static inline MMRESULT waveOutPause(HWAVEOUT hwo) {
    return hal_win32_wave_out_pause(hwo);
}
static inline MMRESULT waveOutRestart(HWAVEOUT hwo) {
    return hal_win32_wave_out_restart(hwo);
}

static inline uint32_t FUN_0042cb68(uint32_t dst_va, uint32_t src_va, uint32_t byte_len) {
    void *dst = hal_guest_to_host(dst_va);
    const void *src = hal_guest_to_host(src_va);
    if (dst != NULL && src != NULL && byte_len > 0) {
        memcpy(dst, src, byte_len);
    }
    return dst_va;
}

static inline uint32_t FUN_0042cbd8(uint32_t dst_va, uint32_t fill_val, uint32_t byte_len) {
    void *dst = hal_guest_to_host(dst_va);
    if (dst != NULL && byte_len > 0) {
        memset(dst, (int)(fill_val & 0xFFU), byte_len);
    }
    return dst_va;
}

static inline uint32_t FUN_0042cc08(uint32_t dst_va, uint32_t src_va) {
    char *dst = (char *)hal_guest_to_host(dst_va);
    const char *src = (const char *)hal_guest_to_host(src_va);
    if (dst != NULL && src != NULL) {
        strcat(dst, src);
    }
    return dst_va;
}

static inline uint32_t FUN_0042cc44(uint32_t str_va, uint32_t ch_val) {
    const char *str = (const char *)hal_guest_to_host(str_va);
    if (str == NULL) {
        return 0;
    }
    const char *found = strchr(str, (int)(ch_val & 0xFFU));
    if (found == NULL) {
        return 0;
    }
    return str_va + (uint32_t)(found - str);
}

static inline int32_t FUN_0042cc6c(uint32_t lhs_va, uint32_t rhs_va) {
    const char *lhs = (const char *)hal_guest_to_host(lhs_va);
    const char *rhs = (const char *)hal_guest_to_host(rhs_va);
    if (lhs == NULL || rhs == NULL) {
        return 0;
    }
    return (int32_t)strcmp(lhs, rhs);
}

static inline uint32_t FUN_0042cc98(uint32_t dst_va, uint32_t src_va) {
    char *dst = (char *)hal_guest_to_host(dst_va);
    const char *src = (const char *)hal_guest_to_host(src_va);
    if (dst != NULL && src != NULL) {
        strcpy(dst, src);
    }
    return dst_va;
}

static inline int32_t FUN_0042ccc8(uint32_t str_va) {
    const char *str = (const char *)hal_guest_to_host(str_va);
    return str ? (int32_t)strlen(str) : 0;
}

static inline int32_t FUN_0042cce4(uint32_t lhs_va, uint32_t rhs_va, int32_t max_len) {
    const char *lhs = (const char *)hal_guest_to_host(lhs_va);
    const char *rhs = (const char *)hal_guest_to_host(rhs_va);
    if (lhs == NULL || rhs == NULL || max_len <= 0) {
        return 0;
    }
    return (int32_t)strncmp(lhs, rhs, (size_t)max_len);
}

static inline uint32_t FUN_0042eb2c(uint32_t fh) {
    return (uint32_t)hal_crt_fclose(fh);
}

static inline uint32_t FUN_0042ee4c(uint32_t path_va, uint32_t mode_va) {
    const char *path = (const char *)hal_guest_to_host(path_va);
    const char *mode = (const char *)hal_guest_to_host(mode_va);
    return hal_crt_fopen(path, mode);
}

static inline uint32_t FUN_0042f0b8(uint32_t dst_va, uint32_t elem_size, uint32_t count, uint32_t fh) {
    return hal_crt_fread(dst_va, elem_size, count, fh);
}

static inline uint32_t FUN_0042f148(uint32_t fh, int32_t offset, int32_t origin) {
    return (uint32_t)hal_crt_fseek(fh, offset, origin);
}

static inline uint32_t FUN_0042f230(uint32_t src_va, uint32_t elem_size, uint32_t count, uint32_t fh) {
    return hal_crt_fwrite(src_va, elem_size, count, fh);
}

static inline uint32_t FUN_0042f260(uint32_t buf_va, uint32_t buf_len) {
    char *dst = (char *)hal_guest_to_host(buf_va);
    if (dst != NULL && buf_len > 1) {
        dst[0] = '.';
        dst[1] = '\0';
        return buf_va;
    }
    return 0;
}

static inline int32_t FUN_0042f680(uint32_t dst_va, uint32_t fmt_va, ...) {
    char *dst = (char *)hal_guest_to_host(dst_va);
    const char *fmt = (const char *)hal_guest_to_host(fmt_va);
    if (dst == NULL || fmt == NULL) {
        return 0;
    }
    va_list args;
    va_start(args, fmt_va);
    char *out = dst;
    const char *scan = fmt;
    while (*scan != '\0') {
        if (*scan == '%' && scan[1] != '\0') {
            scan++;
            char spec_buf[32];
            size_t spec_len = 0;
            spec_buf[spec_len++] = '%';
            while (*scan != '\0' && strchr("diuxXoscp%", *scan) == NULL && spec_len + 2 < sizeof(spec_buf)) {
                spec_buf[spec_len++] = *scan++;
            }
            char conv = *scan ? *scan++ : '\0';
            spec_buf[spec_len++] = conv;
            spec_buf[spec_len] = '\0';
            if (conv == '%') {
                *out++ = '%';
            } else if (conv == 's') {
                uint32_t str_arg_va = va_arg(args, uint32_t);
                const char *str_arg = (const char *)hal_guest_to_host(str_arg_va);
                out += sprintf(out, spec_buf, str_arg ? str_arg : "");
            } else {
                uint32_t int_arg = va_arg(args, uint32_t);
                out += sprintf(out, spec_buf, int_arg);
            }
        } else {
            *out++ = *scan++;
        }
    }
    *out = '\0';
    va_end(args);
    return (int32_t)(out - dst);
}

static inline uint32_t FUN_0042f6a4(uint32_t dst_va, uint32_t fmt_va, uint32_t arg_va) {
    (void)arg_va;
    return (uint32_t)FUN_0042f680(dst_va, fmt_va);
}

static inline uint32_t FUN_00430b40(uint32_t ch_val) {
    if (ch_val == 0xFFFFFFFFU) {
        return 0xFFFFFFFFU;
    }
    return (uint32_t)tolower((int)(ch_val & 0xFFU));
}

static inline uint32_t FUN_00430b68(uint32_t ch_val) {
    if (ch_val == 0xFFFFFFFFU) {
        return 0xFFFFFFFFU;
    }
    return (uint32_t)toupper((int)(ch_val & 0xFFU));
}

static uint32_t hal_crt_rng_state = 1;

static inline uint32_t FUN_00430d84(uint32_t seed) {
    hal_crt_rng_state = seed;
    return 0;
}

static inline uint32_t FUN_00430db4(void) {
    hal_crt_rng_state = hal_crt_rng_state * 0x015A4E35U + 1U;
    return (hal_crt_rng_state >> 16) & 0x7FFFU;
}

static inline uint32_t FUN_00430f38(uint32_t ptr_va) {
    hal_guest_free(ptr_va);
    return 0;
}

static inline uint32_t FUN_00431074(uint32_t byte_len) {
    return hal_guest_alloc(byte_len);
}

static inline uint32_t FUN_00431440(uint32_t fn_va) {
    (void)fn_va;
    return 0;
}

static inline uint32_t FUN_004314c8(uint32_t code_val) {
    (void)code_val;
    hal_request_quit();
    return 0;
}

static inline uint32_t FUN_00431f90(uint32_t out_va) {
    uint32_t now_sec = (uint32_t)time(NULL);
    if (out_va != 0) {
        G_U32(out_va) = now_sec;
    }
    return now_sec;
}

static inline uint32_t FUN_0042e823(uint32_t arg_1) { (void)arg_1; return 0; }
static inline void FUN_00431988(void) {}
static inline uint32_t __GetExceptDLLinfo(uint32_t arg_1) { (void)arg_1; return 0; }

#endif
