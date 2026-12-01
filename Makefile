# Makefile for Ada Page Replacement Algorithms

# Compiler
GNATMAKE = gnatmake

# Project file
PROJECT = page_replacement.gpr

# Directories
SRC_DIR = .
OBJ_DIR = obj
BIN_DIR = bin

# Main executable
MAIN = test_page_replacement

.PHONY: all build run clean check

all: build

build: 
	$(GNATMAKE) -P $(PROJECT)

run: build
	./$(BIN_DIR)/$(MAIN)

# Randomised comparison with brute-force reference simulators (seed 6502)
check:
	mkdir -p $(OBJ_DIR) $(BIN_DIR)
	$(GNATMAKE) -gnat2022 -gnata -D $(OBJ_DIR) -o $(BIN_DIR)/check_page_replacement check_page_replacement.adb
	./$(BIN_DIR)/check_page_replacement

clean:
	rm -rf $(OBJ_DIR)/* $(BIN_DIR)/$(MAIN)

.PHONY: rebuild
rebuild: clean build
