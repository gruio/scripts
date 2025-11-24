#!/bin/bash

# 设置错误时退出
set -e

# 加载配置文件中的全局变量
load_global_config() {
    echo "正在加载全局配置..."
    # 只读取全局配置部分（前4行）
    while IFS= read -r line || [[ -n "$line" ]]; do
        # 跳过空行和以冒号结尾的行（模块定义行）
        if [[ -z "$line" ]] || [[ "$line" =~ :$ ]]; then
            continue
        fi
        # 跳过以空格开头的行（模块内容）
        if [[ "$line" =~ ^[[:space:]] ]]; then
            continue
        fi
        # 执行全局变量赋值
        eval "$line"
    done <"./compile.conf"

    # 验证必要的全局变量
    if [[ -z "${compile_path}" || -z "${binary_path}" || -z "${build_base_cmd}" || -z "${compile_dest_path}" ]]; then
        echo "错误：缺少必要的全局配置变量"
        exit 1
    fi
}

# 获取配置文件中的所有模块名称
get_modules() {
    local modules=()
    while IFS= read -r line; do
        # 去除前后空格
        line=$(echo "$line" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
        # 检查是否是模块名（以冒号结尾的行）
        if [[ "$line" =~ ^[A-Za-z0-9_-]+:$ ]]; then
            # 去除冒号并添加到数组
            module_name="${line%:}"
            modules+=("$module_name")
        fi
    done <compile.conf
    echo "${modules[@]}"
}

# 获取模块的特定配置值
get_module_value() {
    local module=$1
    local key=$2
    local in_module=0
    local value=""

    while IFS= read -r line; do
        line=$(echo "$line" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')

        # 检查是否进入目标模块段
        if [[ "$line" == "${module}:" ]]; then
            in_module=1
            continue
        fi

        # 检查是否离开模块段（遇到新的模块或空行）
        if [[ $in_module -eq 1 && ("$line" =~ ^[A-Za-z0-9_-]+:$ || -z "$line") ]]; then
            break
        fi

        # 在目标模块段内，查找目标键
        if [[ $in_module -eq 1 && "$line" =~ ^[[:space:]]*${key}= ]]; then
            value=$(echo "$line" | sed "s/^[[:space:]]*${key}=//")
            break
        fi
    done <compile.conf

    echo "$value"
}

# 编译和部署单个模块
build_and_deploy_module() {
    local module_name=$1
    echo "开始处理 ${module_name} 模块..."

    # 获取模块配置
    local compile_dir=$(get_module_value "$module_name" "compile_dir")
    local build_cmd=$(get_module_value "$module_name" "build_cmd")
    local source_path=$(get_module_value "$module_name" "source_path")
    local target_path=$(get_module_value "$module_name" "target_path")
    local target_libs=$(get_module_value "$module_name" "target_libs")
    local wildcard_libs=$(get_module_value "$module_name" "wildcard_libs")

    # 验证必要的配置
    if [[ -z "$compile_dir" || -z "$build_cmd" || -z "$target_path" || -z "$source_path" ]]; then
        echo "错误：模块 ${module_name} 缺少必要的配置信息"
        return 1
    fi

    # 解析配置中的变量
    compile_dir=$(eval echo "$compile_dir")
    build_cmd=$(eval echo "$build_cmd")
    source_path=$(eval echo "$source_path")
    target_path=$(eval echo "$target_path")

    # 保存当前目录
    local current_dir=$(pwd)

    # 切换到compile_path目录
    echo "切换到编译根目录: ${compile_path}"
    cd "${compile_path}"

    # 执行编译
    echo "正在编译 ${module_name} 模块..."
    eval "${build_cmd}"

    # 创建目标目录（如果不存在）
    mkdir -p "${target_path}"

    # 拷贝目标文件
    echo "正在部署 ${module_name} 模块库文件..."
    echo "源路径: ${source_path}"
    echo "目标路径: ${target_path}"

    # 处理固定库文件
    if [[ -n "$target_libs" ]]; then
        # 移除方括号并分割成数组
        target_libs=${target_libs#[}
        target_libs=${target_libs%]}
        IFS=',' read -ra LIBS <<<"$target_libs"
        for lib in "${LIBS[@]}"; do
            # 移除可能的空格和引号
            lib=$(echo "$lib" | sed -e 's/^[[:space:]"]*//g' -e 's/[[:space:]"]*$//g')
            if [[ -n "$lib" ]]; then
                if [ -f "${source_path}/${lib}" ]; then
                    if cp -f "${source_path}/${lib}" "${target_path}/"; then
                        echo "成功: 已拷贝 ${lib} 到目标目录 ${target_path}"
                    else
                        echo "错误: 拷贝 ${lib} 失败，请检查文件权限和磁盘空间"
                    fi
                else
                    echo "错误: 源文件 ${source_path}/${lib} 不存在"
                fi
            fi
        done
    fi

    # 处理通配符库文件
    if [[ -n "$wildcard_libs" ]]; then
        # 移除方括号和引号，分割成数组
        wildcard_libs=${wildcard_libs#[}
        wildcard_libs=${wildcard_libs%]}
        IFS=',' read -ra PATTERNS <<<"$wildcard_libs"
        for pattern in "${PATTERNS[@]}"; do
            # 移除可能的空格和引号
            pattern=$(echo "$pattern" | sed -e 's/^[[:space:]"]*//g' -e 's/[[:space:]"]*$//g')
            if [[ -n "$pattern" ]]; then
                # 使用source_path作为源目录
                # 首先检查是否有匹配的文件
                files=("${source_path}"/${pattern})
                if [ ${#files[@]} -eq 0 ] || [ ! -f "${files[0]}" ]; then
                    echo "警告: 未找到匹配 ${pattern} 的文件"
                else
                    for file in "${files[@]}"; do
                        if cp -f "$file" "${target_path}/"; then
                            echo "成功: 已拷贝 $(basename "$file") 到目标目录 ${target_path}"
                        else
                            echo "错误: 拷贝 $(basename "$file") 失败，请检查文件权限和磁盘空间"
                        fi
                    done
                fi
            fi
        done
    fi

    # 返回到原始目录
    cd "${current_dir}"

    echo "${module_name} 模块处理完成"
}

main() {
    echo "开始编译和部署流程..."

    # 第一步：加载全局配置
    load_global_config

    # 第二步：获取所有模块
    local modules=($(get_modules))

    if [[ ${#modules[@]} -eq 0 ]]; then
        echo "错误：未找到任何模块配置"
        exit 1
    fi

    # 第三步：依次处理每个模块
    for module in "${modules[@]}"; do
        build_and_deploy_module "$module"
    done

    echo "所有模块处理完成！"
}

# 执行主函数
main
