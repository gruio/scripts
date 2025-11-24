#include "output_mode.h"
#include <an_json.h>
#include <an_string.h>
#include <an_log.h>
#include <stdio.h>
#include <time.h>
#include <string.h>

#define OUTPUT_LOG_TAG "output"

/**
 * @brief 向JSON对象添加字符串字段的宏
 * @param obj JSON对象
 * @param key 字段名（同时也是结构体成员名）
 */
#define JSON_ADD_STR(obj, key) \
    do { \
        if (msg->key && strlen(msg->key) > 0) { \
            yyjson_mut_obj_add_str(doc, obj, #key, msg->key); \
        } \
    } while (0)

/**
 * @brief 向JSON对象添加字符串字段，使用自定义JSON键名
 * @param obj JSON对象
 * @param field_name 结构体成员名
 * @param json_key JSON中的键名
 */
#define JSON_ADD_STR_NAMED(obj, field_name, json_key) \
    do { \
        if (msg->field_name && strlen(msg->field_name) > 0) { \
            yyjson_mut_obj_add_str(doc, obj, json_key, msg->field_name); \
        } \
    } while (0)

/**
 * @brief 向JSON对象添加整数字段
 * @param obj JSON对象
 * @param key 字段名（同时也是结构体成员名）
 */
#define JSON_ADD_INT(obj, key) yyjson_mut_obj_add_int(doc, obj, #key, msg->key)

/**
 * @brief 向JSON对象添加整数字段，使用自定义JSON键名
 * @param obj JSON对象
 * @param field_name 结构体成员名
 * @param json_key JSON中的键名
 */
#define JSON_ADD_INT_NAMED(obj, field_name, json_key) yyjson_mut_obj_add_int(doc, obj, json_key, msg->field_name)

/**
 * @brief 获取当前时间戳字符串
 * @param buffer 输出缓冲区
 * @param size 缓冲区大小
 * @return 成功返回0，失败返回-1
 */
static int get_current_timestamp(char *buffer, size_t size)
{
    time_t now = time(NULL);
    struct tm *tm_info = gmtime(&now);

    if (!tm_info) {
        return -1;
    }

    // ISO 8601 格式: 2024-01-01T12:00:00.000Z
    int ret = strftime(buffer, size, "%Y-%m-%dT%H:%M:%S.000Z", tm_info);
    return ret > 0 ? 0 : -1;
}

/**
 * @brief 添加命中规则数组到JSON对象
 * @param doc JSON文档
 * @param root JSON根对象
 * @param msg 风险消息结构体
 */
static void add_hit_rules_array(yyjson_mut_doc *doc, yyjson_mut_val *root, risk_message_t *msg)
{
    if (!msg->hit_rules || cvector_size(msg->hit_rules) == 0) {
        return;
    }

    yyjson_mut_val *rules_array = yyjson_mut_arr(doc);
    if (!rules_array) {
        LOG_WARN(OUTPUT_LOG_TAG, "Failed to create hit_rules array");
        return;
    }

    for (size_t i = 0; i < cvector_size(msg->hit_rules); i++) {
        const char *rule = msg->hit_rules[i];
        if (rule && strlen(rule) > 0) {
            yyjson_mut_arr_add_str(doc, rules_array, rule);
        }
    }

    yyjson_mut_obj_add_val(doc, root, "hit_rules", rules_array);
}

/**
 * @brief 将risk_message_t结构转换为API新版本JSON格式
 * @param msg 风险消息结构体
 * @return JSON字符串，需要调用者释放内存，失败返回NULL
 */
static char *risk_message_to_json(risk_message_t *msg)
{
    if (!msg) {
        LOG_ERROR(OUTPUT_LOG_TAG, "Input message is NULL");
        return NULL;
    }

    // 创建可变JSON文档
    yyjson_mut_doc *doc = yyjson_mut_doc_new(NULL);
    if (!doc) {
        LOG_ERROR(OUTPUT_LOG_TAG, "Failed to create JSON document");
        return NULL;
    }

    // 创建根对象
    yyjson_mut_val *root = yyjson_mut_obj(doc);
    if (!root) {
        LOG_ERROR(OUTPUT_LOG_TAG, "Failed to create JSON root object");
        yyjson_mut_doc_free(doc);
        return NULL;
    }
    yyjson_mut_doc_set_root(doc, root);

    // 添加基本信息
    char timestamp_buf[64];
    if (msg->timestamp && strlen(msg->timestamp) > 0) {
        yyjson_mut_obj_add_str(doc, root, "timestamp", msg->timestamp);
    } else if (get_current_timestamp(timestamp_buf, sizeof(timestamp_buf)) == 0) {
        yyjson_mut_obj_add_str(doc, root, "timestamp", timestamp_buf);
    }

    // 添加事件类型和流ID
    JSON_ADD_STR_NAMED(root, type, "event_type");
    JSON_ADD_INT_NAMED(root, flow_id, "flow_id");

    // 添加网络信息
    yyjson_mut_val *network = yyjson_mut_obj(doc);
    if (network) {
        JSON_ADD_STR_NAMED(network, sip, "src_ip");
        JSON_ADD_STR_NAMED(network, dip, "dest_ip");
        JSON_ADD_INT_NAMED(network, sport, "src_port");
        JSON_ADD_INT_NAMED(network, dport, "dest_port");
        JSON_ADD_STR_NAMED(network, sip_geo, "src_geo");
        JSON_ADD_STR_NAMED(network, dip_geo, "dest_geo");
        yyjson_mut_obj_add_val(doc, root, "network", network);
    }

    // 添加HTTP信息
    yyjson_mut_val *http = yyjson_mut_obj(doc);
    if (http) {
        JSON_ADD_STR(http, url);
        JSON_ADD_STR(http, domain);
        JSON_ADD_STR(http, cookies);
        yyjson_mut_obj_add_val(doc, root, "http", http);
    }

    // 添加命中规则
    add_hit_rules_array(doc, root, msg);

    // 添加元数据
    yyjson_mut_val *metadata = yyjson_mut_obj(doc);
    if (metadata) {
        yyjson_mut_obj_add_str(doc, metadata, "version", "2.0");
        yyjson_mut_obj_add_str(doc, metadata, "source", "risk_analyzer");
        yyjson_mut_obj_add_val(doc, root, "metadata", metadata);
    }

    // 序列化为JSON字符串
    char *json_str = yyjson_mut_write(doc, YYJSON_WRITE_PRETTY, NULL);
    yyjson_mut_doc_free(doc);

    if (!json_str) {
        LOG_ERROR(OUTPUT_LOG_TAG, "Failed to serialize JSON");
        return NULL;
    }

    return json_str;
}

/**
 * @brief 输出风险消息日志
 * @param msg 风险消息结构体
 */
void output_message(risk_message_t *msg)
{
    if (!msg) {
        LOG_ERROR(OUTPUT_LOG_TAG, "Cannot output NULL message");
        return;
    }

    // 转换为JSON格式
    char *json_str = risk_message_to_json(msg);
    if (!json_str) {
        LOG_ERROR(OUTPUT_LOG_TAG, "Failed to convert message to JSON");
        return;
    }

    // 输出JSON日志
    LOG_INFO(OUTPUT_LOG_TAG, "Risk Event: %s", json_str);

    // 释放JSON字符串内存
    free(json_str);
}

/**
 * @brief 输出风险消息日志到指定文件
 * @param msg 风险消息结构体
 * @param filename 输出文件名
 * @return 成功返回0，失败返回-1
 */
int output_message_to_file(risk_message_t *msg, const char *filename)
{
    if (!msg || !filename) {
        LOG_ERROR(OUTPUT_LOG_TAG, "Invalid parameters for file output");
        return -1;
    }

    // 转换为JSON格式
    char *json_str = risk_message_to_json(msg);
    if (!json_str) {
        LOG_ERROR(OUTPUT_LOG_TAG, "Failed to convert message to JSON for file output");
        return -1;
    }

    // 打开文件进行追加写入
    FILE *fp = fopen(filename, "a");
    if (!fp) {
        LOG_ERROR(OUTPUT_LOG_TAG, "Failed to open output file: %s", filename);
        free(json_str);
        return -1;
    }

    // 写入JSON字符串和换行符
    if (fprintf(fp, "%s\n", json_str) < 0) {
        LOG_ERROR(OUTPUT_LOG_TAG, "Failed to write to output file: %s", filename);
        fclose(fp);
        free(json_str);
        return -1;
    }

    // 刷新缓冲区确保数据写入
    fflush(fp);
    fclose(fp);
    free(json_str);

    LOG_DEBUG(OUTPUT_LOG_TAG, "Successfully wrote risk event to file: %s", filename);
    return 0;
}
