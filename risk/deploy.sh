#!/bin/bash

# 自动部署脚本 - 支持自动搜索和直接拷贝两种模式
# 用法: ./deploy.sh <源目录路径> [目标目录路径]
# 示例: ./deploy.sh /home/dsap/dsap_compile-tls-1.2_0.1.12_x86-64/risk /home/dsap/api_risk_v0.1

#=============================================================================
# 全局变量定义
#=============================================================================

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 统计变量
total_files=0
copied_files=0
failed_files=0

# 路径变量
SOURCE_PATH=""
TARGET_PATH=""

# 调试模式开关
DEBUG_MODE=false

#=============================================================================
# 工具函数
#=============================================================================

# 打印带颜色的消息
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_debug() {
    if [ "$DEBUG_MODE" = true ]; then
        echo -e "${YELLOW}[DEBUG]${NC} $1"
    fi
}

# 显示使用帮助
show_usage() {
    echo "用法: $0 [选项] <源目录路径> [目标目录路径] [配置文件路径]"
    echo ""
    echo "选项:"
    echo "  -d, --debug    启用调试模式，显示详细的路径匹配信息"
    echo "  -h, --help     显示此帮助信息"
    echo ""
    echo "示例:"
    echo "  $0 /home/dsap/dsap_compile-tls-1.2_0.1.12_x86-64/risk /home/dsap/api_risk_v0.1"
    echo "  $0 -d /home/dsap/dsap_compile-tls-1.2_0.1.12_x86-64/risk /home/dsap/api_risk_v0.1"
    echo "  $0 /home/dsap/dsap_compile-tls-1.2_0.1.12_x86-64/risk /home/dsap/api_risk_v0.1 ./deploy_config.sh"
    echo ""
    echo "功能说明:"
    echo "  1. 自动搜索源目录下所有obj子目录中的动态库文件"
    echo "  2. 根据路径智能分类拷贝到目标目录"
    echo "  3. 支持直接拷贝指定文件（内置配置或外部配置文件）"
    echo "  4. 自动设置文件权限"
    echo "  5. 提供详细的部署统计和目录结构显示"
}

# 从外部配置文件加载直接拷贝映射
load_external_config() {
    local config_file="$1"

    if [ -f "$config_file" ]; then
        print_info "加载外部配置文件: $config_file"
        # 这里可以source配置文件或解析配置
        # 暂时作为扩展功能预留
        print_warning "外部配置文件功能暂未实现，使用内置配置"
        return 1
    else
        print_warning "配置文件不存在: $config_file，使用内置配置"
        return 1
    fi
}

#=============================================================================
# 核心功能函数
#=============================================================================

# 检查和解析命令行参数
parse_arguments() {
    if [ $# -lt 1 ]; then
        print_error "缺少必要参数"
        show_usage
        exit 1
    fi

    # 解析命令行参数
    while [[ $# -gt 0 ]]; do
        case $1 in
            -d|--debug)
                DEBUG_MODE=true
                print_info "启用调试模式"
                shift
                ;;
            -h|--help)
                show_usage
                exit 0
                ;;
            -*)
                print_error "未知参数: $1"
                show_usage
                exit 1
                ;;
            *)
                # 位置参数
                if [ -z "$SOURCE_PATH" ]; then
                    SOURCE_PATH="$1"
                elif [ -z "$TARGET_PATH" ]; then
                    TARGET_PATH="$1"
                elif [ -z "$CONFIG_FILE" ]; then
                    CONFIG_FILE="$1"
                else
                    print_error "过多的参数: $1"
                    show_usage
                    exit 1
                fi
                shift
                ;;
        esac
    done

    # 目标路径 - 如果未提供则使用默认值
    if [ -z "$TARGET_PATH" ]; then
        TARGET_PATH="/home/dsap/api_risk_v0.1"
        print_warning "未指定目标路径，使用默认路径: $TARGET_PATH"
    fi

    # 配置文件路径 - 可选参数
    if [ -n "$CONFIG_FILE" ]; then
        print_info "指定配置文件: $CONFIG_FILE"
    fi

    # 检查源路径是否存在
    if [ ! -d "$SOURCE_PATH" ]; then
        print_error "源路径不存在: $SOURCE_PATH"
        exit 1
    fi

    print_info "参数解析完成"
    print_info "源路径: $SOURCE_PATH"
    print_info "目标路径: $TARGET_PATH"
    print_debug "调试模式: $DEBUG_MODE"

    # 尝试加载外部配置
    if [ -n "$CONFIG_FILE" ]; then
        load_external_config "$CONFIG_FILE"
    fi
}

