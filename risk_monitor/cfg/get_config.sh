#!/bin/bash
set -e # 在发生错误时退出脚本

# 定义颜色代码
RED='\033[0;31m'    # 红色
GREEN='\033[0;32m'  # 绿色
YELLOW='\033[0;33m' # 黄色
BLUE='\033[0;34m'   # 蓝色
PURPLE='\033[0;35m' # 紫色
CYAN='\033[0;36m'   # 青色
NC='\033[0m'        # 无颜色

# 为不同类别定义颜色
declare -A category_colors
category_colors=(
    ["whitelist"]="$GREEN" # 白名单使用绿色
    ["labels"]="$BLUE"     # 标签使用蓝色
    ["business"]="$PURPLE" # 业务使用紫色
    ["operator"]="$YELLOW" # 操作符使用黄色
    ["risk"]="$RED"        # 风险使用红色
    ["app"]="$CYAN"        # 应用状态使用青色
)

# 定义服务器地址
server_url="http://127.0.0.1:7555"

# 定义配置项类别
declare -A config_categories
config_categories=(
    ["whitelist"]="white_ip white_url white_file white_email"
    ["labels"]="label_md5 label_sens label_combination label_class"
    ["business"]="business_system import_business"
    ["operator"]="oper_abroad oper_class oper_file_size oper_file_type oper_ip oper_proto oper_regu oper_sens_cnt oper_time oper_url"
    ["risk"]="risk"
    ["app"]="app_stat"
)

# 定义所有可用的配置项
all_configs=(
    "white_ip"
    "white_url"
    "white_file"
    "white_email"
    "label_md5"
    "label_sens"
    "label_combination"
    "label_class"
    "business_system"
    "import_business"
    "oper_abroad"
    "oper_class"
    "oper_file_size"
    "oper_file_type"
    "oper_ip"
    "oper_proto"
    "oper_regu"
    "oper_sens_cnt"
    "oper_time"
    "oper_url"
    "risk"
    "app_stat"
)

# 创建临时目录用于存储响应
temp_dir=$(mktemp -d)
trap 'rm -rf "$temp_dir"' EXIT

# 输出目录
output_dir="./configs"
# 默认输出到终端
output_mode="terminal"
# 输出文件名（如果指定）
output_file=""

# 获取配置项所属的类别
get_config_category() {
    local config=$1
    for category in "${!config_categories[@]}"; do
        if [[ " ${config_categories[$category]} " =~ " $config " ]]; then
            echo "$category"
            return 0
        fi
    done
    echo ""
    return 1
}

# 获取单个配置项
get_single_config() {
    local config=$1
    local temp_file="$temp_dir/${config}.xml"
    local category=$(get_config_category "$config")
    local color="${category_colors[$category]:-$NC}"

    echo -e "${color}正在获取配置: $config${NC}"
    echo -e "${color}请求URL: ${server_url}/show/sketch/$config${NC}"

    # 获取配置并保存到临时文件
    if curl --location --request GET "${server_url}/show/sketch/$config" --fail --silent --show-error >"$temp_file"; then
        # 检查响应是否包含错误信息
        if grep -q "<code>200</code>" "$temp_file"; then
            if [ -s "$temp_file" ]; then
                # 根据输出模式处理配置内容
                if [ "$output_mode" = "terminal" ] && [ "$SHOW_CONFIG_CONTENT" = "1" ]; then
                    # 输出到终端
                    echo -e "${color}"
                    cat "$temp_file"
                    echo -e "${NC}"
                elif [ "$output_mode" = "file" ]; then
                    # 输出到文件
                    if [ -n "$output_file" ]; then
                        # 如果指定了单一输出文件，追加到该文件
                        cat "$temp_file" >>"$output_file"
                        echo "" >>"$output_file" # 添加空行分隔
                    else
                        # 否则输出到配置类型对应的文件
                        mkdir -p "$output_dir"
                        cat "$temp_file" >"$output_dir/${config}.xml"
                        echo -e "${color}配置已保存到: $output_dir/${config}.xml${NC}"
                    fi
                fi
            fi

            echo -e "${color}成功获取配置: $config${NC}"
            echo -e "${color}----------------------------------------${NC}"
            return 0
        else
            echo -e "${RED}获取配置失败: $config (服务器返回错误)${NC}" >&2
            echo -e "${color}----------------------------------------${NC}"
            return 1
        fi
    else
        echo -e "${RED}获取配置失败: $config (网络错误)${NC}" >&2
        echo -e "${color}----------------------------------------${NC}"
        return 1
    fi
}

