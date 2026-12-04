#ifndef RR1_HAL_GR_BRIDGE_H
#define RR1_HAL_GR_BRIDGE_H

#include "ghidra_defs.h"

static inline int32_t gr_row(int32_t py) {
    return (HAL_SCREEN_HEIGHT - 1) - py;
}

static inline uint8_t *gr_active_surf(void) {
    uint32_t surf_va = G_U32(0x00444878U);
    if (surf_va == 0U) {
        surf_va = G_U32(0x00444846U);
    }
    return (uint8_t *)hal_guest_to_host(surf_va);
}

static inline uint8_t *gr_other_surf(void) {
    uint32_t surf_va = G_U32(0x0044487CU);
    if (surf_va == 0U) {
        surf_va = G_U32(0x00444862U);
    }
    return (uint8_t *)hal_guest_to_host(surf_va);
}

static inline uint8_t *gr_page0_surf(void) {
    return (uint8_t *)hal_guest_to_host(G_U32(0x00444846U));
}

static inline uint8_t *gr_page1_surf(void) {
    return (uint8_t *)hal_guest_to_host(G_U32(0x00444862U));
}

static inline uint32_t FUN_00417550(uint32_t arg_1, uint32_t arg_2, uint32_t arg_3) {
    int32_t dst_x = (int16_t)arg_1;
    int32_t dst_y = (int16_t)arg_2;
    const uint8_t *pmap = (const uint8_t *)hal_guest_to_host(arg_3);
    uint8_t *dst = gr_page1_surf();
    if (pmap == NULL || dst == NULL) {
        return 0;
    }
    uint16_t width = (uint16_t)pmap[0] | ((uint16_t)pmap[1] << 8);
    uint16_t height = (uint16_t)pmap[2] | ((uint16_t)pmap[3] << 8);
    const uint8_t *pixels = pmap + 4;
    for (int32_t yy = 0; yy < (int32_t)height; yy++) {
        int32_t py = dst_y + yy;
        if (py < 0 || py >= HAL_SCREEN_HEIGHT) {
            continue;
        }
        for (int32_t xx = 0; xx < (int32_t)width; xx++) {
            int32_t px = dst_x + xx;
            if (px < 0 || px >= HAL_SCREEN_WIDTH) {
                continue;
            }
            dst[gr_row(py) * HAL_SCREEN_WIDTH + px] = pixels[yy * width + xx];
        }
    }
    return 1;
}

static inline uint32_t FUN_004175a6(uint32_t arg_1, uint32_t arg_2) {
    const int16_t *rect = (const int16_t *)hal_guest_to_host(arg_1);
    uint8_t *buf = (uint8_t *)hal_guest_to_host(arg_2);
    const uint8_t *src = gr_active_surf();
    if (rect == NULL || buf == NULL || src == NULL) {
        return 0;
    }
    int16_t rx = rect[0];
    int16_t ry = rect[1];
    int16_t rw = rect[2];
    int16_t rh = rect[3];
    memcpy(buf, rect, 8);
    uint8_t *dst_px = buf + 8;
    for (int32_t yy = 0; yy < (int32_t)rh; yy++) {
        int32_t py = ry + yy;
        for (int32_t xx = 0; xx < (int32_t)rw; xx++) {
            int32_t px = rx + xx;
            if (px >= 0 && px < HAL_SCREEN_WIDTH && py >= 0 && py < HAL_SCREEN_HEIGHT) {
                dst_px[yy * rw + xx] = src[gr_row(py) * HAL_SCREEN_WIDTH + px];
            } else {
                dst_px[yy * rw + xx] = 0;
            }
        }
    }
    return 1;
}

