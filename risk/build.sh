#!/bin/bash
# =============================================================================
# DSAP 构建系统（重构版）
# 版本: 3.0
# 说明:
#   1) 所有模块配置集中在 “模块配置区”
#   2) 路径规则统一，减少重复配置
#   3) 兼容老用法: ./脚本 all / cfg / cfg_api / main
#   4) 新用法更直观: build / build-all / build-group / list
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
RISK_BASE="risk"  # 源码中 DSAP 模块的基目录

# 构建配置
declare -A BUILD_CONFIG=(
    [TARGETS]="clean build"
    [ARCH]="x86_64"
    [CPUS]="8"
    [DEBUG]="--debug"
)

# 日志颜色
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
# 2. 模块配置区（★维护重点区域★）
# =============================================================================
# 说明：
#   1) 所有模块的「构建路径」「源基路径」「目标基路径」「文件列表」都在这里集中配置
#   2) 如果以后新增 / 修改模块，只需要改这一块即可
#   3) 文件条目格式:  SRC_REL:DST_REL:描述
#
#   路径规则：
#     - SRC 最终 = $SOURCE_BASE/$RISK_BASE/$MODULE_SRC_BASE[$m]/$SRC_REL
#     - DST_REL 解释规则：
#         1) 为空或 "."     -> 拷贝到 $TARGET_BASE/$MODULE_DST_BASE 下，文件名保持源文件名
#         2) 不以 "/" 开头:
#               a) 以 "/" 结尾 -> 视为目录，相对于 $MODULE_DST_BASE，再加源文件名
#               b) 否则       -> 视为相对路径/文件名，相对于 $MODULE_DST_BASE
#         3) 以 "/" 开头:
#               a) 以 "/" 结尾 -> 视为目录，相对于 $TARGET_BASE，再加源文件名
#               b) 否则       -> 视为文件路径，相对于 $TARGET_BASE
#     - 例子：
#         "a.so::描述"                          -> $TARGET_BASE/$dst_base/a.so
#         "a.so:libxxx.so:描述"                 -> $TARGET_BASE/$dst_base/libxxx.so
#         "a.so:subdir/:描述"                   -> $TARGET_BASE/$dst_base/subdir/a.so
#         "a.so:/usr/local/lib/:描述"           -> $TARGET_BASE/usr/local/lib/a.so
#         "a.so:/usr/local/lib/libx.so:描述"    -> $TARGET_BASE/usr/local/lib/libx.so
# =============================================================================

# 构建顺序（all 时的顺序）
MODULE_BUILD_ORDER=(
    tool
    cfg_common cfg_api cfg_dsrcm
    oper_common oper_api oper_dsrcm
    main
)

# 模块描述
declare -A MODULE_DESC=(
    [tool]="工具库模块"
    [cfg_common]="配置模块-Common"
    [cfg_api]="配置模块-API"
    [cfg_dsrcm]="配置模块-DSRCM"
    [oper_common]="算子模块-Common"
    [oper_api]="算子模块-API"
    [oper_dsrcm]="算子模块-DSRCM"
    [main]="主程序"
)

# 模块构建路径（相对于 $SOURCE_BASE/$RISK_BASE，用于调用 build.sh 的 --paths）
declare -A MODULE_BUILD_PATH=(
    [tool]="plugins/tools"
    [cfg_common]="plugins/config/common"
    [cfg_api]="plugins/config/api"
    [cfg_dsrcm]="plugins/config/dsrcm"
    [oper_common]="plugins/operator/common"
    [oper_api]="plugins/operator/api"
    [oper_dsrcm]="plugins/operator/dsrcm"
    [main]="main"
)

