include $(DSAP_BUILD_MACROS_MK)

#CFLAGS_LOCAL += $(shell pkg-config --cflags hiredis)
CFLAGS_LOCAL += -I $(INSTALL_ROOT_INCLUDE)/an_util -I $(INSTALL_ROOT_INCLUDE)/zmq
# CFLAGS_LOCAL += -I $(INSTALL_ROOT_INCLUDE)/an_util -I $(INSTALL_ROOT_INCLUDE)/json_wrapper
# CFLAGS_LOCAL += -I $(INSTALL_ROOT_INCLUDE)/in_adapter -I $(INSTALL_ROOT_INCLUDE)/zmq

# LDFLAGS += -lzlog -lan_util -ljson_wrapper -lyyjson -lin_adapter -lzmq -lstdc++
LDFLAGS += -lzlog -lan_util -lzmq -lyyjson -lstdc++

BUILD_TYPE = bin
BUILD_NAME = dsap
BUILD_VERSION = 1
INSTALL_APEEND_PATH =
BUILD_DYNLIB_PGKCONFIG = 1

include $(DSAP_BUILD_RULES_MK)
