#include "hal.h"

#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define HAL_MAX_DLLS 32
#define HAL_MAX_RESOURCES 4096
#define HAL_MAX_EVENTS 256
#define HAL_MAX_FILES 48
#define HAL_FB_GUEST_VA (HAL_HEAP_BASE + 0x00001000U)
#define HAL_ALLOC_START (HAL_HEAP_BASE + 0x00100000U)
#define HAL_SPIN_POLL_BUDGET 1024U
#define HAL_WHDR_FLAGS_OFFSET 16U
#define HAL_WHDR_DONE 1U

typedef struct NeResEntry {
    uint16_t res_type;
    uint16_t res_id;
    uint32_t file_offset;
    uint32_t byte_len;
    uint32_t guest_va;
} NeResEntry;

typedef struct HalDllSlot {
    int in_use;
    char name[64];
    uint8_t *raw_bytes;
    uint32_t raw_len;
    NeResEntry *entries;
    uint32_t entry_count;
} HalDllSlot;

static uint8_t hal_image_ram[HAL_IMAGE_SIZE];
static uint8_t hal_stack_ram[HAL_STACK_SIZE];
static uint32_t hal_stack_cursor = HAL_STACK_BASE;
static uint8_t hal_heap_ram[HAL_HEAP_SIZE];
static uint32_t hal_heap_cursor = HAL_ALLOC_START;
static uint32_t hal_wndproc_va = 0;
static uint32_t hal_last_res_id = 0;

static uint32_t hal_palette[256];
static int hal_fb_dirty = 0;
static uint32_t hal_clock_ms = 0;
static HalClockFn hal_clock_fn = NULL;
static void *hal_clock_ctx = NULL;
static uint32_t hal_clock_base_ms = 0;
static uint32_t hal_spin_polls = 0;
static int hal_quit_flag = 0;

static char hal_data_dir[512];
static char hal_save_dir[512];

static HalDllSlot hal_dlls[HAL_MAX_DLLS];
static HalMsg hal_event_queue[HAL_MAX_EVENTS];
static uint32_t hal_event_head = 0;
static uint32_t hal_event_tail = 0;
static int32_t hal_cursor_x = 0;
static int32_t hal_cursor_y = 0;

static HalAudioCallbacks hal_audio_cb = {0, 0, 0};
static int hal_wave_open = 0;
static int hal_wave_pending = 0;
static uint32_t hal_wave_whdr_va = 0;
static uint32_t hal_wave_status_va = 0;
static uint32_t hal_wave_end_ms = 0;
static uint32_t hal_audio_play_count = 0;
static uint32_t hal_audio_last_len = 0;

typedef struct HalFileSlot {
    int in_use;
    FILE *fp;
    const uint8_t *mem_buf;
    uint32_t mem_len;
    uint32_t mem_pos;
} HalFileSlot;

static HalFileSlot hal_open_files[HAL_MAX_FILES];

static const uint8_t HAL_WIN_STATIC_LOW[10][3] = {
    {0, 0, 0}, {128, 0, 0}, {0, 128, 0}, {128, 128, 0}, {0, 0, 128},
    {128, 0, 128}, {0, 128, 128}, {192, 192, 192}, {192, 220, 192}, {166, 202, 240}
};

static const uint8_t HAL_WIN_STATIC_HIGH[10][3] = {
    {255, 251, 240}, {160, 160, 164}, {128, 128, 128}, {255, 0, 0}, {0, 255, 0},
    {255, 255, 0}, {0, 0, 255}, {255, 0, 255}, {0, 255, 255}, {255, 255, 255}
};

static uint32_t pack_rgba(uint8_t red, uint8_t green, uint8_t blue, uint8_t alpha) {
    return ((uint32_t)red) | ((uint32_t)green << 8) | ((uint32_t)blue << 16) | ((uint32_t)alpha << 24);
}

static uint16_t read_u16_le(const uint8_t *buf, uint32_t off) {
    return (uint16_t)buf[off] | ((uint16_t)buf[off + 1] << 8);
}

static uint32_t read_u32_le(const uint8_t *buf, uint32_t off) {
    return (uint32_t)buf[off] | ((uint32_t)buf[off + 1] << 8) |
           ((uint32_t)buf[off + 2] << 16) | ((uint32_t)buf[off + 3] << 24);
}

static void str_to_upper_basename(const char *src, char *dst, size_t dst_cap) {
    const char *base = src;
    for (const char *scan = src; *scan != '\0'; scan++) {
        if (*scan == '/' || *scan == '\\') {
            base = scan + 1;
        }
    }
    size_t idx = 0;
    while (base[idx] != '\0' && idx + 1 < dst_cap) {
        dst[idx] = (char)toupper((unsigned char)base[idx]);
        idx++;
    }
    dst[idx] = '\0';
}

