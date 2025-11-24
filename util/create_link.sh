#!/bin/bash
#
# ======================================================
# Script Name : create_lib_symlinks.sh
# 描述：自动为所有 lib*.so.1 文件创建 .so 符号链接。
# 用法：./create_lib_symlinks.sh [options] <directory_path>
#
# 选项：
# -r, --recursive 递归搜索子目录。
# -h, --help 显示帮助信息。
#
# 示例：
# ./create_lib_symlinks.sh /usr/local/lib
# ./create_lib_symlinks.sh -r ./target/sysroot/usr/local/lib
# ======================================================

# --- Color definitions ---
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
NC='\033[0m' # No Color

# --- Global variables ---
RECURSIVE=false
TARGET_DIR=""
CREATED_COUNT=0
SKIPPED_COUNT=0

# --- Usage function ---
usage() {
    grep '^#' "$0" | sed 's/^#//' | sed 's/^ //'
    exit 0
}

# --- Check arguments ---
parse_args() {
    if [ $# -eq 0 ]; then
        usage
    fi

    while [[ $# -gt 0 ]]; do
        case "$1" in
            -r|--recursive)
                RECURSIVE=true
                shift
                ;;
            -h|--help)
                usage
                ;;
            *)
                TARGET_DIR="$1"
                shift
                ;;
        esac
    done

    if [ -z "$TARGET_DIR" ]; then
        echo -e "${RED}Error:${NC} Missing directory argument"
        usage
    fi

    if [ ! -d "$TARGET_DIR" ]; then
        echo -e "${RED}Error:${NC} '$TARGET_DIR' is not a valid directory"
        exit 1
    fi
}

# --- Create symlinks ---
create_symlinks() {
    local dir=$1
    local files

    if $RECURSIVE; then
        files=$(find "$dir" -type f -name "lib*.so.1")
    else
        files=$(find "$dir" -maxdepth 1 -type f -name "lib*.so.1")
    fi

    if [ -z "$files" ]; then
        echo -e "${YELLOW}No lib*.so.1 files found in $dir${NC}"
        return
    fi

    while IFS= read -r file; do
        local base_name="${file%.so.1}.so"
        if [ -L "$base_name" ]; then
            echo -e "${YELLOW}Skip:${NC} $base_name (symlink already exists)"
            ((SKIPPED_COUNT++))
        else
            ln -s "$(basename "$file")" "$base_name"
            echo -e "${GREEN}Created:${NC} $(basename "$base_name") -> $(basename "$file")"
            ((CREATED_COUNT++))
        fi
    done <<< "$files"
}

# --- Main ---
main() {
    parse_args "$@"
    cd "$TARGET_DIR" || {
        echo -e "${RED}Error:${NC} Unable to change to directory $TARGET_DIR"
        exit 1
    }

    echo "Working directory: $(pwd)"
    echo "Recursive mode: $RECURSIVE"
    echo "---------------------------------------"

    create_symlinks "$(pwd)"

    echo "---------------------------------------"
    echo -e "${GREEN}Created:${NC} $CREATED_COUNT symlinks"
    echo -e "${YELLOW}Skipped:${NC} $SKIPPED_COUNT symlinks"
}

main "$@"
