#include "plugin_manager.h"
#include "plugin_interface.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <dlfcn.h>
#include <jansson.h>
#include <yaml.h>

#define LOG_TAG "plugin_manager"

// 释放插件参数
static void free_plugin_parameters(plugin_param_t *params)
{
    plugin_param_t *param = params;
    while (param) {
        plugin_param_t *next = param->next;
        free(param->name);
        free(param->default_value);
        free(param->description);
        free(param);
        param = next;
    }
}

// 释放插件元数据
static void free_plugin_metadata(plugin_metadata_t *plugin)
{
    if (!plugin) return;

    free(plugin->name);
    free(plugin->version);
    free(plugin->library_path);
    free(plugin->entry_point);
    free(plugin->category);
    free(plugin->config_json);

    free_plugin_parameters(plugin->inputs);
    free_plugin_parameters(plugin->outputs);

    free(plugin);
}

// 解析数据类型
static plugin_data_type_t parse_plugin_data_type(const char *type_str)
{
    if (strcmp(type_str, "string") == 0) return PLUGIN_TYPE_STRING;
    if (strcmp(type_str, "integer") == 0) return PLUGIN_TYPE_INTEGER;
    if (strcmp(type_str, "boolean") == 0) return PLUGIN_TYPE_BOOLEAN;
    if (strncmp(type_str, "array", 5) == 0) return PLUGIN_TYPE_ARRAY;
    if (strcmp(type_str, "object") == 0) return PLUGIN_TYPE_OBJECT;
    return PLUGIN_TYPE_UNKNOWN;
}

// 解析插件参数
static plugin_param_t *parse_plugin_parameters(yaml_document_t *doc, yaml_node_t *node)
{
    plugin_param_t *params = NULL;
    plugin_param_t *last = NULL;

    if (node->type == YAML_SEQUENCE_NODE) {
        yaml_node_item_t *item;
        for (item = node->data.sequence.items.start;
            item < node->data.sequence.items.top; item++) {

            yaml_node_t *param_node = yaml_document_get_node(doc, *item);
            if (param_node && param_node->type == YAML_MAPPING_NODE) {

                plugin_param_t *param = calloc(1, sizeof(plugin_param_t));
                if (!param) continue;

                // 解析参数属性
                yaml_node_pair_t *pair;
                for (pair = param_node->data.mapping.pairs.start;
                    pair < param_node->data.mapping.pairs.top; pair++) {

                    yaml_node_t *key = yaml_document_get_node(doc, pair->key);
                    yaml_node_t *value = yaml_document_get_node(doc, pair->value);

                    if (!key || !value) continue;

                    char *key_str = (char *)key->data.scalar.value;
                    char *value_str = (char *)value->data.scalar.value;

                    if (strcmp(key_str, "name") == 0) {
                        param->name = strdup(value_str);
                    } else if (strcmp(key_str, "type") == 0) {
                        param->type = parse_plugin_data_type(value_str);
                    } else if (strcmp(key_str, "required") == 0) {
                        param->required = (strcmp(value_str, "true") == 0);
                    } else if (strcmp(key_str, "default") == 0) {
                        param->default_value = strdup(value_str);
                    } else if (strcmp(key_str, "description") == 0) {
                        param->description = strdup(value_str);
                    }
                }

                // 链接到参数列表
                if (!params) {
                    params = param;
                    last = param;
                } else {
                    last->next = param;
                    last = param;
                }
            }
        }
    }

    return params;
}

