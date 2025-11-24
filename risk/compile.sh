#!/bin/bash

# =============================================================================
# DSAP 构建系统
# 版本: 2.2 (引入模块分组和依赖)
# 描述: 用于编译和部署 DSAP 系统各个模块的自动化脚本
# =============================================================================

set -e

# 捕获 Ctrl+C 中断信号，友好退出
trap 'echo -e "${LOG_COLORS[ERROR]}[ERROR]${LOG_COLORS[NC]} 脚本被用户中断"; exit 1' SIGINT

# =============================================================================
# 1. 基础配置
# =============================================================================

# 路径配置
SOURCE_BASE="/home/dsap/dsap_compile-tls-3_0.1.12_x86-64"
TARGET_BASE="/home/dsap/dsap_binary_x86-64"
BUILD_SCRIPT="$SOURCE_BASE/build/build.sh"
# 源码中 DSAP 模块的基目录
RISK_BASE="risk"

# 编译配置
declare -A BUILD_CONFIG=(
    [TARGETS]="clean build"
    [ARCH]="x86_64"
    [CPUS]="8"
    [DEBUG]="--debug"
)

declare -A LOG_COLORS=(
  ["DEBUG"]="\033[0;36m"    # 深青蓝（调试信息）
  ["INFO"]="\033[1;33m"     # 黄色
  ["SUCCESS"]="\033[0;32m"  # 绿色（成功）
  ["WARNING"]="\033[1;33m"  # 黄色（警告）
  ["ERROR"]="\033[0;31m"    # 红色（错误）
  ["NC"]="\033[0m"          # 重置颜色
)
readonly -A LOG_COLORS

# =============================================================================
# 2. 模块配置 (核心优化部分)
# =============================================================================

# 新增: 模块分组配置
# 定义"元模块"及其包含的子模块，会按照定义的顺序进行构建
# 格式: [组名]="子模块1 子模块2 ..."
declare -A MODULE_GROUPS=(
    ["cfg"]="cfg_common cfg_api cfg_dsrcm"
    ["oper"]="oper_common oper_api oper_dsrcm"
)

# 模块配置: 模块源码路径 -> 描述 (包含所有可构建的原子模块和元模块)
declare -A MODULES=(
    # --- 原子模块 ---
    ["tool"]="plugins/plugin_tool:工具库模块"
    ["cfg_common"]="plugins/config/common:配置模块-Common"
    ["cfg_api"]="plugins/config/api:配置模块-API"
    ["cfg_dsrcm"]="plugins/config/dsrcm:配置模块-DSRCM"

    ["oper_common"]="plugins/operator/common:算子模块-Common"
    ["oper_api"]="plugins/operator/api:算子模块-API"
    ["oper_dsrcm"]="plugins/operator/dsrcm:算子模块-DSRCM"
    ["main"]="main:主程序"

    # --- 元模块 (用于分组和显示帮助信息) ---
    ["cfg"]="plugins/config:配置模块 (组)"
    ["oper"]="plugins/operator:算子模块 (组)"
)

# 定义模块的源文件和目标文件的基路径
# 格式: [模块名]="源目录基路径:目标目录基路径"
declare -A BASE_PATHS=(
    ["tool"]="plugins/plugin_tool/obj:usr/local/lib"
    ["cfg_common"]="plugins/config/common:usr/local/lib/cfg"
    ["cfg_api"]="plugins/config/api:api/plugins/config"
    ["cfg_dsrcm"]="plugins/config/dsrcm:api/plugins/config"
    ["oper_common"]="plugins/operator/common:api/plugins/operator"
    ["oper_api"]="plugins/operator/api:api/plugins/operator"
    ["oper_dsrcm"]="plugins/operator/dsrcm:api/plugins/operator"
    ["main"]="main/obj:api"
)