static void init_static_palette(void) {
    for (uint32_t ii = 0; ii < 256; ii++) {
        hal_palette[ii] = pack_rgba((uint8_t)ii, (uint8_t)ii, (uint8_t)ii, 255);
    }
    for (uint32_t ii = 0; ii < 10; ii++) {
        hal_palette[ii] = pack_rgba(
            HAL_WIN_STATIC_LOW[ii][0],
            HAL_WIN_STATIC_LOW[ii][1],
            HAL_WIN_STATIC_LOW[ii][2],
            255
        );
        hal_palette[246 + ii] = pack_rgba(
            HAL_WIN_STATIC_HIGH[ii][0],
            HAL_WIN_STATIC_HIGH[ii][1],
            HAL_WIN_STATIC_HIGH[ii][2],
            255
        );
    }
}

static void parse_ne_table(HalDllSlot *slot) {
    if (slot->raw_len < 64) {
        return;
    }
    if (slot->raw_bytes[0] != 'M' || slot->raw_bytes[1] != 'Z') {
        return;
    }
    uint32_t ne_off = read_u32_le(slot->raw_bytes, 0x3C);
    if (ne_off + 0x26 > slot->raw_len) {
        return;
    }
    if (slot->raw_bytes[ne_off] != 'N' || slot->raw_bytes[ne_off + 1] != 'E') {
        return;
    }
    uint16_t rsrc_rel = read_u16_le(slot->raw_bytes, ne_off + 0x24);
    uint32_t rsrc_off = ne_off + rsrc_rel;
    if (rsrc_off + 2 > slot->raw_len) {
        return;
    }
    uint16_t align_shift = read_u16_le(slot->raw_bytes, rsrc_off);
    uint32_t cursor = rsrc_off + 2;

    uint32_t capacity = 256;
    slot->entries = (NeResEntry *)calloc(capacity, sizeof(NeResEntry));
    slot->entry_count = 0;

    while (cursor + 8 <= slot->raw_len) {
        uint16_t raw_type = read_u16_le(slot->raw_bytes, cursor);
        if (raw_type == 0) {
            break;
        }
        uint16_t count = read_u16_le(slot->raw_bytes, cursor + 2);
        cursor += 8;
        uint16_t type_id = (raw_type & 0x8000U) ? (raw_type & 0x7FFFU) : raw_type;
        for (uint16_t ii = 0; ii < count && cursor + 12 <= slot->raw_len; ii++) {
            uint16_t file_units = read_u16_le(slot->raw_bytes, cursor);
            uint16_t len_units = read_u16_le(slot->raw_bytes, cursor + 2);
            uint16_t raw_id = read_u16_le(slot->raw_bytes, cursor + 6);
            cursor += 12;
            uint16_t res_id = (raw_id & 0x8000U) ? (raw_id & 0x7FFFU) : raw_id;
            uint32_t byte_off = ((uint32_t)file_units) << align_shift;
            uint32_t byte_len = ((uint32_t)len_units) << align_shift;
            if (byte_off + byte_len > slot->raw_len) {
                continue;
            }
            if (slot->entry_count >= capacity) {
                capacity *= 2;
                slot->entries = (NeResEntry *)realloc(slot->entries, capacity * sizeof(NeResEntry));
            }
            NeResEntry *item = &slot->entries[slot->entry_count++];
            item->res_type = type_id;
            item->res_id = res_id;
            item->file_offset = byte_off;
            item->byte_len = byte_len;
            item->guest_va = 0;
        }
    }
}

void hal_init(void) {
    memset(hal_image_ram, 0, sizeof(hal_image_ram));
    memset(hal_stack_ram, 0, sizeof(hal_stack_ram));
    hal_stack_cursor = HAL_STACK_BASE;
    memset(hal_heap_ram, 0, sizeof(hal_heap_ram));
    hal_heap_cursor = HAL_ALLOC_START;
    hal_wndproc_va = 0;
    hal_last_res_id = 0;
    init_static_palette();
    hal_fb_dirty = 1;
    hal_clock_ms = 0;
    hal_clock_fn = NULL;
    hal_clock_ctx = NULL;
    hal_clock_base_ms = 0;
    hal_spin_polls = 0;
    hal_quit_flag = 0;
    hal_event_head = 0;
    hal_event_tail = 0;
    hal_cursor_x = 0;
    hal_cursor_y = 0;
    hal_wave_open = 0;
    hal_wave_pending = 0;
    hal_wave_whdr_va = 0;
    hal_wave_status_va = 0;
    hal_wave_end_ms = 0;
    hal_audio_play_count = 0;
    hal_audio_last_len = 0;
    memset(hal_dlls, 0, sizeof(hal_dlls));
    memset(hal_open_files, 0, sizeof(hal_open_files));
}

void hal_shutdown(void) {
    for (uint32_t ii = 0; ii < HAL_MAX_DLLS; ii++) {
        if (hal_dlls[ii].in_use) {
            free(hal_dlls[ii].raw_bytes);
            free(hal_dlls[ii].entries);
            hal_dlls[ii].in_use = 0;
            hal_dlls[ii].raw_bytes = NULL;
            hal_dlls[ii].entries = NULL;
        }
    }
    for (uint32_t ii = 0; ii < HAL_MAX_FILES; ii++) {
        if (hal_open_files[ii].in_use && hal_open_files[ii].fp != NULL) {
            fclose(hal_open_files[ii].fp);
        }
        memset(&hal_open_files[ii], 0, sizeof(hal_open_files[ii]));
    }
}

