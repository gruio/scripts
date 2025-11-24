#ifndef PLUGIN_INTERFACE_H
#define PLUGIN_INTERFACE_H

#include <stdint.h>

// 插件API版本
#define PLUGIN_API_VERSION "1.0.0"

// 插件返回码
#define PLUGIN_SUCCESS          0
#define PLUGIN_ERROR_INIT      -1
#define PLUGIN_ERROR_PARAM     -2
#define PLUGIN_ERROR_EXEC      -3
#define PLUGIN_ERROR_MEMORY    -4
#define PLUGIN_ERROR_CONFIG    -5

// 标准插件接口 - 所有插件必须实现这些函数
typedef struct plugin_api {
    // 获取插件信息
    int (*get_info)(char **info_json);

    // 初始化插件实例
    int (*init)(void **context, const char *config_json);

    // 执行插件逻辑
    int (*execute)(void *context, const char *input_json, char **output_json);

    // 清理插件实例
    int (*cleanup)(void *context);

    // 获取插件状态
    int (*get_status)(void *context, char **status_json);

    // 重新加载配置
    int (*reload_config)(void *context, const char *config_json);
} plugin_api_t;

// 插件导出函数名称约定
#define PLUGIN_GET_API_FUNC     "plugin_get_api"
#define PLUGIN_GET_VERSION_FUNC "plugin_get_version"

// 插件必须导出的函数签名
typedef plugin_api_t *(*plugin_get_api_func_t)(void);
typedef const char *(*plugin_get_version_func_t)(void);

// 插件信息结构（JSON格式的C结构体表示）
typedef struct plugin_info {
    char *name;
    char *version;
    char *description;
    char *author;
    char *category;
    char **deps;
    int dependency_count;
} plugin_info_t;

// 辅助宏定义，简化插件开发
#define PLUGIN_DECLARE(name) \
    static plugin_api_t name##_api; \
    plugin_api_t* plugin_get_api(void) { return &name##_api; } \
    const char* plugin_get_version(void) { return PLUGIN_API_VERSION; }

#define PLUGIN_INIT_API(name) \
    name##_api.get_info = name##_get_info; \
    name##_api.init = name##_init; \
    name##_api.execute = name##_execute; \
    name##_api.cleanup = name##_cleanup; \
    name##_api.get_status = name##_get_status; \
    name##_api.reload_config = name##_reload_config;

// JSON辅助函数声明（需要链接JSON库）
char *plugin_create_success_response(const char *data);
char *plugin_create_error_response(int error_code, const char *message);
int plugin_parse_json_string(const char *json, const char *key, char **value);
int plugin_parse_json_int(const char *json, const char *key, int *value);
int plugin_parse_json_bool(const char *json, const char *key, bool *value);

#endif // PLUGIN_INTERFACE_H