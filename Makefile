EXT =
ifeq ($(OS),Windows_NT)
	EXT = .exe
else
	ifeq ($(shell uname -s),Linux)
		OS_LINUX = true
	endif
endif

PROG = crux$(EXT)

SRC = src
TESTS = tests
BUILD_DIR = build
COLLECTIONS = -collection:src=$(SRC) -collection:lib=lib

is_true = $(filter 1 true TRUE yes YES on ON,$($(1)))

USE_URING = false
ifneq ($(call is_true,DUSE_URING),)
ifeq ($(OS_LINUX),)
$(error DUSE_URING can only be used on linux)
endif
$(info DUSE_URING is enabled)
USE_URING = true
endif

CC = odin
CFLAGS += \
	-strict-style \
	-vet-semicolon \
	-vet-cast $(COLLECTIONS) \
	-define:CRUX_USE_IO_URING=$(USE_URING) \
	-define:TRACY_MANUAL_LIFETIME=true \
	-vet-using-param

BUILD_FLAGS = -out:$(BUILD_DIR)/$(PROG) -extra-linker-flags="-Wl,-rpath,\$$ORIGIN:\$$ORIGIN/../lib"

.PHONY: release debug run test profile check clean codegen

all: release

# only build and test need the output path and linker flags, check doesn't
$(PROG) test: CFLAGS += $(BUILD_FLAGS)

# always compile Tracy in (the bindings need its symbols), but only start it manually
TRACY_CFLAGS = -O2 -fPIC -shared -Wl,-soname,tracy.so -DTRACY_ENABLE \
	-DTRACY_DELAYED_INIT -DTRACY_MANUAL_LIFETIME
TRACY_LIB = $(BUILD_DIR)/tracy.so
TRACY_LINK = lib/tracy/tracy.so

$(TRACY_LIB): lib/tracy/tracy/public/TracyClient.cpp Makefile
	@mkdir -p $(BUILD_DIR)
	$(info Compiling Tracy)
	$(CXX) $(TRACY_CFLAGS) $< -o $@ -lpthread -ldl

# the bindings import the library from lib/tracy/
$(TRACY_LINK): $(TRACY_LIB)
	ln -sfn $(CURDIR)/$< $@

release: CFLAGS += -vet-unused -o:speed -microarch:native
release: $(PROG)

debug: CFLAGS += -debug -o:none
debug: $(PROG)

$(PROG): codegen $(TRACY_LINK)
	@mkdir -p $(BUILD_DIR)
	$(CC) build $(SRC) $(CFLAGS)

GENERATED_CODE = src/items/generated.odin
codegen: $(GENERATED_CODE)

DELETE_CONFLICTING_OUTPUTS ?= false

$(GENERATED_CODE): misc/codegen.odin
	@mkdir -p $(BUILD_DIR)
	# we can assume CWD is the root of the project
	$(CC) run misc/codegen.odin -file -out:$(BUILD_DIR)/codegen$(EXT) -- \
		--output-file $(GENERATED_CODE) \
		--delete-conflicting-outputs=$(DELETE_CONFLICTING_OUTPUTS)

run: debug
	./$(BUILD_DIR)/$(PROG) $(ARGS)

test: CFLAGS += -define:ODIN_TEST_LOG_LEVEL=warning -define:ODIN_TEST_FANCY=false -define:ODIN_TEST_SHORT_LOGS=true -debug -keep-executable
test:
	@mkdir -p $(BUILD_DIR)
	$(CC) test $(TESTS) $(CFLAGS)


profile: CFLAGS += -define:TRACY_ENABLE=true -debug
profile: release
	./$(BUILD_DIR)/$(PROG)

check:
	$(CC) check $(SRC) $(CFLAGS) -debug

clean:
	-@rm -r $(BUILD_DIR) $(TRACY_LINK)