void hal_set_data_dir(const char *dir_path) {
    snprintf(hal_data_dir, sizeof(hal_data_dir), "%s", dir_path ? dir_path : "");
}

void hal_set_save_dir(const char *dir_path) {
    snprintf(hal_save_dir, sizeof(hal_save_dir), "%s", dir_path ? dir_path : "");
}

void hal_set_audio_callbacks(const HalAudioCallbacks *callbacks) {
    if (callbacks != NULL) {
        hal_audio_cb = *callbacks;
    } else {
        memset(&hal_audio_cb, 0, sizeof(hal_audio_cb));
    }
}

int hal_register_dll_bytes(const char *dll_name, const uint8_t *bytes, uint32_t byte_len) {
    char upper_name[64];
    str_to_upper_basename(dll_name, upper_name, sizeof(upper_name));
    for (uint32_t ii = 0; ii < HAL_MAX_DLLS; ii++) {
        if (hal_dlls[ii].in_use && strcmp(hal_dlls[ii].name, upper_name) == 0) {
            return (int)(ii + 1);
        }
    }
    for (uint32_t ii = 0; ii < HAL_MAX_DLLS; ii++) {
        if (!hal_dlls[ii].in_use) {
            HalDllSlot *slot = &hal_dlls[ii];
            memset(slot, 0, sizeof(*slot));
            slot->in_use = 1;
            snprintf(slot->name, sizeof(slot->name), "%s", upper_name);
            slot->raw_bytes = (uint8_t *)malloc(byte_len);
            if (slot->raw_bytes == NULL) {
                slot->in_use = 0;
                return 0;
            }
            memcpy(slot->raw_bytes, bytes, byte_len);
            slot->raw_len = byte_len;
            parse_ne_table(slot);
            return (int)(ii + 1);
        }
    }
    return 0;
}

void hal_load_pe_section(uint32_t virtual_addr, const uint8_t *bytes, uint32_t byte_len) {
    if (virtual_addr < HAL_IMAGE_BASE) {
        return;
    }
    uint32_t offset = virtual_addr - HAL_IMAGE_BASE;
    if (offset + byte_len > HAL_IMAGE_SIZE) {
        return;
    }
    memcpy(hal_image_ram + offset, bytes, byte_len);
}

static void hal_wave_status_observed(void);

void *hal_guest_to_host(uint32_t guest_va) {
    if (hal_wave_pending && guest_va - hal_wave_status_va < 4U) {
        hal_wave_status_observed();
    }
    if (guest_va >= HAL_IMAGE_BASE && guest_va < HAL_IMAGE_BASE + HAL_IMAGE_SIZE) {
        return hal_image_ram + (guest_va - HAL_IMAGE_BASE);
    }
    if (guest_va >= HAL_STACK_BASE && guest_va < HAL_STACK_BASE + HAL_STACK_SIZE) {
        return hal_stack_ram + (guest_va - HAL_STACK_BASE);
    }
    if (guest_va >= HAL_HEAP_BASE && guest_va < HAL_HEAP_BASE + HAL_HEAP_SIZE) {
        return hal_heap_ram + (guest_va - HAL_HEAP_BASE);
    }
    return NULL;
}

uint32_t hal_stack_save(void) {
    return hal_stack_cursor;
}

uint32_t hal_stack_alloc(uint32_t byte_len) {
    uint32_t aligned_len = (byte_len + 15U) & ~15U;
    if (aligned_len == 0) {
        aligned_len = 16U;
    }
    if ((hal_stack_cursor - HAL_STACK_BASE) + aligned_len > HAL_STACK_SIZE) {
        return 0;
    }
    uint32_t ptr_va = hal_stack_cursor;
    hal_stack_cursor += aligned_len;
    memset(hal_stack_ram + (ptr_va - HAL_STACK_BASE), 0, aligned_len);
    return ptr_va;
}

void hal_stack_restore(uint32_t saved_sp) {
    if (saved_sp >= HAL_STACK_BASE && saved_sp <= HAL_STACK_BASE + HAL_STACK_SIZE) {
        hal_stack_cursor = saved_sp;
    }
}

void hal_set_wndproc(uint32_t wndproc_va) {
    hal_wndproc_va = wndproc_va;
}

uint32_t hal_get_wndproc(void) {
    return hal_wndproc_va;
}

