
local osal        = require("osal")
local zcl         = require("osal_zcl")
local mapi        = require("mqttapi")

local namespace = {}
--battery 0x0001  attr 0x0021
  
--{ep = ep,battery = 0}

local Context = {}
Context.__index = Context


function Context:report(ep,control,cmd,cluster,data)

    if(self.ep ~= ep) then
        return false
    end

    local payload = mapi.on_report(cluster,control,cmd,data)

    if payload.BatteryPercentage then

        self.battery = payload.BatteryPercentage
    end

    return true
end

function namespace.new(mac,ep)

    if(ep == 0) then
        print("ep error!!!!!",ep)
        return nil
    end

    local obj = {ep = ep,mac = mac,battery = 200}

    setmetatable( obj, Context )

    return obj
end


return namespace
