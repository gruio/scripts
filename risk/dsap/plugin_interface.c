#include "plugin_interface.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <jansson.h>

// JSON辅助函数实现
char *plugin_create_success_response(const char *data)
{
    json_t *response = json_object();
    json_object_set_new(response, "status", json_string("success"));
    json_object_set_new(response, "code", json_integer(PLUGIN_SUCCESS));

    if (data) {
        json_t *data_json = json_loads(data, 0, NULL);
        if (data_json) {
            json_object_set(response, "data", data_json);
            json_decref(data_json);
        } else {
            json_object_set_new(response, "data", json_string(data));
        }
    }

    char *result = json_dumps(response, JSON_COMPACT);
    json_decref(response);
    return result;
}

char *plugin_create_error_response(int error_code, const char *message)
{
    json_t *response = json_object();
    json_object_set_new(response, "status", json_string("error"));
    json_object_set_new(response, "code", json_integer(error_code));

    if (message) {
        json_object_set_new(response, "message", json_string(message));
    }

    char *result = json_dumps(response, JSON_COMPACT);
    json_decref(response);
    return result;
}

int plugin_parse_json_string(const char *json, const char *key, char **value)
{
    if (!json || !key || !value) return PLUGIN_ERROR_PARAM;

    json_t *root = json_loads(json, 0, NULL);
    if (!root) return PLUGIN_ERROR_PARAM;

    json_t *json_value = json_object_get(root, key);
    if (!json_value || !json_is_string(json_value)) {
        json_decref(root);
        return PLUGIN_ERROR_PARAM;
    }

    *value = strdup(json_string_value(json_value));
    json_decref(root);
    return PLUGIN_SUCCESS;
}

int plugin_parse_json_int(const char *json, const char *key, int *value)
{
    if (!json || !key || !value) return PLUGIN_ERROR_PARAM;

    json_t *root = json_loads(json, 0, NULL);
    if (!root) return PLUGIN_ERROR_PARAM;

    json_t *json_value = json_object_get(root, key);
    if (!json_value || !json_is_integer(json_value)) {
        json_decref(root);
        return PLUGIN_ERROR_PARAM;
    }

    *value = (int)json_integer_value(json_value);
    json_decref(root);
    return PLUGIN_SUCCESS;
}

int plugin_parse_json_bool(const char *json, const char *key, bool *value)
{
    if (!json || !key || !value) return PLUGIN_ERROR_PARAM;

    json_t *root = json_loads(json, 0, NULL);
    if (!root) return PLUGIN_ERROR_PARAM;

    json_t *json_value = json_object_get(root, key);
    if (!json_value || !json_is_boolean(json_value)) {
        json_decref(root);
        return PLUGIN_ERROR_PARAM;
    }

    *value = json_is_true(json_value);
    json_decref(root);
    return PLUGIN_SUCCESS;
}

// 插件信息辅助函数
char *plugin_create_info_json(const plugin_info_t *info)
{
    if (!info) return NULL;

    json_t *json_info = json_object();

    if (info->name) {
        json_object_set_new(json_info, "name", json_string(info->name));
    }
    if (info->version) {
        json_object_set_new(json_info, "version", json_string(info->version));
    }
    if (info->description) {
        json_object_set_new(json_info, "description", json_string(info->description));
    }
    if (info->author) {
        json_object_set_new(json_info, "author", json_string(info->author));
    }
    if (info->category) {
        json_object_set_new(json_info, "category", json_string(info->category));
    }

    if (info->deps && info->dependency_count > 0) {
        json_t *deps_array = json_array();
        for (int i = 0; i < info->dependency_count; i++) {
            if (info->deps[i]) {
                json_array_append_new(deps_array, json_string(info->deps[i]));
            }
        }
        json_object_set(json_info, "deps", deps_array);
        json_decref(deps_array);
    }

    char *result = json_dumps(json_info, JSON_COMPACT);
    json_decref(json_info);
    return result;
}

// 插件状态辅助函数
char *plugin_create_status_json(const char *status, const char *message)
{
    json_t *json_status = json_object();

    if (status) {
        json_object_set_new(json_status, "status", json_string(status));
    }
    if (message) {
        json_object_set_new(json_status, "message", json_string(message));
    }

    // 添加时间戳
    time_t now = time(NULL);
    json_object_set_new(json_status, "timestamp", json_integer(now));

    char *result = json_dumps(json_status, JSON_COMPACT);
    json_decref(json_status);
    return result;
}

// 验证插件API接口
int plugin_validate_api(const plugin_api_t *api)
{
    if (!api) return PLUGIN_ERROR_PARAM;

    // 检查必需的函数指针
    if (!api->get_info || !api->init || !api->execute || !api->cleanup) {
        return PLUGIN_ERROR_PARAM;
    }

    return PLUGIN_SUCCESS;
}

// 插件配置验证
int plugin_validate_config(const char *config_json)
{
    if (!config_json) return PLUGIN_SUCCESS; // 配置可以为空

    json_t *config = json_loads(config_json, 0, NULL);
    if (!config) return PLUGIN_ERROR_CONFIG;

    json_decref(config);
    return PLUGIN_SUCCESS;
}