void hal_set_palette_entries(uint32_t start_idx, uint32_t count, uint32_t pal_entries_va) {
    const uint8_t *entries = (const uint8_t *)hal_guest_to_host(pal_entries_va);
    if (entries == NULL) {
        return;
    }
    for (uint32_t ii = 0; ii < count; ii++) {
        uint32_t idx = start_idx + ii;
        if (idx >= 256) {
            break;
        }
        uint8_t red = entries[ii * 4 + 0];
        uint8_t green = entries[ii * 4 + 1];
        uint8_t blue = entries[ii * 4 + 2];
        hal_palette[idx] = pack_rgba(red, green, blue, 255);
    }
    hal_fb_dirty = 1;
}

void hal_present_from_guest(uint32_t src_va, int32_t width, int32_t height, int32_t stride) {
    const uint8_t *src = (const uint8_t *)hal_guest_to_host(src_va);
    uint8_t *dst = (uint8_t *)hal_guest_to_host(HAL_FB_GUEST_VA);
    if (src == NULL || dst == NULL || width <= 0 || height <= 0 || stride <= 0) {
        return;
    }
    int32_t copy_w = width < HAL_SCREEN_WIDTH ? width : HAL_SCREEN_WIDTH;
    int32_t copy_h = height < HAL_SCREEN_HEIGHT ? height : HAL_SCREEN_HEIGHT;
    for (int32_t yy = 0; yy < copy_h; yy++) {
        int32_t src_row = (height - 1) - yy;
        memcpy(dst + yy * HAL_SCREEN_WIDTH, src + src_row * stride, (size_t)copy_w);
    }
    hal_fb_dirty = 1;
}

uint32_t hal_get_last_resource_id(void) {
    return hal_last_res_id;
}

uint32_t hal_guest_alloc(uint32_t byte_len) {
    uint32_t aligned_len = (byte_len + 15U) & ~15U;
    if (aligned_len == 0) {
        aligned_len = 16U;
    }
    if ((hal_heap_cursor - HAL_HEAP_BASE) + aligned_len > HAL_HEAP_SIZE) {
        return 0;
    }
    uint32_t ptr_va = hal_heap_cursor;
    hal_heap_cursor += aligned_len;
    memset(hal_guest_to_host(ptr_va), 0, aligned_len);
    return ptr_va;
}

void hal_guest_free(uint32_t guest_va) {
    (void)guest_va;
}

void hal_set_clock_source(HalClockFn clock_fn, void *user_ctx) {
    if (clock_fn != NULL) {
        hal_clock_base_ms = clock_fn(user_ctx) - hal_clock_ms;
    } else if (hal_clock_fn != NULL) {
        hal_clock_ms = hal_clock_fn(hal_clock_ctx) - hal_clock_base_ms;
    }
    hal_clock_fn = clock_fn;
    hal_clock_ctx = user_ctx;
}

static uint32_t hal_now_ms(void) {
    if (hal_clock_fn != NULL) {
        return hal_clock_fn(hal_clock_ctx) - hal_clock_base_ms;
    }
    return hal_clock_ms;
}

static void hal_note_guest_poll(uint32_t wake_ms) {
    if (hal_clock_fn != NULL) {
        return;
    }
    hal_spin_polls++;
    if (hal_spin_polls > HAL_SPIN_POLL_BUDGET && (int32_t)(wake_ms - hal_clock_ms) > 0) {
        hal_clock_ms = wake_ms;
    }
}

static void hal_write_whdr_flags(uint32_t set_bits, uint32_t clear_bits) {
    uint8_t *whdr = (uint8_t *)hal_guest_to_host(hal_wave_whdr_va);
    if (whdr == NULL) {
        return;
    }
    uint32_t flags = (read_u32_le(whdr, HAL_WHDR_FLAGS_OFFSET) & ~clear_bits) | set_bits;
    whdr[HAL_WHDR_FLAGS_OFFSET + 0] = (uint8_t)(flags & 0xFFU);
    whdr[HAL_WHDR_FLAGS_OFFSET + 1] = (uint8_t)((flags >> 8) & 0xFFU);
    whdr[HAL_WHDR_FLAGS_OFFSET + 2] = (uint8_t)((flags >> 16) & 0xFFU);
    whdr[HAL_WHDR_FLAGS_OFFSET + 3] = (uint8_t)((flags >> 24) & 0xFFU);
}

static void hal_wave_complete(void) {
    if (!hal_wave_pending) {
        return;
    }
    hal_wave_pending = 0;
    hal_wave_status_va = 0;
    hal_write_whdr_flags(HAL_WHDR_DONE, 0U);
}

static void hal_wave_update(void) {
    if (hal_wave_pending && (int32_t)(hal_now_ms() - hal_wave_end_ms) >= 0) {
        hal_wave_complete();
    }
}

static void hal_wave_status_observed(void) {
    hal_note_guest_poll(hal_wave_end_ms);
    hal_wave_update();
}

void hal_advance_time(uint32_t delta_ms) {
    hal_clock_ms += delta_ms;
    hal_spin_polls = 0;
    hal_wave_update();
}

uint32_t hal_get_tick_count(void) {
    hal_note_guest_poll(hal_clock_ms + 1U);
    hal_wave_update();
    return hal_now_ms();
}

