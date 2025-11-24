#!/bin/bash

# =============================================================================
# 文件映射配置
# 此文件定义了各个模块的文件部署映射关系
# 格式: 模块名=源文件路径=目标路径:描述
# =============================================================================

declare -r -A FILE_MAPPINGS=(
    ["plugin_tool"]="plugins/plugin_tool/obj/libutil_tool.so.1=usr/local/lib:工具库"

    ["cfg"]="plugins/config/config_common/obj/libconfig_common.so.1=usr/local/lib:配置库|\
plugins/config/config_main/obj/libconfig_main.so.1=usr/local/lib:配置库|\
plugins/config/vars_manager/obj/libvars_manager.so.1=api/plugins/config/libvars_manager.so:配置库|\
plugins/config/snort_rule/obj/libapi_snort.so.1=api/plugins/config/libapi_snort.so:配置库|\
plugins/config/operator/obj/libapi_operator.so.1=api/plugins/config/libapi_operator.so:配置库|\
plugins/config/loophole/obj/libapi_loophole.so.1=api/plugins/config/libapi_loophole.so:配置库|\
plugins/config/dictionary/obj/libapi_dictionary.so.1=api/plugins/config/libapi_dictionary.so:配置库|\
plugins/config/whitelist/obj/libapi_whitelist.so.1=api/plugins/config/libapi_whitelist.so:配置库|\
plugins/config/regular/obj/libapi_regular.so.1=api/plugins/config/libapi_regular.so:配置库|\
plugins/config/business_system/obj/libbusiness_system.so.1=api/plugins/config/libbusiness_system.so:配置库"

    ["common"]="plugins/operator/common/oper_business/obj/liboper_business.so.1=api/plugins/operator/liboper_business.so:common算子|\
plugins/operator/common/oper_hs_check/obj/liboper_hs_check.so.1=api/plugins/operator/liboper_hs_check.so:common算子|\
plugins/operator/common/oper_hs_sens/obj/liboper_hs_sens.so.1=api/plugins/operator/liboper_hs_sens.so:common算子|\
plugins/operator/common/oper_ip_geo/obj/liboper_ip_geo.so.1=api/plugins/operator/liboper_ip_geo.so:common算子"

    ["api"]="plugins/operator/api/oper_dict/obj/liboper_dict.so.1=api/plugins/operator/liboper_dict.so:api算子|\
plugins/operator/api/oper_whitelist/obj/liboper_whitelist.so.1=api/plugins/operator/liboper_whitelist.so:api算子"

    ["main"]="main/obj/risk=api/risk:主程序"
)
