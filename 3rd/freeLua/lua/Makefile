#工程名称
TARGET 			= lua

#设置编译器
#CC    			= arm-linux-gnueabihf-gcc
CC     			?= gcc

#获取当前工作目录
TOP=.

LUA_VM = lua-5.4.3

#设定头文件包含目录
INC_FLAGS 		+= -I $(TOP)/$(LUA_VM)

#编译选项
CFLAGS			=-fPIC -DLUA_USE_LINUX
CFLAGS 			+= -Wall -g -O0 -std=gnu11

#链接选项
LFLAGS 			+= -lm -pthread -lrt

LUA_CORE_O=	lapi.o lcode.o lctype.o ldebug.o ldo.o ldump.o lfunc.o lgc.o llex.o \
	lmem.o lobject.o lopcodes.o lparser.o lstate.o lstring.o ltable.o \
	ltm.o lundump.o lvm.o lzio.o

LUA_LIB_O=	lauxlib.o lbaselib.o  lcorolib.o ldblib.o liolib.o \
	lmathlib.o loslib.o lstrlib.o ltablib.o lutf8lib.o loadlib.o linit.o

#lbitlib.o

LUA_BASE = $(addprefix $(TOP)/$(LUA_VM)/,${LUA_CORE_O})
LUA_BASE +=$(addprefix $(TOP)/$(LUA_VM)/,${LUA_LIB_O})

SRC_LUA=$(wildcard $(TOP)/$(LUA_VM)/*.c)
OBJ_LUA:=$(SRC_LUA:.c=.o)


CUR_OBJS =  $(OBJ_LUA)


APP = $(TOP)/$(LUA_VM)/lua.o

CONSTRAINED_LIBS = libfreeSproto.a libfreeSproto.so

.PHONY: all clean rebuild ctags

all:$(CONSTRAINED_LIBS) $(TARGET)

%.o: %.c
#	@mkdir -p obj
	@echo "building $<"
	${CC} -c -o $@ $< ${CFLAGS} $(INC_FLAGS)
	
libfreeSproto.a: $(CUR_OBJS)
	$(AR) -rcs $@ $(LUA_BASE) $(OBJ_LPEG) $(OBJ_SPROTO)

libfreeSproto.so: $(CUR_OBJS)
	$(CC) -shared -o $@ $(LUA_BASE) $(OBJ_LPEG) $(OBJ_SPROTO)
	
$(TARGET):
	@echo "linking object to $<"
	${CC} -o $@ $(APP) libfreeSproto.a ${CFLAGS} ${INC_FLAGS} ${LFLAGS}

clean:
	-rm -rf obj
	-rm -f  $(TARGET)
	-rm -rf $(CONSTRAINED_LIBS) $(CUR_OBJS)
	
rebuild: clean all

ctags:
	@ctags -R `pwd`
	@echo "making tags file"