static void push_msg(uint32_t msg_id, uint32_t wparam, uint32_t lparam, int32_t pt_x, int32_t pt_y) {
    uint32_t next_tail = (hal_event_tail + 1U) % HAL_MAX_EVENTS;
    if (next_tail == hal_event_head) {
        return;
    }
    HalMsg *slot = &hal_event_queue[hal_event_tail];
    slot->hwnd = 1;
    slot->message = msg_id;
    slot->wparam = wparam;
    slot->lparam = lparam;
    slot->time_ms = hal_now_ms();
    slot->pt_x = pt_x;
    slot->pt_y = pt_y;
    hal_event_tail = next_tail;
}

void hal_push_mouse_move(int32_t pos_x, int32_t pos_y) {
    hal_cursor_x = pos_x;
    hal_cursor_y = pos_y;
    uint32_t lparam = ((uint32_t)(pos_x & 0xFFFF)) | (((uint32_t)(pos_y & 0xFFFF)) << 16);
    push_msg(HAL_WM_MOUSEMOVE, 0, lparam, pos_x, pos_y);
}

void hal_push_mouse_button(int32_t pos_x, int32_t pos_y, int pressed) {
    hal_cursor_x = pos_x;
    hal_cursor_y = pos_y;
    uint32_t lparam = ((uint32_t)(pos_x & 0xFFFF)) | (((uint32_t)(pos_y & 0xFFFF)) << 16);
    push_msg(pressed ? HAL_WM_LBUTTONDOWN : HAL_WM_LBUTTONUP, pressed ? 1U : 0U, lparam, pos_x, pos_y);
}

void hal_get_cursor_pos(int32_t *out_x, int32_t *out_y) {
    if (out_x != NULL) {
        *out_x = hal_cursor_x;
    }
    if (out_y != NULL) {
        *out_y = hal_cursor_y;
    }
}

void hal_push_key(uint32_t win_vk, int pressed, uint32_t char_code) {
    push_msg(pressed ? HAL_WM_KEYDOWN : HAL_WM_KEYUP, win_vk, 0, 0, 0);
    if (pressed && char_code > 0) {
        push_msg(HAL_WM_CHAR, char_code, 0, 0, 0);
    }
}

void hal_request_quit(void) {
    hal_quit_flag = 1;
    push_msg(HAL_WM_QUIT, 0, 0, 0, 0);
}

int hal_is_quit_requested(void) {
    return hal_quit_flag;
}

const uint8_t *hal_get_framebuffer(void) {
    return (const uint8_t *)hal_guest_to_host(HAL_FB_GUEST_VA);
}

const uint32_t *hal_get_palette_rgba(void) {
    return hal_palette;
}

int hal_consume_dirty_flag(void) {
    int was_dirty = hal_fb_dirty;
    hal_fb_dirty = 0;
    return was_dirty;
}

uint32_t hal_get_audio_play_count(void) {
    return hal_audio_play_count;
}

uint32_t hal_get_last_audio_len(void) {
    return hal_audio_last_len;
}

uint32_t hal_win32_load_library(const char *dll_name) {
    char upper_name[64];
    str_to_upper_basename(dll_name, upper_name, sizeof(upper_name));
    for (uint32_t ii = 0; ii < HAL_MAX_DLLS; ii++) {
        if (hal_dlls[ii].in_use && strcmp(hal_dlls[ii].name, upper_name) == 0) {
            return ii + 1U;
        }
    }
    if (hal_data_dir[0] == '\0') {
        return 0;
    }
    char full_path[640];
    snprintf(full_path, sizeof(full_path), "%s/%s", hal_data_dir, upper_name);
    FILE *fp = fopen(full_path, "rb");
    if (fp == NULL) {
        return 0;
    }
    fseek(fp, 0, SEEK_END);
    long file_len = ftell(fp);
    fseek(fp, 0, SEEK_SET);
    if (file_len <= 0) {
        fclose(fp);
        return 0;
    }
    uint8_t *buf = (uint8_t *)malloc((size_t)file_len);
    if (buf == NULL) {
        fclose(fp);
        return 0;
    }
    size_t read_len = fread(buf, 1, (size_t)file_len, fp);
    fclose(fp);
    int handle = hal_register_dll_bytes(upper_name, buf, (uint32_t)read_len);
    free(buf);
    return (uint32_t)handle;
}

uint32_t hal_win32_free_library(uint32_t hmodule) {
    (void)hmodule;
    return 1;
}

uint32_t hal_win32_find_resource(uint32_t hmodule, uint32_t res_id, uint32_t res_type) {
    if (hmodule == 0 || hmodule > HAL_MAX_DLLS) {
        return 0;
    }
    HalDllSlot *slot = &hal_dlls[hmodule - 1U];
    if (!slot->in_use) {
        return 0;
    }
    uint16_t want_id = (uint16_t)(res_id & 0xFFFFU);
    uint16_t want_type = (uint16_t)(res_type & 0x7FFFU);
    for (uint32_t ii = 0; ii < slot->entry_count; ii++) {
        if (slot->entries[ii].res_id == want_id &&
            (want_type == 0 || slot->entries[ii].res_type == want_type)) {
            return ((hmodule & 0xFFU) << 16) | (ii + 1U);
        }
    }
    return 0;
}

