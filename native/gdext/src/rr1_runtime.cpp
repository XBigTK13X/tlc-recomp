#include "rr1_runtime.hpp"

#include <cstring>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/core/class_db.hpp>

extern "C" {
#include "hal.h"
int rr32_init(void);
void rr32_tick_once(void);
}

using namespace godot;

RR1Runtime::RR1Runtime() {
    fb_bytes.resize(HAL_SCREEN_WIDTH * HAL_SCREEN_HEIGHT);
    pal_bytes.resize(256 * 4);
    fb_image = Image::create_empty(HAL_SCREEN_WIDTH, HAL_SCREEN_HEIGHT, false, Image::FORMAT_L8);
    fb_texture = ImageTexture::create_from_image(fb_image);
    pal_image = Image::create_empty(256, 1, false, Image::FORMAT_RGBA8);
    pal_texture = ImageTexture::create_from_image(pal_image);
}

RR1Runtime::~RR1Runtime() {
    stop_game();
}

void RR1Runtime::_bind_methods() {
    ClassDB::bind_method(D_METHOD("set_audio_player", "player"), &RR1Runtime::set_audio_player);
    ClassDB::bind_method(D_METHOD("set_headless_audio", "headless"), &RR1Runtime::set_headless_audio);
    ClassDB::bind_method(D_METHOD("set_virtual_clock", "virtual_clock"), &RR1Runtime::set_virtual_clock);
    ClassDB::bind_method(D_METHOD("register_dll_bytes", "dll_name", "bytes"), &RR1Runtime::register_dll_bytes);
    ClassDB::bind_method(D_METHOD("start_game", "data_dir", "save_dir"), &RR1Runtime::start_game);
    ClassDB::bind_method(D_METHOD("stop_game"), &RR1Runtime::stop_game);
    ClassDB::bind_method(D_METHOD("step_frame", "delta_ms"), &RR1Runtime::step_frame);
    ClassDB::bind_method(D_METHOD("push_mouse_move", "pos_x", "pos_y"), &RR1Runtime::push_mouse_move);
    ClassDB::bind_method(D_METHOD("push_mouse_button", "pos_x", "pos_y", "pressed"), &RR1Runtime::push_mouse_button);
    ClassDB::bind_method(D_METHOD("push_key", "win_vk", "pressed", "char_code"), &RR1Runtime::push_key);
    ClassDB::bind_method(D_METHOD("get_framebuffer_texture"), &RR1Runtime::get_framebuffer_texture);
    ClassDB::bind_method(D_METHOD("get_palette_texture"), &RR1Runtime::get_palette_texture);
    ClassDB::bind_method(D_METHOD("capture_rgba_image"), &RR1Runtime::capture_rgba_image);
    ClassDB::bind_method(D_METHOD("get_audio_play_count"), &RR1Runtime::get_audio_play_count);
    ClassDB::bind_method(D_METHOD("is_quit_requested"), &RR1Runtime::is_quit_requested);
}

void RR1Runtime::set_audio_player(AudioStreamPlayer *player) {
    audio_player = player;
}

void RR1Runtime::set_headless_audio(bool headless) {
    use_godot_audio = !headless;
}

void RR1Runtime::set_virtual_clock(bool virtual_clock) {
    use_virtual_clock = virtual_clock;
}

uint32_t RR1Runtime::on_clock_ms(void *user_ctx) {
    (void)user_ctx;
    return static_cast<uint32_t>(Time::get_singleton()->get_ticks_msec());
}

void RR1Runtime::on_audio_play(const uint8_t *pcm_data, uint32_t pcm_len, uint32_t sample_rate, void *user_ctx) {
    RR1Runtime *self = static_cast<RR1Runtime *>(user_ctx);
    if (self == nullptr || !self->use_godot_audio || self->audio_player == nullptr || pcm_data == nullptr || pcm_len == 0) {
        return;
    }
    PackedByteArray signed_pcm;
    signed_pcm.resize(static_cast<int64_t>(pcm_len));
    uint8_t *dst = signed_pcm.ptrw();
    for (uint32_t ii = 0; ii < pcm_len; ii++) {
        dst[ii] = static_cast<uint8_t>(pcm_data[ii] ^ 0x80U);
    }
    Ref<AudioStreamWAV> wav;
    wav.instantiate();
    wav->set_format(AudioStreamWAV::FORMAT_8_BITS);
    wav->set_mix_rate(static_cast<int32_t>(sample_rate));
    wav->set_stereo(false);
    wav->set_data(signed_pcm);
    self->audio_player->stop();
    self->audio_player->set_stream(wav);
    self->audio_player->play();
}

void RR1Runtime::on_audio_stop(void *user_ctx) {
    RR1Runtime *self = static_cast<RR1Runtime *>(user_ctx);
    if (self != nullptr && self->audio_player != nullptr) {
        self->audio_player->stop();
    }
}