static inline uint32_t FUN_00417619(uint32_t arg_1) {
    const uint8_t *buf = (const uint8_t *)hal_guest_to_host(arg_1);
    uint8_t *dst = gr_active_surf();
    if (buf == NULL || dst == NULL) {
        return 0;
    }
    int16_t rect[4];
    memcpy(rect, buf, 8);
    const uint8_t *src_px = buf + 8;
    for (int32_t yy = 0; yy < (int32_t)rect[3]; yy++) {
        int32_t py = rect[1] + yy;
        if (py < 0 || py >= HAL_SCREEN_HEIGHT) {
            continue;
        }
        for (int32_t xx = 0; xx < (int32_t)rect[2]; xx++) {
            int32_t px = rect[0] + xx;
            if (px >= 0 && px < HAL_SCREEN_WIDTH) {
                dst[gr_row(py) * HAL_SCREEN_WIDTH + px] = src_px[yy * rect[2] + xx];
            }
        }
    }
    return 1;
}

static inline uint32_t FUN_004176b2(uint32_t arg_1, uint32_t arg_2, uint32_t arg_3, uint32_t arg_4) {
    int32_t pos_x = (int16_t)arg_1;
    int32_t pos_y = (int16_t)arg_2;
    int32_t width = (int16_t)arg_3;
    uint8_t color = (uint8_t)(arg_4 & 0xFFU);
    uint8_t *dst = gr_active_surf();
    if (dst == NULL || pos_y < 0 || pos_y >= HAL_SCREEN_HEIGHT) {
        return 0;
    }
    for (int32_t xx = 0; xx < width; xx++) {
        int32_t px = pos_x + xx;
        if (px >= 0 && px < HAL_SCREEN_WIDTH) {
            dst[gr_row(pos_y) * HAL_SCREEN_WIDTH + px] = color;
        }
    }
    return 1;
}

static inline uint32_t FUN_004176f6(uint32_t arg_1, uint32_t arg_2, uint32_t arg_3, uint32_t arg_4) {
    int32_t pos_x = (int16_t)arg_1;
    int32_t pos_y = (int16_t)arg_2;
    int32_t height = (int16_t)arg_3;
    uint8_t color = (uint8_t)(arg_4 & 0xFFU);
    uint8_t *dst = gr_active_surf();
    if (dst == NULL || pos_x < 0 || pos_x >= HAL_SCREEN_WIDTH) {
        return 0;
    }
    for (int32_t yy = 0; yy < height; yy++) {
        int32_t py = pos_y + yy;
        if (py >= 0 && py < HAL_SCREEN_HEIGHT) {
            dst[gr_row(py) * HAL_SCREEN_WIDTH + pos_x] = color;
        }
    }
    return 1;
}

static inline uint32_t FUN_00417739(uint32_t arg_1, uint32_t arg_2, uint32_t arg_3) {
    int32_t pos_x = (int16_t)arg_1;
    int32_t pos_y = (int16_t)arg_2;
    uint8_t color = (uint8_t)(arg_3 & 0xFFU);
    uint8_t *dst = gr_active_surf();
    if (dst != NULL && pos_x >= 0 && pos_x < HAL_SCREEN_WIDTH && pos_y >= 0 && pos_y < HAL_SCREEN_HEIGHT) {
        dst[gr_row(pos_y) * HAL_SCREEN_WIDTH + pos_x] = color;
    }
    return 1;
}

static inline uint32_t FUN_0041780b(uint32_t arg_1, uint32_t arg_2, uint32_t arg_3, uint32_t arg_4, uint32_t arg_5) {
    int32_t pos_x = (int16_t)arg_1;
    int32_t pos_y = (int16_t)arg_2;
    int32_t width = (int16_t)arg_3;
    int32_t height = (int16_t)arg_4;
    uint8_t color = (uint8_t)(arg_5 & 0xFFU);
    uint8_t *dst = gr_active_surf();
    if (dst == NULL) {
        return 0;
    }
    for (int32_t yy = 0; yy < height; yy++) {
        int32_t py = pos_y + yy;
        if (py < 0 || py >= HAL_SCREEN_HEIGHT) {
            continue;
        }
        for (int32_t xx = 0; xx < width; xx++) {
            int32_t px = pos_x + xx;
            if (px >= 0 && px < HAL_SCREEN_WIDTH) {
                dst[gr_row(py) * HAL_SCREEN_WIDTH + px] = color;
            }
        }
    }
    return 1;
}