# 存储每个模块的具体文件映射 (相对于 BASE_PATHS 的相对路径)
# 格式: [模块名]="源相对路径=目标相对路径:描述|..."
# 注意: 此处已根据细分的模块重新组织
declare -A MODULE_FILES=(
    ["tool"]="libutil_tool.so.1=:工具库" # 目标相对路径留空表示使用目标基路径作为最终路径

    # --- cfg 模块组的文件拆分 ---
    ["cfg_common"]="config_common/obj/libconfig_common.so.1=:配置库-Common"

    ["cfg_api"]="config_main/obj/libconfig_main.so.1=${TARGET_BASE}/usr/local/lib:配置库-Main| \
                 vars_manager/obj/libvars_manager.so.1=libvars_manager.so:配置库-Vars| \
                 snort_rule/obj/libapi_snort.so.1=libapi_snort.so:配置库-Snort| \
                 operator/obj/libapi_operator.so.1=libapi_operator.so:配置库-Operator| \
                 loophole/obj/libapi_loophole.so.1=libapi_loophole.so:配置库-Loophole| \
                 dictionary/obj/libapi_dictionary.so.1=libapi_dictionary.so:配置库-Dictionary| \
                 whitelist/obj/libapi_whitelist.so.1=libapi_whitelist.so:配置库-Whitelist| \
                 risk_regu/obj/librisk_regu.so.1=librisk_regu.so:配置库-Regu| \
                 business_system/obj/libbusiness_system.so.1=libbusiness_system.so:配置库-Business"

    # ["cfg_dsrcm"]="" # 如果 dsrcm 有文件，在此处添加

    # --- operator 模块组的文件拆分 ---
    ["oper_common"]="oper_business/obj/liboper_business.so.1=liboper_business.so:算子-Business| \
                     oper_hs_check/obj/liboper_hs_check.so.1=liboper_hs_check.so:算子-HS Check| \
                     oper_hs_sens/obj/liboper_hs_sens.so.1=liboper_hs_sens.so:算子-HS Sens| \
                     oper_ip_geo/obj/liboper_ip_geo.so.1=liboper_ip_geo.so:算子-IP Geo| \
                     oper_weak/obj/liboper_weak.so.1=liboper_weak.so:算子-Weak"

    ["oper_api"]="oper_cipher/obj/liboper_cipher.so.1=liboper_cipher.so:算子-Cipher| \
                  oper_dict/obj/liboper_dict.so.1=liboper_dict.so:算子-Dict| \
                  oper_interface/obj/liboper_interface.so.1=liboper_interface.so:算子-Interface| \
                  oper_filter/oper_bs_filter/obj/liboper_bs_filter.so.1=liboper_bs_filter.so:算子-BS Filter| \
                  oper_filter/oper_domain_filter/obj/liboper_domain_filter.so.1=liboper_domain_filter.so:算子-Domain Filter| \
                  oper_filter/oper_ip_filter/obj/liboper_ip_filter.so.1=liboper_ip_filter.so:算子-IP Filter| \
                  oper_filter/oper_url_filter/obj/liboper_url_filter.so.1=liboper_url_filter.so:算子-URL Filter"

    # ["oper_dsrcm"]="" # 如果 dsrcm 有文件，在此处添加

    ["main"]="risk=risk:主程序" # 源相对路径 risk, 目标相对路径 risk, 最终是 api/risk
)


# =============================================================================
# 3. 工具函数
# =============================================================================

log() {
    local level="$1"
    local message="$2"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "${LOG_COLORS[$level]}[$timestamp][$level]${LOG_COLORS[NC]} $message"
}

debug() { log "DEBUG" "$1"; }
info() { log "INFO" "$1"; }
success() { log "SUCCESS" "$1"; }
warning() { log "WARNING" "$1"; }
error() { log "ERROR" "$1"; }

print_separator() {
    echo "============================================================================="
}

# =============================================================================
# 4. 环境检查
# =============================================================================

check_path() {
    local path="$1"
    local description="$2"
    if [[ ! -d "$path" ]]; then
        warning "路径不存在: $path ($description)"
        return 1
    fi
    return 0
}

check_environment() {
    local -a checks=(
        "check_paths"
        "check_docker"
        "check_build_script"
        "check_permissions"
    )

    for check in "${checks[@]}"; do
        if ! $check; then
            error "环境检查失败: $check"
            return 1
        fi
    done
    success "环境检查通过"
}

