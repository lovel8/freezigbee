#获取当前工作目录
TOP= ./test/
#工程名称
TARGET 			= 
CUR_OBJS =  $(OBJ_CODE)

#设置编译器
#CC    			= arm-linux-gnueabihf-gcc
CC     			?= gcc

ZBHCI =./zbhci
OSAL  = ../freeOsal
NCP   = ./ncp
API  = ./api

APP = $(API)/host_main.c
#设定头文件包含目录
INC_FLAGS 		+= -I $(OSAL)/app
INC_FLAGS 		+= -I $(OSAL)/inc
INC_FLAGS 		+= -I $(OSAL)/hal
INC_FLAGS 		+= -I $(NCP)
INC_FLAGS 		+= -I $(ZBHCI)
INC_FLAGS 		+= -I inc
INC_FLAGS 		+= -I $(API)

#编译选项
CFLAGS			=-fPIC
CFLAGS 			+= -W -g -O0 -std=gnu11

#链接选项
LFLAGS 			+= -lm -pthread -lrt

SRC_CODE  =$(wildcard $(NCP)/*.c) 
SRC_CODE +=$(wildcard $(ZBHCI)/*.c)
SRC_CODE +=$(wildcard $(API)/*.c)

CUR_OBJS:=$(SRC_CODE:.c=.o)

CONSTRAINED_LIBS += $(OSAL)/libfree_osal.a  

export CC AR CFLAGS

PRJAPP_LIBS = libhost.a libhost.so

SUBDIRS    = 

.PHONY: all clean rebuild ctags

all:$(SUBDIRS) $(CONSTRAINED_LIBS) $(PRJAPP_LIBS) $(TARGET)

%.o: %.c
#	@mkdir -p obj
	@echo "building $<"
	${CC} -c -o $@ $< ${CFLAGS} $(INC_FLAGS)
	
libhost.a: $(CUR_OBJS)
	$(AR) -rcs $@ $(CUR_OBJS)

libhost.so: $(CUR_OBJS)
	$(CC) -shared -o $@ $(CUR_OBJS)

$(TARGET):
	@echo "linking object to $<"
	${CC} -o $@ $(APP) libhost.a ${CFLAGS} ${INC_FLAGS} ${LFLAGS}

$(SUBDIRS):ECHO	
	@echo "bulid begin ....................."
	make	-C $@
ECHO:
	@echo $(SUBDIRS)
	
clean:
	make -C $(OSAL) clean
	-rm -f  $(TARGET)
	-rm -rf $(CONSTRAINED_LIBS) $(CUR_OBJS) $(PRJAPP_LIBS)
	
rebuild: clean all

ctags:
	@ctags -R `pwd`
	@echo "making tags file"