static inline uint32_t FUN_0041785e(uint32_t arg_1, uint32_t arg_2, uint32_t arg_3) {
    int32_t dst_x = (int16_t)arg_1;
    int32_t dst_y = (int16_t)arg_2;
    const uint8_t *cel = (const uint8_t *)hal_guest_to_host(arg_3);
    uint8_t *dst = gr_active_surf();
    if (cel == NULL || dst == NULL) {
        return 0;
    }
    uint16_t comp_type = (uint16_t)cel[0] | ((uint16_t)cel[1] << 8);
    uint16_t width = (uint16_t)cel[2] | ((uint16_t)cel[3] << 8);
    uint16_t height = (uint16_t)cel[4] | ((uint16_t)cel[5] << 8);
    if (width == 0 || height == 0 || width > 640 || height > 480) {
        return 0;
    }
    const uint8_t *stream = cel + 6;
    uint32_t total_px = (uint32_t)width * (uint32_t)height;
    if ((comp_type & 5U) == 0U) {
        return 0;
    }
    uint32_t out_idx = 0;
    uint32_t pos = 0;
    while (out_idx < total_px) {
        uint8_t ctrl = stream[pos++];
        if (ctrl == 0x00U) {
            uint8_t skip_len = stream[pos++];
            out_idx += skip_len;
        } else if (ctrl == 0xFFU) {
            uint8_t color = stream[pos++];
            uint8_t run_len = stream[pos++];
            for (uint32_t rr = 0; rr < run_len && out_idx < total_px; rr++) {
                int32_t px = dst_x + (int32_t)(out_idx % width);
                int32_t py = dst_y + (int32_t)(out_idx / width);
                if (px >= 0 && px < HAL_SCREEN_WIDTH && py >= 0 && py < HAL_SCREEN_HEIGHT) {
                    dst[gr_row(py) * HAL_SCREEN_WIDTH + px] = color;
                }
                out_idx++;
            }
        } else {
            for (uint32_t rr = 0; rr < ctrl && out_idx < total_px; rr++) {
                uint8_t color = stream[pos++];
                int32_t px = dst_x + (int32_t)(out_idx % width);
                int32_t py = dst_y + (int32_t)(out_idx / width);
                if (px >= 0 && px < HAL_SCREEN_WIDTH && py >= 0 && py < HAL_SCREEN_HEIGHT) {
                    dst[gr_row(py) * HAL_SCREEN_WIDTH + px] = color;
                }
                out_idx++;
            }
        }
    }
    return 1;
}

static inline uint32_t FUN_00416518(uint32_t arg_1, uint32_t arg_2, uint32_t arg_3, uint32_t arg_4) {
    int32_t rx = (int16_t)arg_1;
    int32_t ry = (int16_t)arg_2;
    int32_t rw = (int16_t)arg_3;
    int32_t rh = (int16_t)arg_4;
    uint8_t *dst = gr_page0_surf();
    const uint8_t *src = gr_page1_surf();
    if (dst == NULL || src == NULL) {
        return 0;
    }
    for (int32_t yy = 0; yy < rh; yy++) {
        int32_t py = ry + yy;
        if (py < 0 || py >= HAL_SCREEN_HEIGHT) {
            continue;
        }
        for (int32_t xx = 0; xx < rw; xx++) {
            int32_t px = rx + xx;
            if (px >= 0 && px < HAL_SCREEN_WIDTH) {
                dst[gr_row(py) * HAL_SCREEN_WIDTH + px] = src[gr_row(py) * HAL_SCREEN_WIDTH + px];
            }
        }
    }
    return 1;
}

