# Host tests and Android binaries.
CC      ?= gcc
OUT     ?= build
CFLAGS  ?= -O2
CFLAGS  += -Wall -Wextra -Wshadow -std=gnu11 -D_FILE_OFFSET_BITS=64

all: $(OUT)/oblivd $(OUT)/oblivion_threadpinner

$(OUT)/oblivd: daemon/oblivd.c
	@mkdir -p $(OUT)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $<

$(OUT)/oblivion_threadpinner: daemon/threadpinner.c
	@mkdir -p $(OUT)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $<

test: all
	sh tests/test_oblivd.sh $(OUT)/oblivd
	sh tests/test_threadpinner.sh $(OUT)/oblivion_threadpinner
	sh tests/test_modules.sh

clean:
	rm -rf build dist

.PHONY: all test clean