# 模块源基路径（相对于 $SOURCE_BASE/$RISK_BASE，用于部署阶段找文件）
declare -A MODULE_SRC_BASE=(
    [tool]="plugins/tools/obj"
    [cfg_common]="plugins/config/common"
    [cfg_api]="plugins/config/api"
    [cfg_dsrcm]="plugins/config/dsrcm"
    [oper_common]="plugins/operator/common"
    [oper_api]="plugins/operator/api"
    [oper_dsrcm]="plugins/operator/dsrcm"
    [main]="main/obj"
)

# 模块目标基路径（相对于 $TARGET_BASE）
declare -A MODULE_DST_BASE=(
    [tool]="usr/local/lib"
    [cfg_common]="usr/local/lib/cfg"
    [cfg_api]="api/plugins/config"
    [cfg_dsrcm]="api/plugins/config"
    [oper_common]="api/plugins/operator"
    [oper_api]="api/plugins/operator"
    [oper_dsrcm]="api/plugins/operator"
    [main]="api"
)

# 模块文件列表（SRC_REL:DST_REL:描述 | SRC_REL2:DST_REL2:描述2 | ....）
# 注意：DSTS_REL 可以留空或写 "." 表示“跟着模块目标基路径走并保持同名”
declare -A MODULE_FILES=(
    # 工具库
    [tool]="libutil_tool.so.1::工具库"

    # cfg_common
    [cfg_common]="\
config_util/obj/libconfig_util.so.1::配置库-Util|\
config_api/obj/libconfig_api.so.1::配置库-api"

    [cfg_api]="\
risk_regu/obj/librisk_regu.so.1:librisk_regu.so:配置库-Regu|\
snort_rule/obj/libapi_snort.so.1:libapi_snort.so:配置库-Snort|\
vars_manager/obj/libvars_manager.so.1:libvars_manager.so:配置库-Vars|\
operator/obj/libapi_operator.so.1:libapi_operator.so:配置库-Operator|\
loophole/obj/libapi_loophole.so.1:libapi_loophole.so:配置库-Loophole|\
whitelist/obj/libapi_whitelist.so.1:libapi_whitelist.so:配置库-Whitelist|\
dictionary/obj/libapi_dictionary.so.1:libapi_dictionary.so:配置库-Dictionary|\
business_system/obj/libbusiness_system.so.1:libbusiness_system.so:配置库-Business"

    # cfg_dsrcm 暂无文件，后期需要可在此补充
    [cfg_dsrcm]=""

    # oper_common
    [oper_common]="\
oper_weak/obj/liboper_weak.so.1:liboper_weak.so:算子-Weak|\
oper_ip_geo/obj/liboper_ip_geo.so.1:liboper_ip_geo.so:算子-IP Geo|\
oper_business/obj/liboper_business.so.1:liboper_business.so:算子-Business|\
oper_hs_check/obj/liboper_hs_check.so.1:liboper_hs_check.so:算子-HS-Check|\
oper_label_scan/obj/liboper_label_scan.so.1:liboper_label_scan.so:算子-Label Scan|\
oper_filter/oper_ip_filter/obj/liboper_ip_filter.so.1:liboper_ip_filter.so:算子-IP Filter|\
oper_filter/oper_url_filter/obj/liboper_url_filter.so.1:liboper_url_filter.so:算子-URL Filter|\
oper_filter/oper_bs_filter/obj/liboper_bs_filter.so.1:liboper_bs_filter.so:算子-BS Filter|\
oper_filter/oper_domain_filter/obj/liboper_domain_filter.so.1:liboper_domain_filter.so:算子-Domain Filter"

    # oper_api
    [oper_api]="\
oper_dict/obj/liboper_dict.so.1:liboper_dict.so:算子-Dict|\
oper_encrypted/obj/liboper_encrypted.so.1:liboper_encrypted.so:算子-Encrypted|\
oper_risk_scan/obj/liboper_risk_scan.so.1:liboper_risk_scan.so:算子-Risk-Scan"

    # oper_dsrcm 暂无文件
    [oper_dsrcm]="oper_interface/obj/liboper_interface.so.1:liboper_interface.so:算子-Interface"

    # 主程序：将 main/obj/risk 目录整体拷贝到 $TARGET_BASE/api/risk
    [main]="risk:risk:主程序"
)

