#!/bin/bash

# 检查参数和目录是否有效
check_args() {
    if [ $# -ne 1 ]; then
        echo "Usage: $0 <directory_path>"
        exit 1
    fi

    if [ ! -d "$1" ]; then
        echo "Error: '$1' is not a valid directory"
        exit 1
    fi
}

# 切换到目标目录
change_dir() {
    local target_dir=$1
    cd "$target_dir" || {
        echo "Error: Unable to change to directory $target_dir"
        exit 1
    }
}

# 创建软链接
create_symlinks() {
    local dir=$1
    local found_files=false

    for file in lib*.so.1; do
        # 检查是否存在匹配的文件
        if [ ! -e "$file" ]; then
            continue
        fi

        found_files=true
        # 从文件名中提取基本名称(去掉.so.1后缀)
        local base_name="${file%.so.1}"
        if [ ! -L "$base_name.so" ]; then # 检查是否已有软链接
            ln -s "$file" "$base_name.so"
            echo "Created symlink: $base_name.so -> $file"
        else
            echo "Symlink $base_name.so already exists."
        fi
    done

    if [ "$found_files" = false ]; then
        echo "No lib*.so.1 files found in $dir"
    fi
}

# 主函数
main() {
    check_args "$@"
    change_dir "$1"
    create_symlinks "$1"
}

# 执行主函数
main "$@"
