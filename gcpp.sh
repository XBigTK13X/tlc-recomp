git clone --depth 1 https://github.com/godotengine/godot-cpp.git thirdparty/godot-cpp
godot --headless --dump-extension-api-with-docs
mv extension_api.json thirdparty/godot-cpp/gdextension/extension_api.json