# 模块分组
declare -A MODULE_GROUPS=(
    [cfg]="cfg_common cfg_api cfg_dsrcm"
    [oper]="oper_common oper_api oper_dsrcm"
)

# =============================================================================
# 3. 通用工具函数
# =============================================================================
log() {
    local level="$1"; shift
    local message="$*"
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "${LOG_COLORS[$level]}[$timestamp][$level]${LOG_COLORS[NC]} $message"
}
debug()   { log "DEBUG"   "$@"; }
info()    { log "INFO"    "$@"; }
success() { log "SUCCESS" "$@"; }
warning() { log "WARNING" "$@"; }
error()   { log "ERROR"   "$@"; }

print_separator() {
    echo "============================================================================="
}

# =============================================================================
# 4. 环境检查
# =============================================================================
check_paths() {
    if [[ ! -d "$SOURCE_BASE" ]]; then
    error "源码目录不存在: $SOURCE_BASE"
    return 1
    fi

    if [[ ! -d "$TARGET_BASE" ]]; then
    info "目标目录不存在，尝试创建: $TARGET_BASE"
    mkdir -p "$TARGET_BASE" || { error "无法创建目标目录: $TARGET_BASE"; return 1; }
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
    # 如果你的 build.sh 不依赖 docker，可以把这个直接改成 return 0
    if ! command -v docker >/dev/null 2>&1; then
    error "Docker 未安装"
    return 1
    fi
    if ! docker info >/dev/null 2>&1; then
    error "Docker 服务未启动"
    return 1
    fi
    return 0
}

check_build_script() {
    if [[ ! -f "$BUILD_SCRIPT" ]]; then
    error "构建脚本不存在: $BUILD_SCRIPT"
    return 1
    fi

    if [[ ! -x "$BUILD_SCRIPT" ]]; then
    info "构建脚本不可执行，尝试添加执行权限: $BUILD_SCRIPT"
    chmod +x "$BUILD_SCRIPT" || { error "无法添加构建脚本执行权限: $BUILD_SCRIPT"; return 1; }
    fi
    return 0
}

check_permissions() {
    [[ -w "/tmp" ]] || { error "/tmp 目录不可写"; return 1; }
    return 0
}

check_environment() {
    local checks=(
    check_paths
    check_docker
    check_build_script
    check_permissions
    )
    for fn in "${checks[@]}"; do
    if ! "$fn"; then
        error "环境检查失败: $fn"
        return 1
    fi
    done
    success "环境检查通过"
    return 0
}

# =============================================================================
# 5. 构建与部署
# =============================================================================
execute_build() {
    local build_path="$1"   # 相对于 $SOURCE_BASE/$RISK_BASE
    local desc="$2"

    local abs_path="$SOURCE_BASE/$RISK_BASE/$build_path"
    if [[ ! -d "$abs_path" ]]; then
    error "构建路径不存在: $abs_path"
    return 1
    fi

    info "执行构建: $desc ($build_path)"

    cd "$SOURCE_BASE" || { error "无法切换到源码目录: $SOURCE_BASE"; return 1; }

    local relative_path="${RISK_BASE}/${build_path}"
    local cmd="$BUILD_SCRIPT \
    --targets ${BUILD_CONFIG[TARGETS]} \
    --arch ${BUILD_CONFIG[ARCH]} \
    --job-cpus ${BUILD_CONFIG[CPUS]} \
    ${BUILD_CONFIG[DEBUG]} \
    --paths $relative_path"

    debug "构建命令: $cmd"

    if ! eval "$cmd"; then
    error "构建失败: $desc"
    return 1
    fi

    success "构建成功: $desc"
    return 0
}

