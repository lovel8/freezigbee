
#工程名称
TARGET 			= 
#设置编译器
#CC    			= arm-linux-gnueabihf-gcc
CC     			?= gcc

#获取当前工作目录
TOP= .

LUA =./lua
OSAL = ../freeOsal

LUA_VM = lua-5.4.3

#设定头文件包含目录
INC_FLAGS 		+= -I $(OSAL)/app
INC_FLAGS 		+= -I $(OSAL)/osal
INC_FLAGS 		+= -I $(OSAL)/hal
INC_FLAGS 		+= -I $(OSAL)/inc
INC_FLAGS 		+= -I $(TOP)/lua_os
INC_FLAGS 		+= -I $(LUA)/$(LUA_VM)


#编译选项
CFLAGS			=-fPIC -DLUA_USE_LINUX
CFLAGS 			+= -W -g -O0 -std=gnu11

#链接选项
LFLAGS 			+= -lm -pthread -lrt


SRC_LUA=$(wildcard $(TOP)/lua_os/*.c)
OBJ_LUA:=$(SRC_LUA:.c=.o)

CUR_OBJS =  $(OBJ_LUA)

APP = $(TOP)/main.c

CONSTRAINED_LIBS += $(LUA)/libfreeSproto.a

export CC AR CFLAGS

PRJAPP_LIBS = liblua.a liblua.so

SUBDIRS    = $(LUA)

.PHONY: all clean rebuild ctags

all:$(SUBDIRS) $(CONSTRAINED_LIBS) $(PRJAPP_LIBS) $(TARGET)

%.o: %.c
#	@mkdir -p obj
	@echo "building $<"
	${CC} -c -o $@ $< ${CFLAGS} $(INC_FLAGS) 
	
liblua.a: $(CUR_OBJS)
	$(AR) cDPrST  $@ $(CUR_OBJS) $(CONSTRAINED_LIBS)
	ranlib $@

liblua.so: $(CUR_OBJS)
	$(CC) -shared -o $@ $(CUR_OBJS) $(CONSTRAINED_LIBS) ${CFLAGS}

$(TARGET):
	@echo "linking object to $<"
	${CC} -o $@ $(APP) liblua.a ${CFLAGS} ${INC_FLAGS} ${LFLAGS}

$(SUBDIRS):ECHO	
	@echo "bulid begin ....................."
	make	-C $@
ECHO:
	@echo $(SUBDIRS)
	
clean:
	make -C $(OSAL) clean
	make -C $(LUA) clean
	-rm -f  $(TARGET)
	-rm -rf $(CONSTRAINED_LIBS) $(CUR_OBJS) $(PRJAPP_LIBS)
	
rebuild: clean all

ctags:
	@ctags -R `pwd`
	@echo "making tags file"
