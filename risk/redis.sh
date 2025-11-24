#!/bin/bash

# =============================================================================
# Redis 数据管理脚本
# 功能：通用的Redis数据读写管理工具
# 作者：System
# 版本：2.1 (修复与优化)
# =============================================================================

set -euo pipefail  # 严格模式：遇到错误立即退出

# 日志文件
LOG_FILE="/home/dsap/dsap_compile-tls-3_0.1.12_x86-64/scripts/risk/log/redis_script_$(date +%Y%m%d_%H%M%S).log"

# =============================================================================
# 配置区域 - 可通过环境变量或配置文件覆盖
# =============================================================================

# 默认配置
DEFAULT_REDIS_CLI="/home/dsap/dsap_binary_x86-64/usr/local/bin/redis-cli"
DEFAULT_REDIS_HOST="127.0.0.1"
DEFAULT_REDIS_PORT="6379"
DEFAULT_DB_NAME="12"
DEFAULT_CONFIG_FILE="$(dirname "$0")/redis_config.conf"

# 从环境变量或使用默认值
REDIS_CLI="${REDIS_CLI:-$DEFAULT_REDIS_CLI}"
REDIS_HOST="${REDIS_HOST:-$DEFAULT_REDIS_HOST}"
REDIS_PORT="${REDIS_PORT:-$DEFAULT_REDIS_PORT}"
DB_NAME="${DB_NAME:-$DEFAULT_DB_NAME}"
CONFIG_FILE="${CONFIG_FILE:-$DEFAULT_CONFIG_FILE}"

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# =============================================================================
# 数据配置定义
# =============================================================================

# 定义数据集配置（可扩展）
declare -A DATA_SETS=(
    ["policy"]="label_regu risk_regu dict bs oper loop" # 使用空格分隔以方便SADD
    ["modules"]="snort white black identity merge"
    ["system"]="config status health"
)

# 定义数据类型配置
declare -A DATA_TYPES=(
    ["policy"]="set"
    ["modules"]="set"
    ["system"]="hash"
    ["config"]="string"
)

# =============================================================================
# 工具函数
# =============================================================================

# 日志函数 (使用 printf 保证可靠性)
log_info() {
    printf "${GREEN}[INFO]${NC} $(date '+%Y-%m-%d %H:%M:%S') - %s\n" "$1" | tee -a "$LOG_FILE"
}

log_warn() {
    printf "${YELLOW}[WARN]${NC} $(date '+%Y-%m-%d %H:%M:%S') - %s\n" "$1" | tee -a "$LOG_FILE"
}

log_error() {
    printf "${RED}[ERROR]${NC} $(date '+%Y-%m-%d %H:%M:%S') - %s\n" "$1" | tee -a "$LOG_FILE" >&2
}

log_debug() {
    if [[ "${DEBUG:-0}" == "1" ]]; then
        printf "${BLUE}[DEBUG]${NC} $(date '+%Y-%m-%d %H:%M:%S') - %s\n" "$1" | tee -a "$LOG_FILE"
    fi
}

# 检查Redis连接
check_redis_connection() {
    if [[ ! -x "$REDIS_CLI" ]]; then
        log_error "Redis CLI 未找到或不可执行: $REDIS_CLI"
        exit 1
    fi
    log_debug "检查Redis连接: $REDIS_HOST:$REDIS_PORT"
    if ! "$REDIS_CLI" -h "$REDIS_HOST" -p "$REDIS_PORT" ping >/dev/null 2>&1; then
        log_error "无法连接到Redis服务器 $REDIS_HOST:$REDIS_PORT"
        return 1
    fi
    log_debug "Redis连接正常"
    return 0
}

# 执行Redis命令 (优化：安全处理多参数)
execute_redis_cmd() {
    log_debug "执行Redis命令: $*"
    "$REDIS_CLI" -h "$REDIS_HOST" -p "$REDIS_PORT" -n "$DB_NAME" "$@"
}

# 加载外部配置文件
load_config() {
    if [[ -f "$CONFIG_FILE" ]]; then
        log_info "加载配置文件: $CONFIG_FILE"
        # shellcheck source=/dev/null
        source "$CONFIG_FILE"
        # 重新应用，确保环境变量 > 配置文件 > 默认值
        REDIS_HOST="${REDIS_HOST:-$DEFAULT_REDIS_HOST}"
        REDIS_PORT="${REDIS_PORT:-$DEFAULT_REDIS_PORT}"
        DB_NAME="${DB_NAME:-$DEFAULT_DB_NAME}"
    else
        log_debug "配置文件不存在: $CONFIG_FILE，使用默认或环境变量配置"
    fi
}