# 创建目标目录结构
create_target_directories() {
    print_info "创建目标目录结构..."

    local dirs=(
        "$TARGET_PATH/usr/local/lib"
        "$TARGET_PATH/usr/local/lib/plugins"
        "$TARGET_PATH/usr/local/lib/cfg"
        "$TARGET_PATH/usr/local/bin"
        "$TARGET_PATH/etc"
    )

    for dir in "${dirs[@]}"; do
        if mkdir -p "$dir" 2>/dev/null; then
            print_success "创建目录: $dir"
        else
            print_error "创建目录失败: $dir"
            exit 1
        fi
    done
}

# 拷贝单个文件并统计结果
copy_single_file() {
    local src="$1"
    local dst="$2"
    local file_type="$3"

    total_files=$((total_files + 1))

    # 确保目标目录存在
    local dst_dir=$(dirname "$dst")
    mkdir -p "$dst_dir" 2>/dev/null

    if cp "$src" "$dst" 2>/dev/null; then
        print_success "拷贝 $file_type: $(basename "$src") -> $dst"
        copied_files=$((copied_files + 1))
        return 0
    else
        print_error "拷贝失败 $file_type: $(basename "$src") -> $dst"
        failed_files=$((failed_files + 1))
        return 1
    fi
}

# 直接拷贝指定文件（源路径到目标路径的直接映射）
direct_copy_files() {
    print_info "执行直接拷贝任务..."

    # 定义直接拷贝映射表 (源文件相对路径:目标文件相对路径:文件类型)
    local direct_copy_list=(
        # 主程序和可执行文件
        "main/obj/risk:risk:主程序"

        # 配置文件
        "etc/risk.conf:etc/risk.conf:主配置文件"
        "etc/risk.yml:etc/risk.yml:YAML配置文件"
        "etc/analyser.conf:etc/analyser.conf:分析器配置"
        "etc/analyser.yaml:etc/analyser.yaml:分析器YAML配置"

        # 脚本文件
        "scripts/redis.sh:bin/redis.sh:Redis脚本"
        "scripts/check_redis.sh:bin/check_redis.sh:Redis检查脚本"

        # 文档文件
        "README.md:README.md:说明文档"
        "scripts/OUTPUT_MODE_README.md:doc/OUTPUT_MODE_README.md:输出模式文档"

        # 示例和模板文件
        "scripts/output_mode_usage_example.c:examples/output_mode_usage_example.c:使用示例"
        "scripts/api新版本输出单一话单内容示例.json:examples/api_output_example.json:API输出示例"
    )

    local direct_count=0

    for mapping in "${direct_copy_list[@]}"; do
        if [ -z "$mapping" ]; then
            continue
        fi

        IFS=':' read -r src_rel dst_rel file_type <<< "$mapping"
        local src_full="$SOURCE_PATH/$src_rel"
        local dst_full="$TARGET_PATH/$dst_rel"

        if [ -f "$src_full" ]; then
            copy_single_file "$src_full" "$dst_full" "$file_type"
            direct_count=$((direct_count + 1))
        elif [ -d "$src_full" ]; then
            # 如果是目录，递归拷贝
            if cp -r "$src_full" "$(dirname "$dst_full")" 2>/dev/null; then
                print_success "拷贝目录 $file_type: $(basename "$src_full") -> $(dirname "$dst_full")"
                total_files=$((total_files + 1))
                copied_files=$((copied_files + 1))
                direct_count=$((direct_count + 1))
            else
                print_error "拷贝目录失败 $file_type: $src_full -> $(dirname "$dst_full")"
                total_files=$((total_files + 1))
                failed_files=$((failed_files + 1))
            fi
        else
            print_warning "直接拷贝源文件不存在: $src_full"
        fi
    done

    print_info "直接拷贝任务完成，共处理 $direct_count 个项目"
}

