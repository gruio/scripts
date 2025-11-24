#include "workflow_engine.h"
#include "plugin_manager.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <jansson.h>
#include <yaml.h>

#define LOG_TAG "workflow_engine"

// 工作流引擎创建
workflow_engine_t *workflow_engine_create(const char *config_file, plugin_manager_t *plugin_manager)
{
    workflow_engine_t *engine = calloc(1, sizeof(workflow_engine_t));
    if (!engine) return NULL;

    engine->config_file = strdup(config_file);
    engine->plugin_manager = plugin_manager;
    engine->workflows = NULL;
    engine->workflow_count = 0;
    engine->initialized = false;

    return engine;
}

// 工作流引擎初始化
int workflow_engine_init(workflow_engine_t *engine)
{
    if (!engine || !engine->config_file || !engine->plugin_manager) {
        return -1;
    }

    // 加载工作流配置
    if (workflow_engine_load_workflows(engine) != 0) {
        return -1;
    }

    engine->initialized = true;
    return 0;
}

// 从YAML配置文件加载工作流定义
int workflow_engine_load_workflows(workflow_engine_t *engine)
{
    FILE *file = fopen(engine->config_file, "r");
    if (!file) {
        printf("Failed to open workflow config file: %s\n", engine->config_file);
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

    // 解析workflows节点
    yaml_node_t *root = yaml_document_get_root_node(&document);
    if (root && root->type == YAML_MAPPING_NODE) {
        yaml_node_pair_t *pair;
        for (pair = root->data.mapping.pairs.start;
            pair < root->data.mapping.pairs.top; pair++) {

            yaml_node_t *key = yaml_document_get_node(&document, pair->key);
            yaml_node_t *value = yaml_document_get_node(&document, pair->value);

            if (key && strcmp((char *)key->data.scalar.value, "workflows") == 0) {
                // 解析每个工作流
                if (value->type == YAML_MAPPING_NODE) {
                    yaml_node_pair_t *wf_pair;
                    for (wf_pair = value->data.mapping.pairs.start;
                        wf_pair < value->data.mapping.pairs.top; wf_pair++) {

                        yaml_node_t *wf_key = yaml_document_get_node(&document, wf_pair->key);
                        yaml_node_t *wf_value = yaml_document_get_node(&document, wf_pair->value);

                        // 解析单个工作流定义
                        workflow_definition_t *workflow = parse_workflow_definition(
                            &document, (char *)wf_key->data.scalar.value, wf_value);

                        if (workflow) {
                            // 添加到引擎中
                            engine->workflows = realloc(engine->workflows,
                                (engine->workflow_count + 1) * sizeof(workflow_definition_t *));
                            engine->workflows[engine->workflow_count] = workflow;
                            engine->workflow_count++;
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

// 解析单个工作流定义
static workflow_definition_t *parse_workflow_definition(yaml_document_t *doc, const char *name, yaml_node_t *node)
{
    workflow_definition_t *workflow = calloc(1, sizeof(workflow_definition_t));
    if (!workflow) return NULL;

    workflow->name = strdup(name);
    workflow->execution_mode = EXECUTION_MODE_SEQUENTIAL;
    workflow->timeout_ms = 30000;
    workflow->retry_count = 0;

    if (node->type == YAML_MAPPING_NODE) {
        yaml_node_pair_t *pair;
        for (pair = node->data.mapping.pairs.start;
            pair < node->data.mapping.pairs.top; pair++) {

            yaml_node_t *key = yaml_document_get_node(doc, pair->key);
            yaml_node_t *value = yaml_document_get_node(doc, pair->value);

            if (!key || !value) continue;

            char *key_str = (char *)key->data.scalar.value;

            if (strcmp(key_str, "description") == 0) {
                workflow->description = strdup((char *)value->data.scalar.value);
            } else if (strcmp(key_str, "version") == 0) {
                workflow->version = strdup((char *)value->data.scalar.value);
            } else if (strcmp(key_str, "inputs") == 0) {
                workflow->inputs = parse_parameters(doc, value);
            } else if (strcmp(key_str, "outputs") == 0) {
                workflow->outputs = parse_parameters(doc, value);
            } else if (strcmp(key_str, "steps") == 0) {
                workflow->steps = parse_workflow_steps(doc, value);
            } else if (strcmp(key_str, "execution") == 0) {
                parse_execution_config(doc, value, workflow);
            }
        }
    }

    return workflow;
}

// 解析参数列表
static plugin_param_t *parse_parameters(yaml_document_t *doc, yaml_node_t *node)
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
                        param->type = parse_data_type(value_str);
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

// 解析工作流步骤
static workflow_step_t *parse_workflow_steps(yaml_document_t *doc, yaml_node_t *node)
{
    workflow_step_t *steps = NULL;
    workflow_step_t *last = NULL;

    if (node->type == YAML_SEQUENCE_NODE) {
        yaml_node_item_t *item;
        for (item = node->data.sequence.items.start;
            item < node->data.sequence.items.top; item++) {

            yaml_node_t *step_node = yaml_document_get_node(doc, *item);
            if (step_node && step_node->type == YAML_MAPPING_NODE) {

                workflow_step_t *step = calloc(1, sizeof(workflow_step_t));
                if (!step) continue;

                step->status = STEP_STATUS_PENDING;

                // 解析步骤属性
                yaml_node_pair_t *pair;
                for (pair = step_node->data.mapping.pairs.start;
                    pair < step_node->data.mapping.pairs.top; pair++) {

                    yaml_node_t *key = yaml_document_get_node(doc, pair->key);
                    yaml_node_t *value = yaml_document_get_node(doc, pair->value);

                    if (!key || !value) continue;

                    char *key_str = (char *)key->data.scalar.value;

                    if (strcmp(key_str, "id") == 0) {
                        step->id = strdup((char *)value->data.scalar.value);
                    } else if (strcmp(key_str, "plugin") == 0) {
                        step->plugin_name = strdup((char *)value->data.scalar.value);
                    } else if (strcmp(key_str, "inputs") == 0) {
                        step->input_mappings = parse_variable_mappings(doc, value);
                    } else if (strcmp(key_str, "outputs") == 0) {
                        step->output_mappings = parse_variable_mappings(doc, value);
                    } else if (strcmp(key_str, "depends_on") == 0) {
                        step->deps = parse_dependencies(doc, value, &step->dependency_count);
                    } else if (strcmp(key_str, "condition") == 0) {
                        step->condition = strdup((char *)value->data.scalar.value);
                    }
                }

                // 链接到步骤列表
                if (!steps) {
                    steps = step;
                    last = step;
                } else {
                    last->next = step;
                    last = step;
                }
            }
        }
    }

    return steps;
}

// 解析变量映射
static variable_mapping_t *parse_variable_mappings(yaml_document_t *doc, yaml_node_t *node)
{
    variable_mapping_t *mappings = NULL;
    variable_mapping_t *last = NULL;

    if (node->type == YAML_MAPPING_NODE) {
        yaml_node_pair_t *pair;
        for (pair = node->data.mapping.pairs.start;
            pair < node->data.mapping.pairs.top; pair++) {

            yaml_node_t *key = yaml_document_get_node(doc, pair->key);
            yaml_node_t *value = yaml_document_get_node(doc, pair->value);

            if (!key || !value) continue;

            variable_mapping_t *mapping = calloc(1, sizeof(variable_mapping_t));
            if (!mapping) continue;

            mapping->target = strdup((char *)key->data.scalar.value);
            mapping->source = strdup((char *)value->data.scalar.value);

            // 链接到映射列表
            if (!mappings) {
                mappings = mapping;
                last = mapping;
            } else {
                last->next = mapping;
                last = mapping;
            }
        }
    }

    return mappings;
}

// 解析数据类型
static plugin_data_type_t parse_data_type(const char *type_str)
{
    if (strcmp(type_str, "string") == 0) return PLUGIN_TYPE_STRING;
    if (strcmp(type_str, "integer") == 0) return PLUGIN_TYPE_INTEGER;
    if (strcmp(type_str, "boolean") == 0) return PLUGIN_TYPE_BOOLEAN;
    if (strncmp(type_str, "array", 5) == 0) return PLUGIN_TYPE_ARRAY;
    if (strcmp(type_str, "object") == 0) return PLUGIN_TYPE_OBJECT;
    return PLUGIN_TYPE_UNKNOWN;
}

// 解析依赖关系
static char **parse_dependencies(yaml_document_t *doc, yaml_node_t *node, int *count)
{
    *count = 0;
    char **deps = NULL;

    if (node->type == YAML_SEQUENCE_NODE) {
        yaml_node_item_t *item;
        int capacity = 0;

        for (item = node->data.sequence.items.start;
            item < node->data.sequence.items.top; item++) {

            yaml_node_t *dep_node = yaml_document_get_node(doc, *item);
            if (dep_node && dep_node->type == YAML_SCALAR_NODE) {

                if (*count >= capacity) {
                    capacity = capacity ? capacity * 2 : 4;
                    deps = realloc(deps, capacity * sizeof(char *));
                }

                deps[*count] = strdup((char *)dep_node->data.scalar.value);
                (*count)++;
            }
        }
    }

    return deps;
}

// 解析执行配置
static void parse_execution_config(yaml_document_t *doc, yaml_node_t *node, workflow_definition_t *workflow)
{
    if (node->type == YAML_MAPPING_NODE) {
        yaml_node_pair_t *pair;
        for (pair = node->data.mapping.pairs.start;
            pair < node->data.mapping.pairs.top; pair++) {

            yaml_node_t *key = yaml_document_get_node(doc, pair->key);
            yaml_node_t *value = yaml_document_get_node(doc, pair->value);

            if (!key || !value) continue;

            char *key_str = (char *)key->data.scalar.value;
            char *value_str = (char *)value->data.scalar.value;

            if (strcmp(key_str, "mode") == 0) {
                if (strcmp(value_str, "parallel") == 0) {
                    workflow->execution_mode = EXECUTION_MODE_PARALLEL;
                } else {
                    workflow->execution_mode = EXECUTION_MODE_SEQUENTIAL;
                }
            } else if (strcmp(key_str, "timeout") == 0) {
                workflow->timeout_ms = atoi(value_str);
            } else if (strcmp(key_str, "retry_count") == 0) {
                workflow->retry_count = atoi(value_str);
            }
        }
    }
}

// 获取工作流定义
workflow_definition_t *workflow_engine_get_workflow(workflow_engine_t *engine, const char *workflow_name)
{
    if (!engine || !workflow_name) return NULL;

    for (int i = 0; i < engine->workflow_count; i++) {
        if (engine->workflows[i] &&
            strcmp(engine->workflows[i]->name, workflow_name) == 0) {
            return engine->workflows[i];
        }
    }

    return NULL;
}

// 创建工作流执行上下文
workflow_context_t *workflow_context_create(workflow_definition_t *definition, plugin_manager_t *plugin_manager)
{
    if (!definition || !plugin_manager) return NULL;

    workflow_context_t *context = calloc(1, sizeof(workflow_context_t));
    if (!context) return NULL;

    context->definition = definition;
    context->plugin_manager = plugin_manager;
    context->is_running = false;
    context->completed_steps = 0;

    // 计算总步骤数
    workflow_step_t *step = definition->steps;
    while (step) {
        context->total_steps++;
        step = step->next;
    }

    // 初始化变量存储
    context->variables_json = strdup("{}");

    return context;
}

// 执行工作流
int workflow_execute(workflow_context_t *context, const char *input_json)
{
    if (!context || !input_json) return -1;

    context->is_running = true;
    context->start_time = get_current_timestamp();
    context->input_json = strdup(input_json);

    // 将输入数据设置到变量存储中
    json_t *variables = json_loads(context->variables_json, 0, NULL);
    json_t *inputs = json_loads(input_json, 0, NULL);
    json_t *workflow_obj = json_object();
    json_object_set(workflow_obj, "inputs", inputs);
    json_object_set(variables, "workflow", workflow_obj);

    free(context->variables_json);
    context->variables_json = json_dumps(variables, JSON_COMPACT);
    json_decref(variables);

    int result = 0;

    if (context->definition->execution_mode == EXECUTION_MODE_SEQUENTIAL) {
        result = execute_sequential(context);
    } else {
        result = execute_parallel(context);
    }

    context->end_time = get_current_timestamp();
    context->is_running = false;

    return result;
}

// 顺序执行工作流
static int execute_sequential(workflow_context_t *context)
{
    workflow_step_t *step = context->definition->steps;

    while (step) {
        // 检查依赖关系
        if (!workflow_check_dependencies(context, step)) {
            printf("Step %s deps not satisfied\n", step->id);
            step->status = STEP_STATUS_SKIPPED;
            step = step->next;
            continue;
        }

        // 检查执行条件
        if (step->condition && !workflow_evaluate_condition(context, step->condition)) {
            printf("Step %s condition not met\n", step->id);
            step->status = STEP_STATUS_SKIPPED;
            step = step->next;
            continue;
        }

        // 执行步骤
        int result = workflow_execute_step(context, step);
        if (result != 0) {
            printf("Step %s execution failed\n", step->id);
            step->status = STEP_STATUS_FAILED;
            return -1;
        }

        step->status = STEP_STATUS_COMPLETED;
        context->completed_steps++;
        step = step->next;
    }

    return 0;
}

// 并行执行工作流（简化版本，实际需要线程池）
static int execute_parallel(workflow_context_t *context)
{
    // 简化实现：按依赖关系分层执行
    workflow_step_t *step = context->definition->steps;

    while (step) {
        // 找到所有可以并行执行的步骤
        workflow_step_t *current = step;
        workflow_step_t *parallel_steps[32]; // 最多32个并行步骤
        int parallel_count = 0;

        while (current && parallel_count < 32) {
            if (workflow_check_dependencies(context, current) &&
                (!current->condition || workflow_evaluate_condition(context, current->condition))) {
                parallel_steps[parallel_count++] = current;
            }
            current = current->next;
        }

        // 执行并行步骤
        for (int i = 0; i < parallel_count; i++) {
            int result = workflow_execute_step(context, parallel_steps[i]);
            if (result != 0) {
                parallel_steps[i]->status = STEP_STATUS_FAILED;
                return -1;
            }
            parallel_steps[i]->status = STEP_STATUS_COMPLETED;
            context->completed_steps++;
        }

        // 移动到下一批步骤
        for (int i = 0; i < parallel_count; i++) {
            if (parallel_steps[i] == step) {
                step = step->next;
                break;
            }
        }

        if (parallel_count == 0) break; // 没有更多可执行的步骤
    }

    return 0;
}

// 执行单个工作流步骤
int workflow_execute_step(workflow_context_t *context, workflow_step_t *step)
{
    if (!context || !step) return -1;

    step->status = STEP_STATUS_RUNNING;
    step->start_time = get_current_timestamp();

    // 解析输入变量
    if (workflow_resolve_variables(context, step->input_mappings) != 0) {
        return -1;
    }

    // 构建插件输入JSON
    json_t *plugin_input = json_object();
    variable_mapping_t *mapping = step->input_mappings;
    while (mapping) {
        char *value = workflow_get_variable(context, mapping->source);
        if (value) {
            json_object_set_new(plugin_input, mapping->target, json_string(value));
            free(value);
        }
        mapping = mapping->next;
    }

    char *input_json = json_dumps(plugin_input, JSON_COMPACT);
    json_decref(plugin_input);

    // 执行插件
    char *output_json = NULL;
    int result = plugin_manager_execute_plugin(context->plugin_manager,
        step->plugin_name,
        input_json,
        &output_json);

    free(input_json);

    if (result != 0) {
        step->end_time = get_current_timestamp();
        return -1;
    }

    // 保存步骤结果
    step->result_json = output_json;

    // 处理输出映射
    if (output_json) {
        json_t *output = json_loads(output_json, 0, NULL);
        if (output) {
            variable_mapping_t *out_mapping = step->output_mappings;
            while (out_mapping) {
                json_t *value = json_object_get(output, out_mapping->source);
                if (value) {
                    char *value_str = json_dumps(value, JSON_COMPACT);
                    char step_path[256];
                    snprintf(step_path, sizeof(step_path), "steps.%s.outputs.%s",
                        step->id, out_mapping->target);
                    workflow_set_variable(context, step_path, value_str);
                    free(value_str);
                }
                out_mapping = out_mapping->next;
            }
            json_decref(output);
        }
    }

    step->end_time = get_current_timestamp();
    return 0;
}

// 检查步骤依赖关系
bool workflow_check_dependencies(workflow_context_t *context, workflow_step_t *step)
{
    if (!step->deps || step->dependency_count == 0) {
        return true; // 没有依赖
    }

    for (int i = 0; i < step->dependency_count; i++) {
        char *dep_id = step->deps[i];

        // 查找依赖步骤
        workflow_step_t *dep_step = context->definition->steps;
        bool found = false;

        while (dep_step) {
            if (strcmp(dep_step->id, dep_id) == 0) {
                if (dep_step->status != STEP_STATUS_COMPLETED) {
                    return false; // 依赖步骤未完成
                }
                found = true;
                break;
            }
            dep_step = dep_step->next;
        }

        if (!found) {
            return false; // 依赖步骤不存在
        }
    }

    return true;
}

// 评估条件表达式
bool workflow_evaluate_condition(workflow_context_t *context, const char *condition)
{
    if (!condition || strcmp(condition, "always") == 0) {
        return true;
    }

    // 简单的条件评估实现
    // 支持格式: ${variable} != "" 或 ${variable} == "value"

    if (strstr(condition, "!= \"\"")) {
        // 检查变量是否非空
        char *start = strstr(condition, "${");
        char *end = strstr(condition, "}");
        if (start && end && end > start) {
            char var_path[256];
            int len = end - start - 2;
            strncpy(var_path, start + 2, len);
            var_path[len] = '\0';

            char *value = workflow_get_variable(context, var_path);
            bool result = (value && strlen(value) > 0);
            free(value);
            return result;
        }
    }

    // 默认返回true
    return true;
}

// 解析变量映射
int workflow_resolve_variables(workflow_context_t *context, variable_mapping_t *mappings)
{
    variable_mapping_t *mapping = mappings;
    while (mapping) {
        char *resolved = workflow_resolve_expression(context, mapping->source);
        if (resolved) {
            free(mapping->resolved_value);
            mapping->resolved_value = resolved;
        }
        mapping = mapping->next;
    }
    return 0;
}

// 解析表达式
char *workflow_resolve_expression(workflow_context_t *context, const char *expression)
{
    if (!expression) return NULL;

    // 如果不是表达式，直接返回
    if (strncmp(expression, "${", 2) != 0) {
        return strdup(expression);
    }

    // 提取变量路径
    char *start = strstr(expression, "${");
    char *end = strstr(expression, "}");
    if (!start || !end || end <= start) {
        return strdup(expression);
    }

    char var_path[256];
    int len = end - start - 2;
    strncpy(var_path, start + 2, len);
    var_path[len] = '\0';

    return workflow_get_variable(context, var_path);
}

// 设置变量值
int workflow_set_variable(workflow_context_t *context, const char *path, const char *value)
{
    if (!context || !path || !value) return -1;

    json_t *variables = json_loads(context->variables_json, 0, NULL);
    if (!variables) return -1;

    // 解析路径并设置值
    char *path_copy = strdup(path);
    char *token = strtok(path_copy, ".");
    json_t *current = variables;

    while (token) {
        char *next_token = strtok(NULL, ".");
        if (!next_token) {
            // 最后一个token，设置值
            json_t *json_value;
            if (value[0] == '{' || value[0] == '[') {
                json_value = json_loads(value, 0, NULL);
            } else if (strcmp(value, "true") == 0 || strcmp(value, "false") == 0) {
                json_value = json_boolean(strcmp(value, "true") == 0);
            } else {
                json_value = json_string(value);
            }

            if (json_value) {
                json_object_set(current, token, json_value);
                json_decref(json_value);
            }
        } else {
            // 中间路径，确保对象存在
            json_t *next_obj = json_object_get(current, token);
            if (!next_obj) {
                next_obj = json_object();
                json_object_set(current, token, next_obj);
                json_decref(next_obj);
                next_obj = json_object_get(current, token);
            }
            current = next_obj;
        }
        token = next_token;
    }

    free(path_copy);

    // 更新变量存储
    free(context->variables_json);
    context->variables_json = json_dumps(variables, JSON_COMPACT);
    json_decref(variables);

    return 0;
}

// 获取变量值
char *workflow_get_variable(workflow_context_t *context, const char *path)
{
    if (!context || !path) return NULL;

    json_t *variables = json_loads(context->variables_json, 0, NULL);
    if (!variables) return NULL;

    // 解析路径并获取值
    char *path_copy = strdup(path);
    char *token = strtok(path_copy, ".");
    json_t *current = variables;

    while (token && current) {
        current = json_object_get(current, token);
        token = strtok(NULL, ".");
    }

    free(path_copy);

    char *result = NULL;
    if (current) {
        if (json_is_string(current)) {
            result = strdup(json_string_value(current));
        } else {
            result = json_dumps(current, JSON_COMPACT);
        }
    }

    json_decref(variables);
    return result;
}

// 获取当前时间戳
static uint64_t get_current_timestamp(void)
{
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return ts.tv_sec * 1000 + ts.tv_nsec / 1000000;
}

// 清理函数
void workflow_context_destroy(workflow_context_t *context)
{
    if (!context) return;

    free(context->input_json);
    free(context->output_json);
    free(context->variables_json);
    free(context);
}

void workflow_engine_destroy(workflow_engine_t *engine)
{
    if (!engine) return;

    // 清理工作流定义
    for (int i = 0; i < engine->workflow_count; i++) {
        workflow_definition_destroy(engine->workflows[i]);
    }
    free(engine->workflows);

    free(engine->config_file);
    free(engine);
}

static void workflow_definition_destroy(workflow_definition_t *workflow)
{
    if (!workflow) return;

    free(workflow->name);
    free(workflow->description);
    free(workflow->version);

    // 清理参数
    plugin_param_t *param = workflow->inputs;
    while (param) {
        plugin_param_t *next = param->next;
        free(param->name);
        free(param->default_value);
        free(param->description);
        free(param);
        param = next;
    }

    param = workflow->outputs;
    while (param) {
        plugin_param_t *next = param->next;
        free(param->name);
        free(param->default_value);
        free(param->description);
        free(param);
        param = next;
    }

    // 清理步骤
    workflow_step_t *step = workflow->steps;
    while (step) {
        workflow_step_t *next = step->next;
        workflow_step_destroy(step);
        step = next;
    }

    free(workflow);
}

static void workflow_step_destroy(workflow_step_t *step)
{
    if (!step) return;

    free(step->id);
    free(step->plugin_name);
    free(step->condition);
    free(step->result_json);

    // 清理依赖
    for (int i = 0; i < step->dependency_count; i++) {
        free(step->deps[i]);
    }
    free(step->deps);

    // 清理映射
    variable_mapping_t *mapping = step->input_mappings;
    while (mapping) {
        variable_mapping_t *next = mapping->next;
        free(mapping->source);
        free(mapping->target);
        free(mapping->resolved_value);
        free(mapping);
        mapping = next;
    }

    mapping = step->output_mappings;
    while (mapping) {
        variable_mapping_t *next = mapping->next;
        free(mapping->source);
        free(mapping->target);
        free(mapping->resolved_value);
        free(mapping);
        mapping = next;
    }

    free(step);
}
