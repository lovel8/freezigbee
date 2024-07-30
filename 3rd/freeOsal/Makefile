#工程名称
TARGET 			= linux-freeOsal-example

#设置编译器
#CC    			= arm-linux-gnueabihf-gcc
CC     			?= gcc
     
#获取当前工作目录
TOP=.

#OSAL_CONFIG		?= $(TOP)
#设定头文件包含目录
INC_FLAGS 		+= -I $(TOP)/app
INC_FLAGS 		+= -I $(TOP)/inc
INC_FLAGS 		+= -I $(TOP)/hal

#编译选项
CFLAGS			=-fPIC
CFLAGS 			+= -W -g -O0 -std=gnu11

#链接选项
LFLAGS 			+= -lm -pthread -lrt

SRC_COMMON=$(wildcard $(TOP)/osal/*.c)
OBJ_COMMON:=$(SRC_COMMON:.c=.o)

SRC_PLATFORM=$(wildcard $(TOP)/hal/*.c)
OBJ_PLATFORM:=$(SRC_PLATFORM:.c=.o)

CUR_OBJS = $(OBJ_COMMON) $(OBJ_PLATFORM)

APP = $(TOP)/app/main.c

CONSTRAINED_LIBS = libfree_osal.a libfree_osal.so

.PHONY: all clean rebuild ctags

all:$(CONSTRAINED_LIBS) $(TARGET)

%.o: %.c
#	@mkdir -p obj
	@echo "building $<"
	${CC} -c -o $@ $< ${CFLAGS} $(INC_FLAGS)
	
libfree_osal.a: $(CUR_OBJS)
	$(AR) -rcs $@ $(CUR_OBJS)

libfree_osal.so: $(CUR_OBJS)
	$(CC) -shared -o $@ $(CUR_OBJS)
	
linux-freeOsal-example: libfree_osal.a $(APP)
	@echo "linking object to $<"
	${CC} -o $@ $(APP) libfree_osal.a ${CFLAGS} ${INC_FLAGS} ${LFLAGS}

clean:
	-rm -rf obj
	-rm -f  $(TARGET)
	-rm -rf $(CONSTRAINED_LIBS) $(CUR_OBJS)
	
rebuild: clean all

ctags:
	@ctags -R `pwd`
	@echo "making tags file"