// YAML节点转JSON字符串的辅助函数
static char *yaml_node_to_json(yaml_document_t *doc, yaml_node_t *node)
{
    if (!doc || !node) return NULL;

    json_t *json_obj = NULL;

    switch (node->type) {
    case YAML_SCALAR_NODE:
        json_obj = json_string((char *)node->data.scalar.value);
        break;

    case YAML_MAPPING_NODE: {
        json_obj = json_object();
        yaml_node_pair_t *pair;
        for (pair = node->data.mapping.pairs.start;
            pair < node->data.mapping.pairs.top; pair++) {

            yaml_node_t *key = yaml_document_get_node(doc, pair->key);
            yaml_node_t *value = yaml_document_get_node(doc, pair->value);

            if (key && value) {
                char *value_json = yaml_node_to_json(doc, value);
                if (value_json) {
                    json_t *json_value = json_loads(value_json, 0, NULL);
                    if (json_value) {
                        json_object_set(json_obj, (char *)key->data.scalar.value, json_value);
                        json_decref(json_value);
                    }
                    free(value_json);
                }
            }
        }
        break;
    }

    case YAML_SEQUENCE_NODE: {
        json_obj = json_array();
        yaml_node_item_t *item;
        for (item = node->data.sequence.items.start;
            item < node->data.sequence.items.top; item++) {

            yaml_node_t *value = yaml_document_get_node(doc, *item);
            if (value) {
                char *value_json = yaml_node_to_json(doc, value);
                if (value_json) {
                    json_t *json_value = json_loads(value_json, 0, NULL);
                    if (json_value) {
                        json_array_append(json_obj, json_value);
                        json_decref(json_value);
                    }
                    free(value_json);
                }
            }
        }
        break;
    }

    default:
        return NULL;
    }

    if (json_obj) {
        char *result = json_dumps(json_obj, JSON_COMPACT);
        json_decref(json_obj);
        return result;
    }

    return NULL;
}

// 解析插件元数据
static plugin_metadata_t *parse_plugin_metadata(yaml_document_t *doc, const char *name, yaml_node_t *node)
{
    plugin_metadata_t *plugin = calloc(1, sizeof(plugin_metadata_t));
    if (!plugin) return NULL;

    plugin->name = strdup(name);

    if (node->type == YAML_MAPPING_NODE) {
        yaml_node_pair_t *pair;
        for (pair = node->data.mapping.pairs.start;
            pair < node->data.mapping.pairs.top; pair++) {

            yaml_node_t *key = yaml_document_get_node(doc, pair->key);
            yaml_node_t *value = yaml_document_get_node(doc, pair->value);

            if (!key || !value) continue;

            char *key_str = (char *)key->data.scalar.value;

            if (strcmp(key_str, "version") == 0) {
                plugin->version = strdup((char *)value->data.scalar.value);
            } else if (strcmp(key_str, "library") == 0) {
                plugin->library_path = strdup((char *)value->data.scalar.value);
            } else if (strcmp(key_str, "entry_point") == 0) {
                plugin->entry_point = strdup((char *)value->data.scalar.value);
            } else if (strcmp(key_str, "category") == 0) {
                plugin->category = strdup((char *)value->data.scalar.value);
            } else if (strcmp(key_str, "inputs") == 0) {
                plugin->inputs = parse_plugin_parameters(doc, value);
            } else if (strcmp(key_str, "outputs") == 0) {
                plugin->outputs = parse_plugin_parameters(doc, value);
            } else if (strcmp(key_str, "config") == 0) {
                // 将配置节点转换为JSON字符串
                char *config_json = yaml_node_to_json(doc, value);
                plugin->config_json = config_json;
            }
        }
    }

    return plugin;
}

// 加载插件注册表
static int load_plugin_registry(plugin_manager_t *manager)
{
    FILE *file = fopen(manager->registry_file, "r");
    if (!file) {
        printf("Failed to open plugin registry file: %s\n", manager->registry_file);
        return -1;
    }

    yaml_parser_t parser;
    yaml_document_t document;

    if (!yaml_parser_initialize(&parser)) {
        fclose(file);
        return -1;
    }

    yaml_parser_set_input_file(&parser, file);

    if (!yaml_parser_load(&parser, &document)) {
        yaml_parser_delete(&parser);
        fclose(file);
        return -1;
    }

    // 解析plugins节点
    yaml_node_t *root = yaml_document_get_root_node(&document);
    if (root && root->type == YAML_MAPPING_NODE) {
        yaml_node_pair_t *pair;
        for (pair = root->data.mapping.pairs.start;
            pair < root->data.mapping.pairs.top; pair++) {

            yaml_node_t *key = yaml_document_get_node(&document, pair->key);
            yaml_node_t *value = yaml_document_get_node(&document, pair->value);

            if (key && strcmp((char *)key->data.scalar.value, "plugins") == 0) {
                // 解析每个插件
                if (value->type == YAML_MAPPING_NODE) {
                    yaml_node_pair_t *plugin_pair;
                    for (plugin_pair = value->data.mapping.pairs.start;
                        plugin_pair < value->data.mapping.pairs.top; plugin_pair++) {

                        yaml_node_t *plugin_key = yaml_document_get_node(&document, plugin_pair->key);
                        yaml_node_t *plugin_value = yaml_document_get_node(&document, plugin_pair->value);

                        // 解析单个插件定义
                        plugin_metadata_t *plugin = parse_plugin_metadata(
                            &document, (char *)plugin_key->data.scalar.value, plugin_value);

                        if (plugin) {
                            // 添加到管理器中
                            plugin->next = manager->plugins;
                            manager->plugins = plugin;
                        }
                    }
                }
            }
        }
    }

    yaml_document_delete(&document);
    yaml_parser_delete(&parser);
    fclose(file);

    return 0;
}