# 获取所有配置项
get_all_configs() {
    echo -e "${BLUE}开始获取所有配置项...${NC}"
    echo -e "${BLUE}服务器地址: $server_url${NC}"
    echo -e "${BLUE}----------------------------------------${NC}"

    # 在写入文件前确保目录存在
    if [ "$output_mode" = "file" ] && [ -n "$output_file" ]; then
        mkdir -p "$(dirname "$output_file")"
        echo "# 所有配置项 - 获取时间: $(date)" >"$output_file"
        echo "# 服务器地址: $server_url" >>"$output_file"
        echo "" >>"$output_file"
    fi

    for config in "${all_configs[@]}"; do
        get_single_config "$config"
    done

    echo -e "${BLUE}所有配置项获取完成${NC}"
}

# 获取指定的多个配置项
get_multiple_configs() {
    echo -e "${BLUE}服务器地址: $server_url${NC}"
    echo -e "${BLUE}----------------------------------------${NC}"

    # 在写入文件前确保目录存在
    if [ "$output_mode" = "file" ] && [ -n "$output_file" ]; then
        mkdir -p "$(dirname "$output_file")"
        echo "# 指定配置项 - 获取时间: $(date)" >"$output_file"
        echo "# 服务器地址: $server_url" >>"$output_file"
        echo "" >>"$output_file"
    fi

    for config in "$@"; do
        get_single_config "$config"
    done

    echo -e "${BLUE}所有指定配置项获取完成${NC}"
}

# 获取指定类别的所有配置项
get_category_configs() {
    local category=$1
    local category_name=""
    local configs=""
    local color="${category_colors[$category]:-$NC}"

    # 根据类别获取对应的配置项
    case "$category" in
    "whitelist")
        category_name="白名单"
        configs=${config_categories["whitelist"]}
        ;;
    "labels")
        category_name="标签"
        configs=${config_categories["labels"]}
        ;;
    "business")
        category_name="业务"
        configs=${config_categories["business"]}
        ;;
    "operator")
        category_name="操作符"
        configs=${config_categories["operator"]}
        ;;
    "risk")
        category_name="风险"
        configs=${config_categories["risk"]}
        ;;
    "app")
        category_name="应用状态"
        configs=${config_categories["app"]}
        ;;
    *)
        echo -e "${RED}错误: 未知类别 '$category'${NC}" >&2
        return 1
        ;;
    esac

    echo -e "${color}开始获取${category_name}类别的所有配置项...${NC}"
    echo -e "${color}服务器地址: $server_url${NC}"
    echo -e "${color}----------------------------------------${NC}"

    # 在写入文件前确保目录存在
    if [ "$output_mode" = "file" ] && [ -n "$output_file" ]; then
        mkdir -p "$(dirname "$output_file")"
        echo "# ${category_name}类别配置项 - 获取时间: $(date)" >"$output_file"
        echo "# 服务器地址: $server_url" >>"$output_file"
        echo "" >>"$output_file"
    fi

    # 将配置项字符串转换为数组
    read -ra config_array <<<"$configs"

    # 获取该类别的所有配置项
    get_multiple_configs "${config_array[@]}"
}

# 列出所有可用的类别
list_categories() {
    echo -e "${GREEN}可用的配置类别:${NC}"
    echo ""
    echo -e "${GREEN}whitelist  - 白名单${NC} (white_ip, white_url, white_file, white_email)"
    echo -e "${BLUE}labels     - 标签${NC} (label_md5, label_sens, label_combination, label_class)"
    echo -e "${PURPLE}business   - 业务${NC} (business_system, import_business)"
    echo -e "${YELLOW}operator   - 操作符${NC} (oper_abroad, oper_class, oper_file_size, oper_file_type, oper_ip, oper_proto, oper_regu, oper_sens_cnt, oper_time, oper_url)"
    echo -e "${RED}risk       - 风险${NC} (risk)"
    echo -e "${CYAN}app        - 应用状态${NC} (app_stat)"
    echo ""
    echo -e "${BLUE}使用示例:${NC}"
    echo -e "  $(basename "$0") -c labels            # 获取所有标签配置"
    echo -e "  $(basename "$0") -c risk -o risk.xml  # 获取风险配置并保存到文件"
}

