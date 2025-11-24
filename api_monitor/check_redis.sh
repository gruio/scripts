#!/bin/bash

#dis 客户端路径
REDIS_CLI="/home/dsap/dsap_binary-tls-3_0.1.12_x86-64/usr/local/bin/redis-cli"

# Redis 数据库编号
DB_NUMBER=10

# 要查询的键名
KEY_NAME="api_processor"

# 循环查询
while true; do
    # 查询 Redis 数据库中的集合数据
    result=$($REDIS_CLI -n $DB_NUMBER SMEMBERS $KEY_NAME)

    # 判断是否查询到数据
    if [ -n "$result" ]; then
        # 输出查询到的内容和当前时间
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] Found data in $KEY_NAME:"
        echo "$result"
        # break  # 找到数据后退出循环
    else
        # 没有查询到数据，等待 500 毫秒
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] No data found in $KEY_NAME. Retrying in 500ms..."
        # sleep 0.5
    fi
   sleep 1
done