# 自动搜索并拷贝obj目录下的动态库文件
auto_copy_dynamic_libraries() {
    print_info "自动搜索obj目录下的动态库文件..."

    local lib_count=0

    # 查找所有obj目录下的.so和.so.*文件
    while IFS= read -r -d '' so_file; do
        # 获取相对于SOURCE_PATH的路径
        local rel_path
        if command -v realpath >/dev/null 2>&1; then
            rel_path=$(realpath --relative-to="$SOURCE_PATH" "$so_file" 2>/dev/null)
        else
            # 如果没有realpath命令，使用简单的字符串替换
            rel_path=${so_file#$SOURCE_PATH/}
        fi

        local dst_path
        local file_type

        # 根据路径和文件名判断拷贝到哪个目录
        local filename=$(basename "$so_file")
        print_debug "文件路径分析: $so_file"
        print_debug "相对路径: $rel_path"
        print_debug "文件名: $filename"

        # 检查目标路径是否已经包含具体的子目录
        local base_target_path
        if [[ "$TARGET_PATH" == */usr/local/lib/cfg* ]] || [[ "$TARGET_PATH" == */usr/local/lib/plugins* ]] || [[ "$TARGET_PATH" == */usr/local/lib ]]; then
            # 用户已经指定了具体的库目录，直接使用
            base_target_path="$TARGET_PATH"
            dst_path="$TARGET_PATH/$(basename "$so_file")"
            file_type="指定目录库"
            print_debug "匹配规则: 用户指定目录 -> $TARGET_PATH"
        elif [[ "$rel_path" == plugins/plugin_tool/* ]]; then
            base_target_path="$TARGET_PATH/usr/local/lib"
            dst_path="$base_target_path/$(basename "$so_file")"
            file_type="工具库"
            print_debug "匹配规则: plugins/plugin_tool/* -> usr/local/lib/"
        elif [[ "$rel_path" == plugins/config/* ]] || [[ "$filename" == *config* ]]; then
            base_target_path="$TARGET_PATH/usr/local/lib/cfg"
            dst_path="$base_target_path/$(basename "$so_file")"
            file_type="配置库"
            print_debug "匹配规则: plugins/config/* 或文件名包含config -> usr/local/lib/cfg/"
            print_debug "路径匹配结果: [[ $rel_path == plugins/config/* ]] = $(if [[ "$rel_path" == plugins/config/* ]]; then echo true; else echo false; fi)"
            print_debug "文件名匹配结果: [[ $filename == *config* ]] = $(if [[ "$filename" == *config* ]]; then echo true; else echo false; fi)"
        elif [[ "$rel_path" == plugins/operator/* ]] || [[ "$filename" == *operator* ]]; then
            base_target_path="$TARGET_PATH/usr/local/lib/plugins"
            dst_path="$base_target_path/$(basename "$so_file")"
            file_type="算子插件"
            print_debug "匹配规则: plugins/operator/* 或文件名包含operator -> usr/local/lib/plugins/"
        elif [[ "$filename" == *api* ]] && [[ "$filename" == *dictionary* ]]; then
            base_target_path="$TARGET_PATH/usr/local/lib/cfg"
            dst_path="$base_target_path/$(basename "$so_file")"
            file_type="配置库"
            print_debug "匹配规则: 文件名包含api和dictionary -> usr/local/lib/cfg/"
        else
            base_target_path="$TARGET_PATH/usr/local/lib"
            dst_path="$base_target_path/$(basename "$so_file")"
            file_type="其他库"
            print_debug "匹配规则: 默认 -> usr/local/lib/"
        fi

        print_debug "目标路径: $dst_path"

        copy_single_file "$so_file" "$dst_path" "$file_type"
        lib_count=$((lib_count + 1))

    done < <(find "$SOURCE_PATH" -path "*/obj/*" -name "*.so*" -type f -print0 2>/dev/null)

    print_info "动态库搜索完成，共处理 $lib_count 个库文件"
}

# 自动搜索并拷贝可执行文件
auto_copy_executables() {
    print_info "自动搜索可执行文件..."

    local exe_count=0

    while IFS= read -r -d '' exe_file; do
        # 排除.so文件，只拷贝可执行文件
        if [[ ! "$exe_file" =~ \.so ]] && [[ -x "$exe_file" ]]; then
            local exe_name=$(basename "$exe_file")
            local dst_path="$TARGET_PATH/$exe_name"

            copy_single_file "$exe_file" "$dst_path" "可执行文件"
            exe_count=$((exe_count + 1))
        fi
    done < <(find "$SOURCE_PATH" -path "*/obj/*" -type f -executable -print0 2>/dev/null)

    print_info "可执行文件搜索完成，共处理 $exe_count 个文件"
}

# 显示部署统计结果
show_deployment_summary() {
    echo
    print_info "=== 部署完成统计 ==="
    print_info "总文件数: $total_files"
    print_success "成功拷贝: $copied_files"

    if [ $failed_files -gt 0 ]; then
        print_error "拷贝失败: $failed_files"
    else
        print_success "拷贝失败: $failed_files"
    fi

    # 计算成功率
    if [ $total_files -gt 0 ]; then
        local success_rate=$((copied_files * 100 / total_files))
        print_info "成功率: ${success_rate}%"
    fi
}

# 显示目标目录结构
show_target_structure() {
    echo
    print_info "=== 目标目录结构 ==="

    if command -v tree >/dev/null 2>&1; then
        tree "$TARGET_PATH" -L 3
    else
        print_info "目录结构 (前20个文件):"
        find "$TARGET_PATH" -type f 2>/dev/null | head -20
        local total_files_count=$(find "$TARGET_PATH" -type f 2>/dev/null | wc -l)
        if [ $total_files_count -gt 20 ]; then
            print_info "... (共 $total_files_count 个文件，使用 'find $TARGET_PATH -type f' 查看全部)"
        fi
    fi
}

# 设置文件权限
set_file_permissions() {
    print_info "设置文件权限..."

    # 设置可执行文件权限
    find "$TARGET_PATH" -name "risk" -type f -exec chmod +x {} \; 2>/dev/null
    find "$TARGET_PATH" -name "*.sh" -type f -exec chmod +x {} \; 2>/dev/null

    # 设置库文件权限
    find "$TARGET_PATH" -name "*.so*" -type f -exec chmod 755 {} \; 2>/dev/null

    print_success "文件权限设置完成"
}

#=============================================================================
# 主函数
#=============================================================================

main() {
    print_info "=== 开始部署流程 ==="

    # 1. 解析命令行参数
    parse_arguments "$@"

    # 2. 创建目标目录结构
    # create_target_directories

    # 3. 执行直接拷贝任务
    # direct_copy_files

    # 4. 自动搜索并拷贝动态库
    auto_copy_dynamic_libraries

    # 5. 自动搜索并拷贝可执行文件
    auto_copy_executables

    # 6. 设置文件权限
    # set_file_permissions

    # 7. 显示部署统计
    show_deployment_summary

    # 8. 显示目标目录结构
    # show_target_structure

    # 9. 返回结果
    echo
    if [ $failed_files -eq 0 ]; then
        print_success "=== 所有文件部署成功！ ==="
        exit 0
    else
        print_error "=== 部署过程中有 $failed_files 个文件失败，请检查错误信息 ==="
        exit 1
    fi
}

# 执行主函数
main "$@"
