#!/bin/bash

set -e # 在发生错误时退出脚本

# 定义服务器地址和请求头
server_url="http://192.168.10.10:7555/edit"
user_agent="Apifox/1.0.0 (https://apifox.com)"
content_type="application/xml"

# 检查是否传递了参数（即数据内容文件）
if [ $# -ne 1 ]; then
    echo "Usage: $0 <data-file>"
    exit 1
fi

# 读取数据内容文件
data_file="$1"
if [ ! -f "$data_file" ]; then
    echo "Error: File '$data_file' not found."
    exit 1
fi
xml_data=$(cat "$data_file")

# 构建 curl 命令的指令部分
curl_command="curl --location --request POST '$server_url' \
    --header 'User-Agent: $user_agent' \
    --header 'Content-Type: $content_type' \
    --data '$xml_data'"

# 使用 eval 执行 curl 命令（注意：这里使用 eval 是因为我们要在命令中插入变量）
# 出于安全考虑，通常不推荐使用 eval，但在这个例子中，我们假设输入的文件是可信的
# 如果您担心安全问题，可以考虑使用其他方法来构建和执行 curl 命令
eval "$curl_command"

# 检查 curl 命令的退出状态
if [ $? -ne 0 ]; then
    echo "Request to $server_url failed." >&2
    exit 1
else
    echo "Request to $server_url succeeded."
fi
