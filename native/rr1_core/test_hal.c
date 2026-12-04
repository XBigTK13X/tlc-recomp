#include "hal.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int assert_true(int cond, const char *label) {
    if (!cond) {
        fprintf(stderr, "FAIL: %s\n", label);
        return 1;
    }
    printf("PASS: %s\n", label);
    return 0;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "Usage: %s <RR1CDWIN_dir>\n", argv[0]);
        return 2;
    }
    int failures = 0;
    hal_init();
    hal_set_data_dir(argv[1]);

    uint32_t rr1_256 = hal_win32_load_library("RR1_256.DLL");
    failures += assert_true(rr1_256 != 0, "Load RR1_256.DLL");

    uint32_t rr1_snd = hal_win32_load_library("RR1_SND.DLL");
    failures += assert_true(rr1_snd != 0, "Load RR1_SND.DLL");

    uint32_t font_dat = hal_win32_load_library("FONT.DAT");
    failures += assert_true(font_dat != 0, "Load FONT.DAT");

    uint32_t sort_256 = hal_win32_load_library("SORT256.DLL");
    failures += assert_true(sort_256 != 0, "Load SORT256.DLL");

    uint32_t popup_256 = hal_win32_load_library("POPUP256.DLL");
    failures += assert_true(popup_256 != 0, "Load POPUP256.DLL");

    uint32_t res_500 = hal_win32_find_resource(rr1_256, 500, 0);
    failures += assert_true(res_500 != 0, "Find RR1_256:500");
    uint32_t ptr_500 = hal_win32_lock_resource(hal_win32_load_resource(rr1_256, res_500));
    failures += assert_true(ptr_500 != 0 && hal_win32_sizeof_resource(rr1_256, res_500) > 1000, "Lock RR1_256:500");

    uint32_t res_801 = hal_win32_find_resource(rr1_snd, 801, 0);
    failures += assert_true(res_801 != 0, "Find RR1_SND:801");
    uint32_t ptr_801 = hal_win32_lock_resource(hal_win32_load_resource(rr1_snd, res_801));
    const uint8_t *wav_hdr = (const uint8_t *)hal_guest_to_host(ptr_801);
    failures += assert_true(wav_hdr != NULL && memcmp(wav_hdr, "RIFF", 4) == 0, "RR1_SND:801 is RIFF WAVE");

    uint32_t res_font = hal_win32_find_resource(font_dat, 50, 0);
    failures += assert_true(res_font != 0 && hal_win32_sizeof_resource(font_dat, res_font) == 5632, "Find FONT.DAT:50 (5632 bytes)");

    uint32_t res_4090 = hal_win32_find_resource(sort_256, 4090, 0);
    failures += assert_true(res_4090 != 0, "Find SORT256:4090");

    uint32_t res_22149 = hal_win32_find_resource(popup_256, 22149, 0);
    failures += assert_true(res_22149 != 0, "Find POPUP256:22149");

    uint32_t quads_va = hal_guest_alloc(256 * 4);
    uint8_t *quads = (uint8_t *)hal_guest_to_host(quads_va);
    memset(quads, 0xAA, 256 * 4);
    hal_win32_wing_set_dib_color_table(1, 0, 256, quads_va);
    const uint32_t *pal = hal_get_palette_rgba();
    failures += assert_true((pal[0] & 0xFFFFFFU) == 0x000000U, "Static palette[0] preserved black");
    failures += assert_true((pal[255] & 0xFFFFFFU) == 0xFFFFFFU, "Static palette[255] preserved white");
    failures += assert_true((pal[10] & 0xFFFFFFU) == 0xAAAAAAU, "Dynamic palette[10] updated");

    uint32_t hwo_va = hal_guest_alloc(4);
    uint32_t whdr_va = hal_guest_alloc(32);
    uint32_t pcm_va = hal_guest_alloc(22050);
    uint32_t *whdr_u32 = (uint32_t *)hal_guest_to_host(whdr_va);
    whdr_u32[0] = pcm_va;
    whdr_u32[1] = 22050;
    hal_win32_wave_out_open(hwo_va, 0xFFFFFFFFU, 0, 0, 0, 0);
    hal_win32_wave_out_write(1, whdr_va, 32);
    failures += assert_true(hal_win32_audio_is_playing() == 1, "waveOutWrite marks audio playing");
    hal_advance_time(500);
    failures += assert_true(hal_win32_audio_is_playing() == 1, "Audio still playing at 500ms");
    hal_advance_time(600);
    failures += assert_true(hal_win32_audio_is_playing() == 0, "Audio finishes after 1100ms");
    hal_win32_wave_out_close(1);

    hal_push_mouse_button(123, 234, 1);
    uint32_t msg_va = hal_guest_alloc(sizeof(HalMsg));
    int got_msg = hal_win32_peek_message(msg_va, 0, 0, 0, 1);
    HalMsg *msg = (HalMsg *)hal_guest_to_host(msg_va);
    failures += assert_true(got_msg == 1 && msg->message == HAL_WM_LBUTTONDOWN && msg->pt_x == 123 && msg->pt_y == 234, "Input event queue roundtrip");

    hal_shutdown();
    if (failures == 0) {
        printf("ALL HAL TESTS PASSED\n");
    }
    return failures == 0 ? 0 : 1;
}