# =============================================================================
# 业务函数
# =============================================================================

# 显示使用帮助
show_usage() {
    local script_name
    script_name=$(basename "$0")

    if [[ "${1:-}" == "short" ]]; then
        printf "%b" \
        "${GREEN}Redis数据管理工具 v2.1${NC}\n" \
        "用法: $script_name [选项] <操作> <数据集> [值]\n" \
        "  ${YELLOW}操作:${NC} read, write, delete, list, backup, restore, health\n" \
        "  ${YELLOW}数据集:${NC} policy, modules, system, all, <自定义>\n" \
        "  ${YELLOW}选项:${NC} -h, --help, -d, --debug, -c FILE, -H HOST, -p PORT, -n DB\n" \
        "示例: $script_name read policy\n" \
        "运行 '$script_name -h' 获取完整帮助信息\n"
        exit 1
    fi

    # 使用 printf 保证颜色和格式正确
    printf "%b" \
    "${GREEN}Redis数据管理工具 v2.1${NC}\n\n" \
    "${YELLOW}概述:${NC}\n  通用的 Redis 数据管理工具，支持读取、写入、删除、备份和健康检查。\n\n" \
    "${YELLOW}用法:${NC}\n  $script_name [选项] <操作> <数据集> [值]\n\n" \
    "${YELLOW}操作:${NC}\n" \
    "  read   <数据集>        读取指定数据集。'all' 读取所有预定义数据集。\n" \
    "  write  <数据集> [值]   写入数据。无 [值] 则写入预定义数据；有 [值] 则追加。\n" \
    "  delete <数据集>        删除指定数据集。'all' 会提示确认。\n" \
    "  list                   列出所有预定义的数据集。\n" \
    "  backup [文件路径]      执行 BGSAVE 备份。可指定可选的 RDB 文件最终存放路径。\n" \
    "  restore                提示手动恢复步骤（为安全未实现自动恢复）。\n" \
    "  health                 检查 Redis 服务健康状况。\n\n" \
    "${YELLOW}数据集:${NC}\n" \
    "  policy      策略数据集 (${DATA_SETS[policy]})\n" \
    "  modules     模块数据集 (${DATA_SETS[modules]})\n" \
    "  system      系统数据集 (${DATA_SETS[system]})\n" \
    "  all         代表所有预定义的数据集。\n" \
    "  <自定义>    自定义的数据集名称。\n\n" \
    "${YELLOW}选项:${NC}\n" \
    "  -h, --help          显示此帮助信息并退出。\n" \
    "  -v, --verbose       启用详细输出模式 (set -x)。\n" \
    "  -d, --debug         启用调试日志。\n" \
    "  -c, --config FILE   指定配置文件路径 (默认: ${DEFAULT_CONFIG_FILE})。\n" \
    "  -H, --host HOST     Redis主机地址 (默认: ${REDIS_HOST})。\n" \
    "  -p, --port PORT     Redis端口 (默认: ${REDIS_PORT})。\n" \
    "  -n, --db DB         数据库编号 (默认: ${DB_NAME})。\n\n" \
    "${YELLOW}示例:${NC}\n" \
    "  $script_name read all                       # 读取所有数据集\n" \
    "  $script_name write modules new_module       # 添加 'new_module'到 modules\n" \
    "  $script_name delete all                     # 删除所有（需确认）\n" \
    "  $script_name backup /backup/redis.rdb       # 备份到指定文件\n" \
    "  REDIS_HOST=192.168.1.100 $script_name health # 使用环境变量覆盖主机\n"
    exit 0
}

# 列出所有数据集
list_datasets() {
    log_info "可用的预定义数据集:"
    for dataset in "${!DATA_SETS[@]}"; do
        printf "  ${GREEN}%-10s${NC}: %s\n" "$dataset" "${DATA_SETS[$dataset]}"
    done
}