resolve_dst_path() {
    # 解析目标路径规则（见配置区说明）
    local module="$1"
    local src="$2"
    local dst_rel="$3"

    local dst_base="${MODULE_DST_BASE[$module]}"
    local dst=""

    if [[ -z "$dst_rel" || "$dst_rel" == "." ]]; then
    # 按模块的目标基路径 + 同名文件
    dst="$TARGET_BASE/$dst_base/$(basename "$src")"
    elif [[ "$dst_rel" == /* ]]; then
    # 以 / 开头: 相对于 TARGET_BASE
    local rel="${dst_rel#/}"
    if [[ "$rel" == */ ]]; then
        dst="$TARGET_BASE/$rel$(basename "$src")"
    else
        dst="$TARGET_BASE/$rel"
    fi
    else
    # 不以 / 开头: 相对于模块目标基路径
    if [[ "$dst_rel" == */ ]]; then
        dst="$TARGET_BASE/$dst_base/$dst_rel$(basename "$src")"
    else
        dst="$TARGET_BASE/$dst_base/$dst_rel"
    fi
    fi

    echo "$dst"
}

deploy_module() {
    local module="$1"
    local files="${MODULE_FILES[$module]}"
    local src_base="${MODULE_SRC_BASE[$module]}"

    if [[ -z "$files" ]]; then
    debug "模块 $module 未配置部署文件，跳过部署。"
    return 0
    fi

    info "开始部署模块: $module (${MODULE_DESC[$module]})"

    # 去掉多余换行和空格
    files=$(echo "$files" | tr -d '\n' | sed 's/| */|/g' | sed 's/ *|/|/g')

    IFS='|' read -r -a entries <<< "$files"
    local all_ok=true

    for entry in "${entries[@]}"; do
    [[ -z "$entry" ]] && continue

    local src_rel dst_rel desc
    IFS=':' read -r src_rel dst_rel desc <<< "$entry"

    local src="$SOURCE_BASE/$RISK_BASE/$src_base/$src_rel"
    if [[ ! -e "$src" ]]; then
        warning "源文件不存在: $src ($module / $desc)"
        all_ok=false
        continue
    fi

    local dst
    dst=$(resolve_dst_path "$module" "$src" "$dst_rel")

    debug "部署文件: $desc"
    debug "  源: $src"
    debug "  目标: $dst"

    mkdir -p "$(dirname "$dst")" || { error "创建目标目录失败: $(dirname "$dst")"; all_ok=false; continue; }

    if ! \cp -rfp "$src" "$dst"; then
        error "文件复制失败: $src -> $dst"
        all_ok=false
        continue
    fi

    success "文件部署成功: $desc"
    done

    $all_ok && return 0 || return 1
}

build_module() {
    local module="$1"

    if [[ -z "${MODULE_BUILD_PATH[$module]+x}" ]]; then
    error "未知模块: $module"
    return 1
    fi

    local desc="${MODULE_DESC[$module]:-$module}"
    local build_path="${MODULE_BUILD_PATH[$module]}"

    info "========== 开始构建模块: $module ($desc) =========="

    if ! execute_build "$build_path" "$desc"; then
    error "模块构建失败: $module"
    return 1
    fi

    if ! deploy_module "$module"; then
    error "模块部署失败: $module"
    return 1
    fi

    success "模块 $module ($desc) 构建 + 部署完成"
    return 0
}

build_group() {
    local group="$1"
    local modules="${MODULE_GROUPS[$group]}"

    if [[ -z "$modules" ]]; then
    error "未知模块组: $group"
    return 1
    fi

    info "模块组 '$group' 包含模块: $modules"

    local m
    for m in $modules; do
    build_module "$m" || { error "子模块构建失败: $m (组: $group)"; return 1; }
    done

    success "模块组 '$group' 构建完成"
    return 0
}

build_all() {
    info "开始全量构建，顺序: ${MODULE_BUILD_ORDER[*]}"
    local m
    for m in "${MODULE_BUILD_ORDER[@]}"; do
    build_module "$m" || { error "全量构建中断，失败模块: $m"; return 1; }
    done
    success "全量构建完成"
    return 0
}