// 加载插件动态库
static int load_plugin_library(plugin_metadata_t *plugin)
{
    if (!plugin || !plugin->library_path) return -1;

    // 加载动态库
    plugin->handle = dlopen(plugin->library_path, RTLD_LAZY);
    if (!plugin->handle) {
        printf("Failed to load plugin library %s: %s\n", plugin->library_path, dlerror());
        return -1;
    }

    // 获取插件API函数
    plugin_get_api_func_t get_api_func = (plugin_get_api_func_t)dlsym(plugin->handle, PLUGIN_GET_API_FUNC);
    if (!get_api_func) {
        printf("Plugin %s missing get_api function\n", plugin->name);
        dlclose(plugin->handle);
        plugin->handle = NULL;
        return -1;
    }

    // 获取插件接口
    plugin->interface = get_api_func();
    if (!plugin->interface) {
        printf("Plugin %s returned NULL interface\n", plugin->name);
        dlclose(plugin->handle);
        plugin->handle = NULL;
        return -1;
    }

    // 验证接口
    if (plugin_validate_api(plugin->interface) != PLUGIN_SUCCESS) {
        printf("Plugin %s has invalid API interface\n", plugin->name);
        dlclose(plugin->handle);
        plugin->handle = NULL;
        plugin->interface = NULL;
        return -1;
    }

    printf("Plugin %s loaded successfully\n", plugin->name);
    return 0;
}

// 创建插件管理器
plugin_manager_t *plugin_manager_create(const char *registry_file)
{
    if (!registry_file) return NULL;

    plugin_manager_t *manager = calloc(1, sizeof(plugin_manager_t));
    if (!manager) return NULL;

    manager->registry_file = strdup(registry_file);
    manager->plugins = NULL;
    manager->initialized = false;

    return manager;
}

// 初始化插件管理器
int plugin_manager_init(plugin_manager_t *manager)
{
    if (!manager || !manager->registry_file) {
        return -1;
    }

    // 加载插件注册表
    if (load_plugin_registry(manager) != 0) {
        printf("Failed to load plugin registry: %s\n", manager->registry_file);
        return -1;
    }

    manager->initialized = true;
    printf("Plugin manager initialized successfully\n");
    return 0;
}

// 加载插件
int plugin_manager_load_plugin(plugin_manager_t *manager, const char *plugin_name)
{
    if (!manager || !plugin_name) return -1;

    plugin_metadata_t *plugin = plugin_manager_get_plugin(manager, plugin_name);
    if (!plugin) {
        printf("Plugin not found: %s\n", plugin_name);
        return -1;
    }

    if (plugin->handle) {
        printf("Plugin already loaded: %s\n", plugin_name);
        return 0; // 已经加载
    }

    return load_plugin_library(plugin);
}

// 卸载插件
int plugin_manager_unload_plugin(plugin_manager_t *manager, const char *plugin_name)
{
    if (!manager || !plugin_name) return -1;

    plugin_metadata_t *plugin = plugin_manager_get_plugin(manager, plugin_name);
    if (!plugin) {
        printf("Plugin not found: %s\n", plugin_name);
        return -1;
    }

    if (!plugin->handle) {
        printf("Plugin not loaded: %s\n", plugin_name);
        return 0; // 已经卸载
    }

    // 关闭动态库
    dlclose(plugin->handle);
    plugin->handle = NULL;
    plugin->interface = NULL;

    printf("Plugin %s unloaded successfully\n", plugin->name);
    return 0;
}

