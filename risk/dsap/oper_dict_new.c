#include "plugin_interface.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define LOG_TAG "oper_dict_new"

// 插件上下文结构
typedef struct {
    char *dict_file;
    bool case_sensitive;
    int max_matches;
    // 这里可以添加字典数据结构
    char **dict_words;
    int word_count;
} dict_plugin_ctx_t;

// 插件信息
static plugin_info_t plugin_info = {
    .name = "Dictionary Operator",
    .version = "2.0.0",
    .description = "检测文本中的敏感词汇",
    .author = "Security Team",
    .category = "content_analysis",
    .deps = NULL,
    .dependency_count = 0
};

const char *plugin_get_version(void)
{
    return PLUGIN_API_VERSION;
}

// 获取插件信息
static int dict_get_info(char **info_json)
{
    if (!info_json) return PLUGIN_ERROR_PARAM;

    *info_json = plugin_create_info_json(&plugin_info);
    return *info_json ? PLUGIN_SUCCESS : PLUGIN_ERROR_MEMORY;
}

// 初始化插件
static int dict_init(void **context, const char *config_json)
{
    if (!context) return PLUGIN_ERROR_PARAM;

    dict_plugin_ctx_t *ctx = calloc(1, sizeof(dict_plugin_ctx_t));
    if (!ctx) return PLUGIN_ERROR_MEMORY;

    // 设置默认配置
    ctx->dict_file = strdup("/etc/dict/sensitive.txt");
    ctx->case_sensitive = false;
    ctx->max_matches = 100;

    // 解析配置
    if (config_json) {
        char *dict_file = NULL;
        if (plugin_parse_json_string(config_json, "dict_file", &dict_file) == PLUGIN_SUCCESS) {
            free(ctx->dict_file);
            ctx->dict_file = dict_file;
        }

        bool case_sensitive;
        if (plugin_parse_json_bool(config_json, "case_sensitive", &case_sensitive) == PLUGIN_SUCCESS) {
            ctx->case_sensitive = case_sensitive;
        }

        int max_matches;
        if (plugin_parse_json_int(config_json, "max_matches", &max_matches) == PLUGIN_SUCCESS) {
            ctx->max_matches = max_matches;
        }
    }

    // 加载字典文件（简化实现）
    ctx->dict_words = malloc(10 * sizeof(char *));
    ctx->dict_words[0] = strdup("敏感词1");
    ctx->dict_words[1] = strdup("敏感词2");
    ctx->dict_words[2] = strdup("违禁词");
    ctx->word_count = 3;

    *context = ctx;
    return PLUGIN_SUCCESS;
}

// 执行插件逻辑
static int dict_execute(void *context, const char *input_json, char **output_json)
{
    if (!context || !input_json || !output_json) {
        return PLUGIN_ERROR_PARAM;
    }

    dict_plugin_ctx_t *ctx = (dict_plugin_ctx_t *)context;

    // 解析输入
    char *content = NULL;
    if (plugin_parse_json_string(input_json, "content", &content) != PLUGIN_SUCCESS) {
        return PLUGIN_ERROR_PARAM;
    }

    char *dict_type = NULL;
    plugin_parse_json_string(input_json, "dict_type", &dict_type);

    // 执行字典匹配（简化实现）
    bool match_found = false;
    json_t *matched_words = json_array();
    int risk_level = 0;

    for (int i = 0; i < ctx->word_count; i++) {
        if (strstr(content, ctx->dict_words[i])) {
            match_found = true;
            json_array_append_new(matched_words, json_string(ctx->dict_words[i]));
            risk_level += 10;
        }
    }

    // 构建输出
    json_t *output = json_object();
    json_object_set_new(output, "match_result", json_boolean(match_found));
    json_object_set(output, "match_words", matched_words);
    json_object_set_new(output, "risk_level", json_integer(risk_level));

    *output_json = json_dumps(output, JSON_COMPACT);

    // 清理
    json_decref(output);
    json_decref(matched_words);
    free(content);
    free(dict_type);

    return PLUGIN_SUCCESS;
}

// 清理插件
static int dict_cleanup(void *context)
{
    if (!context) return PLUGIN_SUCCESS;

    dict_plugin_ctx_t *ctx = (dict_plugin_ctx_t *)context;

    free(ctx->dict_file);

    for (int i = 0; i < ctx->word_count; i++) {
        free(ctx->dict_words[i]);
    }
    free(ctx->dict_words);

    free(ctx);
    return PLUGIN_SUCCESS;
}

// 获取插件状态
static int dict_get_status(void *context, char **status_json)
{
    if (!context || !status_json) return PLUGIN_ERROR_PARAM;

    dict_plugin_ctx_t *ctx = (dict_plugin_ctx_t *)context;

    char status_msg[256];
    snprintf(status_msg, sizeof(status_msg),
             "Dictionary loaded: %d words, file: %s",
             ctx->word_count, ctx->dict_file);

    *status_json = plugin_create_status_json("running", status_msg);
    return PLUGIN_SUCCESS;
}

// 重新加载配置
static int dict_reload_config(void *context, const char *config_json)
{
    if (!context) return PLUGIN_ERROR_PARAM;

    // 简化实现：重新初始化
    dict_cleanup(context);
    return dict_init(&context, config_json);
}

// 插件API实现
static plugin_api_t dict_api = {
    .get_info = dict_get_info,
    .init = dict_init,
    .execute = dict_execute,
    .cleanup = dict_cleanup,
    .get_status = dict_get_status,
    .reload_config = dict_reload_config
};

// 导出函数
plugin_api_t *plugin_get_api(void)
{
    return &dict_api;
}
