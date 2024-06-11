local namespace = {}

local zcl         = require("osal_zcl")
local osal        = require("osal")
local aux_core    = require("aux_core")

local pcallx      = osal.pcall


--{ep = ep,energy = 0,step = zcl.FINISH}

local Context = {}
Context.__index = Context

function Context:report(ep,control,cmd,cluster,data)

    if(self.ep ~= ep) then
        return false
    end

    if(control == 1) then
        return false
    end
    if cluster ~= 0x0702 then
        return false
    end
    if cmd ~= zcl.REPORT then
        return false
    end
    zcl.report_unpack(data,function(attrid,data)
                    
                    if(attrid == 0x0000) then
                        self.energy = string.unpack("<I",data)
                    end
                    end)
    return true
end


function Context:update(mac)

    local data,rssi =  zcl.read(mac,self.ep,0x0702,{0x0000})

    if(data == nil) then
        osal.ERR("read time out :%s ep:%d ",aux_core.HexToStr(mac),ep)
        return  false
    end

    zcl.readack_unpack(data,function(attrid,status,atrdata)
                         
                            if(status == 0) then
                                if(attrid == 0x0000) then
                                    self.energy = string.unpack("<I",atrdata)
                                end
                            end
                         end)    
    return true
 end

function namespace.new(mac,ep)

    if(ep == 0) then
        print("ep error!!!!!",ep)
        return nil
    end

    local obj = {mac = mac,ep = ep,energy = 0}

    setmetatable( obj, Context )

    return obj
end

return namespace