// 获取插件元数据
plugin_metadata_t *plugin_manager_get_plugin(plugin_manager_t *manager, const char *plugin_name)
{
    if (!manager || !plugin_name) return NULL;

    plugin_metadata_t *plugin = manager->plugins;
    while (plugin) {
        if (strcmp(plugin->name, plugin_name) == 0) {
            return plugin;
        }
        plugin = plugin->next;
    }

    return NULL;
}

// 执行插件
int plugin_manager_execute_plugin(plugin_manager_t *manager, const char *plugin_name,
    const char *input_json, char **output_json)
{
    if (!manager || !plugin_name || !input_json || !output_json) {
        return PLUGIN_ERROR_PARAM;
    }

    plugin_metadata_t *plugin = plugin_manager_get_plugin(manager, plugin_name);
    if (!plugin) {
        printf("Plugin not found: %s\n", plugin_name);
        return PLUGIN_ERROR_PARAM;
    }

    // 确保插件已加载
    if (!plugin->handle && plugin_manager_load_plugin(manager, plugin_name) != 0) {
        return PLUGIN_ERROR_INIT;
    }

    if (!plugin->interface) {
        printf("Plugin interface not available: %s\n", plugin_name);
        return PLUGIN_ERROR_INIT;
    }

    // 验证输入参数
    if (plugin_validate_inputs(plugin, input_json) != 0) {
        printf("Plugin input validation failed: %s\n", plugin_name);
        return PLUGIN_ERROR_PARAM;
    }

    // 创建插件实例
    void *context = NULL;
    int result = plugin->interface->init(&context, plugin->config_json);
    if (result != PLUGIN_SUCCESS) {
        printf("Plugin init failed: %s, error: %d\n", plugin_name, result);
        return result;
    }

    // 执行插件
    result = plugin->interface->execute(context, input_json, output_json);
    if (result != PLUGIN_SUCCESS) {
        printf("Plugin execute failed: %s, error: %d\n", plugin_name, result);
    }

    // 清理插件实例
    plugin->interface->cleanup(context);

    return result;
}

// 验证插件输入
int plugin_validate_inputs(plugin_metadata_t *plugin, const char *input_json)
{
    if (!plugin || !input_json) return -1;

    json_t *input = json_loads(input_json, 0, NULL);
    if (!input) return -1;

    plugin_param_t *param = plugin->inputs;
    while (param) {
        json_t *value = json_object_get(input, param->name);

        // 检查必需参数
        if (param->required && !value) {
            printf("Required parameter missing: %s\n", param->name);
            json_decref(input);
            return -1;
        }

        // 检查参数类型
        if (value) {
            bool type_valid = false;
            switch (param->type) {
            case PLUGIN_TYPE_STRING:
                type_valid = json_is_string(value);
                break;
            case PLUGIN_TYPE_INTEGER:
                type_valid = json_is_integer(value);
                break;
            case PLUGIN_TYPE_BOOLEAN:
                type_valid = json_is_boolean(value);
                break;
            case PLUGIN_TYPE_ARRAY:
                type_valid = json_is_array(value);
                break;
            case PLUGIN_TYPE_OBJECT:
                type_valid = json_is_object(value);
                break;
            default:
                type_valid = true; // 未知类型不验证
                break;
            }

            if (!type_valid) {
                printf("Parameter type mismatch: %s\n", param->name);
                json_decref(input);
                return -1;
            }
        }

        param = param->next;
    }

    json_decref(input);
    return 0;
}

// 序列化插件输出
char *plugin_serialize_outputs(plugin_metadata_t *plugin, const char *output_data)
{
    if (!plugin || !output_data) return NULL;

    // 简单实现：直接返回输出数据
    // 实际实现中可以根据插件的输出定义进行格式化
    return strdup(output_data);
}