# 读取数据
read_data() {
    local dataset="$1"
    if [[ "$dataset" == "all" ]]; then
        log_info "读取所有预定义数据集:"
        for ds in "${!DATA_SETS[@]}"; do
            printf "\n${YELLOW}=== %s ===${NC}\n" "$ds"
            read_single_dataset "$ds"
        done
    else
        read_single_dataset "$dataset"
    fi
}

# 读取单个数据集
read_single_dataset() {
    local dataset="$1"
    local data_type="${DATA_TYPES[$dataset]:-set}" # 默认为 set
    log_info "读取数据集: $dataset (类型: $data_type)"
    case "$data_type" in
        "set") execute_redis_cmd "SMEMBERS" "$dataset" ;;
        "hash") execute_redis_cmd "HGETALL" "$dataset" ;;
        "string") execute_redis_cmd "GET" "$dataset" ;;
        *) log_error "不支持的数据类型: $data_type"; return 1 ;;
    esac
}

# 写入数据
write_data() {
    local dataset="$1"
    local custom_value="${2:-}"
    if [[ "$dataset" == "all" ]]; then
        log_info "写入所有预定义数据集:"
        for ds in "${!DATA_SETS[@]}"; do
            write_single_dataset "$ds"
        done
    else
        write_single_dataset "$dataset" "$custom_value"
    fi
}

# 写入单个数据集
write_single_dataset() {
    local dataset="$1"
    local custom_value="${2:-}"
    local data_type="${DATA_TYPES[$dataset]:-set}"
    log_info "写入数据集: $dataset (类型: $data_type)"

    if [[ -n "$custom_value" ]]; then # 处理自定义值
        case "$data_type" in
            "set") execute_redis_cmd "SADD" "$dataset" "$custom_value" ;;
            "string") execute_redis_cmd "SET" "$dataset" "$custom_value" ;;
            *) log_error "自定义值写入不支持此数据类型: $data_type"; return 1 ;;
        esac
        log_info "已添加自定义值到 '$dataset': $custom_value"
        return 0
    fi

    if [[ -z "${DATA_SETS[$dataset]:-}" ]]; then
        log_error "无预定义数据可写入，也未提供自定义值: $dataset"
        return 1
    fi

    # 处理预定义值
    case "$data_type" in
        "set")
            execute_redis_cmd "DEL" "$dataset" # 清空
            # 一次性添加所有成员，效率更高
            execute_redis_cmd "SADD" "$dataset" ${DATA_SETS[$dataset]}
            ;;
        *) log_error "预定义值写入不支持此数据类型: $data_type"; return 1 ;;
    esac
    log_info "数据集 '$dataset' 写入完成"
}

# 删除数据
delete_data() {
    local dataset="$1"
    if [[ "$dataset" == "all" ]]; then
        log_warn "此操作将删除所有预定义的数据集，请在10秒内输入 'yes' 确认:"
        read -r -t 10 confirmation || true
        if [[ "$confirmation" != "yes" ]]; then
            log_info "操作已取消"
            return 0
        fi
        for ds in "${!DATA_SETS[@]}"; do
            execute_redis_cmd "DEL" "$ds"
            log_info "已删除数据集: $ds"
        done
    else
        execute_redis_cmd "DEL" "$dataset"
        log_info "已删除数据集: $dataset"
    fi
}

# 备份数据
backup_data() {
    local backup_path="${1:-}" # 可选的备份文件路径
    log_info "正在启动后台备份 (BGSAVE)..."
    local lastsave
    lastsave=$(execute_redis_cmd LASTSAVE)
    execute_redis_cmd "BGSAVE"

    log_info "等待备份完成..."
    while true; do
        local current_save
        current_save=$(execute_redis_cmd LASTSAVE)
        if [[ "$current_save" != "$lastsave" ]]; then
            log_info "后台备份已完成。"
            break
        fi
        printf "."
        sleep 1
    done

    if [[ -n "$backup_path" ]]; then
        local rdb_dir
        rdb_dir=$(execute_redis_cmd CONFIG GET dir | tail -n 1)
        local rdb_filename
        rdb_filename=$(execute_redis_cmd CONFIG GET dbfilename | tail -n 1)
        local source_rdb="${rdb_dir}/${rdb_filename}"
        log_info "正在复制RDB文件从 '$source_rdb' 到 '$backup_path'"
        if cp "$source_rdb" "$backup_path"; then
            log_info "备份文件已成功保存到: $backup_path"
        else
            log_error "复制RDB文件失败！"
        fi
    else
        log_warn "备份已在Redis服务器上完成，但未指定目标路径进行复制。"
    fi
}