# =============================================================================
# 6. CLI 接口
# =============================================================================
show_usage() {
    local script
    script=$(basename "$0")

    cat <<EOF
用法:
  $script [选项] [命令] [模块名|模块组]

命令(新):
  build <模块名>          构建指定模块
  build-group <组名>      构建模块组 (cfg / oper ...)
  build-all               全量构建所有模块
  list                    列出所有模块和模块组
  help                    显示帮助

兼容旧用法:
  $script                  # 等同于: build-all
  $script all              # 等同于: build-all
  $script cfg              # 等同于: build-group cfg
  $script cfg_api          # 等同于: build cfg_api
  $script main             # 等同于: build main

选项:
  -v, --verbose            显示详细日志 (set -x)
  -h, --help               显示此帮助

可用模块:
EOF

    # 模块按名字排序展示
    local names=()
    local k
    for k in "${!MODULE_BUILD_PATH[@]}"; do
    names+=("$k")
    done
    IFS=$'\n' names=($(sort <<<"${names[*]}")); unset IFS

    for k in "${names[@]}"; do
    printf "  %-15s - %s\n" "$k" "${MODULE_DESC[$k]}"
    done

    echo
    echo "模块组:"
    for k in "${!MODULE_GROUPS[@]}"; do
    printf "  %-15s - %s\n" "$k" "${MODULE_GROUPS[$k]}"
    done
}

list_all() {
    show_usage
}

parse_global_opts() {
    # 处理 -v / -h 等全局选项
    while [[ $# -gt 0 ]]; do
    case "$1" in
        -v|--verbose)
        set -x
        shift
        ;;
        -h|--help)
        show_usage
        exit 0
        ;;
        *)
        break
        ;;
    esac
    done

    # 剩余参数回传给调用方
    echo "$@"
}

main() {
    # 解析全局选项
    local rest
    rest=$(parse_global_opts "$@")
    # shellcheck disable=SC2086
    set -- $rest

    local cmd="${1:-}"
    local arg="${2:-}"

    print_separator
    info "=== DSAP 构建系统启动 ==="
    info "源码目录: $SOURCE_BASE"
    info "目标目录: $TARGET_BASE"

    check_environment || exit 1

    # 兼容旧调用风格
    if [[ -z "$cmd" ]]; then
    cmd="build-all"
    elif [[ "$cmd" == "all" ]]; then
    cmd="build-all"
    elif [[ -z "${MODULE_BUILD_PATH[$cmd]+x}" && -z "${MODULE_GROUPS[$cmd]+x}" && \
            "$cmd" != build && "$cmd" != build-all && "$cmd" != build-group && \
            "$cmd" != list && "$cmd" != help ]]; then
    # 单参数且不是标准命令，则认为是老风格的模块/组名
    arg="$cmd"
    cmd="build"
    fi

    case "$cmd" in
    build)
        if [[ -z "$arg" ]]; then
        error "build 命令需要指定模块名"
        show_usage
        exit 1
        fi
        if [[ -n "${MODULE_BUILD_PATH[$arg]+x}" ]]; then
        build_module "$arg"
        elif [[ -n "${MODULE_GROUPS[$arg]+x}" ]]; then
        build_group "$arg"
        else
        error "未知模块或模块组: $arg"
        show_usage
        exit 1
        fi
        ;;
    build-group)
        if [[ -z "$arg" ]]; then
        error "build-group 命令需要指定模块组名"
        show_usage
        exit 1
        fi
        build_group "$arg"
        ;;
    build-all)
        build_all
        ;;
    list)
        list_all
        ;;
    help|--help|-h)
        show_usage
        ;;
    *)
        error "未知命令: $cmd"
        show_usage
        exit 1
        ;;
    esac

    print_separator
    success "=== DSAP 构建任务成功结束 ==="
}

main "$@"
