local namespace = {}

local zcl         = require("osal_zcl")
local osal        = require("osal")
local aux_core    = require("aux_core")

local pcallx      = osal.pcall

--[[
    [ "RMS_VOLTAGE"            ] = 0x0505,
	[ "ZCL_ATTRID_RMS_CURRENT" ] = 0x0508,
	[ "ZCL_ATTRID_ACTIVE_POWER"             ] = 0x050B,
]]
--{ep = ep,voltage = 0,current = 0,power = 0}

local Context = {}
Context.__index = Context

function Context:report(ep,control,cmd,cluster,data)

    if(self.ep ~= ep) then
        return false
    end

    if(control == 1) then
        return false
    end
    if cluster ~= 0x0b04 then
        return false
    end
    if cmd ~= zcl.REPORT then
        return false
    end

    zcl.report_unpack(data,function(attrid,atrdata,dtype)
            --  v
            if(attrid == 0x0505) then
                self.voltage = string.unpack("<H",atrdata)
            end
                -- c
            if(attrid == 0x0508) then
                self.current = string.unpack("<H",atrdata)
            end
            --  p
            if(attrid == 0x050B) then
                self.power = string.unpack("<H",atrdata)
            end
        end)
    return true
end

function Context:unpackread(data)

    zcl.readack_unpack(data,function(attrid,status,atrdata)
        
        if status  ~= 0 then
            return
        end
        --v
        if(attrid == 0x0505) then
            self.voltage = string.unpack("<H",atrdata)
        end
        --c
        if(attrid == 0x0508) then
            self.current = string.unpack("<H",atrdata)
        end
        --p
        if(attrid == 0x050B) then
            self.power = string.unpack("<H",atrdata)
        end
    end)
end

function Context:update(ackfn)
    return zcl.read(ackfn,self.mac,self.ep,0x0b04,{0x0505,0x0508,0x050B})
end

function namespace.new(mac,ep)

    if(ep == 0) then
        print("ep error!!!!!",ep)
        return nil
    end

    local obj = {ep = ep,mac = mac,voltage = 0,current = 0,power = 0}

    setmetatable( obj, Context )

    return obj
end


return namespace

