#!/bin/bash

# 部署配置文件 - 定义直接拷贝映射关系
# 这个文件可以被 deploy.sh 引用，或者作为配置参考

# 如果要在 deploy.sh 中使用直接拷贝功能，请修改 direct_copy_files() 函数中的 direct_copy_list 数组

# 直接拷贝映射表格式说明:
# "源文件相对路径:目标文件相对路径:文件类型描述"

# 示例配置 - 根据实际需要修改
DIRECT_COPY_MAPPINGS=(
    # 主程序
    "main/obj/risk:risk:主程序"
    "main/obj/risk:usr/local/bin/risk:主程序备份"
    
    # 配置文件
    "etc/risk.conf:etc/risk.conf:主配置文件"
    "etc/risk.yml:etc/risk.yml:YAML配置文件"
    "etc/analyser.conf:etc/analyser.conf:分析器配置"
    "etc/analyser.yaml:etc/analyser.yaml:分析器YAML配置"
    
    # 启动脚本
    "scripts/start.sh:bin/start.sh:启动脚本"
    "scripts/stop.sh:bin/stop.sh:停止脚本"
    "scripts/redis.sh:bin/redis.sh:Redis脚本"
    
    # 文档文件
    "README.md:README.md:说明文档"
    "scripts/OUTPUT_MODE_README.md:doc/OUTPUT_MODE_README.md:输出模式文档"
    
    # 特殊库文件 (如果不在obj目录下)
    "lib/special.so:usr/local/lib/special.so:特殊库文件"
    
    # 其他资源文件
    "data/config.json:data/config.json:数据配置"
)

# 函数：显示配置映射
show_mappings() {
    echo "当前配置的直接拷贝映射:"
    echo "格式: 源路径 -> 目标路径 (文件类型)"
    echo "----------------------------------------"
    
    for mapping in "${DIRECT_COPY_MAPPINGS[@]}"; do
        if [ -n "$mapping" ]; then
            IFS=':' read -r src dst type <<< "$mapping"
            printf "%-30s -> %-30s (%s)\n" "$src" "$dst" "$type"
        fi
    done
}

# 如果直接运行此脚本，显示配置
if [ "${BASH_SOURCE[0]}" == "${0}" ]; then
    show_mappings
fi
