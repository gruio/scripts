#!/bin/bash

REDIS_CLI=/home/dsap/dsap_binary-tls-3_0.1.12_x86-64/usr/local/bin/redis-cli

DB_NAME=12 # 数据库名

# 显示使用帮助
show_usage() {
    echo "用法: $0 [read|write] [processor|flusher|all]"
    echo "  read        - 读取数据"
    echo "  write       - 写入数据"
    echo "  processor   - 操作api_processor"
    echo "  flusher     - 操作api_flusher"
    echo "  all         - 操作所有key"
    exit 1
}

# 检查参数
if [ $# -lt 2 ]; then
    show_usage
fi

if [ "$1" == "read" ]; then
    case "$2" in
    "processor")
        $REDIS_CLI -n $DB_NAME SMEMBERS api_processor
        ;;
    "flusher")
        $REDIS_CLI -n $DB_NAME SMEMBERS api_flusher
        ;;
    "all")
        $REDIS_CLI -n $DB_NAME SMEMBERS api_processor
        $REDIS_CLI -n $DB_NAME SMEMBERS api_flusher
        ;;
    *)
        show_usage
        ;;
    esac
elif [ "$1" == "write" ]; then
    case "$2" in
    "processor" | "all")
        # 写入api_processor数据
        $REDIS_CLI -n $DB_NAME SADD api_processor label
        $REDIS_CLI -n $DB_NAME SADD api_processor app
        $REDIS_CLI -n $DB_NAME SADD api_processor dictionary
        $REDIS_CLI -n $DB_NAME SADD api_processor whitelist
        $REDIS_CLI -n $DB_NAME SADD api_processor blacklist
        ;;
    esac

    case "$2" in
    "flusher" | "all")
        # 写入api_flusher数据
        $REDIS_CLI -n $DB_NAME SADD api_flusher rule
        $REDIS_CLI -n $DB_NAME SADD api_flusher rule_rel
        $REDIS_CLI -n $DB_NAME SADD api_flusher stratege
        $REDIS_CLI -n $DB_NAME SADD api_flusher identity
        $REDIS_CLI -n $DB_NAME SADD api_flusher snort
        ;;
    esac

    if [[ "$2" != "processor" && "$2" != "flusher" && "$2" != "all" ]]; then
        show_usage
    fi
else
    show_usage
fi