check_paths() {
    if [[ ! -d "$SOURCE_BASE" ]]; then
        error "源码目录不存在: $SOURCE_BASE"
        return 1
    fi

    if [[ ! -d "$TARGET_BASE" ]]; then
        info "目标目录不存在，尝试创建: $TARGET_BASE"
        if ! mkdir -p "$TARGET_BASE"; then
            error "无法创建目标目录: $TARGET_BASE"
            return 1
        fi
    fi

    local required_dirs=(
        "$SOURCE_BASE/$RISK_BASE/main"
        "$SOURCE_BASE/$RISK_BASE/plugins"
        "$SOURCE_BASE/build"
    )

    for dir in "${required_dirs[@]}"; do
        if [[ ! -d "$dir" ]]; then
            error "关键目录不存在: $dir"
            return 1
        fi
    done

    debug "源码目录: $SOURCE_BASE"
    debug "目标目录: $TARGET_BASE"
    return 0
}

check_docker() {
    command -v docker >/dev/null 2>&1 || { error "Docker未安装"; return 1; }
    docker info >/dev/null 2>&1 || { error "Docker服务未启动"; return 1; }
    return 0
}

check_build_script() {
    if [[ ! -f "$BUILD_SCRIPT" ]]; then
        error "构建脚本不存在: $BUILD_SCRIPT"
        return 1
    fi

    if [[ ! -x "$BUILD_SCRIPT" ]]; then
        info "构建脚本不可执行，尝试添加执行权限: $BUILD_SCRIPT"
        if ! chmod +x "$BUILD_SCRIPT"; then
            error "无法添加构建脚本执行权限: $BUILD_SCRIPT"
            return 1
        fi
    fi

    return 0
}

check_permissions() {
    [[ -w "/tmp" ]] || { error "/tmp目录不可写"; return 1; }
    return 0
}

# =============================================================================
# 5. 构建系统
# =============================================================================

build_module() {
    local module="$1"
    local module_info="${MODULES[$module]}"
    local path_part="${module_info%%:*}"
    local description="${module_info##*:}"
    local source_path="$SOURCE_BASE/$RISK_BASE/$path_part"

    info "开始构建模块: $description"

    if ! execute_build "$source_path" "$description"; then
        error "模块构建失败: $module"
        return 1
    fi

    if ! deploy_module "$module"; then
        error "模块部署失败: $module"
        return 1
    fi

    success "模块 $description 构建与部署完成"
    return 0
}

execute_build() {
    local path="$1"
    local description="$2"
    local relative_path="${path#$SOURCE_BASE/}"

    info "执行构建命令: $description"
    cd "$SOURCE_BASE" || { error "无法切换到源码目录"; return 1; }

    local build_cmd="$BUILD_SCRIPT --targets ${BUILD_CONFIG[TARGETS]} --arch ${BUILD_CONFIG[ARCH]} --job-cpus ${BUILD_CONFIG[CPUS]} ${BUILD_CONFIG[DEBUG]} --paths $relative_path"

    debug "构建命令: $build_cmd"
    if ! eval "$build_cmd"; then
        error "构建失败: $description"
        return 1
    fi

    success "构建成功: $description"
    return 0
}

# =============================================================================
# 6. 部署系统
# =============================================================================

deploy_module() {
    local module="$1"
    local module_files_str="${MODULE_FILES[$module]}"
    local base_paths_str="${BASE_PATHS[$module]}"
    local success=true

    if [[ -z "$module_files_str" ]]; then
        # 对于没有文件的模块（如某些子模块），这不是一个错误，只是跳过部署
        debug "模块 '$module' 没有配置部署文件，跳过部署阶段。"
        return 0
    fi

    info "开始部署模块: $module"

    # 清理多余的空白字符和换行
    module_files_str=$(echo "$module_files_str" | tr -d '\n' | sed 's/| */|/g' | sed 's/ *|/|/g')

    IFS='|' read -ra file_entries <<< "$module_files_str"
    for entry in "${file_entries[@]}"; do
        deploy_file "$module" "$entry" || success=false
    done

    $success && return 0 || return 1
}