uint32_t hal_win32_load_resource(uint32_t hmodule, uint32_t hres_info) {
    (void)hmodule;
    return hres_info;
}

uint32_t hal_win32_lock_resource(uint32_t hres_data) {
    uint32_t hmodule = (hres_data >> 16) & 0xFFU;
    uint32_t entry_idx = (hres_data & 0xFFFFU);
    if (hmodule == 0 || hmodule > HAL_MAX_DLLS || entry_idx == 0) {
        return 0;
    }
    HalDllSlot *slot = &hal_dlls[hmodule - 1U];
    if (!slot->in_use || entry_idx > slot->entry_count) {
        return 0;
    }
    NeResEntry *item = &slot->entries[entry_idx - 1U];
    if (item->guest_va == 0) {
        item->guest_va = hal_guest_alloc(item->byte_len);
        if (item->guest_va != 0) {
            memcpy(hal_guest_to_host(item->guest_va), slot->raw_bytes + item->file_offset, item->byte_len);
        }
    }
    return item->guest_va;
}

uint32_t hal_win32_sizeof_resource(uint32_t hmodule, uint32_t hres_info) {
    (void)hmodule;
    uint32_t mod_idx = (hres_info >> 16) & 0xFFU;
    uint32_t entry_idx = (hres_info & 0xFFFFU);
    if (mod_idx == 0 || mod_idx > HAL_MAX_DLLS || entry_idx == 0) {
        return 0;
    }
    HalDllSlot *slot = &hal_dlls[mod_idx - 1U];
    if (!slot->in_use || entry_idx > slot->entry_count) {
        return 0;
    }
    return slot->entries[entry_idx - 1U].byte_len;
}

uint32_t hal_win32_wing_create_dc(void) {
    return 1U;
}

uint32_t hal_win32_wing_create_bitmap(uint32_t hdc, uint32_t bmi_va, uint32_t out_bits_va) {
    (void)hdc;
    (void)bmi_va;
    uint32_t *out_ptr = (uint32_t *)hal_guest_to_host(out_bits_va);
    if (out_ptr != NULL) {
        *out_ptr = HAL_FB_GUEST_VA;
    }
    hal_fb_dirty = 1;
    return 1U;
}

uint32_t hal_win32_wing_set_dib_color_table(uint32_t hdc, uint32_t start_idx, uint32_t count, uint32_t rgbquads_va) {
    (void)hdc;
    const uint8_t *quads = (const uint8_t *)hal_guest_to_host(rgbquads_va);
    if (quads == NULL) {
        return 0;
    }
    uint32_t applied = 0;
    for (uint32_t ii = 0; ii < count && (start_idx + ii) < 256U; ii++) {
        uint32_t pal_idx = start_idx + ii;
        if (pal_idx >= 10U && pal_idx <= 245U) {
            uint8_t blue = quads[ii * 4U + 0U];
            uint8_t green = quads[ii * 4U + 1U];
            uint8_t red = quads[ii * 4U + 2U];
            hal_palette[pal_idx] = pack_rgba(red, green, blue, 255);
        }
        applied++;
    }
    hal_fb_dirty = 1;
    return applied;
}

uint32_t hal_win32_wing_bitblt(uint32_t dst_dc, int32_t dst_x, int32_t dst_y, int32_t width, int32_t height, uint32_t src_dc, int32_t src_x, int32_t src_y) {
    (void)dst_dc;
    (void)dst_x;
    (void)dst_y;
    (void)width;
    (void)height;
    (void)src_dc;
    (void)src_x;
    (void)src_y;
    hal_fb_dirty = 1;
    return 1U;
}

uint32_t hal_win32_wave_out_open(uint32_t out_handle_va, uint32_t dev_id, uint32_t wfex_va, uint32_t cb_val, uint32_t inst_val, uint32_t flags_val) {
    (void)dev_id;
    (void)wfex_va;
    (void)cb_val;
    (void)inst_val;
    (void)flags_val;
    uint32_t *out_ptr = (uint32_t *)hal_guest_to_host(out_handle_va);
    if (out_ptr != NULL) {
        *out_ptr = 1U;
    }
    hal_wave_open = 1;
    return 0U;
}

uint32_t hal_win32_wave_out_prepare_header(uint32_t hwo, uint32_t whdr_va, uint32_t cb_whdr) {
    (void)hwo;
    (void)whdr_va;
    (void)cb_whdr;
    return 0U;
}

