#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "hal.h"

int rr32_init(void);
void rr32_tick_once(void);

static uint32_t crc32_compute(const uint8_t *buf, size_t len) {
    uint32_t crc = 0xFFFFFFFFU;
    for (size_t ii = 0; ii < len; ii++) {
        crc ^= (uint32_t)buf[ii];
        for (int bit = 0; bit < 8; bit++) {
            uint32_t mask = (uint32_t)(-(int32_t)(crc & 1U));
            crc = (crc >> 1) ^ (0xEDB88320U & mask);
        }
    }
    return ~crc;
}

static uint32_t adler32_compute(const uint8_t *buf, size_t len) {
    uint32_t sum_a = 1;
    uint32_t sum_b = 0;
    for (size_t ii = 0; ii < len; ii++) {
        sum_a = (sum_a + buf[ii]) % 65521U;
        sum_b = (sum_b + sum_a) % 65521U;
    }
    return (sum_b << 16) | sum_a;
}

static void write_be32(FILE *out_f, uint32_t val) {
    uint8_t bytes[4] = {
        (uint8_t)((val >> 24) & 0xFFU),
        (uint8_t)((val >> 16) & 0xFFU),
        (uint8_t)((val >> 8) & 0xFFU),
        (uint8_t)(val & 0xFFU)
    };
    fwrite(bytes, 1, 4, out_f);
}

static void write_png_chunk(FILE *out_f, const char tag[4], const uint8_t *data, uint32_t data_len) {
    write_be32(out_f, data_len);
    uint8_t *crc_buf = (uint8_t *)malloc(4U + data_len);
    memcpy(crc_buf, tag, 4);
    if (data_len > 0) {
        memcpy(crc_buf + 4, data, data_len);
    }
    fwrite(crc_buf, 1, 4U + data_len, out_f);
    write_be32(out_f, crc32_compute(crc_buf, 4U + data_len));
    free(crc_buf);
}

static int save_framebuffer_png(const char *path_str) {
    const uint8_t *fb = hal_get_framebuffer();
    const uint32_t *pal = hal_get_palette_rgba();
    uint32_t row_bytes = 1U + HAL_SCREEN_WIDTH * 4U;
    uint32_t raw_len = row_bytes * HAL_SCREEN_HEIGHT;
    uint8_t *raw = (uint8_t *)malloc(raw_len);
    if (raw == NULL) {
        return 0;
    }
    for (uint32_t yy = 0; yy < HAL_SCREEN_HEIGHT; yy++) {
        uint8_t *dst_row = raw + yy * row_bytes;
        dst_row[0] = 0;
        for (uint32_t xx = 0; xx < HAL_SCREEN_WIDTH; xx++) {
            uint8_t idx = fb[yy * HAL_SCREEN_WIDTH + xx];
            uint32_t rgba = pal[idx];
            dst_row[1 + xx * 4 + 0] = (uint8_t)(rgba & 0xFFU);
            dst_row[1 + xx * 4 + 1] = (uint8_t)((rgba >> 8) & 0xFFU);
            dst_row[1 + xx * 4 + 2] = (uint8_t)((rgba >> 16) & 0xFFU);
            dst_row[1 + xx * 4 + 3] = 255;
        }
    }

    uint32_t num_blocks = (raw_len + 65534U) / 65535U;
    uint32_t zlen = 2U + raw_len + num_blocks * 5U + 4U;
    uint8_t *zbuf = (uint8_t *)malloc(zlen);
    uint32_t zpos = 0;
    zbuf[zpos++] = 0x78;
    zbuf[zpos++] = 0x01;
    uint32_t rem = raw_len;
    uint32_t src_off = 0;
    while (rem > 0) {
        uint16_t blk = rem > 65535U ? 65535U : (uint16_t)rem;
        uint8_t is_last = (rem <= 65535U) ? 1U : 0U;
        uint16_t nblk = (uint16_t)(~blk);
        zbuf[zpos++] = is_last;
        zbuf[zpos++] = (uint8_t)(blk & 0xFFU);
        zbuf[zpos++] = (uint8_t)((blk >> 8) & 0xFFU);
        zbuf[zpos++] = (uint8_t)(nblk & 0xFFU);
        zbuf[zpos++] = (uint8_t)((nblk >> 8) & 0xFFU);
        memcpy(zbuf + zpos, raw + src_off, blk);
        zpos += blk;
        src_off += blk;
        rem -= blk;
    }
    uint32_t adler = adler32_compute(raw, raw_len);
    zbuf[zpos++] = (uint8_t)((adler >> 24) & 0xFFU);
    zbuf[zpos++] = (uint8_t)((adler >> 16) & 0xFFU);
    zbuf[zpos++] = (uint8_t)((adler >> 8) & 0xFFU);
    zbuf[zpos++] = (uint8_t)(adler & 0xFFU);

    FILE *out_f = fopen(path_str, "wb");
    if (out_f == NULL) {
        free(zbuf);
        free(raw);
        return 0;
    }
    static const uint8_t png_sig[8] = {137, 80, 78, 71, 13, 10, 26, 10};
    fwrite(png_sig, 1, 8, out_f);

    uint8_t ihdr[13] = {
        (uint8_t)((HAL_SCREEN_WIDTH >> 24) & 0xFFU),
        (uint8_t)((HAL_SCREEN_WIDTH >> 16) & 0xFFU),
        (uint8_t)((HAL_SCREEN_WIDTH >> 8) & 0xFFU),
        (uint8_t)(HAL_SCREEN_WIDTH & 0xFFU),
        (uint8_t)((HAL_SCREEN_HEIGHT >> 24) & 0xFFU),
        (uint8_t)((HAL_SCREEN_HEIGHT >> 16) & 0xFFU),
        (uint8_t)((HAL_SCREEN_HEIGHT >> 8) & 0xFFU),
        (uint8_t)(HAL_SCREEN_HEIGHT & 0xFFU),
        8, 6, 0, 0, 0
    };
    write_png_chunk(out_f, "IHDR", ihdr, 13);
    write_png_chunk(out_f, "IDAT", zbuf, zpos);
    write_png_chunk(out_f, "IEND", NULL, 0);
    fclose(out_f);

    free(zbuf);
    free(raw);
    return 1;
}