deploy_file() {
    local module="$1"
    local entry="$2"

    local base_paths_str="${BASE_PATHS[$module]}"
    local src_base_rel="${base_paths_str%%:*}"
    local dst_base_rel="${base_paths_str##*:}"

    local src_rel=$(echo "$entry" | cut -d'=' -f1)
    local dst_and_desc=$(echo "$entry" | cut -d'=' -f2-)
    local dst_rel=$(echo "$dst_and_desc" | cut -d':' -f1)
    local desc=$(echo "$dst_and_desc" | cut -d':' -f2-)

    local src="$SOURCE_BASE/$RISK_BASE/$src_base_rel/$src_rel"
    local dst_path_part="$TARGET_BASE/$dst_base_rel"

    # 如果目标相对路径不为空，则追加到目标基路径
    if [[ -n "$dst_rel" && "$dst_rel" != "$dst_base_rel" ]]; then
        dst_path_part="$TARGET_BASE/$dst_base_rel/$dst_rel"
    fi
    # 处理目标路径是绝对路径的情况
    if [[ "$dst_rel" == /* ]]; then
        dst_path_part="$dst_rel"
    fi

    # 确保目标路径是目录还是文件
    local dst
    if [[ "$dst_path_part" == */ || -d "$dst_path_part" ]]; then
        dst="$dst_path_part/$(basename "$src")"
    else
        dst="$dst_path_part"
    fi

    # debug "准备复制: $desc (模块: $module)"
    debug "源: $src"
    debug "目标: $dst"

    if [[ ! -e "$src" ]]; then
        warning "源文件或目录不存在: $src"
        return 1
    fi

    mkdir -p "$(dirname "$dst")" || { error "创建目标目录失败: $(dirname "$dst")"; return 1; }
    if ! \cp -rfp "$src" "$dst"; then
        error "文件复制失败: $src -> $dst"
        return 1
    fi

    success "文件部署成功: $desc"
    return 0
}

# =============================================================================
# 模块处理函数
# =============================================================================

copy_file_for_all() {
    local src="$1"
    local dst="$2"
    local desc="$3"

    debug "全量复制: $desc"
    debug "源: $src"
    debug "目标: $dst"

    if [[ ! -e "$src" ]]; then
        warning "源文件不存在: $src"
        return 1
    fi

    mkdir -p "$(dirname "$dst")" || { error "创建目标目录失败: $(dirname "$dst")"; return 1; }
    if ! \cp -rfp "$src" "$dst"; then
        error "文件复制失败: $src -> $dst"
        return 1
    fi
    return 0
}

build_all() {
    print_separator
    info "开始全量编译..."
    if ! execute_build "$SOURCE_BASE/$RISK_BASE" "全量编译"; then
        warning "全量编译失败，将继续尝试部署已生成的旧文件"
    else
        success "全量编译完成"
    fi

    print_separator
    info "开始部署所有模块..."
    local all_success=true
    # 获取所有模块名并排序
    local sorted_modules=($(for k in "${!MODULES[@]}"; do echo "$k"; done | sort))

    for module in "${sorted_modules[@]}"; do
        # 跳过元模块/组模块，因为它们没有自己的文件定义
        [[ -n "${MODULE_GROUPS[$module]}" ]] && continue

        local module_files_str="${MODULE_FILES[$module]}"
        local base_paths_str="${BASE_PATHS[$module]}"

        if [[ -z "$module_files_str" || -z "$base_paths_str" ]]; then
            continue
        fi

        local src_base_rel="${base_paths_str%%:*}"
        local dst_base_rel="${base_paths_str##*:}"

        module_files_str=$(echo "$module_files_str" | tr -d '\n' | sed 's/| */|/g' | sed 's/ *|/|/g')
        IFS='|' read -ra file_entries <<< "$module_files_str"

        for entry in "${file_entries[@]}"; do
            local src_rel=$(echo "$entry" | cut -d'=' -f1)
            local dst_and_desc=$(echo "$entry" | cut -d'=' -f2-)
            local dst_rel=$(echo "$dst_and_desc" | cut -d':' -f1)
            local desc=$(echo "$dst_and_desc" | cut -d':' -f2-)

            local src="$SOURCE_BASE/$RISK_BASE/$src_base_rel/$src_rel"
            local dst_path_part="$TARGET_BASE/$dst_base_rel"

            if [[ -n "$dst_rel" && "$dst_rel" != "$dst_base_rel" ]]; then
                dst_path_part="$TARGET_BASE/$dst_base_rel/$dst_rel"
            fi
            if [[ "$dst_rel" == /* ]]; then
                dst_path_part="$dst_rel"
            fi

            local dst
            if [[ "$dst_path_part" == */ || -d "$dst_path_part" ]]; then
                dst="$dst_path_part/$(basename "$src")"
            else
                dst="$dst_path_part"
            fi

            if ! copy_file_for_all "$src" "$dst" "$desc"; then
                all_success=false
            fi
        done
    done

    if $all_success; then
        success "全量部署完成"
    else
        warning "全量部署期间部分文件拷贝失败"
    fi
}


