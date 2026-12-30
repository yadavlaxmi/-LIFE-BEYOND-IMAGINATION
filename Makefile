# Relative paths only: the project folder name has spaces and a semicolon.
CXX ?= g++
PCH := core/build/pch/ks1/simulation.hpp.gch
FLAGS := -std=c++17 -O1 -fPIC -Wall -Wextra -Icore/build/pch -Icore/include -isystem core/third_party
SRC := $(wildcard core/src/*.cpp)
OBJ := $(SRC:core/src/%.cpp=core/build/%.o)
GC := tools/godot-cpp
.PHONY: all test bridge play clean web-core web import
all: bridge
# Compile the large JSON header once and reuse it.
$(PCH): core/include/ks1/simulation.hpp
	@mkdir -p $(dir $@)
	$(CXX) $(FLAGS) -w -x c++-header $< -o $@
core/build/%.o: core/src/%.cpp core/include/ks1/simulation.hpp $(PCH)
	@mkdir -p core/build
	$(CXX) $(FLAGS) -c $< -o $@
core/build/test_core: core/tests/test_core.cpp $(OBJ)
	$(CXX) $(FLAGS) $^ -o $@
test: core/build/test_core
	./core/build/test_core
bridge: game/bin/libks1.so
game/bin/libks1.so: bridge/ks1_bridge.cpp $(OBJ)
	@mkdir -p game/bin
	$(CXX) $(FLAGS) -shared -isystem $(GC)/include -isystem $(GC)/gen/include -isystem $(GC)/gdextension $^ $(GC)/bin/libgodot-cpp.linux.template_debug.x86_64.a -o $@
# Godot must import new scripts, fonts and sounds once before it can run them.
import: game/.godot/ks1.stamp
game/.godot/ks1.stamp: game/bin/libks1.so $(wildcard game/fonts/*.ttf game/audio/*.wav game/scripts/*.gd game/textures/*.png game/textures/*.hdr)
	./tools/godot/godot --headless --path game --import > core/build/import.log 2>&1 || (cat core/build/import.log; exit 1)
	@touch $@
# The same rules as WebAssembly, for the browser version.
WEB_SRC := bridge/ks1_web.cpp $(SRC)
WEB_OBJ := $(patsubst %.cpp,core/build/web/%.o,$(notdir $(WEB_SRC)))
EMXX := EM_CONFIG="$(CURDIR)/tools/emsdk/.emscripten" tools/emsdk/upstream/emscripten/em++
WEB_FLAGS := -std=c++17 -O2 -fwasm-exceptions -Wall -Wextra -Icore/include -isystem core/third_party
vpath %.cpp core/src bridge
core/build/web/%.o: %.cpp core/include/ks1/simulation.hpp
	@mkdir -p core/build/web
	$(EMXX) $(WEB_FLAGS) -c $< -o $@
core/build/web/ks1_core.js: $(WEB_OBJ)
	$(EMXX) $(WEB_FLAGS) $^ -o $@ -sMODULARIZE -sEXPORT_NAME=createKs1Core -sENVIRONMENT=web,node -sALLOW_MEMORY_GROWTH -sSTACK_SIZE=1MB -sEXPORTED_RUNTIME_METHODS=cwrap
web-core: core/build/web/ks1_core.js
web:
	tools/export_web.sh
play: import
	./tools/godot/godot --path game
clean:
	rm -rf core/build game/bin build/web
