#!/bin/bash
#
# DLP编译脚本
# 用途: 编译DLP监控相关组件并复制到目标目录
# 版本: 1.0.6 (最终修复通配符循环中断问题)
# 日期: $(date +%Y-%m-%d)

# 严格模式 - 如果命令返回非零状态，则立即退出脚本
set -e

###################
# 颜色和格式定义
###################
BOLD="\033[1m"
GREEN="\033[32m"
YELLOW="\033[33m"
RED="\033[31m"
BLUE="\033[34m"
CYAN="\033[36m"
RESET="\033[0m"

# 格式化输出函数
print_header() {
    echo -e "\n${BOLD}${BLUE}=== $1 ===${RESET}\n"
}

print_step() {
    echo -e "${BOLD}${CYAN}>>> $1${RESET}"
}

###################
# 路径定义
###################
COMPILE_PATH="/home/dsap/dsap_compile-tls-3_0.1.12_x86-64"
BINARY_PATH="/home/dsap/dsap_binary_x86-64"

# 编译路径
COMPILE_LOCAL="$COMPILE_PATH/target/sysroot/usr/local"
COMPILE_LIB="$COMPILE_LOCAL/lib"
COMPILE_CFG="$COMPILE_LIB/cfg"
COMPILE_CROSSBOW="$COMPILE_LIB/crossbow"
COMPILE_PROCESSOR_PATH="$COMPILE_PATH/risk_monitor/src-plugins-crossbow/processors"

# 目标路径
BINARY_LIB="$BINARY_PATH/usr/local/lib"
BINARY_CFG="$BINARY_LIB/cfg"
BINARY_CROSSBOW="$BINARY_LIB/crossbow"

# 编译命令
BUILD_CMD="$COMPILE_PATH/build/build.sh --targets clean build --arch x86_64 --job-cpus 8 --debug --paths"

###################
# 辅助函数
###################

# 日志函数
log() {
    local level=$1
    local message=$2
    local color=$GREEN
    local timestamp=$(date "+%Y-%m-%d %H:%M:%S")

    case $level in
    "INFO") color=$GREEN ;;
    "WARN") color=$YELLOW ;;
    "ERROR") color=$RED ;;
    esac

    echo -e "${timestamp} ${color}[$level]${RESET} $message"
}

# 检查目录是否存在
check_dir() {
    local dir=$1
    if [ ! -d "$dir" ]; then
        log "ERROR" "目录不存在: $dir"
        exit 1
    fi
}

# 创建目录
create_dir() {
    local dir=$1
    if [ ! -d "$dir" ]; then
        mkdir -p "$dir" || {
            log "ERROR" "无法创建目录: $dir"
            exit 1
        }
        log "INFO" "创建目录: $dir"
    fi
}

# 复制文件
copy_file() {
    local src=$1
    local dest=$2

    # 确保目标目录存在
    create_dir "$(dirname "$dest")"

    # 检查源文件
    if [ ! -f "$src" ]; then
        log "WARN" "源文件不存在: $src"
        return 1
    fi

    # 复制文件 (使用 if/else 结构确保清晰的返回值)
    if cp -f "$src" "$dest"; then
        log "INFO" "复制: $src -> $dest"
        return 0
    else
        log "ERROR" "复制失败: $src -> $dest"
        return 1
    fi
}

# 编译目标
compile() {
    local target=$1
    print_step "编译: $target"

    if ! $BUILD_CMD "$target"; then
        log "ERROR" "编译失败: $target"
        return 1
    fi

    log "INFO" "编译成功: $target"
    return 0
}

