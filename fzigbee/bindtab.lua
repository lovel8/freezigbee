local osal        = require "osal"
local aux_core    = require "aux_core"
local zcl         = require "osal_zcl"
local mapi        = require "mqttapi"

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

local bindapi     = {}
local bind_tab    = {}
local group_tab   = {}

local function _get_bind_index(sceneid)

    for i = 1, #bind_tab ,1 do
        if  bind_tab[i]  and  sceneid == bind_tab[i].sceneid  then
            return i
        end
	end

    for i = 1, #bind_tab ,1 do
        if  not bind_tab[i]  then
            return i
        end
    end
    return #bind_tab + 1
end

local function _bind_action(cmd)

    if cmd.Group and cmd.Cmd then

        mapi.group(cmd.Group,cmd.Cmd)
        return
    end

    if cmd.Device and cmd.Endpoint and cmd.Cmd then

        local function _ackfn(control,cmd,data,rssi)

            if rssi then
                print("action ok")
            else
                print("action time out")
            end
        end

        local r = mapi.cmd(_ackfn,str_to_hex(cmd.Device),cmd.Endpoint,cmd.Cmd)

        if not r then
            print("cmd is Invalid")
        end
    end
end

local function _bind_start_start(output)

    local i  = 1

    osal.fork(function() 
        local is = output[i]

        if not is then
        return -1
        end

        if 200 > zcl.offset() then
            return 10 * osal.random(10,20)
        end

        _bind_action(is)
        i  = i+1
        if i > #output then
            return -1
        end
        return 100 + 10 * osal.random(10,20)
    end,50)
end

local function _bind_action(mac,ep,name,code)
    
    osal.array_foreach(bind_tab,function(tab)

        local input = tab.input

        if input.Device == mac and input.Endpoint == ep then

        osal.table_foreach(input,function(k,v)

        if k == name and code == v and tab.output then
            _bind_start_start(tab.output)
        end
        end)
        end
    end)
end

function bindapi.on_bind(mac,ep,name,code)

    print("on bind",name,code)
    _bind_action(mac,ep,name,code)
end

function bindapi.set_tab(index,gpid,sceneid,name,input,output)

    local tout = nil
    local tin  = nil

    if is_string(output) then
        tout = to_table(output)
    end

    if is_string(input) then
        tin = to_table(input)
    end

    if  tout then
        bind_tab[index+1] = {sceneid = sceneid,name = name,input = tin,output = tout}
    end
end

function bindapi.bind(binfo)

    local output  = nil
    local input   = nil

    local index = _get_bind_index(binfo.sceneid)

    if index > 256 then
        return false
    end

    bind_tab[index] = nil

    if binfo.input then 
        input = to_json(binfo.input)
    end
    
    if binfo.output and 0 < #binfo.output then 
        output = to_json(binfo.output)
        bind_tab[index] = {sceneid = binfo.sceneid,
                            name = binfo.name,
                            input = binfo.input,
                            output = binfo.output}
    end
    zcl.bind_table(index-1,0,binfo.sceneid,binfo.name,input,output)
    return true
end

function bindapi.action(sceneid)

    local index = _get_bind_index(sceneid)

    if index > 256 then
        return false
    end
    local btab = bind_tab[index]

    if btab and btab.output and 0 < #btab.output then
        _bind_action(btab.output)
        return true
    end
    return false
end

function bindapi.bindinfo(acfn)
    
    for i = 1, #bind_tab ,1 do

        local binfo = bind_tab[i]

        if  binfo then
		    osal.pcall(acfn,{sceneid = binfo.sceneid,
                             name = binfo.name,
                             input = binfo.input,
                             output = binfo.output})
        end
	end
end

------------------------------------------------------------------------
local function _add_roup(ackfn,mac,ep,gpid)
    return zcl.cmd(ackfn,mac,ep,0x0004,0x00,string.pack("<H",gpid))
end

local function _del_roup(ackfn,mac,ep,gpid)
    return zcl.cmd(ackfn,mac,ep,0x0004,0x03,string.pack("<H",gpid))
end

local function _get_group_index(gpid)

    for i = 1, #group_tab ,1 do
        if  group_tab[i]  and  gpid == group_tab[i].gpid then
            return i
        end
	end

    for i = 1, #group_tab ,1 do
        if  not group_tab[i]  then
            return i
        end
    end

    return #group_tab + 1
end

local function _set_group_start(gpid,group,func)

    local g  = group
    local i  = 1
    local ie = 1

    osal.fork(function() 
        local ig = g[i]

        if not ig then
        return -1
        end

        if 300 > zcl.offset() then
            return 10 * osal.random(10,20)
        end

        local function _ackfn(control,cmd,data,rssi)
            if rssi then
                print("set group ok",ig.Device,ig.Endpoint[ie])
            else
                print("set group timeout",ig.Device,ig.Endpoint[ie])
            end
        end

        func(_ackfn,str_to_hex(ig.Device),ig.Endpoint[ie],gpid)

        ie = ie+1

        if ie > #ig.Endpoint then
            i  = i+1
            ie = 1
        end

        if i > #g then
            return -1
        end
        return 100 + 10 * osal.random(10,20)
    end,50)
end

function bindapi.set_group(index,gpid,name,info)

    if is_string(info) then
        group_tab[index+1] = {gpid = gpid,name = name,info = to_table(info)}
    end
end

function bindapi.group(gpinfo)

    local info  = nil
    local index = _get_group_index(gpinfo.gpid)

    print("group table",index)

    if index > 256 then
        return false
    end

    local gtab = group_tab[index]
    group_tab[index] = nil

    if is_table(gpinfo.info) and 0 < #gpinfo.info then
        info = to_json(gpinfo.info)
        group_tab[index] = {gpid = gpinfo.gpid,name = gpinfo.name,info = gpinfo.info}
        _set_group_start(gpinfo.gpid,gpinfo.info,_add_roup)
    else
        _set_group_start(gtab.gpid,gtab.info,_del_roup)
    end
    zcl.group_table(index-1,gpinfo.gpid,gpinfo.name,info)
    return true
end

function bindapi.groupinfo(acfn)

    for i = 1, #group_tab ,1 do

        local gpinfo = group_tab[i]

        if gpinfo then
		    osal.pcall(acfn,{gpid = gpinfo.gpid,name = gpinfo.name,info = gpinfo.info})
        end
	end
end

return bindapi
