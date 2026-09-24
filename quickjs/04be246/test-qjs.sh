#!/bin/sh

set -u

QJS_DIR="/mnt/sdcard/quickjs-mips"

# Log output to screen and a text file on the SD card for easy reading
LOG_FILE="/mnt/sdcard/quickjs_test.log"

QJS="$QJS_DIR/qjs"

TMP_DIR="\(QJS_DIR/.qjs-test-\)$"
TEST_MODULE="$TMP_DIR/test-module.js"
TEST_MAIN="$TMP_DIR/test-main.js"
TEST_FILE="$TMP_DIR/filesystem-test.txt"

cleanup()
{
    rm -rf "$TMP_DIR"
}

trap cleanup EXIT INT TERM

{
    echo "=========================================="
    echo "       SF3000 MIPS QuickJS Test          "
    echo "=========================================="

    # Check binary path
    if [ -x "$QJS" ]; then
        echo "[ OK ]    Found QuickJS binary: $QJS"
    else
        echo "[FAIL]   Missing or non-executable QuickJS binary: $QJS"
    fi

    echo "------------------------------------------"

    mkdir -p "$TMP_DIR"
    passed=0
    failed=0

    # Helper function to print results
    run_test()
    {
        local name="$1"
        shift
        if "$@" >/dev/null 2>&1; then
            printf "[ OK ]   %-35s\n" "$name"
            passed=$((passed + 1))
        else
            printf "[FAIL]   %-35s\n" "$name"
            failed=$((failed + 1))
        fi
    }

    # 1. Test Basic JavaScript
    run_test "Basic JavaScript (math, JSON, array)" "$QJS" -e '
        if (2 + 3 !== 5) throw new Error("2 + 3 failed");
        if (typeof JSON !== "object") throw new Error("JSON unavailable");
        if ([1, 2, 3].map(x => x * 2).join(",") !== "2,4,6") throw new Error("Array.map failed");
    '

    # 2. Test ES Modules
    cat > "$TEST_MODULE" <<'EOF'
export const name = "QuickJS";
export function add(a, b) { return a + b; }
EOF

    cat > "$TEST_MAIN" <<'EOF'
import { name, add } from "./test-module.js";
if (name !== "QuickJS") throw new Error("module export failed");
if (add(10, 20) !== 30) throw new Error("module function failed");
EOF

    run_test "ES modules / import / export" "\(QJS" "\)TEST_MAIN"

    # 3. Test std module
    cat > "$TEST_MAIN" <<'EOF'
import * as std from "std";
if (typeof std.open !== "function") throw new Error("std.open unavailable");
if (typeof std.loadFile !== "function") throw new Error("std.loadFile unavailable");
EOF

    run_test "std module" "\(QJS" "\)TEST_MAIN"

    # 4. Test os module
    cat > "$TEST_MAIN" <<'EOF'
import * as os from "os";
if (typeof os.open !== "function") throw new Error("os.open unavailable");
if (typeof os.close !== "function") throw new Error("os.close unavailable");
if (typeof os.getcwd !== "function") throw new Error("os.getcwd unavailable");
EOF

    run_test "os module" "\(QJS" "\)TEST_MAIN"

    # 5. Test std filesystem read/write
    cat > "$TEST_MAIN" < "$TEST_MAIN" <&1 | tee "$LOG_FILE"

echo "Test output also saved to: $LOG_FILE"
