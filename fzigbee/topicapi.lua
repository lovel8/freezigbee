local osal     = require "osal"
local aux_core = require "aux_core"
local zcl      = require "osal_zcl"
local mapi     = require "mqttapi"
local hmqtt    = require "ha_mqtt"
local bind     = require "bindtab"
local bndlock  = require "bndlock"
local tuyadp   = require "tuya"
local dname    = require "devname"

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

local topicapi = {}
local version  = "1.1.9"

local promitjoin_senssion = nil

local function _rpc_report(gmac,data)
    hmqtt.report("/rpc/" .. gmac,data)
end

local function _gw_online()
    hmqtt.push_retain("tele/".. hex_to_str(zcl.net_info()) .."/LWT","Online")
end


local function _sensor_push(api,data)

    if not is_string(api) then
        error("sensor api error")
        return
    end

    hmqtt.report("tele/".. hex_to_str(zcl.net_info()) .. api,to_json(data))
end

local function _promitjoin()

    if promitjoin_senssion then
        osal.awake(promitjoin_senssion)
    end

    promitjoin_senssion = osal.timecall(function()
        zcl.unallow_join()
        _sensor_push("/ZbPermitJoinReport", {ZbPermitJoin = 0})
    end,120*1000)
end

function topicapi.devleft(mac)

    local strmac = hex_to_str(mac)

    bind.devleft(strmac)
    
    _sensor_push("/leave",{Device = strmac})
    mapi.report("leave",{mac = strmac})
end

function topicapi.devinfo(mac,mfd,mid)

    local strmac = hex_to_str(mac)
    local dn,swn ,dmfd,dmid = dname.defname(strmac,mfd,mid)
                    dn,swn  = bind.name(strmac,dn,swn)

    _sensor_push("/join",{Device = strmac,mfd = dmfd,mid = dmid,devname = dn,switchname = swn})
    mapi.report("join",{mac = hex_to_str(mac),mfd = mfd,mid = mid})
end

function topicapi.devrejoin(mac,mfd,mid)

    local strmac = hex_to_str(mac)
    local dn,swn ,dmfd,dmid = dname.defname(strmac,mfd,mid)
                    dn,swn  = bind.name(strmac,dn,swn)

    _sensor_push("/rejoin",{Device = hex_to_str(mac),mfd = dmfd,mid = dmid,devname = dn,switchname = swn})
    mapi.report("rejoin",{mac = hex_to_str(mac),mfd = mfd,mid = mid})
end

function topicapi.net_ok(mac,channel)
    _sensor_push("/ready",{Device = hex_to_str(mac),channel = channel})
    mapi.report("ready",{mac = hex_to_str(mac),channel = channel})
end

function topicapi.on_report(mac,ep,cluster,rssi,control,menu,sql,cmd,data)

    local r = zcl.on_report(mac,ep,cluster,rssi,control,menu,sql,cmd,data)

    if r then
        return
    end
        -- time read 2000 - 2023
    if  control&1 == 0 and cmd == zcl.READ  and cluster  == 0x000a then
        zcl.readrsp(mac,ep,cluster,data .. string.pack("B B <I",0,zcl.UINT32,os.time()-725760000))
        return
    end
 
    mapi.report("report",{mac = hex_to_str(mac),ep = ep,rssi = rssi,cluster = cluster,control = control&1,cmd = cmd,payload = hex_to_str(data)})

    local report,n,d = mapi.on_report(mac,ep,cluster,control,cmd,data)

    if report then
        bind.on_bind(hex_to_str(mac),ep,n,d)
    end

    if not report then
        report,r = bndlock.on_report(mac,ep,cluster,control,cmd,data)
        if not report and r then
            return
        end
    end

    if report then
        _sensor_push("/report", {Device = hex_to_str(mac),Endpoint = ep,LinkQuality = rssi,report = report})
        return
    end

    report = tuyadp.on_report(mac,ep,cluster,control,cmd,data)

    if report then
         _sensor_push("/report", {Device = hex_to_str(mac),Endpoint = ep,LinkQuality = rssi,report = report})
        return
    end
    _sensor_push("/transmit",{Device = hex_to_str(mac),Endpoint = ep,LinkQuality = rssi,payload = {control = control&1,cluster = cluster,cmd = cmd,data = hex_to_str(data)}})  
