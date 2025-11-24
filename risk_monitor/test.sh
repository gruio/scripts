#!/bin/bash

# 定义要操作的目录
DIR="/home/dsap/api_binary-20241212094230-debug_1.0.7_x86-64/usr/local/lib/cfg"

# 遍历目录中的所有符号链接
for LINK in "$DIR"/*.so; do
    # 检查是否是一个符号链接
    if [ -L "$LINK" ]; then
        # 获取符号链接的直接目标（不解析为最终目标）
        TARGET=$(readlink -n "$LINK")

        # 检查目标是否以斜杠开头（即是否为绝对路径）
        if [[ "$TARGET" == /* ]]; then
            # 如果是绝对路径，则提取文件名部分（不带路径）
            TARGET_FILENAME=$(basename "$TARGET")

            # 构造在同一目录下的新目标路径（仅文件名）
            NEW_TARGET="$DIR/$TARGET_FILENAME"

            # 检查新目标是否存在且是一个 .so.1 文件
            if [[ -e "$NEW_TARGET" && "$NEW_TARGET" == *".so.1" ]]; then
                # 如果是，则删除旧的符号链接
                echo "Removing old symlink: $LINK -> $TARGET"
                rm "$LINK"

                # 创建新的符号链接（不带路径）
                ln -s "$TARGET_FILENAME" "$LINK"
                echo "Created new symlink: $LINK -> $TARGET_FILENAME"
            fi
        fi
    fi
done
