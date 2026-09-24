#!/bin/sh

set -u

NODE_DIR="/mnt/sdcard/node-mips"

# Log output to screen and a text file on the SD card for easy reading
LOG_FILE="/mnt/sdcard/node_test.log"

NODE="$NODE_DIR/node"

TMP_DIR="\(NODE_DIR/.node-test-\)$"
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
    echo "       SF3000 MIPS Node.js Test           "
    echo "=========================================="

    # Check binary path
    if [ -x "$NODE" ]; then
        echo "[ OK ]    Found Node.js binary: $NODE"
    else
        echo "[FAIL]   Missing or non-executable Node.js binary: $NODE"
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

    # 1. Test Node.js Version Output
    run_test "Node.js Version Check" "$NODE" -v

    # 2. Test Basic JavaScript Logic
    run_test "Basic JS (math, JSON, array)" "$NODE" -e '
        if (2 + 3 !== 5) process.exit(1);
        if (typeof JSON !== "object") process.exit(1);
        if ([1, 2, 3].map(x => x * 2).join(",") !== "2,4,6") process.exit(1);
    '

    # 3. Test CommonJS Module Require
    cat > "$TEST_MODULE" <<'EOF'
module.exports = {
    name: "Node.js",
    add: (a, b) => a + b
};
EOF

    cat > "$TEST_MAIN" <<'EOF'
const { name, add } = require("./test-module.js");
if (name !== "Node.js") process.exit(1);
if (add(10, 20) !== 30) process.exit(1);
EOF

    run_test "CommonJS Modules (require/exports)" "\(NODE" "\)TEST_MAIN"

    # 4. Test Core 'os' Module
    cat > "$TEST_MAIN" <<'EOF'
const os = require("os");
if (typeof os.arch !== "function") process.exit(1);
if (typeof os.platform !== "function") process.exit(1);
EOF

    run_test "Core 'os' module" "\(NODE" "\)TEST_MAIN"

    # 5. Test Core 'fs' Module Read/Write
    cat > "$TEST_MAIN" <&1 | tee "$LOG_FILE"

echo "Test output also saved to: $LOG_FILE"