# 健康检查
health_check() {
    log_info "执行Redis健康检查..."
    if ! check_redis_connection; then
        log_error "健康检查失败: Redis连接异常"; return 1
    fi
    local memory_info
    memory_info=$(execute_redis_cmd "INFO" "memory" | grep "used_memory_human")
    log_info "内存使用: $memory_info"
    local total_keys
    total_keys=$(execute_redis_cmd "DBSIZE")
    log_info "数据库 $DB_NAME 中的键数量: $total_keys"
    for dataset in "${!DATA_SETS[@]}"; do
        local exists
        exists=$(execute_redis_cmd "EXISTS" "$dataset")
        if [[ "$exists" == "1" ]]; then
            log_info "数据集 '$dataset': ${GREEN}存在${NC}"
        else
            log_warn "数据集 '$dataset': ${YELLOW}不存在${NC}"
        fi
    done
    log_info "健康检查完成"
}

# =============================================================================
# 参数解析
# =============================================================================
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_usage
                ;;
            -v|--verbose)
                set -x
                shift
                ;;
            -d|--debug)
                export DEBUG=1
                shift
                ;;
            -c|--config)
                # 检查选项后面是否有值
                if [[ -z "${2:-}" || "$2" == -* ]]; then
                    log_error "选项 '$1' 需要一个文件路径参数"
                    show_usage short
                fi
                CONFIG_FILE="$2"
                shift 2
                ;;
            -H|--host)
                if [[ -z "${2:-}" || "$2" == -* ]]; then
                    log_error "选项 '$1' 需要一个主机名或IP地址参数"
                    show_usage short
                fi
                REDIS_HOST="$2"
                shift 2
                ;;
            -p|--port)
                if [[ -z "${2:-}" || "$2" == -* ]]; then
                    log_error "选项 '$1' 需要一个端口号参数"
                    show_usage short
                fi
                REDIS_PORT="$2"
                shift 2
                ;;
            -n|--db)
                if [[ -z "${2:-}" || "$2" == -* ]]; then
                    log_error "选项 '$1' 需要一个数据库编号参数"
                    show_usage short
                fi
                DB_NAME="$2"
                shift 2
                ;;
            -*)
                log_error "未知选项: $1"
                show_usage short
                ;;
            *)
                break # 遇到非选项参数（如'read', 'write'），停止解析
                ;;
        esac
    done

    # 剩余的参数是操作、数据集和值
    OPERATION="${1:-}"
    DATASET="${2:-}"
    VALUE="${3:-}"

    # 验证操作是否有效
    valid_ops=("read" "write" "delete" "list" "backup" "restore" "health")
    if [[ -n "$OPERATION" && ! " ${valid_ops[*]} " =~ " ${OPERATION} " ]]; then
        log_error "无效操作: $OPERATION"
        show_usage short
    fi
}

# =============================================================================
# 主函数
# =============================================================================

main() {
    # 解析参数
    parse_arguments "$@"

    log_info "运行 Redis 数据管理脚本 v2.1"
    load_config

    if [[ -z "$OPERATION" ]]; then
        log_error "缺少操作参数"
        show_usage short
    fi

    # 连接检查放在执行具体操作之前
    if ! check_redis_connection; then exit 1; fi

    case "$OPERATION" in
        "read")
            [[ -z "$DATASET" ]] && { log_error "读取操作需要指定数据集"; show_usage short; }
            read_data "$DATASET"
            ;;
        "write")
            [[ -z "$DATASET" ]] && { log_error "写入操作需要指定数据集"; show_usage short; }
            write_data "$DATASET" "$VALUE"
            ;;
        "delete")
            [[ -z "$DATASET" ]] && { log_error "删除操作需要指定数据集"; show_usage short; }
            delete_data "$DATASET"
            ;;
        "list") list_datasets ;;
        "backup") backup_data "$DATASET" ;; # $DATASET在这里被用作可选路径
        "restore") log_warn "恢复功能需要手动实现，请参考Redis文档以避免数据丢失。" ;;
        "health") health_check ;;
    esac
}

# 执行主函数
main "$@"