uint32_t hal_win32_wave_out_write(uint32_t hwo, uint32_t whdr_va, uint32_t cb_whdr) {
    (void)hwo;
    (void)cb_whdr;
    const uint8_t *whdr = (const uint8_t *)hal_guest_to_host(whdr_va);
    if (whdr == NULL) {
        return 1U;
    }
    uint32_t data_va = read_u32_le(whdr, 0);
    uint32_t data_len = read_u32_le(whdr, 4);
    const uint8_t *pcm = (const uint8_t *)hal_guest_to_host(data_va);
    if (pcm == NULL || data_len == 0) {
        return 1U;
    }
    hal_wave_whdr_va = whdr_va;
    hal_wave_pending = 0;
    hal_write_whdr_flags(0U, HAL_WHDR_DONE);
    hal_audio_play_count++;
    hal_audio_last_len = data_len;
    uint32_t duration_ms = (uint32_t)(((uint64_t)data_len * 1000ULL) / 22050ULL);
    if (duration_ms < 10U) {
        duration_ms = 10U;
    }
    hal_wave_end_ms = hal_now_ms() + duration_ms;
    hal_wave_status_va = whdr_va + HAL_WHDR_FLAGS_OFFSET;
    hal_wave_pending = 1;
    if (hal_audio_cb.play_fn != NULL) {
        hal_audio_cb.play_fn(pcm, data_len, 22050U, hal_audio_cb.user_ctx);
    }
    return 0U;
}

uint32_t hal_win32_wave_out_reset(uint32_t hwo) {
    (void)hwo;
    hal_wave_end_ms = hal_now_ms();
    hal_wave_complete();
    if (hal_audio_cb.stop_fn != NULL) {
        hal_audio_cb.stop_fn(hal_audio_cb.user_ctx);
    }
    return 0U;
}

uint32_t hal_win32_wave_out_unprepare_header(uint32_t hwo, uint32_t whdr_va, uint32_t cb_whdr) {
    (void)hwo;
    (void)whdr_va;
    (void)cb_whdr;
    return 0U;
}

uint32_t hal_win32_wave_out_close(uint32_t hwo) {
    (void)hwo;
    hal_wave_open = 0;
    hal_wave_pending = 0;
    hal_wave_status_va = 0;
    hal_wave_end_ms = hal_now_ms();
    return 0U;
}

uint32_t hal_win32_wave_out_pause(uint32_t hwo) {
    (void)hwo;
    return 0U;
}

uint32_t hal_win32_wave_out_restart(uint32_t hwo) {
    (void)hwo;
    return 0U;
}

int hal_win32_audio_is_playing(void) {
    if (!hal_wave_open) {
        return 0;
    }
    return (int32_t)(hal_now_ms() - hal_wave_end_ms) < 0 ? 1 : 0;
}

int hal_win32_peek_message(uint32_t msg_va, uint32_t hwnd, uint32_t filter_min, uint32_t filter_max, uint32_t remove_msg) {
    (void)hwnd;
    if (hal_event_head == hal_event_tail) {
        return 0;
    }
    HalMsg *front = &hal_event_queue[hal_event_head];
    if ((filter_min != 0 || filter_max != 0) &&
        (front->message < filter_min || front->message > filter_max)) {
        return 0;
    }
    if (front->message == HAL_WM_MOUSEMOVE || front->message == HAL_WM_LBUTTONDOWN || front->message == HAL_WM_LBUTTONUP) {
        hal_cursor_x = front->pt_x;
        hal_cursor_y = front->pt_y;
    }
    HalMsg *dst = (HalMsg *)hal_guest_to_host(msg_va);
    if (dst != NULL) {
        *dst = *front;
    }
    if (remove_msg & 1U) {
        hal_event_head = (hal_event_head + 1U) % HAL_MAX_EVENTS;
    }
    return 1;
}

int hal_win32_get_message(uint32_t msg_va, uint32_t hwnd, uint32_t filter_min, uint32_t filter_max) {
    if (!hal_win32_peek_message(msg_va, hwnd, filter_min, filter_max, 1U)) {
        return 0;
    }
    HalMsg *dst = (HalMsg *)hal_guest_to_host(msg_va);
    if (dst != NULL && dst->message == HAL_WM_QUIT) {
        return 0;
    }
    return 1;
}