static inline uint32_t FUN_00417ea8(uint32_t arg_1, uint32_t arg_2) {
    const int16_t *rect = (const int16_t *)hal_guest_to_host(arg_1);
    int32_t dst_x = (int16_t)(arg_2 & 0xFFFFU);
    int32_t dst_y = (int16_t)((arg_2 >> 16) & 0xFFFFU);
    uint8_t *dst = gr_active_surf();
    const uint8_t *src = gr_other_surf();
    if (rect == NULL || dst == NULL || src == NULL) {
        return 0;
    }
    int32_t sx = rect[0];
    int32_t sy = rect[1];
    int32_t rw = rect[2];
    int32_t rh = rect[3];
    for (int32_t yy = 0; yy < rh; yy++) {
        int32_t py_s = sy + yy;
        int32_t py_d = dst_y + yy;
        if (py_s < 0 || py_s >= HAL_SCREEN_HEIGHT || py_d < 0 || py_d >= HAL_SCREEN_HEIGHT) {
            continue;
        }
        for (int32_t xx = 0; xx < rw; xx++) {
            int32_t px_s = sx + xx;
            int32_t px_d = dst_x + xx;
            if (px_s >= 0 && px_s < HAL_SCREEN_WIDTH && px_d >= 0 && px_d < HAL_SCREEN_WIDTH) {
                dst[gr_row(py_d) * HAL_SCREEN_WIDTH + px_d] = src[gr_row(py_s) * HAL_SCREEN_WIDTH + px_s];
            }
        }
    }
    return 1;
}

static inline uint32_t FUN_00417f00(uint32_t arg_1) {
    const int16_t *rect = (const int16_t *)hal_guest_to_host(arg_1);
    uint8_t *dst = gr_page0_surf();
    const uint8_t *src = gr_page1_surf();
    if (rect == NULL || dst == NULL || src == NULL) {
        return 0;
    }
    int32_t rx = rect[0];
    int32_t ry = rect[1];
    int32_t rw = rect[2];
    int32_t rh = rect[3];
    for (int32_t yy = 0; yy < rh; yy++) {
        int32_t py = ry + yy;
        if (py < 0 || py >= HAL_SCREEN_HEIGHT) {
            continue;
        }
        for (int32_t xx = 0; xx < rw; xx++) {
            int32_t px = rx + xx;
            if (px >= 0 && px < HAL_SCREEN_WIDTH) {
                dst[gr_row(py) * HAL_SCREEN_WIDTH + px] = src[gr_row(py) * HAL_SCREEN_WIDTH + px];
            }
        }
    }
    return 1;
}

static inline uint32_t FUN_00415581(uint32_t arg_1, uint32_t arg_2, uint32_t arg_3) {
    if (arg_1 == 0U || arg_2 == 0U) {
        return 0U;
    }
    if (G_U32(arg_1) == 0U) {
        G_U32(arg_1) = arg_2;
        G_U32(arg_1 + 4U) = arg_2;
        G_U32(arg_2) = 0U;
        G_U32(arg_2 + 4U) = 0U;
        return arg_2;
    }
    uint32_t cur = G_U32(arg_1);
    uint32_t prev = 0U;
    int32_t pos = 0;
    while (cur != 0U) {
        int16_t cmp = (int16_t)rr32_call_indirect_2(arg_3, cur, arg_2);
        if (cmp < 0) {
            break;
        }
        pos++;
        prev = cur;
        cur = G_U32(cur);
    }
    if (cur == 0U) {
        G_U32(arg_1 + 4U) = arg_2;
    } else {
        G_U32(cur + 4U) = arg_2;
    }
    G_U32(arg_2) = cur;
    G_U32(arg_2 + 4U) = prev;
    if (prev != 0U) {
        G_U32(prev) = arg_2;
    }
    if (pos == 0) {
        G_U32(arg_1) = arg_2;
    }
    return arg_2;
}

#endif
