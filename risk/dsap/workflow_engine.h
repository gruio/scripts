#ifndef WORKFLOW_ENGINE_H
#define WORKFLOW_ENGINE_H

#include "plugin_manager.h"
#include <stdint.h>
#include <stdbool.h>

// 工作流步骤状态
typedef enum {
    STEP_STATUS_PENDING,
    STEP_STATUS_RUNNING,
    STEP_STATUS_COMPLETED,
    STEP_STATUS_FAILED,
    STEP_STATUS_SKIPPED
} step_status_t;

// 工作流执行模式
typedef enum {
    EXECUTION_MODE_SEQUENTIAL,
    EXECUTION_MODE_PARALLEL
} execution_mode_t;

// 变量映射
typedef struct variable_mapping {
    char *source;      // 源变量路径，如 "${workflow.inputs.content}"
    char *target;      // 目标参数名
    char *resolved_value; // 解析后的值
    struct variable_mapping *next;
} variable_mapping_t;

// 工作流步骤
typedef struct workflow_step {
    char *id;
    char *plugin_name;
    variable_mapping_t *input_mappings;
    variable_mapping_t *output_mappings;
    char **deps;  // 依赖的步骤ID列表
    int dependency_count;
    char *condition;      // 执行条件表达式
    step_status_t status;
    char *result_json;    // 步骤执行结果
    uint64_t start_time;
    uint64_t end_time;
    struct workflow_step *next;
} workflow_step_t;

// 工作流定义
typedef struct workflow_definition {
    char *name;
    char *description;
    char *version;
    plugin_param_t *inputs;
    plugin_param_t *outputs;
    workflow_step_t *steps;
    execution_mode_t execution_mode;
    uint32_t timeout_ms;
    int retry_count;
} workflow_definition_t;

// 工作流执行上下文
typedef struct workflow_context {
    workflow_definition_t *definition;
    plugin_manager_t *plugin_manager;
    char *input_json;     // 工作流输入数据
    char *output_json;    // 工作流输出数据
    char *variables_json; // 所有变量的JSON存储
    bool is_running;
    uint64_t start_time;
    uint64_t end_time;
    int completed_steps;
    int total_steps;
} workflow_context_t;

// 工作流引擎
typedef struct workflow_engine {
    workflow_definition_t **workflows;
    int workflow_count;
    plugin_manager_t *plugin_manager;
    char *config_file;
    bool initialized;
} workflow_engine_t;

/** 创建工作流引擎
 *
 * @param config_file 配置文件
 * @param plugin_manager 插件管理器
 */
workflow_engine_t *workflow_engine_create(const char *config_file, plugin_manager_t *plugin_manager);

/** 初始化工作流引擎
 *
 * @param engine 工作流引擎
 */
int workflow_engine_init(workflow_engine_t *engine);

/** 加载工作流
 *
 * @param engine 工作流引擎
 */
int workflow_engine_load_workflows(workflow_engine_t *engine);

/** 运行工作流
 *
 * @param engine 工作流引擎
 * @param workflow_name 工作流名称
 * @param input_json 输入数据
 * @param output_json 输出数据
 */
workflow_definition_t *workflow_engine_get_workflow(workflow_engine_t *engine, const char *workflow_name);

/** 运行工作流
 *
 * @param engine 工作流引擎
 * @param workflow_name 工作流名称
 * @param input_json 输入数据
 * @param output_json 输出数据
 */
workflow_context_t *workflow_context_create(workflow_definition_t *definition, plugin_manager_t *plugin_manager);

/** 运行工作流
 *
 * @param engine 工作流引擎
 * @param workflow_name 工作流名称
 * @param input_json 输入数据
 * @param output_json 输出数据
 */
int workflow_execute(workflow_context_t *context, const char *input_json);

/** 运行工作流步骤
 *
 * @param engine 工作流引擎
 * @param workflow_name 工作流名称
 * @param step_id 步骤ID
 * @param input_json 输入数据
 * @param output_json 输出数据
 */
int workflow_execute_step(workflow_context_t *context, workflow_step_t *step);

/** 检查步骤依赖项
 *
 * @param engine 工作流引擎
 * @param workflow_name 工作流名称
 * @param step_id 步骤ID
 * @param input_json 输入数据
 * @param output_json 输出数据
 */
bool workflow_check_dependencies(workflow_context_t *context, workflow_step_t *step);

/** 获取步骤输入参数
 *
 * @param engine 工作流引擎
 * @param workflow_name 工作流名称
 * @param step_id 步骤ID
 * @param input_json 输入数据
 * @param output_json 输出数据
 */
bool workflow_evaluate_condition(workflow_context_t *context, const char *condition);

/** 解析变量映射
 *
 * @param engine 工作流引擎
 * @param workflow_name 工作流名称
 * @param step_id 步骤ID
 * @param input_json 输入数据
 * @param output_json 输出数据
 */
int workflow_resolve_variables(workflow_context_t *context, variable_mapping_t *mappings);

/** 运行工作流
 *
 * @param engine 工作流引擎
 * @param workflow_name 工作流名称
 * @param input_json 输入数据
 * @param output_json 输出数据
 */
char *workflow_resolve_expression(workflow_context_t *context, const char *expression);

/** 设置工作流变量
 *
 * @param engine 工作流引擎
 * @param workflow_name 工作流名称
 * @param path 变量路径
 * @param value 变量值
 */
int workflow_set_variable(workflow_context_t *context, const char *path, const char *value);

/** 获取工作流变量
 *
 * @param engine 工作流引擎
 * @param workflow_name 工作流名称
 * @param path 变量路径
 * @return 获取到的变量值
 */
char *workflow_get_variable(workflow_context_t *context, const char *path);

/** 销毁工作流上下文
 *
 * @param engine 工作流引擎
 * @param workflow_name 工作流名称
 */
void workflow_context_destroy(workflow_context_t *context);

/** 销毁工作流引擎
 *
 * @param engine 工作流引擎
 */
void workflow_engine_destroy(workflow_engine_t *engine);

#endif // WORKFLOW_ENGINE_H