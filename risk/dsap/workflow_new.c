#include "workflow_engine.h"
#include "plugin_manager.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define LOG_TAG "workflow"

// 工作流处理器上下文结构体
typedef struct {
    workflow_engine_t *engine; // 工作流引擎指针
    plugin_manager_t *plugin_manager; // 插件管理器指针
    bool initialized; // 是否已初始化
} workflow_ctx_t;

// 全局工作流处理器上下文变量
static workflow_ctx_t g_workflow_ctx;

/** 工作流处理器
 *
 * @param plugin_registry_file 插件注册表文件路径
 * @param workflow_config_file 工作流配置文件路径
 * @return 0 成功，-1 失败
 */
int workflow_init(const char *plugin_registry_file, const char *workflow_config_file)
{
    // 初始化插件管理器
    g_workflow_ctx.plugin_manager = plugin_manager_create(plugin_registry_file);
    if (!g_workflow_ctx.plugin_manager) {
        printf("Failed to create plugin manager\n");
        return -1;
    }

    if (plugin_manager_init(g_workflow_ctx.plugin_manager) != 0) {
        printf("Failed to initialize plugin manager\n");
        plugin_manager_destroy(g_workflow_ctx.plugin_manager);
        return -1;
    }

    // 初始化工作流引擎
    g_workflow_ctx.engine = workflow_engine_create(workflow_config_file,
                                                       g_workflow_ctx.plugin_manager);
    if (!g_workflow_ctx.engine) {
        printf("Failed to create workflow engine\n");
        plugin_manager_destroy(g_workflow_ctx.plugin_manager);
        return -1;
    }

    if (workflow_engine_init(g_workflow_ctx.engine) != 0) {
        printf("Failed to initialize workflow engine\n");
        workflow_engine_destroy(g_workflow_ctx.engine);
        plugin_manager_destroy(g_workflow_ctx.plugin_manager);
        return -1;
    }

    g_workflow_ctx.initialized = true;
    printf("New workflow system initialized successfully\n");
    return 0;
}

/** 工作流处理器
 *
 * @param workflow_name 工作流名称
 * @param input_json 输入数据
 * @param output_json 输出数据
 * @return 0 成功，-1 失败
 */
int workflow_execute(const char *workflow_name, const char *input_json, char **output_json)
{
    if (!g_workflow_ctx.initialized || !workflow_name || !input_json || !output_json) {
        return -1;
    }

    // 获取工作流定义
    workflow_definition_t *workflow = workflow_engine_get_workflow(g_workflow_ctx.engine, workflow_name);
    if (!workflow) {
        printf("Workflow not found: %s\n", workflow_name);
        return -1;
    }

    // 创建执行上下文
    workflow_context_t *context = workflow_context_create(workflow, g_workflow_ctx.plugin_manager);
    if (!context) {
        printf("Failed to create workflow context\n");
        return -1;
    }

    // 执行工作流
    int result = workflow_execute(context, input_json);
    if (result == 0) {
        // 获取输出结果
        *output_json = strdup(context->variables_json);
    }

    // 清理上下文
    workflow_context_destroy(context);

    return result;
}

/** 新工作流系统处理风险消息（适配现有接口）
 *
 * @param msg 风险消息结构体指针
 * @return 0 成功，-1 失败
 */
int workflow_process_message(risk_message_t *msg)
{
    if (!msg || !g_workflow_ctx.initialized) {
        return -1;
    }

    // 构建输入JSON
    json_t *input = json_object();
    json_object_set_new(input, "raw_content", json_string("test content"));
    json_object_set_new(input, "source_ip", json_string(msg->sip));
    json_object_set_new(input, "user_id", json_string("user123"));

    char *input_json = json_dumps(input, JSON_COMPACT);
    json_decref(input);

    // 执行内容安全检测工作流
    char *output_json = NULL;
    int result = workflow_execute("content_security_check", input_json, &output_json);

    if (result == 0 && output_json) {
        // 解析输出结果并填充到消息中
        json_t *output = json_loads(output_json, 0, NULL);
        if (output) {
            json_t *steps = json_object_get(output, "steps");
            if (steps) {
                // 获取字典检测结果
                json_t *dict_step = json_object_get(steps, "dict_check");
                if (dict_step) {
                    json_t *dict_outputs = json_object_get(dict_step, "outputs");
                    if (dict_outputs) {
                        json_t *dict_result = json_object_get(dict_outputs, "dict_match");
                        // 这里可以将结果保存到msg->dict_result
                    }
                }

                // 获取IP地理位置结果
                json_t *ip_step = json_object_get(steps, "ip_geo_check");
                if (ip_step) {
                    json_t *ip_outputs = json_object_get(ip_step, "outputs");
                    if (ip_outputs) {
                        json_t *geo_result = json_object_get(ip_outputs, "ip_country");
                        if (geo_result && json_is_string(geo_result)) {
                            msg->sip_geo = strdup(json_string_value(geo_result));
                        }
                    }
                }
            }
            json_decref(output);
        }
        free(output_json);
    }

    free(input_json);
    return result;
}

/** 工作流处理器销毁函数
 *
 * @return 无
 */
void workflow_destroy(void)
{
    if (g_workflow_ctx.engine) {
        workflow_engine_destroy(g_workflow_ctx.engine);
        g_workflow_ctx.engine = NULL;
    }

    if (g_workflow_ctx.plugin_manager) {
        plugin_manager_destroy(g_workflow_ctx.plugin_manager);
        g_workflow_ctx.plugin_manager = NULL;
    }

    g_workflow_ctx.initialized = false;
    printf("New workflow system destroyed\n");
}

/** 获取插件列表
 *
 * @param plugin_names 插件名称数组指针
 * @param count 插件数量指针
 * @return 0 成功，-1 失败
 */
int workflow_list_plugins(char ***plugin_names, int *count)
{
    if (!g_workflow_ctx.initialized) return -1;

    return plugin_manager_list_plugins(g_workflow_ctx.plugin_manager, plugin_names, count);
}

/** 获取插件信息
 *
 * @param plugin_name 插件名称
 * @return 插件信息字符串指针，NULL 表示失败
 */
char *workflow_get_plugin_info(const char *plugin_name)
{
    if (!g_workflow_ctx.initialized) return NULL;

    return plugin_manager_get_plugin_info(g_workflow_ctx.plugin_manager, plugin_name);
}

/** 重新加载配置
 *
 * @return 0 成功，-1 失败
 */
int workflow_reload_config(void)
{
    if (!g_workflow_ctx.initialized) return -1;

    // 重新加载插件注册表
    if (plugin_manager_reload_registry(g_workflow_ctx.plugin_manager) != 0) {
        printf("Failed to reload plugin registry\n");
        return -1;
    }

    // 重新加载工作流配置
    if (workflow_engine_load_workflows(g_workflow_ctx.engine) != 0) {
        printf("Failed to reload workflow configurations\n");
        return -1;
    }

    printf("Configuration reloaded successfully\n");
    return 0;
}
