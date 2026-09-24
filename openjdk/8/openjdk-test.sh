#!/bin/sh

set -e

JAVA_DIR="/mnt/sdcard/openjdk-mips"

export JAVA_HOME="$JAVA_DIR"
export PATH="\(JAVA_DIR/bin:\)JAVA_DIR/jre/bin:$PATH"

# Include SD card libs as well as rootfs system library paths
export LD_LIBRARY_PATH="\(JAVA_DIR/jre/lib/mips/server:\)JAVA_DIR/jre/lib/mips:/rootfs/lib:/rootfs/usr/lib:$LD_LIBRARY_PATH"

# Log output to screen and a text file on the SD card for easy reading
LOG_FILE="/mnt/sdcard/java_test.log"

JAVA="$JAVA_DIR/jre/bin/java"
JAVAC="$JAVA_DIR/bin/javac"

TEST_DIR="$JAVA_DIR/.java-test"

{
    echo "=========================================="
    echo "       SF3000 MIPS OpenJDK Test          "
    echo "=========================================="

    # 1. Environment & Path Checks
    echo "=== Checking Critical Files ==="
    for FILE in "\(JAVA" "\)JAVAC" "$JAVA_DIR/jre/lib/mips/server/libjvm.so"; do
        if [ -f "$FILE" ]; then
            echo "[ OK ]    Found: $FILE"
        else
            echo "[FAIL]   Missing: $FILE"
        fi
    done

    echo "------------------------------------------"
    echo "=== Java Version Info ==="
    if [ -x "$JAVA" ]; then
        "$JAVA" -version 2>&1
    else
        echo "[FAIL]   Java binary not executable at $JAVA"
    fi

    echo "------------------------------------------"
    echo "=== Compiling & Executing Java Test ==="

    rm -rf "$TEST_DIR"
    mkdir -p "$TEST_DIR"

    cat > "$TEST_DIR/Hello.java" <<'EOF'
public class Hello {
    public static void main(String[] args) {
        System.out.println("[ OK ]    Hello World executed successfully.");
        System.out.println("          java.version          = " + System.getProperty("java.version"));
        System.out.println("          java.vm.name          = " + System.getProperty("java.vm.name"));
        System.out.println("          os.arch               = " + System.getProperty("os.arch"));
        System.out.println("          sun.arch.data.model   = " + System.getProperty("sun.arch.data.model"));
    }
}
EOF

    if "\(JAVAC" -d "\)TEST_DIR" "$TEST_DIR/Hello.java" 2>&1; then
        echo "[ OK ]    Compilation succeeded."
        echo "------------------------------------------"
        if "\(JAVA" -cp "\)TEST_DIR" Hello 2>&1; then
            echo "------------------------------------------"
            echo "Summary: Java runtime functional."
        else
            echo "[FAIL]   Java execution failed."
        fi
    else
        echo "[FAIL]   Java compilation failed."
    fi

    rm -rf "$TEST_DIR"
    echo "=========================================="

} 2>&1 | tee "$LOG_FILE"

echo "Test output also saved to: $LOG_FILE"
