#!/bin/bash

# 设置常量路径
BUILD_SCRIPT="/home/devel/dsap_compile-release_V0.1.9_x86-64/build/build.sh"

COMPILE_DIR="/home/devel/dsap_compile-release_V0.1.9_x86-64"
LIB_DIR_TARGET="$COMPILE_DIR/target/sysroot/usr/local/lib"
PROCESSORS_DIR="$COMPILE_DIR/src-plugins-crossbow/processors"
RISK_UTIL_DIR="$PROCESSORS_DIR/risk_util/obj"

BINARY_DIR="/home/devel/dsap_binary-release_V0.1.9_x86-64"
LIB_DIR_BINARY="$BINARY_DIR/usr/local/lib"
LIB_CFG_DIR="$LIB_DIR_BINARY/cfg"
LIB_CROSSBOW_DIR="$LIB_DIR_BINARY/crossbow"

# 编译函数：构建指定的路径
build_target() {
    local paths=$1
    echo "Building target: $paths"

    if ! $BUILD_SCRIPT --targets clean build --arch x86_64 --job-cpus 8 --debug --paths "$paths"; then
        echo "ERROR: Build failed for $paths"
        exit 1
    fi

    echo "Build completed successfully for $paths"
}

# 库拷贝和软链接函数
copy_libs() {
    local source=$1
    local dest=$2

    # 确定版本文件
    local source_version="${source}.1"

    # 检查源文件是否存在
    if [ ! -f "$source_version" ]; then
        echo "ERROR: Source file $source_version does not exist."
        exit 1
    fi

    # 检查并创建目标目录
    if [ ! -d "$dest" ]; then
        echo "Creating destination directory: $dest"
        mkdir -p "$dest"
    fi

    # 拷贝文件
    echo "Copying $source_version to $dest"
    if ! /bin/cp -v "$source_version" "$dest"; then
        echo "ERROR: Failed to copy $source_version to $dest"
        exit 1
    fi

    # 创建软链接 -- 相对路径的软连接
    local lib_name="$(basename $source)"
    local dest_link="$dest/$lib_name"

    if [ ! -L "$dest_link" ]; then
        echo "Creating symbolic link: $dest_link -> $lib_name.1"
        ln -s "$lib_name.1" "$dest_link"
    else
        echo "Symbolic link $dest_link already exists."
    fi

    # # 创建软链接 -- 绝对路径的软连接
    # local dest_link="$dest/$(basename $source)"
    # if [ ! -L "$dest_link" ]; then
    #     echo "Creating symbolic link: $dest_link -> $dest/$(basename $source_version)"
    #     ln -s "$dest/$(basename $source_version)" "$dest_link"
    # else
    #     echo "Symbolic link $dest_link already exists."
    # fi
}

# 循环处理库文件的拷贝
copy_libs_batch() {
    local lib_list=("${!1}")
    local source_dir=$2
    local dest_dir=$3

    for lib in "${lib_list[@]}"; do
        copy_libs "$source_dir/$lib" "$dest_dir"
    done
}

# 库文件列表
cfg_libs=(
    "libcfg_util.so"
    "libimport_business.so"
    "libbusiness_system.so"
    "libwhite_ip.so"
    "libwhite_url.so"
    "libwhite_file.so"
    "libwhite_email.so"
    "liblabel_md5.so"
    "liblabel_combination.so"
    "liblabel_sens.so"
    "liblabel_class.so"
    "liboper_abroad.so"
    "liboper_class.so"
    "liboper_file_size.so"
    "liboper_file_type.so"
    "liboper_ip.so"
    "liboper_proto.so"
    "librisk.so"
)

crossbow_libs=(
    "libprocessor_flow_stats.so"
    "libprocessor_risk_monitor.so"
    "libflusher_risk_monitor.so"
)

# 主流程函数，接收参数控制
run_process() {
    local target=$1

    case "$target" in
    "cfg" | "")
        echo ">>> Building and copying cfg libraries..."
        build_target "./src-plugins-cfgd"
        copy_libs_batch cfg_libs[@] "$LIB_DIR_TARGET/cfg" "$LIB_CFG_DIR"
        ;;

    "risk_util" | "")
        echo ">>> Building and copying risk_util libraries..."
        build_target "./src-plugins-crossbow/processors/risk_util"
        copy_libs "$RISK_UTIL_DIR/librisk_util.so" "$LIB_DIR_BINARY"
        /bin/cp "$LIB_DIR_TARGET/pkgconfig/librisk_util.pc" "$RISK_UTIL_DIR/"
        copy_libs "$RISK_UTIL_DIR/librisk_util.so" "$PROCESSORS_DIR/processor_util/obj"
        ;;

    "crossbow" | "")
        echo ">>> Building and copying crossbow libraries..."
        build_target "./src-plugins-crossbow"
        copy_libs_batch crossbow_libs[@] "$LIB_DIR_TARGET/crossbow" "$LIB_CROSSBOW_DIR"
        ;;

    *)
        echo "ERROR: Unknown target: $target"
        exit 1
        ;;
    esac
}

# 判断传入的参数，调用相应的流程
if [ $# -eq 0 ]; then
    echo "No target specified, running all tasks..."
    run_process "cfg"
    run_process "risk_util"
    run_process "crossbow"
else
    for target in "$@"; do
        run_process "$target"
    done
fi

echo ">>> Build and copy process completed."
