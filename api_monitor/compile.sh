#!/bin/bash

# 设置严格模式
set -e

# 脚本说明
# 用途: 编译API监控相关组件并复制到目标目录

# 设置环境变量
COMPILE_PATH=/home/dsap/dsap_compile-tls-3_0.1.12_x86-64
BINARY_PATH=/home/dsap/dsap_binary-tls-3_0.1.12_x86-64

# 日志函数
log_info() {
    echo -e "\033[32m[INFO]\033[0m $1"
}

log_warn() {
    echo -e "\033[33m[WARN]\033[0m $1" >&2
}

log_error() {
    echo -e "\033[31m[ERROR]\033[0m $1" >&2
}

# 检查必要的目录是否存在
if [ ! -d "$COMPILE_PATH" ]; then
    log_error "编译路径不存在: $COMPILE_PATH"
    exit 1
fi

if [ ! -d "$BINARY_PATH" ]; then
    log_error "二进制路径不存在: $BINARY_PATH"
    exit 1
fi

# 定义路径变量
COMPILE_LOCAL="$COMPILE_PATH/target/sysroot/usr/local"
COMPILE_LIB_PATH="$COMPILE_LOCAL/lib"
COMPILE_CROSSBOW_PATH="$COMPILE_LIB_PATH/crossbow"

CFG_INCLUDE_PATH="$COMPILE_LIB_PATH/cfg"
COMMON_INCLUDE_PATH="$COMPILE_LOCAL/include/common"
COMMON_LIB_PATH="$COMPILE_PATH/api_monitor/src-plugins-cfgd/cfg_util"
COMMIN_PC="$COMPILE_LIB_PATH/pkgconfig/libcommon.pc"

BINARY_LIB_PATH="$BINARY_PATH/usr/local/lib"
BINARY_CROSSBOW_PATH="$BINARY_LIB_PATH/crossbow"

# 确保目标目录存在
mkdir -p "$BINARY_LIB_PATH/cfg" "$BINARY_CROSSBOW_PATH"

# 编译命令
COMPILE_CMD="$COMPILE_PATH/build/build.sh --targets clean build --arch x86_64 --job-cpus 8 --debug --paths"

# 复制文件函数
copy_file() {
    local src=$1
    local dest=$2
    local dest_dir=$(dirname "$dest")

    # 确保目标目录存在
    if [ ! -d "$dest_dir" ]; then
        mkdir -p "$dest_dir"
        if [ $? -ne 0 ]; then
            log_error "无法创建目录: $dest_dir"
            return 1
        fi
    fi

    if [ ! -f "$src" ]; then
        log_error "源文件不存在: $src"
        return 1
    fi

    if [ -f "$dest" ]; then
        if cmp -s "$src" "$dest"; then
            log_info "文件相同，跳过复制: $dest"
            return 0
        fi
    fi

    /bin/cp "$src" "$dest"
    if [ $? -eq 0 ]; then
        log_info "成功复制: $src -> $dest"
    else
        log_error "复制失败: $src -> $dest"
        return 1
    fi
}

# 编译和复制cfg函数
compile_and_copy_cfg() {
    log_info "正在编译 cfg..."

    if ! $COMPILE_CMD "./api_monitor/src-plugins-cfgd/libcfg"; then
        log_error "编译 cfg 失败"
        return 1
    fi

    local libs="libapi_processor_label.so.1 libapi_processor_dict.so.1 libapi_processor_app.so.1 libapi_processor_whitelist.so.1 libapi_processor_blacklist.so.1 libapi_flusher_identity.so.1 libapi_flusher_strategy.so.1 libapi_flusher_rule_rel.so.1 libapi_flusher_snort.so.1 libapi_flusher_rule.so.1 libapi_processor_merge_rule.so.1"

    for lib in $libs; do
        copy_file "$CFG_INCLUDE_PATH/$lib" "$BINARY_LIB_PATH/cfg/$lib"
    done

    log_info "cfg 编译和复制完成"
    return 0
}

