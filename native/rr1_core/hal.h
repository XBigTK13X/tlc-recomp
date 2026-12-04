#ifndef RR1_HAL_H
#define RR1_HAL_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define HAL_SCREEN_WIDTH 512
#define HAL_SCREEN_HEIGHT 384
#define HAL_IMAGE_BASE 0x00400000U
#define HAL_IMAGE_SIZE 0x00100000U
#define HAL_STACK_BASE 0x00800000U
#define HAL_STACK_SIZE 0x00100000U
#define HAL_HEAP_BASE 0x01000000U
#define HAL_HEAP_SIZE 0x02000000U

#define HAL_WM_QUIT 0x0012U
#define HAL_WM_KEYDOWN 0x0100U
#define HAL_WM_KEYUP 0x0101U
#define HAL_WM_CHAR 0x0102U
#define HAL_WM_MOUSEMOVE 0x0200U
#define HAL_WM_LBUTTONDOWN 0x0201U
#define HAL_WM_LBUTTONUP 0x0202U
#define HAL_MM_WOM_DONE 0x03BDU

typedef struct HalMsg {
    uint32_t hwnd;
    uint32_t message;
    uint32_t wparam;
    uint32_t lparam;
    uint32_t time_ms;
    int32_t pt_x;
    int32_t pt_y;
} HalMsg;

typedef void (*HalAudioPlayFn)(const uint8_t *pcm_data, uint32_t pcm_len, uint32_t sample_rate, void *user_ctx);
typedef void (*HalAudioStopFn)(void *user_ctx);
typedef uint32_t (*HalClockFn)(void *user_ctx);

typedef struct HalAudioCallbacks {
    HalAudioPlayFn play_fn;
    HalAudioStopFn stop_fn;
    void *user_ctx;
} HalAudioCallbacks;

void hal_init(void);
void hal_shutdown(void);
void hal_set_data_dir(const char *dir_path);
void hal_set_save_dir(const char *dir_path);
void hal_set_audio_callbacks(const HalAudioCallbacks *callbacks);
int hal_register_dll_bytes(const char *dll_name, const uint8_t *bytes, uint32_t byte_len);

void hal_load_pe_section(uint32_t virtual_addr, const uint8_t *bytes, uint32_t byte_len);
void *hal_guest_to_host(uint32_t guest_va);
uint32_t hal_guest_alloc(uint32_t byte_len);
void hal_guest_free(uint32_t guest_va);
uint32_t hal_stack_save(void);
uint32_t hal_stack_alloc(uint32_t byte_len);
void hal_stack_restore(uint32_t saved_sp);
void hal_set_wndproc(uint32_t wndproc_va);
uint32_t hal_get_wndproc(void);
void hal_set_palette_entries(uint32_t start_idx, uint32_t count, uint32_t pal_entries_va);
void hal_present_from_guest(uint32_t src_va, int32_t width, int32_t height, int32_t stride);
uint32_t hal_get_last_resource_id(void);

void hal_advance_time(uint32_t delta_ms);
void hal_set_clock_source(HalClockFn clock_fn, void *user_ctx);
uint32_t hal_get_tick_count(void);
void hal_push_mouse_move(int32_t pos_x, int32_t pos_y);
void hal_push_mouse_button(int32_t pos_x, int32_t pos_y, int pressed);
void hal_get_cursor_pos(int32_t *out_x, int32_t *out_y);
void hal_push_key(uint32_t win_vk, int pressed, uint32_t char_code);
void hal_request_quit(void);
int hal_is_quit_requested(void);

const uint8_t *hal_get_framebuffer(void);
const uint32_t *hal_get_palette_rgba(void);
int hal_consume_dirty_flag(void);
uint32_t hal_get_audio_play_count(void);
uint32_t hal_get_last_audio_len(void);

uint32_t hal_win32_load_library(const char *dll_name);
uint32_t hal_win32_free_library(uint32_t hmodule);
uint32_t hal_win32_find_resource(uint32_t hmodule, uint32_t res_id, uint32_t res_type);
uint32_t hal_win32_load_resource(uint32_t hmodule, uint32_t hres_info);
uint32_t hal_win32_lock_resource(uint32_t hres_data);
uint32_t hal_win32_sizeof_resource(uint32_t hmodule, uint32_t hres_info);

uint32_t hal_win32_wing_create_dc(void);
uint32_t hal_win32_wing_create_bitmap(uint32_t hdc, uint32_t bmi_va, uint32_t out_bits_va);
uint32_t hal_win32_wing_set_dib_color_table(uint32_t hdc, uint32_t start_idx, uint32_t count, uint32_t rgbquads_va);
uint32_t hal_win32_wing_bitblt(uint32_t dst_dc, int32_t dst_x, int32_t dst_y, int32_t width, int32_t height, uint32_t src_dc, int32_t src_x, int32_t src_y);

uint32_t hal_win32_wave_out_open(uint32_t out_handle_va, uint32_t dev_id, uint32_t wfex_va, uint32_t cb_val, uint32_t inst_val, uint32_t flags_val);
uint32_t hal_win32_wave_out_prepare_header(uint32_t hwo, uint32_t whdr_va, uint32_t cb_whdr);
uint32_t hal_win32_wave_out_write(uint32_t hwo, uint32_t whdr_va, uint32_t cb_whdr);
uint32_t hal_win32_wave_out_reset(uint32_t hwo);
uint32_t hal_win32_wave_out_unprepare_header(uint32_t hwo, uint32_t whdr_va, uint32_t cb_whdr);
uint32_t hal_win32_wave_out_close(uint32_t hwo);
uint32_t hal_win32_wave_out_pause(uint32_t hwo);
uint32_t hal_win32_wave_out_restart(uint32_t hwo);
int hal_win32_audio_is_playing(void);

int hal_win32_peek_message(uint32_t msg_va, uint32_t hwnd, uint32_t filter_min, uint32_t filter_max, uint32_t remove_msg);
int hal_win32_get_message(uint32_t msg_va, uint32_t hwnd, uint32_t filter_min, uint32_t filter_max);

uint32_t hal_crt_fopen(const char *path_str, const char *mode_str);
uint32_t hal_crt_fread(uint32_t dst_va, uint32_t elem_size, uint32_t count, uint32_t file_handle);
uint32_t hal_crt_fwrite(uint32_t src_va, uint32_t elem_size, uint32_t count, uint32_t file_handle);
int32_t hal_crt_fseek(uint32_t file_handle, int32_t offset, int32_t origin);
int32_t hal_crt_fclose(uint32_t file_handle);

#ifdef __cplusplus
}
#endif

#endif
