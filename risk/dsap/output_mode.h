#ifndef __OUTPUT_MODE_H__
#define __OUTPUT_MODE_H__

#include <common.h>

#ifdef __cplusplus
extern "C" {
#endif

/**
 * @brief 输出风险消息日志（JSON格式）
 * @param msg 风险消息结构体
 */
void output_message(risk_message_t *msg);

/**
 * @brief 输出风险消息日志到指定文件（JSON格式）
 * @param msg 风险消息结构体
 * @param filename 输出文件名
 * @return 成功返回0，失败返回-1
 */
int output_message_to_file(risk_message_t *msg, const char *filename);

#ifdef __cplusplus
}
#endif

#endif // __OUTPUT_MODE_H__
