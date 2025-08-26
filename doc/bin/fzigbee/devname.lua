local osal        = require "osal"
local aux_core    = require "aux_core"
local zcl         = require "osal_zcl"

local pcallx      = osal.pcall
local is_integer  = aux_core.IsInteger
local is_nil      = aux_core.IsNil
local is_string   = aux_core.IsString
local is_table    = aux_core.IsTable
local is_array    = aux_core.IsArray
local is_empty_table = aux_core.IsemptyTable

local is_function = aux_core.IsFunction
local str_to_hex  = aux_core.StrToHex
local hex_to_str  = aux_core.HexToStr
local to_json     = osal.json_encode
local to_table    = osal.json_decode

local devname     = {}
local devdefname  = {
        {mid = "TS011F",mfd = nil,devname = "Zigbee计量插座",switchname = {""}},
        {mid = "TS130F",mfd = nil,devname = "Zigbee窗帘控制器",switchname ={""}},
        {mid = "TS000F",mfd = nil,devname = "Zigbee计量通断器",switchname ={""}},
        {mid = "TS0501B",mfd = nil,devname = "Zigbee单色调光灯",switchname ={""}},
        {mid = "TS0502B",mfd = nil,devname = "Zigbee双色调光灯",switchname ={""}},
        {mid = "TS0505B",mfd = nil,devname = "Zigbee五色调光灯",switchname ={""}},
        {mid = "TS0004",mfd = nil,devname = "Zigbee4路零火开关",switchname ={"开关1","开关2","开关3","开关4"}},
        {mid = "TS0003",mfd = nil,devname = "Zigbee3路零火开关",switchname ={"开关1","开关2","开关3"}},
        {mid = "TS0002",mfd = nil,devname = "Zigbee2路零火开关",switchname ={"开关1","开关2"}},
        {mid = "TS0001",mfd = nil,devname = "Zigbee1路零火开关",switchname ={"开关1"}},
        {mid = "TS0011",mfd = nil,devname = "Zigbee1路单火开关",switchname ={"开关1"}},
        {mid = "TS0012",mfd = nil,devname = "Zigbee2路单火开关",switchname ={"开关1","开关2"}},
        {mid = "TS0013",mfd = nil,devname = "Zigbee3路单火开关",switchname ={"开关1","开关2","开关3"}},
        {mid = "TS0014",mfd = nil,devname = "Zigbee4路单火开关",switchname ={"开关1","开关2","开关3","开关4"}},
        {mid = "TS0721",mfd = nil,devname = "Zigbee1路复合开关",switchname ={"开关1"}},
        {mid = "TS0722",mfd = nil,devname = "Zigbee2路复合开关",switchname ={"开关1","开关2"}},
        {mid = "TS0723",mfd = nil,devname = "Zigbee3路复合开关",switchname ={"开关1","开关2","开关3"}},
        {mid = "TS0724",mfd = nil,devname = "Zigbee4路复合开关",switchname ={"开关1","开关2","开关3","开关4"}},
        {mid = "TS0726",mfd = nil,devname = "Zigbee6路复合开关",switchname ={"开关1","开关2","开关3","开关4"}},
        {mid = "DS01",  mfd = nil,devname = "Zigbee门磁传感器",switchname ={""}},
        {mid = "TS0203",mfd = nil,devname = "Zigbee门磁传感器",switchname ={""}},
        {mid = "TH01",  mfd = nil,devname = "Zigbee温湿度传感器",switchname ={""}},
        {mid = "TS0201",mfd = nil,devname = "Zigbee温湿度传感器",switchname ={""}},
        {mid = "MS01",  mfd = nil,devname = "Zigbee PIR传感器",switchname ={""}},
        {mid = "TS0202",mfd = nil,devname = "Zigbee PIR传感器",switchname ={""}},
        {mid = "WB01",  mfd = nil,devname = "Zigbee 水浸传感器",switchname ={""}},
        {mid = "TS0207",mfd = nil,devname = "Zigbee 水浸传感器",switchname ={""}},
        {mid = "TS0041",mfd = nil,devname = "Zigbee 无线按钮",switchname ={""}},
        {mid = "TS0207",mfd = "_TZ3000_nkkl7uzv",devname = "Zigbee 中继器",switchname ={""}},
        {mid = "TS000F",mfd = "_TZ3000_m8f3z8ju",devname = "Zigbee二路计量通断器",switchname ={"开关1","开关2"}},
        {mid = "TS0001",mfd = "_TZ3000_skueekg3",devname = "Zigbee1路通断器",switchname ={"开关1"}},
        {mid = "TS0002",mfd = "_TZ3000_ruxexjfz",devname = "Zigbee2路通断器",switchname ={"开关1","开关2"}},
        {mid = "TS0003",mfd = "_TZ3000_nnwehhst",devname = "Zigbee3路通断器",switchname ={"开关1","开关2","开关3"}},
        {mid = "TS0004",mfd = "_TZ3000_hi90yb3t",devname = "Zigbee4路通断器",switchname ={"开关1","开关2","开关3","开关4"}},
}

function devname.defname(strmac,mfd,mid)

    local dname  = "未知设备"
    local swname = {""}

    osal.array_foreach(devdefname,function(tab)

        if mid == tab.mid and  not tab.mfd then
            dname   = tab.devname
            swname  = tab.switchname
        end

        if mfd == tab.mfd  and mid == tab.mid then
            dname   = tab.devname
            swname  = tab.switchname
        end
    end)

    return dname,swname,mfd,mid
end

return devname
