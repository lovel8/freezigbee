# freezigbee

zigbee网关项目，lua脚本开源

## 目录架构

### freeIot_zigbee
#### 一个轻量级的os，包含 消息队列，定时器，内存管理,lua虚拟机。
#### 目录结构
+ fzigbee 包含应用样列
+ lualib 包含lua应用库函数

##### freeIot_zigbee 放在/usr/bin下
##### lualib 放在/usr/lib
##### fzigbee 放在/root/

###### bindtab 绑定表，配置联动控制
###### ha_maqtt mqtt 通讯接口
###### topicapi  topic接口
###### hmqttapi zigbee协议接口