static uint32_t count_nonblack_pixels(void) {
    const uint8_t *fb = hal_get_framebuffer();
    const uint32_t *pal = hal_get_palette_rgba();
    uint32_t count = 0;
    for (uint32_t ii = 0; ii < HAL_SCREEN_WIDTH * HAL_SCREEN_HEIGHT; ii++) {
        uint32_t rgba = pal[fb[ii]];
        if ((rgba & 0x00FFFFFFU) != 0U) {
            count++;
        }
    }
    return count;
}

static void step_frames(int frame_count, uint32_t ms_per_frame) {
    for (int ii = 0; ii < frame_count; ii++) {
        hal_advance_time(ms_per_frame);
        rr32_tick_once();
    }
}

static void click_at(int32_t pos_x, int32_t pos_y) {
    hal_push_mouse_move(pos_x, pos_y);
    step_frames(2, 50);
    hal_push_mouse_button(pos_x, pos_y, 1);
    step_frames(2, 50);
    hal_push_mouse_button(pos_x, pos_y, 0);
    step_frames(4, 50);
}

static void type_text(const char *text_str) {
    for (size_t ii = 0; text_str[ii] != '\0'; ii++) {
        uint8_t ch = (uint8_t)text_str[ii];
        uint32_t vk = (ch >= 'a' && ch <= 'z') ? (uint32_t)(ch - 32) : (uint32_t)ch;
        hal_push_key(vk, 1, ch);
        step_frames(2, 50);
        hal_push_key(vk, 0, 0);
        step_frames(2, 50);
    }
}

static void capture_screen(const char *out_dir, const char *name) {
    char shot_path[512];
    snprintf(shot_path, sizeof(shot_path), "%s/c_%s.png", out_dir, name);
    save_framebuffer_png(shot_path);
    printf("Screen %s: nonblack=%u audio_plays=%u\n", name, count_nonblack_pixels(), hal_get_audio_play_count());
    fflush(stdout);
}

static uint32_t read_guest_u32(uint32_t guest_va) {
    uint32_t value = 0;
    memcpy(&value, hal_guest_to_host(guest_va), sizeof(value));
    return value;
}

static int boot_to_hub(const char *data_dir, const char *out_dir, int capture) {
    hal_init();
    hal_set_data_dir(data_dir);
    hal_set_save_dir("/tmp");

    int init_ok = rr32_init();
    if (!init_ok) {
        fprintf(stderr, "FAIL: rr32_init() failed\n");
        return 0;
    }

    step_frames(50, 50);
    if (capture) {
        capture_screen(out_dir, "01_boot_tlc");
    }

    step_frames(150, 50);
    if (capture) {
        capture_screen(out_dir, "02_walkup");
    }

    step_frames(300, 50);
    if (capture) {
        capture_screen(out_dir, "03_entrance");
    }

    click_at(256, 192);
    step_frames(120, 50);
    if (capture) {
        capture_screen(out_dir, "04_signin");
    }

    type_text("Alex");
    step_frames(20, 50);
    if (capture) {
        capture_screen(out_dir, "05_signin_typed");
    }

    click_at(315, 330);
    step_frames(120, 50);
    if (capture) {
        capture_screen(out_dir, "06_hub");
    }
    return 1;
}

typedef struct ActivityCase {
    const char *name;
    int32_t click_x;
    int32_t click_y;
    uint32_t state_va;
} ActivityCase;

static const ActivityCase ACTIVITY_CASES[] = {
    {"07_match", 128, 96, 0x00441B54U},
    {"08_sort", 384, 96, 0x004421A0U},
    {"09_label", 128, 288, 0x00441990U},
    {"10_train", 384, 288, 0x00442782U},
};

int main(int argc, char **argv) {
    if (argc < 3) {
        fprintf(stderr, "Usage: %s <RR1CDWIN_dir> <out_shots_dir>\n", argv[0]);
        return 1;
    }
    const char *data_dir = argv[1];
    const char *out_dir = argv[2];
    int failures = 0;

    if (!boot_to_hub(data_dir, out_dir, 1)) {
        return 1;
    }
    hal_shutdown();

    size_t case_count = sizeof(ACTIVITY_CASES) / sizeof(ACTIVITY_CASES[0]);
    for (size_t ii = 0; ii < case_count; ii++) {
        const ActivityCase *activity = &ACTIVITY_CASES[ii];
        printf("Activity %zu/%zu: %s\n", ii + 1, case_count, activity->name);
        fflush(stdout);
        if (!boot_to_hub(data_dir, out_dir, 0)) {
            return 1;
        }
        click_at(activity->click_x, activity->click_y);
        step_frames(200, 50);
        capture_screen(out_dir, activity->name);
        uint32_t active_state = read_guest_u32(0x00442540U);
        if (active_state != activity->state_va) {
            fprintf(stderr, "FAIL: %s active state %08x != %08x\n", activity->name, active_state, activity->state_va);
            failures++;
        }
        hal_shutdown();
    }

    return failures == 0 ? 0 : 1;
}
