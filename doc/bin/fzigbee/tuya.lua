local osal     = require "osal"
local aux_core = require "aux_core"
local zcl      = require "osal_zcl"
local rpc      = require "osal_rpc"
local bindtab  = require "bindtab"

local pcallx      = osal.pcall

local is_integer  = aux_core.IsInteger
local is_nil      = aux_core.IsNil
local is_string   = aux_core.IsString
local is_table    = aux_core.IsTable
local is_array    = aux_core.IsArray
local is_bool     = aux_core.IsBoolean

local is_function = aux_core.IsFunction
local str_to_hex  = aux_core.StrToHex
local hex_to_str  = aux_core.HexToStr

local b64_to_str  = osal.b64_encode
local b64_to_hex  = osal.b64_decode

local to_json     = osal.json_encode
local to_table    = osal.json_decode

local tuyadp = {}

--0xEF00   0x02

--[[
0x00  raw 
0x01  bool
0x02  value
0x03  string
0x04  enum
0x05  bitmap
]]

-- DPID  TYPE  LEN  DATA

local tuya_attr_list = {
    -- lux  pir
    { mfd = "_TZE200_3towulqd",tp = 0x02,   dpid = 4,   name = "BatteryPercentage",         },   -- divide by 10
    { mfd = "_TZE200_3towulqd",tp = 0x04,   dpid = 1,   name = "Alarm",         },
    { mfd = "_TZE200_3towulqd",tp = 0x02,   dpid = 12,  name = "Illuminance",         },
    { mfd = "_TZE200_3towulqd",tp = 0x04,   dpid = 10,  name = "zonetime",         },
    { mfd = "_TZE200_3towulqd",tp = 0x04,   dpid = 9,   name = "zonesen",         },
}


local function tuya_tab_2_name(mfd,dpid,dtype)
    local tb = nil

    osal.array_foreach(attr_list,function(tab)
        if mfd == tab.mfd  and dtype == tab.tp and dpid == tab.dpid then
            tb = tab
        end
    end)
    return tb
end

local function tuya_name_2_tab(mfd,name)
    local tb = nil

    osal.array_foreach(attr_list,function(tab)
        if name == tab.name  and mfd == tab.mfd then
            tb = tab
        end
    end)
    return tb
end

local function tuya_get_attr_val(tb,atrdata)

    local rp,code = nil,nil 

    if tb then

        if tb.tp == 1 then
            rp   =  tb.name
            code = string.unpack("B",atrdata)
        end

        if tb.tp  == 2 then
            rp   =  tb.name
            code = string.unpack(">I",atrdata)
        end

        if tb.tp  == 3 then
            rp   =  tb.name
            code = atrdata
        end

        if tb.tp  == 4 then
            rp   =  tb.name
            code = string.unpack("B",atrdata)
        end
    end

    return rp,code
end

local function tuya_report_val(mfd,data)

    local str           = data

    local sql,dpid,dtp,dlen= string.unpack(">H B B >H",str)
        
    str = string.sub(str,7)  -- 2 + 1+1

    return tuya_get_attr_val(tuya_tab_2_name(mfd,dpid,dtp),str)
end

function tuyadp.on_report(mac,ep,cluster,control,cmd,data)

    -- print("on report ----- :",cmd,cluster)
    if control ~= 1 then
        return nil
    end

    if cluster ~= 0xEF00 then
        return nil
    end

    if cmd ~= 0x02 then
        return nil
    end

    local mfd,mid   = zcl.get_dev_info(list[i])

    if mfd == nil then
         return nil
    end

    local name,code = tuya_report_val(mfd,data)

    if name then
        return {[name] = code}
    end
    return nil
end



return tuyadp