# 复制带通配符的文件 (最终优化：使用 Bash 循环和通配符匹配，忽略找不到文件的错误)
copy_wildcard_files_robust() {
    local src_dir=$1
    local pattern=$2
    local dest_dir=$3
    local count=0

    # 确保目标目录存在
    create_dir "$dest_dir"

    log "INFO" "尝试复制匹配 $pattern 的文件从 $src_dir 到 $dest_dir"

    # 启用 nullglob, 这样如果模式不匹配任何文件，它会扩展为空字符串而不是模式本身
    shopt -s nullglob

    # *** 核心优化: 将匹配的文件先存入数组，以增强循环的稳定性 ***
    local files_to_process=($src_dir/$pattern)

    # 禁用 nullglob
    shopt -u nullglob

    log "INFO" "--- 发现 ${#files_to_process[@]} 个文件匹配 '$pattern' ---"

    # *** 关键修复: 临时关闭严格模式 (set +e)，防止循环内部或文件列表处理中
    # 任何微小的非零返回值（即使 copy_file 成功）导致脚本提前退出。
    set +e

    # 循环遍历数组进行复制
    for file in "${files_to_process[@]}"; do
        # 检查文件是否存在
        if [ -f "$file" ]; then
            # 明确定义文件名，防止 basename 在某些情况下返回非零
            local filename=$(basename "$file")
            log "INFO" ">>> 检查: 文件找到并开始复制: $filename" # Debug log

            # 明确检查 copy_file 的返回值，如果成功则增加计数
            if copy_file "$file" "$dest_dir/$filename"; then
                ((count++))
            fi

            log "INFO" ">>> 检查: 文件 $filename 处理完毕。当前成功数: $count" # Debug log
        fi
    done

    # 重新启用严格模式 (set -e)
    set -e

    if [ $count -eq 0 ]; then
        log "WARN" "没有找到匹配 $pattern 的文件 (已跳过)"
    else
        log "INFO" "成功复制了 $count 个匹配 $pattern 的文件"
    fi

    # 保证函数返回 0
    return 0
}

###################
# 主要功能函数
###################

# 编译和复制cfg
build_cfg() {
    print_header "开始处理 CFG"

    # 编译
    compile "./risk_monitor/src-plugins-cfgd/libcfg" || return 1

    # 复制普通文件
    print_step "复制 cfg 普通文件"
    local normal_libs=(
        "libcfg_util.so.1"
        "libimport_business.so.1"
        "libbusiness_system.so.1"
        "librisk.so.1"
        "libglobal_switch.so.1"
        "libapp_stat.so.1"
        "liburl_merge.so.1"
    )

    for lib in "${normal_libs[@]}"; do
        copy_file "$COMPILE_CFG/$lib" "$BINARY_CFG"
    done

    # 复制带通配符的文件 (使用更健壮的函数)
    print_step "复制 cfg 通配符文件 (如果存在)"
    local wildcard_patterns=(
        "libwhite*.so.1"
        "liblabel*.so.1"
        "liboper*.so.1"
    )

    for pattern in "${wildcard_patterns[@]}"; do
        copy_wildcard_files_robust "$COMPILE_CFG" "$pattern" "$BINARY_CFG"
    done

    log "INFO" "cfg 处理完成"
    return 0
}

# 新增函数：编译和复制 risk_base
build_risk_base() {
    print_header "开始处理 RISK_BASE"

    # 编译
    compile "./risk_monitor/src-plugins-crossbow/risk_base" || return 1

    # 复制文件
    print_step "复制 risk_base 文件"
    copy_file "$COMPILE_LIB/librisk_base.so.1" "$BINARY_LIB"

    log "INFO" "risk_base 处理完成"
    return 0
}

# 编译和复制risk_util
build_risk_util() {
    print_header "开始处理 RISK_UTIL"

    # 编译
    compile "./risk_monitor/src-plugins-crossbow/processors/risk_util" || return 1

    # 复制文件
    print_step "复制 risk_util 文件"
    # 复制普通文件
    copy_file "$COMPILE_PROCESSOR_PATH/risk_util/obj/librisk_util.so.1" "$COMPILE_PROCESSOR_PATH/processor_util/librisk_util.c"
    copy_file "$COMPILE_PROCESSOR_PATH/risk_util/risk_monitor_wrapper.h" "$COMPILE_PROCESSOR_PATH/processor_util"
    copy_file "$COMPILE_LIB/pkgconfig/librisk_util.pc" "$COMPILE_PROCESSOR_PATH/processor_util"

    # 复制risk_monitor_wrapper.h文件到./target/sysroot/usr/local/include/crossbow/编译环境下
    copy_file "$COMPILE_PROCESSOR_PATH/risk_util/risk_monitor_wrapper.h" "$COMPILE_LOCAL/include/crossbow/"

    # 复制 SO 文件到 BINARY_LIB
    copy_wildcard_files_robust "$COMPILE_PROCESSOR_PATH/risk_util/obj" "librisk_util.so*" "$BINARY_LIB"

    log "INFO" "risk_util 处理完成"
    return 0
}

