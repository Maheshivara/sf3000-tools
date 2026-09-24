#!/bin/sh

PY_DIR="/mnt/sdcard/python-mips-3.11.16"

export PYTHONHOME="$PY_DIR"
export PYTHONPATH="$PY_DIR/lib/python3.11"

# Include SD card libs as well as rootfs system library paths
export LD_LIBRARY_PATH="$PY_DIR/lib:/rootfs/lib:/rootfs/usr/lib:$LD_LIBRARY_PATH"

# Log output to screen and a text file on the SD card for easy reading
LOG_FILE="/mnt/sdcard/python_test.log"

"$PY_DIR/bin/python3.11" - << 'EOF' 2>&1 | tee "$LOG_FILE"
import sys

print("==========================================")
print(" SF3000 MIPS CPython Test ")
print("==========================================")
print(f"Python Version: {sys.version.split()[0]}")
print(f"Architecture:   {sys.platform}")
print("------------------------------------------")

# 1. Test Standard C-Extensions
modules_to_test = [
    ("readline", "GNU Readline Engine"),
    ("_curses", "Ncurses C Extension"),
    ("ctypes", "libffi C Foreign Function Interface"),
    ("zlib", "zlib Compression"),
    ("bz2", "bzip2 Compression"),
    ("lzma", "lzma/xz Compression"),
    ("math", "C Math Library"),
]

passed = 0
failed = 0

for mod_name, desc in modules_to_test:
    try:
        mod = __import__(mod_name)
        print(f"[ OK ]   {mod_name:<10} - {desc}")
        passed += 1
    except ImportError as e:
        print(f"[FAIL] {mod_name:<10} - {desc} ({e})")
        failed += 1

print("------------------------------------------")

# 2. Non-Interactive Readline Functionality Check
try:
    import readline

    # Test internal readline history operations without requiring keypresses
    readline.add_history("test_command_1")
    readline.add_history("test_command_2")
    history_len = readline.get_current_history_length()
    last_item = readline.get_history_item(history_len)

    if last_item == "test_command_2":
        print("[ OK ]   readline history buffer functioning correctly.")
    else:
        print("[FAIL]   readline loaded, but history buffer failed.")
except Exception as e:
    print(f"[FAIL]   readline functional test failed: {e}")

print("------------------------------------------")
print(f"Summary: {passed} passed, {failed} failed.")
print("==========================================")
EOF

echo "Test output also saved to: $LOG_FILE"
