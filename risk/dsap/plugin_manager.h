#ifndef PLUGIN_MANAGER_H
#define PLUGIN_MANAGER_H

#include <stdint.h>
#include <stdbool.h>

// 插件数据类型枚举
typedef enum {
    PLUGIN_TYPE_STRING,
    PLUGIN_TYPE_INTEGER,
    PLUGIN_TYPE_BOOLEAN,
    PLUGIN_TYPE_ARRAY,
    PLUGIN_TYPE_OBJECT,
    PLUGIN_TYPE_UNKNOWN
} plugin_data_type_t;

// 插件参数定义
typedef struct plugin_param {
    char *name;
    plugin_data_type_t type;
    bool required;
    char *default_value;
    char *description;
    struct plugin_param *next;
} plugin_param_t;

// 插件接口定义
typedef struct plugin_interface {
    int (*init)(void **ctx, const char *config);
    int (*execute)(void *ctx, const char *input_json, char **output_json);
    int (*cleanup)(void *ctx);
    int (*get_info)(char **info_json);
} plugin_interface_t;

// 插件元数据
typedef struct plugin_metadata {
    char *name;
    char *version;
    char *library_path;
    char *entry_point;
    char *category;
    plugin_param_t *inputs;
    plugin_param_t *outputs;
    char *config_json;
    void *handle;  // 动态库句柄
    plugin_interface_t *interface;
    struct plugin_metadata *next;
} plugin_metadata_t;

// 插件管理器
typedef struct plugin_manager {
    plugin_metadata_t *plugins;
    char *registry_file;
    bool initialized;
} plugin_manager_t;

// 插件管理器API
plugin_manager_t *plugin_manager_create(const char *registry_file);

int plugin_manager_init(plugin_manager_t *manager);

int plugin_manager_load_plugin(plugin_manager_t *manager, const char *plugin_name);

int plugin_manager_unload_plugin(plugin_manager_t *manager, const char *plugin_name);

plugin_metadata_t *plugin_manager_get_plugin(plugin_manager_t *manager, const char *plugin_name);

int plugin_manager_execute_plugin(plugin_manager_t *manager, const char *plugin_name, const char *input_json, char **output_json);

void plugin_manager_destroy(plugin_manager_t *manager);

// 工具函数
int plugin_validate_inputs(plugin_metadata_t *plugin, const char *input_json);

char *plugin_serialize_outputs(plugin_metadata_t *plugin, const char *output_data);

#endif // PLUGIN_MANAGER_H