# 显示帮助信息
show_help() {
    echo -e "${BLUE}用法: $(basename "$0") [选项] [配置项...]${NC}"
    echo ""
    echo -e "${GREEN}选项:${NC}"
    echo -e "  -h, --help              显示此帮助信息"
    echo -e "  -a, --all               获取所有配置项"
    echo -e "  -l, --list              列出所有可用的配置项"
    echo -e "  -c, --category <类别>    获取指定类别的所有配置项"
    echo -e "  -s, --stats             仅显示统计信息，不显示配置内容"
    echo -e "  -o, --output <文件>      将输出写入指定文件"
    echo -e "  -d, --dir <目录>         将每个配置保存到指定目录的单独文件中"
    echo -e "  --categories            列出所有可用的配置类别"
    echo ""
    echo -e "${YELLOW}配置项:${NC}"
    echo -e "  可以指定一个或多个配置项名称，用空格分隔"
    echo ""
    echo -e "${PURPLE}示例:${NC}"
    echo -e "  $(basename "$0")                       # 显示所有可用的配置项列表"
    echo -e "  $(basename "$0") -a                    # 获取所有配置项并输出到终端"
    echo -e "  $(basename "$0") white_ip              # 获取单个配置项"
    echo -e "  $(basename "$0") white_ip risk         # 获取多个配置项"
    echo -e "  $(basename "$0") -a -s                 # 获取所有配置项但只显示统计信息"
    echo -e "  $(basename "$0") -a -o configs.xml     # 获取所有配置项并保存到文件"
    echo -e "  $(basename "$0") -a -d ./configs       # 获取所有配置项并保存到目录"
    echo -e "  $(basename "$0") risk -o risk.xml      # 获取风险策略并保存到文件"
    echo -e "  $(basename "$0") -c labels             # 获取所有标签配置"
    echo -e "  $(basename "$0") -c whitelist -o whitelist.xml  # 获取所有白名单配置并保存到文件"
    echo ""
    echo -e "${CYAN}可用的配置项:${NC}"
    echo -e "${GREEN}White List:${NC}"
    echo -e "    white_ip white_url white_file white_email"
    echo ""
    echo -e "${BLUE}Labels:${NC}"
    echo -e "    label_md5 label_sens label_combination label_class"
    echo ""
    echo -e "${PURPLE}Business:${NC}"
    echo -e "    business_system import_business"
    echo ""
    echo -e "${YELLOW}Operator:${NC}"
    echo -e "    oper_abroad oper_class oper_file_size oper_file_type"
    echo -e "    oper_ip oper_proto oper_regu oper_sens_cnt oper_time oper_url"
    echo ""
    echo -e "${RED}Risk:${NC}"
    echo -e "    risk"
    echo ""
    echo -e "${CYAN}App Status:${NC}"
    echo -e "    app_stat"
}

# 列出所有可用的配置项
list_configs() {
    echo -e "${GREEN}White List:${NC}"
    echo -e "    white_ip"
    echo -e "    white_url"
    echo -e "    white_file"
    echo -e "    white_email"
    echo ""
    echo -e "${BLUE}Labels:${NC}"
    echo -e "    label_md5"
    echo -e "    label_sens"
    echo -e "    label_combination"
    echo -e "    label_class"
    echo ""
    echo -e "${PURPLE}Business:${NC}"
    echo -e "    business_system import_business"
    echo ""
    echo -e "${YELLOW}Operator:${NC}"
    echo -e "    oper_abroad oper_class oper_file_size oper_file_type"
    echo -e "    oper_ip oper_proto oper_regu oper_sens_cnt oper_time oper_url"
    echo ""
    echo -e "${RED}Risk:${NC}"
    echo -e "    risk"
    echo ""
    echo -e "${CYAN}App Status:${NC}"
    echo -e "    app_stat"
}

# 主函数
main() {
    # 如果没有参数，显示配置项列表
    if [ $# -eq 0 ]; then
        show_help
        exit 0
    fi

    # 是否只显示统计信息
    local stats_only=0
    local args=()
    local category=""

    # 处理选项和参数
    while [ $# -gt 0 ]; do
        case "$1" in
        -h | --help)
            show_help
            exit 0
            ;;
        -a | --all)
            args+=("all")
            shift
            ;;
        -l | --list)
            list_configs
            exit 0
            ;;
        -c | --category)
            if [ -z "$2" ]; then
                echo -e "${RED}错误: --category 选项需要一个类别名称参数${NC}" >&2
                exit 1
            fi
            category="$2"
            shift 2
            ;;
        --categories)
            list_categories
            exit 0
            ;;
        -s | --stats)
            stats_only=1
            shift
            ;;
        -o | --output)
            if [ -z "$2" ]; then
                echo -e "${RED}错误: --output 选项需要一个文件名参数${NC}" >&2
                exit 1
            fi
            output_mode="file"
            output_file="$2"
            shift 2
            ;;
        -d | --dir)
            if [ -z "$2" ]; then
                echo -e "${RED}错误: --dir 选项需要一个目录名参数${NC}" >&2
                exit 1
            fi
            output_mode="file"
            output_dir="$2"
            shift 2
            ;;
        *)
            args+=("$1")
            shift
            ;;
        esac
    done

    # 设置环境变量控制是否显示配置内容
    if [ $stats_only -eq 1 ]; then
        export SHOW_CONFIG_CONTENT=0
    else
        export SHOW_CONFIG_CONTENT=1
    fi

    # 处理命令
    if [ -n "$category" ]; then
        # 获取指定类别的配置
        get_category_configs "$category"
    elif [[ "${args[0]}" == "all" ]]; then
        # 获取所有配置
        get_all_configs
    elif [ ${#args[@]} -gt 0 ]; then
        # 获取指定的配置项
        get_multiple_configs "${args[@]}"
    else
        echo -e "${RED}错误: 未指定配置项${NC}" >&2
        show_help
        exit 1
    fi
}

# 执行主函数
main "$@"