uint32_t hal_crt_fopen(const char *path_str, const char *mode_str) {
    if (path_str == NULL || mode_str == NULL) {
        return 0;
    }
    char base_name[64];
    str_to_upper_basename(path_str, base_name, sizeof(base_name));
    int is_write = (strchr(mode_str, 'w') != NULL || strchr(mode_str, 'a') != NULL || strchr(mode_str, '+') != NULL);

    if (!is_write) {
        for (uint32_t jj = 0; jj < HAL_MAX_DLLS; jj++) {
            if (hal_dlls[jj].in_use && strcmp(hal_dlls[jj].name, base_name) == 0) {
                for (uint32_t ii = 0; ii < HAL_MAX_FILES; ii++) {
                    if (!hal_open_files[ii].in_use) {
                        hal_open_files[ii].in_use = 1;
                        hal_open_files[ii].fp = NULL;
                        hal_open_files[ii].mem_buf = hal_dlls[jj].raw_bytes;
                        hal_open_files[ii].mem_len = hal_dlls[jj].raw_len;
                        hal_open_files[ii].mem_pos = 0;
                        return ii + 1U;
                    }
                }
            }
        }
    }

    char lower_name[64];
    for (size_t kk = 0; kk < sizeof(lower_name); kk++) {
        lower_name[kk] = (char)tolower((unsigned char)base_name[kk]);
        if (base_name[kk] == '\0') {
            break;
        }
    }

    char target_path[640];
    FILE *fp = NULL;
    if (!is_write && hal_data_dir[0] != '\0') {
        snprintf(target_path, sizeof(target_path), "%s/%s", hal_data_dir, base_name);
        fp = fopen(target_path, mode_str);
        if (fp == NULL) {
            snprintf(target_path, sizeof(target_path), "%s/%s", hal_data_dir, lower_name);
            fp = fopen(target_path, mode_str);
        }
    }
    if (fp == NULL && hal_save_dir[0] != '\0') {
        snprintf(target_path, sizeof(target_path), "%s/%s", hal_save_dir, base_name);
        fp = fopen(target_path, mode_str);
    }
    if (fp == NULL) {
        fp = fopen(path_str, mode_str);
    }
    if (fp == NULL) {
        return 0;
    }
    for (uint32_t ii = 0; ii < HAL_MAX_FILES; ii++) {
        if (!hal_open_files[ii].in_use) {
            hal_open_files[ii].in_use = 1;
            hal_open_files[ii].fp = fp;
            hal_open_files[ii].mem_buf = NULL;
            hal_open_files[ii].mem_len = 0;
            hal_open_files[ii].mem_pos = 0;
            return ii + 1U;
        }
    }
    fclose(fp);
    return 0;
}

uint32_t hal_crt_fread(uint32_t dst_va, uint32_t elem_size, uint32_t count, uint32_t file_handle) {
    if (file_handle == 0 || file_handle > HAL_MAX_FILES || !hal_open_files[file_handle - 1U].in_use) {
        return 0;
    }
    void *dst = hal_guest_to_host(dst_va);
    if (dst == NULL || elem_size == 0 || count == 0) {
        return 0;
    }
    HalFileSlot *slot = &hal_open_files[file_handle - 1U];
    if (slot->mem_buf != NULL) {
        uint32_t avail = slot->mem_pos < slot->mem_len ? (slot->mem_len - slot->mem_pos) : 0;
        uint32_t items = avail / elem_size;
        if (items > count) {
            items = count;
        }
        uint32_t byte_cnt = items * elem_size;
        if (byte_cnt > 0) {
            memcpy(dst, slot->mem_buf + slot->mem_pos, byte_cnt);
            slot->mem_pos += byte_cnt;
        }
        return items;
    }
    return (uint32_t)fread(dst, elem_size, count, slot->fp);
}

uint32_t hal_crt_fwrite(uint32_t src_va, uint32_t elem_size, uint32_t count, uint32_t file_handle) {
    if (file_handle == 0 || file_handle > HAL_MAX_FILES || !hal_open_files[file_handle - 1U].in_use) {
        return 0;
    }
    HalFileSlot *slot = &hal_open_files[file_handle - 1U];
    if (slot->fp == NULL) {
        return 0;
    }
    const void *src = hal_guest_to_host(src_va);
    if (src == NULL) {
        return 0;
    }
    return (uint32_t)fwrite(src, elem_size, count, slot->fp);
}

int32_t hal_crt_fseek(uint32_t file_handle, int32_t offset, int32_t origin) {
    if (file_handle == 0 || file_handle > HAL_MAX_FILES || !hal_open_files[file_handle - 1U].in_use) {
        return -1;
    }
    HalFileSlot *slot = &hal_open_files[file_handle - 1U];
    if (slot->mem_buf != NULL) {
        int64_t next_pos = 0;
        if (origin == 0) {
            next_pos = offset;
        } else if (origin == 1) {
            next_pos = (int64_t)slot->mem_pos + offset;
        } else if (origin == 2) {
            next_pos = (int64_t)slot->mem_len + offset;
        } else {
            return -1;
        }
        if (next_pos < 0) {
            next_pos = 0;
        }
        if ((uint64_t)next_pos > slot->mem_len) {
            next_pos = slot->mem_len;
        }
        slot->mem_pos = (uint32_t)next_pos;
        return 0;
    }
    return (int32_t)fseek(slot->fp, offset, origin);
}

int32_t hal_crt_fclose(uint32_t file_handle) {
    if (file_handle == 0 || file_handle > HAL_MAX_FILES || !hal_open_files[file_handle - 1U].in_use) {
        return -1;
    }
    HalFileSlot *slot = &hal_open_files[file_handle - 1U];
    int32_t res = 0;
    if (slot->fp != NULL) {
        res = (int32_t)fclose(slot->fp);
    }
    memset(slot, 0, sizeof(*slot));
    return res;
}