# 编译和复制processor
build_processor() {
    print_header "开始处理 PROCESSOR"

    # 编译
    compile "./risk_monitor/src-plugins-crossbow/processors/processor_risk_monitor" || return 1

    # 复制文件
    print_step "复制 processor 文件"
    copy_file "$COMPILE_CROSSBOW/libprocessor_risk_monitor.so.1" "$BINARY_CROSSBOW"
    copy_file "$COMPILE_CROSSBOW/libprocessor_app_stat.so.1" "$BINARY_CROSSBOW"

    log "INFO" "processor 处理完成"
    return 0
}

# 编译和复制flusher
build_flusher() {
    print_header "开始处理 FLUSHER"

    # 编译
    compile "./risk_monitor/src-plugins-crossbow/flushers/flusher_risk_monitor" || return 1

    # 复制文件
    print_step "复制 flusher 文件"
    copy_file "$COMPILE_CROSSBOW/libflusher_risk_monitor.so.1" "$BINARY_CROSSBOW"

    log "INFO" "flusher 处理完成"
    return 0
}

# 编译和复制crossbow
build_crossbow() {
    print_header "开始处理 CROSSBOW"

    # 编译
    compile "./risk_monitor/src-plugins-crossbow" || return 1

    # 复制文件
    print_step "复制 crossbow 文件"
    local crossbow_libs=(
        "libprocessor_app_stat.so.1"
        "libprocessor_risk_monitor.so.1"
        "libflusher_risk_monitor.so.1"
    )

    for lib in "${crossbow_libs[@]}"; do
        copy_file "$COMPILE_CROSSBOW/$lib" "$BINARY_CROSSBOW/$lib"
    done

    log "INFO" "crossbow 处理完成"
    return 0
}

# 显示帮助信息
show_help() {
    # 修复: 使用 echo -e 和命令替换来强制解释 ANSI 颜色码，避免颜色码被显示为纯文本。
    echo -e "$(cat <<EOF
${BOLD}DLP编译脚本${RESET} - 编译DLP监控相关组件并复制到目标目录

${BOLD}用法:${RESET} $(basename "$0") [选项] [目标]

${BOLD}选项:${RESET}
  -h, --help      显示此帮助信息并退出
  -v, --version   显示版本信息并退出

${BOLD}目标:${RESET}
  cfg             编译并复制cfg库
  risk_base, base 编译并复制risk_base库
  risk_util, util 编译并复制risk_util库
  processor       仅编译并复制processor库
  flusher         仅编译并复制flusher库
  crossbow        编译并复制所有crossbow库

如果未指定目标，将编译并复制risk_util、cfg和crossbow。

${BOLD}示例:${RESET}
  $(basename "$0")              # 编译所有组件
  $(basename "$0") risk_util    # 仅编译risk_util
  $(basename "$0") cfg          # 仅编译cfg
EOF
)"
}

# 显示版本信息
show_version() {
    echo -e "${BOLD}$(basename "$0")${RESET} 版本 1.0.6"
    echo "构建日期: $(date +%Y-%m-%d)"
}

###################
# 主函数
###################

main() {
    print_header "DLP编译脚本开始执行"

    # 检查环境
    print_step "检查环境"
    check_dir "$COMPILE_PATH"
    check_dir "$BINARY_PATH"

    # 创建必要的目录
    print_step "创建必要的目录"
    create_dir "$BINARY_CFG"
    create_dir "$BINARY_CROSSBOW"

    # 切换到编译目录
    cd "$COMPILE_PATH" || {
        log "ERROR" "无法切换到目录: $COMPILE_PATH"
        exit 1
    }
    log "INFO" "当前工作目录: $COMPILE_PATH"

    # 处理命令行参数
    if [ $# -eq 0 ]; then
        log "INFO" "未指定目标，将编译risk_util、cfg和crossbow"
        build_cfg && build_risk_base && build_risk_util && build_crossbow
    else
        case "$1" in
            -h|--help|help)
                show_help
                ;;
            -v|--version|version)
                show_version
                ;;
            risk_util|util)
                build_risk_util
                ;;
            cfg)
                build_cfg
                ;;
            risk_base|base)
                build_risk_base
                ;;
            processor)
                build_processor
                ;;
            flusher)
                build_flusher
                ;;
            crossbow)
                build_crossbow
                ;;
            *)
                log "ERROR" "未知的目标: $1"
                show_help
                exit 1
                ;;
        esac
    fi

    print_header "DLP编译脚本执行完成"
}

# 执行主函数
main "$@"
exit 0