bool RR1Runtime::register_dll_bytes(const String &dll_name, const PackedByteArray &bytes) {
    if (bytes.is_empty()) {
        return false;
    }
    CharString name_utf8 = dll_name.utf8();
    int slot = hal_register_dll_bytes(name_utf8.get_data(), bytes.ptr(), static_cast<uint32_t>(bytes.size()));
    return slot > 0;
}

bool RR1Runtime::start_game(const String &data_dir, const String &save_dir) {
    if (initialized) {
        stop_game();
    }
    hal_init();
    CharString data_utf8 = data_dir.utf8();
    CharString save_utf8 = save_dir.utf8();
    hal_set_data_dir(data_utf8.get_data());
    hal_set_save_dir(save_utf8.get_data());
    hal_set_clock_source(use_virtual_clock ? nullptr : &RR1Runtime::on_clock_ms, this);
    if (use_godot_audio && audio_player != nullptr) {
        HalAudioCallbacks callbacks;
        callbacks.play_fn = &RR1Runtime::on_audio_play;
        callbacks.stop_fn = &RR1Runtime::on_audio_stop;
        callbacks.user_ctx = this;
        hal_set_audio_callbacks(&callbacks);
    } else {
        hal_set_audio_callbacks(nullptr);
    }
    int init_ok = rr32_init();
    initialized = (init_ok != 0);
    if (initialized) {
        upload_textures();
    }
    return initialized;
}

void RR1Runtime::stop_game() {
    if (initialized) {
        hal_shutdown();
        initialized = false;
    }
}

void RR1Runtime::upload_textures() {
    const uint8_t *fb_src = hal_get_framebuffer();
    const uint32_t *pal_src = hal_get_palette_rgba();
    if (fb_src != nullptr) {
        std::memcpy(fb_bytes.ptrw(), fb_src, HAL_SCREEN_WIDTH * HAL_SCREEN_HEIGHT);
        fb_image->set_data(HAL_SCREEN_WIDTH, HAL_SCREEN_HEIGHT, false, Image::FORMAT_L8, fb_bytes);
        fb_texture->update(fb_image);
    }
    if (pal_src != nullptr) {
        std::memcpy(pal_bytes.ptrw(), pal_src, 256 * 4);
        pal_image->set_data(256, 1, false, Image::FORMAT_RGBA8, pal_bytes);
        pal_texture->update(pal_image);
    }
}

void RR1Runtime::step_frame(int32_t delta_ms) {
    if (!initialized) {
        return;
    }
    if (delta_ms < 0) {
        delta_ms = 0;
    }
    hal_advance_time(static_cast<uint32_t>(delta_ms));
    rr32_tick_once();
    if (hal_consume_dirty_flag()) {
        upload_textures();
    }
}

void RR1Runtime::push_mouse_move(int32_t pos_x, int32_t pos_y) {
    if (!initialized) {
        return;
    }
    hal_push_mouse_move(pos_x, pos_y);
}

void RR1Runtime::push_mouse_button(int32_t pos_x, int32_t pos_y, bool pressed) {
    if (!initialized) {
        return;
    }
    hal_push_mouse_button(pos_x, pos_y, pressed ? 1 : 0);
}

void RR1Runtime::push_key(int32_t win_vk, bool pressed, int32_t char_code) {
    if (!initialized) {
        return;
    }
    hal_push_key(static_cast<uint32_t>(win_vk), pressed ? 1 : 0, static_cast<uint32_t>(char_code));
}

Ref<ImageTexture> RR1Runtime::get_framebuffer_texture() const {
    return fb_texture;
}

Ref<ImageTexture> RR1Runtime::get_palette_texture() const {
    return pal_texture;
}

Ref<Image> RR1Runtime::capture_rgba_image() const {
    const uint8_t *fb_src = hal_get_framebuffer();
    const uint32_t *pal_src = hal_get_palette_rgba();
    PackedByteArray rgba_bytes;
    rgba_bytes.resize(HAL_SCREEN_WIDTH * HAL_SCREEN_HEIGHT * 4);
    uint8_t *dst = rgba_bytes.ptrw();
    for (uint32_t ii = 0; ii < HAL_SCREEN_WIDTH * HAL_SCREEN_HEIGHT; ii++) {
        uint32_t rgba = pal_src[fb_src[ii]];
        dst[ii * 4 + 0] = static_cast<uint8_t>(rgba & 0xFFU);
        dst[ii * 4 + 1] = static_cast<uint8_t>((rgba >> 8) & 0xFFU);
        dst[ii * 4 + 2] = static_cast<uint8_t>((rgba >> 16) & 0xFFU);
        dst[ii * 4 + 3] = 255;
    }
    return Image::create_from_data(HAL_SCREEN_WIDTH, HAL_SCREEN_HEIGHT, false, Image::FORMAT_RGBA8, rgba_bytes);
}

int32_t RR1Runtime::get_audio_play_count() const {
    return static_cast<int32_t>(hal_get_audio_play_count());
}

bool RR1Runtime::is_quit_requested() const {
    return hal_is_quit_requested() != 0;
}