# 编译和复制common函数
compile_and_copy_common() {
    log_info "正在编译 common..."

    if ! $COMPILE_CMD "./api_monitor/src-plugins-cfgd/common"; then
        log_error "编译 common 失败"
        return 1
    fi

    # 复制到compile路径
    copy_file "$COMMIN_PC" "$COMMON_LIB_PATH/libcommon.pc"
    copy_file "$COMMON_INCLUDE_PATH/common_header.h" "$COMMON_LIB_PATH/common_header.h"
    copy_file "$COMPILE_LIB_PATH/libcommon.so" "$COMMON_LIB_PATH/libcommon.so"
    copy_file "$COMPILE_LIB_PATH/libcommon.so.1" "$COMMON_LIB_PATH/libcommon.so.1"
    # 复制到binary路径
    copy_file "$COMPILE_LIB_PATH/libcommon.so.1" "$BINARY_LIB_PATH/libcommon.so.1"
    copy_file "$COMMON_INCLUDE_PATH/common_header.h" "$COMPILE_LOCAL/include/common_header.h"

    log_info "common 编译和复制完成"
    return 0
}

# 编译和复制crossbow函数
compile_and_copy_crossbow() {
    log_info "正在编译 crossbow..."

    if ! $COMPILE_CMD "./api_monitor/src-plugins-crossbow"; then
        log_error "编译 crossbow 失败"
        return 1
    fi

    local libs="libprocessor_api_risk.so.1 libflusher_api_risk.so.1"

    for lib in $libs; do
        copy_file "$COMPILE_CROSSBOW_PATH/$lib" "$BINARY_CROSSBOW_PATH/$lib"
    done

    log_info "crossbow 编译和复制完成"
    return 0
}

# 编译和复制processor函数
compile_and_copy_processor() {
    log_info "正在编译 processor..."

    if ! $COMPILE_CMD "./api_monitor/src-plugins-crossbow/processors/processor_api_risk"; then
        log_error "编译 processor 失败"
        return 1
    fi

    copy_file "$COMPILE_CROSSBOW_PATH/libprocessor_api_risk.so.1" "$BINARY_CROSSBOW_PATH/libprocessor_api_risk.so.1"

    log_info "processor 编译和复制完成"
    return 0
}

# 编译和复制flusher函数
compile_and_copy_flusher() {
    log_info "正在编译 flusher..."

    if ! $COMPILE_CMD "./api_monitor/src-plugins-crossbow/flushers/flusher_api_risk"; then
        log_error "编译 flusher 失败"
        return 1
    fi

    copy_file "$COMPILE_CROSSBOW_PATH/libflusher_api_risk.so.1" "$BINARY_CROSSBOW_PATH/libflusher_api_risk.so.1"

    log_info "flusher 编译和复制完成"
    return 0
}

# 显示帮助信息
show_help() {
    cat <<EOF
用法: $(basename "$0") [选项] [目标]

选项:
  -h, --help     显示此帮助信息并退出
  -v, --version  显示版本信息并退出

目标:
  common         编译并复制common库
  cfg            编译并复制cfg库
  crossbow       编译并复制所有crossbow库
  processor      仅编译并复制processor库
  flusher        仅编译并复制flusher库

如果未指定目标，将编译并复制common、cfg和crossbow。
EOF
}

# 显示版本信息
show_version() {
    echo "$(basename "$0") 版本 1.0.0"
}

# 主函数
main() {
    # 处理命令行参数
    if [ $# -eq 0 ]; then
        log_info "未指定目标，将编译common、cfg和crossbow"
        compile_and_copy_common && compile_and_copy_cfg && compile_and_copy_crossbow
    else
        case "$1" in
        -h | --help)
            show_help
            ;;
        -v | --version)
            show_version
            ;;
        common)
            compile_and_copy_common
            ;;
        cfg)
            compile_and_copy_cfg
            ;;
        crossbow)
            compile_and_copy_crossbow
            ;;
        processor)
            compile_and_copy_processor
            ;;
        flusher)
            compile_and_copy_flusher
            ;;
        *)
            log_error "未知的目标: $1"
            show_help
            exit 1
            ;;
        esac
    fi
}

# 调用主函数
cd "$COMPILE_PATH" || {
    log_error "无法切换到目录: $COMPILE_PATH"
    exit 1
}

main "$@"
exit 0
