#ifndef RR1_RUNTIME_HPP
#define RR1_RUNTIME_HPP

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/image_texture.hpp>
#include <godot_cpp/classes/audio_stream_player.hpp>
#include <godot_cpp/classes/audio_stream_wav.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/string.hpp>

namespace godot {

class RR1Runtime : public Node {
    GDCLASS(RR1Runtime, Node)

private:
    bool initialized = false;
    Ref<Image> fb_image;
    Ref<ImageTexture> fb_texture;
    Ref<Image> pal_image;
    Ref<ImageTexture> pal_texture;
    PackedByteArray fb_bytes;
    PackedByteArray pal_bytes;
    AudioStreamPlayer *audio_player = nullptr;
    bool use_godot_audio = true;
    bool use_virtual_clock = false;

    static void on_audio_play(const uint8_t *pcm_data, uint32_t pcm_len, uint32_t sample_rate, void *user_ctx);
    static void on_audio_stop(void *user_ctx);
    static uint32_t on_clock_ms(void *user_ctx);

    void upload_textures();

protected:
    static void _bind_methods();

public:
    RR1Runtime();
    ~RR1Runtime();

    void set_audio_player(AudioStreamPlayer *player);
    void set_headless_audio(bool headless);
    void set_virtual_clock(bool virtual_clock);
    bool register_dll_bytes(const String &dll_name, const PackedByteArray &bytes);
    bool start_game(const String &data_dir, const String &save_dir);
    void stop_game();
    void step_frame(int32_t delta_ms);
    void push_mouse_move(int32_t pos_x, int32_t pos_y);
    void push_mouse_button(int32_t pos_x, int32_t pos_y, bool pressed);
    void push_key(int32_t win_vk, bool pressed, int32_t char_code);
    Ref<ImageTexture> get_framebuffer_texture() const;
    Ref<ImageTexture> get_palette_texture() const;
    Ref<Image> capture_rgba_image() const;
    int32_t get_audio_play_count() const;
    bool is_quit_requested() const;
};

}

#endif
