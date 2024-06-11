local zone = {}

--[[
local attr_map = {

	[ "ZoneState"  ] = 0x0000,
	[ "ZoneType"   ] = 0x0001,
	[ "ZoneStatus" ] = 0x0002
}

[Standard CIE]   = 0x0000
[Motion sensor]  = 0x000d
[Contact switch] = 0x0015
[Fire sensor]    = 0x0028
[Water sensor]   = 0x002a
[Gas sensor]     = 0x002b
[Personal emergency device] = 0x002c
[Vibration/Movement sensor] = 0x002d
[Remote Control]            = 0x010f
[Key fob]                   = 0x0115
[Keypad]                    = 0x021d
[Standard Warning Device ]  = 0x0225
]]
zone.alarm1       = 0x0001
zone.alarm2       = 0x0002
zone.tamper       = 0x0004
zone.battery      = 0x0008
zone.supervision_reports = 0x0010
zone.restore_reports     = 0x0020
zone.Trouble             = 0x0040
zone.AC_mains            = 0x0080
zone.Test                = 0x0100
zone.Battery_Defect      = 0x0200


local zcl         = require("osal_zcl")
local osal        = require("osal")
local aux_core    = require("aux_core")

local pcallx      = osal.pcall

-- return type

local function _type(ackfn,mac,ep)

    local data rssi=  zcl.read(mac,ep,0x0500,{0x0001})

    if(data == nil) then
        osal.DBG("read zone type time out :%s ep:%d",aux_core.HexToStr(mac),ep)
        return false
    end

    zcl.readack_unpack(data,function(attrid,status,atrdata)
        if(status == 0) then
            pcallx(ackfn,string.unpack("<H",atrdata))
        end
    end)
    return true
end

---  status exstatus zoneid delay

function zone.change(ackfn,cid,control,cmd,data)

    if(cid ~= 0x0500) then
        return false
    end

    if(control ~= 1) then
        return false
    end

    if(cmd ~= 0) then
        return false
    end
    local status = string.unpack("<H B B <H",atrdata)

    pcallx(ackfn,status)

    return true
end


local Context = {}
Context.__index = Context

function Context:gettype(mac)
    return _type(function(type)
                    self.type = type
                end,mac,self.ep)
end

function zone.new(ep)
    if(ep == 0) then
        print("ep error!!!!!",ep)
        return nil
    end

    local obj = {ep = ep,dtype = 0}

    setmetatable( obj, Context )

    return obj
end

return zone