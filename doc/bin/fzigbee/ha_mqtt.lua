local osal     = require "osal"
local aux_core = require "aux_core"
local lua_tcp  = require("osal_tcp") 
local mqtt     = require("osal_mqtt")
local zcl      = require "osal_zcl"


local pcallx      = osal.pcall

local is_integer  = aux_core.IsInteger
local is_nil      = aux_core.IsNil
local is_string   = aux_core.IsString
local is_table    = aux_core.IsTable
local is_array    = aux_core.IsArray

local is_function = aux_core.IsFunction
local str_to_hex  = aux_core.StrToHex
local hex_to_str  = aux_core.HexToStr
local to_json     = osal.json_encode
local to_table    = osal.json_decode

local namespace     = {}

local dev_tcp_local_cli    = nil
local mqtt_local_cli       = nil 

local dev_tcp_cli    = nil
local mqtt_cli       = nil 

local tcp_last        = ""
local tcp_local_last  = ""

function namespace.subscribe(ctx,topic,cb)
    
    ctx:subscribe(topic,0,cb)
end

function namespace.ack(ctx,topic,payload)
    ctx:publish(topic,0,0,payload)
end

--{"mac": "012345678"}

function namespace.report(topic,payload)
    if mqtt_cli then
        mqtt_cli:publish(topic,0,0,payload)
    end

    if mqtt_local_cli then
        mqtt_local_cli:publish(topic,0,0,payload)
    end 
end

function namespace.push_retain(topic,payload)
    if  mqtt_cli then
        mqtt_cli:publish(topic,0,1,payload)
    end
   
    if  mqtt_local_cli then
        mqtt_local_cli:publish(topic,0,1,payload)
    end
end

--------------------------------------------------------------------------
local function rmqttcfg(name)

    local info = nil

    local file  = io.popen("uci get mqtt_file.mqtt." .. name,"r")

    info = file:read("a")

    file:close()

    return string.match( info, "[%w%p]+" )
end

local function unpack_package(mqcli,text)
    local size = #text
    
	if size < 2 then
		return nil, text
    end
    
    local l,s = mqcli:plen(text)
    
	if not l then
		return nil, text
    end
	return text:sub(1,l-1+s), text:sub(l+s)
end

--0xF6768943
function namespace.start(connectfn,willtp,willmsg,mac,sessin_id)

    if dev_tcp_cli then
        print("mqtt is set")
        return
    end

    local uri    =  rmqttcfg("url")
    local user   =  rmqttcfg("user")
    local passwd =  rmqttcfg("passwd")

    if uri == "tcp://127.0.0.1:8883" then
        osal.DBG("local mqtt is set %s",uri);
        return
    end

    if not uri then
        error("uri is error")
    end

    if not is_function(connectfn) then
        error("connectfn is nil")
    end

    if not is_string(willtp) then
        error("willtp is nil")
    end

    if not is_string(willmsg) then
        error("willmsg is nil")
    end

    osal.DBG("mqtt start:%s %s %s",uri,user,passwd)
    local mac_str = aux_core.HexToStr(mac)

    local function _on_tcp_recv(fd,data)
        tcp_last = tcp_last..data

        while true do
            local v
            v, tcp_last = unpack_package(mqtt_cli,tcp_last)
            if not v then
                break
            end
            mqtt_cli:decode(v)
        end
    end

    local function _re_connect()

        osal.fork(function()
            dev_tcp_cli:reset()
            return -1
        end,3000)
    end

    local function _on_tcp_lost()
        pcallx(_re_connect)
    end

    local  function _on_recv_topic(topic,qos,payload)

    end

    local function _on_tcp_connect()
        mqtt_cli:connect(user,passwd,mac_str,180,willtp,willmsg)
    end

    osal.fork(function()
        dev_tcp_cli = lua_tcp.cli_new(uri,sessin_id)

        if not dev_tcp_cli then
            print("error ip --")
            return 10000
        end

        dev_tcp_cli:bind(_on_tcp_recv,_on_tcp_lost,_on_tcp_connect)

        mqtt_cli    =  mqtt.new(dev_tcp_cli,connectfn,_on_recv_topic)
        mqtt_cli:connect(user,passwd,mac_str,180,willtp,willmsg)
        return -1
    end,500)

    osal.fork(function()
        if mqtt_cli then
            mqtt_cli:ping()
        end
        return 0
    end,30000)
end


function namespace.localstart(connectfn,willtp,willmsg,mac,sessin_id)

    if mqtt_local_cli then
        print("mqtt is set")
        return
    end

    if not is_function(connectfn) then
        error("connectfn is nil")
    end

    if not is_string(willtp) then
        error("willtp is nil")
    end

    if not is_string(willmsg) then
        error("willmsg is nil")
    end

    local uri    =  "tcp://127.0.0.1:8883"
    local user   =  "zbgw01"
    local passwd =  "zbeacon123"

    osal.DBG("mqtt local start:%s %s %s",uri,user,passwd)
    
    local mac_str = aux_core.HexToStr(mac)

    local function _on_tcp_recv(fd,data)
        
        tcp_local_last = tcp_local_last..data

        while true do
            local v
            v, tcp_local_last = unpack_package(mqtt_local_cli,tcp_local_last)
            if not v then
                break
            end
            mqtt_local_cli:decode(v)
        end
    end

    local function _re_connect()

        osal.fork(function()
            dev_tcp_local_cli:reset()
            return -1
        end,3000)
    end

    local function _on_tcp_lost()
        pcallx(_re_connect)
    end

    local  function _on_recv_topic(topic,qos,payload)

    end

    local function _on_tcp_connect()
        mqtt_local_cli:connect(user,passwd,mac_str,180,willtp,willmsg)
    end

    osal.fork(function()
    
        dev_tcp_local_cli = lua_tcp.cli_new(uri,sessin_id)

        if not dev_tcp_local_cli then
            print("error ip --")
            return 10000
        end

        dev_tcp_local_cli:bind(_on_tcp_recv,_on_tcp_lost,_on_tcp_connect)
        mqtt_local_cli    =  mqtt.new(dev_tcp_local_cli,connectfn,_on_recv_topic)

        return -1
    end,50)

    osal.fork(function()
        if mqtt_local_cli then
            mqtt_local_cli:ping()
        end
        return 0
    end,30000)
end


return namespace

