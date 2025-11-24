#!/usr/bin/env python
# -*- coding: utf-8 -*-

import os
import subprocess
import shutil
import sys
import glob


# 设置路径
COMPILE_DIR = "/home/dsap/dsap_compile-beta_0.1.12_x86-64/"
BUILD_SCRIPT = os.path.join(COMPILE_DIR, "build/build.sh")
COMPILE_LIB_DIR = os.path.join(COMPILE_DIR, "target/sysroot/usr/local/lib")

BINARY_DIR = "/home/dsap/api_binary_250110_x86-64"
LIB_DIR_BINARY = os.path.join(BINARY_DIR, "usr/local/lib")
CFG_LIB_DIR = os.path.join(LIB_DIR_BINARY, "cfg")
CROSSBOW_LIB_DIR = os.path.join(LIB_DIR_BINARY, "crossbow")


# 定义函数来运行命令
def run_command(command):
    try:
        subprocess.check_call(command, shell=True)
    except subprocess.CalledProcessError as e:
        print("Command failed: {}".format(e))
        exit(1)


# 定义函数来编译和复制 cfg 库
def compile_and_copy_cfg():
    print("Compiling cfg...")
    run_command(
        "{} --targets clean build --arch x86_64 --job-cpus 8 --debug --paths ./src-plugins-cfgd".format(
            BUILD_SCRIPT)
    )

    libs_to_copy = [
        "cfg/libcfg_util.so.1",
        "cfg/libimport_business.so.1",
        "cfg/libbusiness_system.so.1",
        "cfg/libglobal_switch.so.1",
        "cfg/libapp_stat.so.1",
        "cfg/librisk.so.1",
        "cfg/libwhite*.so.1",
        "cfg/liblabel*.so.1",
        "cfg/liboper*.so.1",
    ]

    for lib in libs_to_copy:
        # 检查是否包含通配符
        if '*' in lib:
            # 使用 glob 查找匹配的文件
            matching_files = glob.glob(os.path.join(COMPILE_LIB_DIR, lib))
            for matching_file in matching_files:
                try:
                    shutil.copy(matching_file, CFG_LIB_DIR)
                    print("Copied: {}".format(matching_file))
                except Exception as e:
                    print("Error copying {}: {}".format(matching_file, e))
        else:
            src = os.path.join(COMPILE_LIB_DIR, lib)
            if os.path.isfile(src):
                try:
                    shutil.copy(src, CFG_LIB_DIR)
                    print("Copied: {}".format(src))
                except Exception as e:
                    print("Error copying {}: {}".format(src, e))
            else:
                print("Warning: File not found - {}".format(src))

    print("cfg library files processed successfully.")


# 定义函数来编译和复制 crossbow 库
def compile_and_copy_crossbow():
    print("Compiling risk_util...")
    run_command("{} --targets clean build --arch x86_64 --job-cpus 8 --debug --paths ./src-plugins-crossbow-risk/processors/risk_util".format(BUILD_SCRIPT))

    risk_util_path = os.path.join(
        COMPILE_DIR, "src-plugins-crossbow-risk/processors/risk_util/obj")
    try:
        shutil.copy(os.path.join(risk_util_path,
                    "librisk_util.so.1"), LIB_DIR_BINARY)
        print("Copied: librisk_util.so.1")
    except Exception as e:
        print("Error copying librisk_util.so.1: {}".format(e))

    try:
        shutil.copy(os.path.join(COMPILE_LIB_DIR, "pkgconfig/librisk_util.pc"),
                    os.path.join(COMPILE_DIR, "src-plugins-crossbow-risk/processors/processor_util/obj"))
        print("Copied: librisk_util.pc")
    except Exception as e:
        print("Error copying librisk_util.pc: {}".format(e))

    print("Compiling crossbow...")
    run_command("{} --targets clean build --arch x86_64 --job-cpus 8 --debug --paths ./src-plugins-crossbow-risk/".format(BUILD_SCRIPT))

    try:
        shutil.copy(os.path.join(
            COMPILE_LIB_DIR, "crossbow/libprocessor_risk_monitor.so.1"), CROSSBOW_LIB_DIR)
        print("Copied: libprocessor_risk_monitor.so.1")
    except Exception as e:
        print("Error copying libprocessor_risk_monitor.so.1: {}".format(e))

    try:
        shutil.copy(os.path.join(COMPILE_LIB_DIR,
                    "crossbow/libflusher_risk_monitor.so.1"), CROSSBOW_LIB_DIR)
        print("Copied: libflusher_risk_monitor.so.1")
    except Exception as e:
        print("Error copying libflusher_risk_monitor.so.1: {}".format(e))


# 主函数
def main():
    # 检查命令行参数数量（可选，但有助于确保用户输入正确）
    if len(sys.argv) < 2:
        print("Usage: {} <cfg|crossbow>".format(sys.argv[0]))
        sys.exit(1)  # 使用sys.exit()来退出程序，并返回错误码1

    mode = sys.argv[1]

    if mode == "cfg":
        compile_and_copy_cfg()  # 假设这是您定义的一个函数
    elif mode == "crossbow":
        compile_and_copy_crossbow()  # 假设这也是您定义的一个函数
    else:
        compile_and_copy_cfg()
        compile_and_copy_crossbow()

    print("All library files processed successfully.")


if __name__ == "__main__":
    main()
