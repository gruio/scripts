# -*- coding: utf-8 -*-

import os
import subprocess
import sys


# 常量路径设置
BUILD_SCRIPT = "/home/devel/dsap_compile-release_V0.1.9_x86-64/build/build.sh"

COMPILE_DIR = "/home/devel/dsap_compile-release_V0.1.9_x86-64"
LIB_DIR_TARGET = os.path.join(COMPILE_DIR, "target/sysroot/usr/local/lib")
PROCESSORS_DIR = os.path.join(COMPILE_DIR, "src-plugins-crossbow/processors")
RISK_UTIL_DIR = os.path.join(PROCESSORS_DIR, "risk_util/obj")

BINARY_DIR = "/home/devel/dsap_binary-release_V0.1.9_x86-64"
LIB_DIR_BINARY = os.path.join(BINARY_DIR, "usr/local/lib")
LIB_CFG_DIR = os.path.join(LIB_DIR_BINARY, "cfg")
LIB_CROSSBOW_DIR = os.path.join(LIB_DIR_BINARY, "crossbow")

# 库文件列表
CFG_LIBS = [
    "libcfg_util.so", "libimport_business.so", "libbusiness_system.so",
    "libwhite_ip.so", "libwhite_url.so", "libwhite_file.so", "libwhite_email.so",
    "liblabel_md5.so", "liblabel_combination.so", "liblabel_sens.so",
    "liblabel_class.so", "liboper_abroad.so", "liboper_class.so",
    "liboper_file_size.so", "liboper_file_type.so", "liboper_ip.so",
    "liboper_proto.so", "librisk.so"
]

CROSSBOW_LIBS = [
    "libprocessor_flow_stats.so", "libprocessor_risk_monitor.so",
    "libflusher_risk_monitor.so"
]


# 执行命令函数
def run_command(command):
    try:
        subprocess.run(command, check=True, shell=True)
    except subprocess.CalledProcessError as e:
        print("ERROR: Command failed: {}".format(command))
        sys.exit(1)


# 编译函数
def build_target(paths):
    print("Building target: {}".format(paths))
    command = "{} --targets clean build --arch x86_64 --job-cpus 8 --debug --paths {}".format(BUILD_SCRIPT, paths)
    run_command(command)
    print("Build completed successfully for {}".format(paths))


# 拷贝和创建软链接函数
def copy_libs(source, dest):
    source_version = "{}.1".format(source)

    if not os.path.isfile(source_version):
        print("ERROR: Source file {} does not exist.".format(source_version))
        sys.exit(1)

    if not os.path.isdir(dest):
        print("Creating destination directory: {}".format(dest))
        os.makedirs(dest)

    print("Copying {} to {}".format(source_version, dest))
    run_command("/bin/cp -v {} {}".format(source_version, dest))

    dest_link = os.path.join(dest, os.path.basename(source))
    if not os.path.islink(dest_link):
        print("Creating symbolic link: {} -> {}".format(dest_link, os.path.basename(source_version)))
        os.symlink(os.path.basename(source_version), dest_link)
    else:
        print("Symbolic link {} already exists.".format(dest_link))


# 循环拷贝库文件
def copy_libs_batch(lib_list, source_dir, dest_dir):
    for lib in lib_list:
        copy_libs(os.path.join(source_dir, lib), dest_dir)


# 主流程函数，处理不同目标
def run_process(target):
    if target == "cfg" or target == "":
        print(">>> Building and copying cfg libraries...")
        build_target("./src-plugins-cfgd")
        copy_libs_batch(CFG_LIBS, os.path.join(LIB_DIR_TARGET, "cfg"), LIB_CFG_DIR)

    elif target == "risk_util" or target == "":
        print(">>> Building and copying risk_util libraries...")
        build_target("./src-plugins-crossbow/processors/risk_util")
        copy_libs(os.path.join(RISK_UTIL_DIR, "librisk_util.so"), LIB_DIR_BINARY)
        run_command("/bin/cp {} {}/".format(LIB_DIR_TARGET, RISK_UTIL_DIR))
        copy_libs(os.path.join(RISK_UTIL_DIR, "librisk_util.so"), os.path.join(PROCESSORS_DIR, "processor_util/obj"))

    elif target == "crossbow" or target == "":
        print(">>> Building and copying crossbow libraries...")
        build_target("./src-plugins-crossbow")
        copy_libs_batch(CROSSBOW_LIBS, os.path.join(LIB_DIR_TARGET, "crossbow"), LIB_CROSSBOW_DIR)

    else:
        print("ERROR: Unknown target: ".format(target))
        sys.exit(1)


# 主入口，判断传入的参数
def main():
    if len(sys.argv) == 1:
        print("No target specified, running all tasks...")
        run_process("cfg")
        run_process("risk_util")
        run_process("crossbow")
    else:
        for target in sys.argv[1:]:
            run_process(target)

    print(">>> Build and copy process completed.")


if __name__ == "__main__":
    main()