# =============================================================================
# 7. 命令行接口
# =============================================================================
show_usage() {
    printf "用法: %s [选项] [模块名称]\n\n" "$(basename "$0")"

    printf "%-20s %s\n" "选项:" ""
    printf "%-20s %s\n" "-h, --help" "显示此帮助信息"
    printf "%-20s %s\n" "-v, --verbose" "显示详细日志 (set -x)"
    printf "\n"

    printf "%-20s %s\n" "可用模块:" ""
    printf "%-20s %s\n" "all" "全量编译并部署所有模块"
    # 使用排序后的key来显示
    local sorted_keys=($(for k in "${!MODULES[@]}"; do echo "$k"; done | sort))
    for m in "${sorted_keys[@]}"; do
        printf "%-20s - %s\n" "$m" "${MODULES[$m]##*:}"
    done
    printf "\n"

    printf "%-20s %s\n" "示例:" ""
    printf "%-20s %s\n" "$(basename "$0") all" "# 执行全量编译"
    printf "%-20s %s\n" "$(basename "$0") cfg" "# 按顺序编译配置模块组"
    printf "%-20s %s\n" "$(basename "$0") cfg_api" "# 只编译API配置模块"
    printf "%-20s %s\n" "$(basename "$0") -v main" "# 编译主程序并显示详细日志"
    printf "\n"
}

parse_args() {
    # 注意: 为了简单，-v 等选项必须在模块名前
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h|--help) show_usage; exit 0 ;;
            -v|--verbose) set -x ;;
            *) break ;; # 遇到非选项参数，停止解析
        esac
        shift
    done
}

# =============================================================================
# 8. 主程序 (核心逻辑修改)
# =============================================================================

main() {
    parse_args "$@"
    local module="${1:-all}" # 如果没有参数，默认为 all

    print_separator
    info "=== DSAP 构建系统启动 ==="
    info "请求模块: $module | 目标目录: $TARGET_BASE"

    check_environment || exit 1

    if [[ "$module" == "all" ]]; then
        # 全量构建
        # 优化后的全量构建顺序，确保依赖正确
        local build_order=(
            "tool"
            "cfg_common" "cfg_api" "cfg_dsrcm"
            "oper_common" "oper_api" "oper_dsrcm"
            "main"
        )
        info "开始全量构建，顺序: ${build_order[*]}"
        for m in "${build_order[@]}"; do
            build_module "$m" || { error "模块构建失败: $m，构建中止"; exit 1; }
        done

    elif [[ -n "${MODULE_GROUPS[$module]}" ]]; then
        # 处理模块组
        local sub_modules_str="${MODULE_GROUPS[$module]}"
        read -ra sub_modules <<< "$sub_modules_str"
        info "检测到模块组 '$module'，将按顺序构建: ${sub_modules[*]}"
        for sub_module in "${sub_modules[@]}"; do
            build_module "$sub_module" || { error "子模块 '$sub_module' 构建失败，'$module' 组构建中止"; exit 1; }
        done
        success "模块组 '$module' 全部构建完成"

    elif [[ -n "${MODULES[$module]}" ]]; then
        # 处理单个原子模块
        build_module "$module" || { error "模块构建失败: $module"; exit 1; }

    else
        # 未知模块
        error "未知模块或命令: '$module'"
        show_usage
        exit 1
    fi

    print_separator
    success "=== DSAP 构建任务成功结束 ==="
}

# 执行主程序，并将所有参数传递给 main 函数
main "$@"