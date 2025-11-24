#include "workflow_new.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main(int argc, char *argv[])
{
    printf("=== 新插件化架构测试 ===\n");
    
    // 1. 初始化新工作流系统
    printf("1. 初始化工作流系统...\n");
    if (workflow_new_init("etc/plugin_registry.yaml", "etc/workflow_config.yaml") != 0) {
        printf("初始化失败\n");
        return -1;
    }
    printf("初始化成功\n\n");
    
    // 2. 列出可用插件
    printf("2. 可用插件列表:\n");
    char **plugin_names = NULL;
    int plugin_count = 0;
    if (workflow_new_list_plugins(&plugin_names, &plugin_count) == 0) {
        for (int i = 0; i < plugin_count; i++) {
            printf("   - %s\n", plugin_names[i]);
            
            // 获取插件详细信息
            char *info = workflow_new_get_plugin_info(plugin_names[i]);
            if (info) {
                printf("     信息: %s\n", info);
                free(info);
            }
            
            free(plugin_names[i]);
        }
        free(plugin_names);
    }
    printf("\n");
    
    // 3. 测试简单文本检测工作流
    printf("3. 测试简单文本检测工作流:\n");
    char *input_json = "{\"text\": \"这是一个包含敏感词1的测试文本\"}";
    char *output_json = NULL;
    
    int result = workflow_new_execute("simple_text_check", input_json, &output_json);
    if (result == 0 && output_json) {
        printf("   输入: %s\n", input_json);
        printf("   输出: %s\n", output_json);
        free(output_json);
    } else {
        printf("   执行失败，错误码: %d\n", result);
    }
    printf("\n");
    
    // 4. 测试内容安全检测工作流
    printf("4. 测试内容安全检测工作流:\n");
    char *complex_input = "{"
        "\"raw_content\": \"这是一个测试内容，包含敏感词2\","
        "\"source_ip\": \"192.168.1.100\","
        "\"user_id\": \"user123\""
        "}";
    
    output_json = NULL;
    result = workflow_new_execute("content_security_check", complex_input, &output_json);
    if (result == 0 && output_json) {
        printf("   输入: %s\n", complex_input);
        printf("   输出: %s\n", output_json);
        free(output_json);
    } else {
        printf("   执行失败，错误码: %d\n", result);
    }
    printf("\n");
    
    // 5. 测试配置重载
    printf("5. 测试配置重载:\n");
    if (workflow_new_reload_config() == 0) {
        printf("   配置重载成功\n");
    } else {
        printf("   配置重载失败\n");
    }
    printf("\n");
    
    // 6. 测试与现有系统的兼容性
    printf("6. 测试与现有系统的兼容性:\n");
    risk_message_t test_msg = {0};
    strcpy(test_msg.sip, "8.8.8.8");
    strcpy(test_msg.dip, "192.168.1.1");
    
    if (workflow_new_process_message(&test_msg) == 0) {
        printf("   消息处理成功\n");
        if (test_msg.sip_geo) {
            printf("   源IP地理位置: %s\n", test_msg.sip_geo);
            free(test_msg.sip_geo);
        }
    } else {
        printf("   消息处理失败\n");
    }
    printf("\n");
    
    // 7. 清理资源
    printf("7. 清理资源...\n");
    workflow_new_destroy();
    printf("清理完成\n");
    
    printf("=== 测试完成 ===\n");
    return 0;
}

// 编译命令示例:
// gcc -o test_new_architecture main/test_new_architecture.c main/workflow_new.c \
//     main/workflow_engine.c main/plugin_manager.c main/plugin_interface.c \
//     -I include -ljansson -lyaml -ldl