// 销毁插件管理器
void plugin_manager_destroy(plugin_manager_t *manager)
{
    if (!manager) return;

    // 卸载所有插件
    plugin_metadata_t *plugin = manager->plugins;
    while (plugin) {
        if (plugin->handle) {
            dlclose(plugin->handle);
        }
        plugin = plugin->next;
    }

    // 释放插件元数据
    plugin = manager->plugins;
    while (plugin) {
        plugin_metadata_t *next = plugin->next;
        free_plugin_metadata(plugin);
        plugin = next;
    }

    free(manager->registry_file);
    free(manager);

    printf("Plugin manager destroyed\n");
}

// 获取插件列表
int plugin_manager_list_plugins(plugin_manager_t *manager, char ***plugin_names, int *count)
{
    if (!manager || !plugin_names || !count) return -1;

    *count = 0;
    *plugin_names = NULL;

    // 计算插件数量
    plugin_metadata_t *plugin = manager->plugins;
    while (plugin) {
        (*count)++;
        plugin = plugin->next;
    }

    if (*count == 0) return 0;

    // 分配名称数组
    *plugin_names = malloc(*count * sizeof(char *));
    if (!*plugin_names) {
        *count = 0;
        return -1;
    }

    // 填充插件名称
    plugin = manager->plugins;
    int i = 0;
    while (plugin && i < *count) {
        (*plugin_names)[i] = strdup(plugin->name);
        plugin = plugin->next;
        i++;
    }

    return 0;
}

// 获取插件信息
char *plugin_manager_get_plugin_info(plugin_manager_t *manager, const char *plugin_name)
{
    if (!manager || !plugin_name) return NULL;

    plugin_metadata_t *plugin = plugin_manager_get_plugin(manager, plugin_name);
    if (!plugin) return NULL;

    json_t *info = json_object();

    json_object_set_new(info, "name", json_string(plugin->name));
    if (plugin->version) {
        json_object_set_new(info, "version", json_string(plugin->version));
    }
    if (plugin->category) {
        json_object_set_new(info, "category", json_string(plugin->category));
    }
    if (plugin->library_path) {
        json_object_set_new(info, "library", json_string(plugin->library_path));
    }

    json_object_set_new(info, "loaded", json_boolean(plugin->handle != NULL));

    // 添加输入参数信息
    if (plugin->inputs) {
        json_t *inputs = json_array();
        plugin_param_t *param = plugin->inputs;
        while (param) {
            json_t *param_info = json_object();
            json_object_set_new(param_info, "name", json_string(param->name));
            json_object_set_new(param_info, "required", json_boolean(param->required));
            if (param->description) {
                json_object_set_new(param_info, "description", json_string(param->description));
            }
            json_array_append(inputs, param_info);
            json_decref(param_info);
            param = param->next;
        }
        json_object_set(info, "inputs", inputs);
        json_decref(inputs);
    }

    // 添加输出参数信息
    if (plugin->outputs) {
        json_t *outputs = json_array();
        plugin_param_t *param = plugin->outputs;
        while (param) {
            json_t *param_info = json_object();
            json_object_set_new(param_info, "name", json_string(param->name));
            if (param->description) {
                json_object_set_new(param_info, "description", json_string(param->description));
            }
            json_array_append(outputs, param_info);
            json_decref(param_info);
            param = param->next;
        }
        json_object_set(info, "outputs", outputs);
        json_decref(outputs);
    }

    char *result = json_dumps(info, JSON_INDENT(2));
    json_decref(info);
    return result;
}

// 重新加载插件注册表
int plugin_manager_reload_registry(plugin_manager_t *manager)
{
    if (!manager) return -1;

    // 卸载所有插件
    plugin_metadata_t *plugin = manager->plugins;
    while (plugin) {
        if (plugin->handle) {
            dlclose(plugin->handle);
            plugin->handle = NULL;
            plugin->interface = NULL;
        }
        plugin = plugin->next;
    }

    // 释放现有插件元数据
    plugin = manager->plugins;
    while (plugin) {
        plugin_metadata_t *next = plugin->next;
        free_plugin_metadata(plugin);
        plugin = next;
    }
    manager->plugins = NULL;

    // 重新加载注册表
    return load_plugin_registry(manager);
}
