# Redis 数据管理工具

一个功能强大、通用的Redis数据管理脚本，支持多种数据类型和操作。

## 功能特性

- ✅ **多数据类型支持**: Set、Hash、String等
- ✅ **配置文件驱动**: 支持外部配置文件
- ✅ **环境变量支持**: 灵活的配置方式
- ✅ **健康检查**: 完整的Redis状态检查
- ✅ **备份恢复**: 数据备份功能
- ✅ **日志系统**: 彩色日志输出
- ✅ **错误处理**: 严格的错误处理机制
- ✅ **扩展性强**: 易于添加新的数据集

## 快速开始

### 基本用法

```bash
# 读取policy数据集
./redis.sh read policy

# 写入policy数据集
./redis.sh write policy

# 删除policy数据集
./redis.sh delete policy

# 列出所有数据集
./redis.sh list

# 健康检查
./redis.sh health
```

### 高级用法

```bash
# 使用自定义配置文件
./redis.sh -c /path/to/config.conf read policy

# 连接到不同的Redis实例
./redis.sh -H 192.168.1.100 -p 6380 -n 5 read policy

# 调试模式
./redis.sh -d write policy

# 添加自定义值到数据集
./redis.sh write policy custom_value

# 备份数据
./redis.sh backup /tmp/my_backup.rdb
```

## 配置说明

### 环境变量

```bash
export REDIS_CLI="/usr/local/bin/redis-cli"
export REDIS_HOST="127.0.0.1"
export REDIS_PORT="6379"
export DB_NAME="12"
export DEBUG="1"
```

### 配置文件

创建 `redis_config.conf` 文件：

```bash
# Redis连接配置
REDIS_HOST="192.168.1.100"
REDIS_PORT="6379"
DB_NAME="12"

# 添加自定义数据集
DATA_SETS["my_dataset"]="value1,value2,value3"
DATA_TYPES["my_dataset"]="set"
```

## 数据集管理

### 预定义数据集

- **policy**: 策略数据 (label_regu, risk_regu, dict, bs, oper, loop)
- **modules**: 模块数据 (snort, white, black, identity, merge)
- **system**: 系统数据 (config, status, health)

### 添加新数据集

1. **通过配置文件**:
```bash
# 在 redis_config.conf 中添加
DATA_SETS["new_dataset"]="item1,item2,item3"
DATA_TYPES["new_dataset"]="set"
```

2. **通过环境变量**:
```bash
export DATA_SETS_new_dataset="item1,item2,item3"
export DATA_TYPES_new_dataset="set"
```

## 操作说明

### 读取操作

```bash
# 读取单个数据集
./redis.sh read policy

# 读取所有数据集
./redis.sh read all
```

### 写入操作

```bash
# 写入预定义数据
./redis.sh write policy

# 添加自定义值
./redis.sh write policy my_custom_value

# 写入所有数据集
./redis.sh write all
```

### 删除操作

```bash
# 删除单个数据集
./redis.sh delete policy

# 删除所有数据集（需要确认）
./redis.sh delete all
```

### 维护操作

```bash
# 健康检查
./redis.sh health

# 备份数据
./redis.sh backup

# 列出数据集
./redis.sh list
```

## 故障排除

### 常见问题

1. **连接失败**
```bash
# 检查Redis服务状态
systemctl status redis

# 检查网络连接
telnet $REDIS_HOST $REDIS_PORT
```

2. **权限问题**
```bash
# 确保脚本有执行权限
chmod +x redis.sh

# 确保Redis客户端可执行
which redis-cli
```

3. **配置问题**
```bash
# 使用调试模式查看详细信息
./redis.sh -d health
```

### 日志分析

脚本提供彩色日志输出：
- 🟢 **INFO**: 正常操作信息
- 🟡 **WARN**: 警告信息
- 🔴 **ERROR**: 错误信息
- 🔵 **DEBUG**: 调试信息（需要开启调试模式）

## 扩展开发

### 添加新操作

1. 在脚本中添加新的操作函数
2. 在 `main()` 函数的 case 语句中添加新操作
3. 更新帮助信息

### 添加新数据类型

1. 在 `DATA_TYPES` 数组中定义新类型
2. 在相关函数中添加处理逻辑
3. 测试新类型的读写操作

## 最佳实践

1. **使用配置文件**: 避免在脚本中硬编码配置
2. **定期备份**: 使用备份功能保护重要数据
3. **健康检查**: 定期运行健康检查确保系统正常
4. **日志监控**: 关注错误和警告日志
5. **权限控制**: 确保脚本在适当的权限下运行

## 版本历史

- **v2.0**: 完全重构，增加配置文件支持、健康检查、备份功能
- **v1.0**: 基础版本，支持基本的读写操作