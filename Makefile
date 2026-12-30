# Relative paths only: the project folder name has spaces and a semicolon.
CXX ?= g++
PCH := core/build/pch/ks1/simulation.hpp.gch
FLAGS := -std=c++17 -O1 -fPIC -Wall -Wextra -Icore/build/pch -Icore/include -isystem core/third_party
SRC := $(wildcard core/src/*.cpp)
OBJ := $(SRC:core/src/%.cpp=core/build/%.o)
GC := tools/godot-cpp
.PHONY: all test bridge play clean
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
play: bridge
	./tools/godot/godot --path game
clean:
	rm -rf core/build game/bin