end

local function _topic_ack(ctx,api,data)

    if not is_string(api) then
        error("sensor api error")
        return
    end

    hmqtt.ack(ctx,"stat/".. hex_to_str(zcl.net_info()) .. api,to_json(data))
end

local function _sub_topic_fn(ctx)

    local gmacstr    = hex_to_str(zcl.net_info())

    hmqtt.subscribe(ctx,"/rpc/" .. gmacstr,function(data)

        local packet = to_table(data)

        if not is_table(packet) then
            return
        end

        if not is_table(packet.extend) then
            return
        end

        if not is_string(packet.extend.sender) then
            return
        end

        mapi.handle({sendfn = function(data)
            _rpc_report(packet.extend.sender,to_json(data))
        end,
        extend = {sender = gmacstr}},packet)
    end)

    --[[Id]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/GwInfo",function(data)

        local cmd = to_table(data)

        if not cmd then
            return 
        end

        local gmac ,channel  = zcl.net_info()
        _topic_ack(ctx,"/GwInfoAck", {Id = cmd.Id,Device = hex_to_str(gmac),channel = channel,version = version})
    end)

    hmqtt.subscribe(ctx,"zbeacon/discovery",function(data)
        _gw_online()
    end)

    --[[Id,ZbPermitJoin:1]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/ZbPermitJoin",function(data)

        local cmd = to_table(data)

        if not cmd then
            return 
        end
        if not cmd.ZbPermitJoin then
            return
        end
        
        _topic_ack(ctx,"/ZbPermitJoinAck", {Id = cmd.Id,result = "ok"})

        if cmd.ZbPermitJoin == 0 then
            zcl.unallow_join()
        else
            zcl.allow_join()
            _promitjoin()
        end
        _sensor_push("/ZbPermitJoinReport", {ZbPermitJoin = cmd.ZbPermitJoin})
    end)

    --[[Id]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/ZbInfo",function(data)

        local cmd = to_table(data)

        if not cmd then
            print("data error")
            return 
        end
        
        if not (is_nil( cmd.Id ) or is_integer( cmd.Id ) or is_string( cmd.Id ) ) then
            print("id is nil")
            return
        end

        local list = osal.array_pack(zcl.all_dev())

        if 0 == #list then
            return
        end
 
        for i = 1, list.n ,1 do
            local mfd,mid = zcl.get_dev_info(list[i]) 
            local strmac  = hex_to_str(list[i])
            local dn,swn,dmfd,dmid = dname.defname(strmac,mfd,mid)
                            dn,swn = bind.name(strmac,dn,swn)

            _topic_ack(ctx,"/ZbInfoAck",{Id = cmd.Id,Device = strmac,mfd = dmfd,mid = dmid,devname = dn,switchname = swn})
        end
    end)

    --[[Device,Id]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/ZbLeave",function(data)
        local cmd = to_table(data)

        if not cmd then
            return 
        end

        if not is_string(cmd.Device) then
            return
        end

        zcl.del_dev(str_to_hex(cmd.Device))
        _topic_ack(ctx,"/ZbLeaveAck",{Id = cmd.Id,result = "ok"})
    end)

    --[[Id]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/Left",function(data)
        local cmd = to_table(data)

        if not cmd then
            return 
        end
        zcl.net_reset()
        _topic_ack(ctx,"/LeftAck",{Id = cmd.Id,result = "ok"})
    end)

    --[[Device,Endpoint,Id,Cmd ={}]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/ZbSend",function(data)

        local apicmd = to_table(data)

        if not is_string(apicmd.Device) then
            return
        end
        if not is_integer(apicmd.Endpoint) then
            return
        end
        if not is_table(apicmd.Cmd) then
            return
        end
        -- ackfn(control,cmd,data,rssi)
        local function _ackfn(control,cmd,data,rssi)
            if rssi then
                _topic_ack(ctx,"/ZbSendAck", {Id = apicmd.Id,LinkQuality = rssi,result = "ok"})
            else
                _topic_ack(ctx,"/ZbSendAck", {Id = apicmd.Id,result = "timeout"})
            end
        end

        local r = mapi.cmd(_ackfn,str_to_hex(apicmd.Device),apicmd.Endpoint,apicmd.Cmd)

        if not r then
            r = bndlock.unlock(_ackfn,str_to_hex(apicmd.Device),apicmd.Endpoint,apicmd.Cmd)
        end

        if not r then
            r = bind.devcfg(apicmd.Device,apicmd.Endpoint,apicmd.Cmd)
         end

        if not r then
            _topic_ack(ctx,"/ZbSendAck",{Id = apicmd.Id,result = "Invalid"})
        else
            _topic_ack(ctx,"/ZbSendAck", {Id = apicmd.Id,LinkQuality = 230,result = "ok"})
        end
    end)

    --[[Id]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/Bind",function(data)

        local cmd = to_table(data)

        if not is_integer(cmd.sceneid) then
            return
        end
        if not is_string(cmd.name) then
            return
        end
        
        if not bind.bind(cmd) then
            _topic_ack(ctx,"/BindAck", {Id = cmd.Id,result = "max index"})
            return
        else
            _topic_ack(ctx,"/BindAck", {Id = cmd.Id,result = "ok"})
        end
    end)

        --[[Id]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/BindInfo",function(data)

        local cmd = to_table(data)
        
        if not cmd then
            print("data error")
            return 
        end

        local function _ackfn(binfo)
            binfo.Id = cmd.Id
            _topic_ack(ctx,"/BindInfoAck", binfo)
        end
        bind.bindinfo(_ackfn)
    end)

    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/BindAction",function(data)

        local cmd = to_table(data)

        if not is_integer(cmd.sceneid) then
            return
        end

        if 500 > zcl.offset() then
            _topic_ack(ctx,"/BindActionAck",{Id = cmd.Id,result = "busy"})
            return
        end

       if bind.action(cmd.sceneid) then
            _topic_ack(ctx,"/BindActionAck",{Id = cmd.Id,result = "ok"})
       else
            _topic_ack(ctx,"/BindActionAck",{Id = cmd.Id,result = "Invalid"})
       end
    end)

    --[[Id]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/GroupSet",function(data)

        local cmd = to_table(data)

        if not is_integer(cmd.gpid) then
            return
        end

        if not is_string(cmd.name) then
            return
        end

        if bind.group(cmd) then
             _topic_ack(ctx,"/GroupSetAck", {Id = cmd.Id,result = "ok"})
        else
           _topic_ack(ctx,"/GroupSetAck", {Id = cmd.Id,result = "max index"}) 
        end
    end)

    --[[Id]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/GroupInfo",function(data)

        local cmd = to_table(data)

        if not cmd then
            print("data error")
            return 
        end

        print("grpup info ",cmd.Id)

        local function _ackfn(gpinfo)
            
            gpinfo.Id = cmd.Id
            _topic_ack(ctx,"/GroupInfoAck", gpinfo)
        end
        bind.groupinfo(_ackfn)
    end)

        --[[Id]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/GroupSceneSet",function(data)

        local cmd = to_table(data)

        if not is_table(cmd.info) then
            return
        end

        if bind.SceneSet(cmd) then
             _topic_ack(ctx,"/GroupSceneSetAck", {Id = cmd.Id,result = "ok"})
        else
           _topic_ack(ctx,"/GroupSceneSetAck", {Id = cmd.Id,result = "max index"}) 
        end
    end)

    --[[Device,Endpoint,Id,Info ={name = "Power"}]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/Info",function(data)

        local apicmd = to_table(data)

        if not is_string(apicmd.Device) then
            return
        end

        if not is_integer(apicmd.Endpoint) then
            return
        end

        if not is_table(apicmd.Info) then
            local info  = mapi.dev_attr(apicmd.Device,apicmd.Endpoint)
            local scene = bind.sceneinfo(apicmd.Device,apicmd.Endpoint)

            if scene then
             info = info or {}
             info.SceneList = scene
            end

            _topic_ack(ctx,"/InfoAck", {Id = apicmd.Id,Device = apicmd.Device,Endpoint = apicmd.Endpoint,result = info})
            return
        end

        if 500 > zcl.offset() then
            _topic_ack(ctx,"/InfoAck",{Id = apicmd.Id,result = "busy"})
            return
        end
        
        local function _ackfn(readdata)
            if readdata then
                _topic_ack(ctx,"/InfoAck", {Id = apicmd.Id,Device = apicmd.Device,Endpoint = apicmd.Endpoint,result = readdata})
            else
                _topic_ack(ctx,"/InfoAck", {Id = apicmd.Id,result = "timeout"})
            end
        end

        local r = mapi.info(_ackfn,str_to_hex(apicmd.Device),apicmd.Endpoint,apicmd.Info)

        if not r then
            _topic_ack(ctx,"/InfoAck",{Id = apicmd.Id,result = "Invalid"})
        end
    end)

    --[[Group,Endpoint,Id,Cmd ={}]]

    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/Gpcmd",function(data)

        local cmd = to_table(data)

        if not is_integer(cmd.Group) then
            return
        end

        if not is_table(cmd.Cmd) then
            return 
        end
        -- str_to_hex(cmd.Cmd.data)
        mapi.group(cmd.Group,cmd.Cmd)

        _topic_ack(ctx,"/GpcmdAck",{Id = cmd.Id,result = "ok"})
    end)
    
    --[[Id,Endpoint,Cmd ={}]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/Bdcmd",function(data)

        local cmd = to_table(data)

        if not is_integer(cmd.Endpoint) then
            return
        end

        if not is_table(cmd.Cmd) then
            return 
        end
        -- str_to_hex(cmd.Cmd.data)
        mapi.bdcmd(cmd.Endpoint,cmd.Cmd)
        _topic_ack(ctx,"/BdcmdAck",{Id = cmd.Id,result = "ok"})
    end)

    --[[Id,Endpoint,Cmd ={}]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/CGchannel",function(data)

        local cmd = to_table(data)

        if not is_table(cmd.channel) then
            return 
        end
        
        zcl.setchannel(cmd.channel)
        _topic_ack(ctx,"/CGchannelAck",{Id = cmd.Id,result = "ok"})
    end)

        --[[Id,Endpoint,Cmd ={}]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/ZbName",function(data)

        local cmd = to_table(data)

        if not is_string(cmd.Device) then
            return
        end
        
        bind.devname(cmd)

        _topic_ack(ctx,"/ZbNameAck",{Id = cmd.Id,result = "ok"})
    end)

    --[[Device,Endpoint,Id,Cmd ={control,cluster,cmd,data}]]
    hmqtt.subscribe(ctx,"cmnd/".. gmacstr .."/Cmd",function(data)

        local apicmd = to_table(data)

        if not is_string(apicmd.Device) then
            return
        end

        if not is_integer(apicmd.Endpoint) then
            return
        end

        if not is_table(apicmd.Cmd) then
            return 
        end

        -- ackfn(control,cmd,data,rssi)
        local function _ackfn(control,cmd,data,rssi)

            if rssi then
                _topic_ack(ctx,"/CmdAck",{Id = apicmd.Id,LinkQuality = rssi,ack = {control = control,cmd = cmd,data = hex_to_str(data)}})
            else
                _topic_ack(ctx,"/CmdAck",{Id = apicmd.Id,result = "timeout"})
            end
        end

        local r = zcl.send(_ackfn,str_to_hex(apicmd.Device),apicmd.Endpoint,apicmd.Cmd.cluster,apicmd.Cmd.control,0,apicmd.Cmd.cmd,str_to_hex(apicmd.Cmd.data))

        if not r then
            _topic_ack(ctx,"/CmdAck",{Id = apicmd.Id,result = "Invalid"})
        end
    end)
end

function topicapi.start(mac)

    hmqtt.start(function(flags,status,ctx)
        if status == 0  then
            print("mqtt connect ok!!!!")
            _sub_topic_fn(ctx)
            _gw_online()
        else
            print("mqtt connect error!!!!")
        end
    end,
    "tele/".. hex_to_str(zcl.net_info()) .."/LWT", "Offline", mac,0xF6768952)

    hmqtt.localstart(function(flags,status,ctx)
        if status == 0  then
            print("mqtt connect ok!!!!")
            osal.timecall(zcl.online,1000)
            _sub_topic_fn(ctx)
            _gw_online()
        else
            print("mqtt connect local error!!!!")
        end
    end,
    "tele/".. hex_to_str(zcl.net_info()) .."/LWT","Offline", mac,0xF6768943)
end

return topicapi

