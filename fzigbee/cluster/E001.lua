local osal        = require("osal")
local zcl         = require("osal_zcl")
local aux_core    = require("aux_core")

local pcallx      = osal.pcall

--[[

    [swtype]  = 0xD030
    [swstart] = 0xD010
]]
local cfg = {}

local function _write(ackfn,mac,ep,attrid,dtype,date)

    zcl.write(ackfn,mac,ep,0xE001,attrid,dtype,date)
end


local Context = {}
Context.__index = Context

function Context:report(ep,control,cmd,cluster,data)

    if(self.ep ~= ep) then
        return false
    end

    if(control == 1) then
        return false
    end
    if cluster ~= 0xE001 then
        return false
    end
    if cmd ~= zcl.REPORT then
        return false
    end
    zcl.report_unpack(data,function(attrid,sw)

                    if(attrid == 0xD030) then
                        self.swtype = string.unpack("B",sw)
                    end
                    if attrid == 0xD010 then
                        self.start   = string.unpack("B",atrdata)    
                    end
                    end)
    return true
end
-------------------------------------------------------------------------------
function Context:change(swtype)

    self.swtype = swtype
end

function Context:set(mac)

    return _write(nil,mac,self.ep,0xD030,zcl.ENUM8,string.pack("B",self.swtype))
end
---------------------------------------------------------------
function Context:start_set(onoff)

    self.start   = onoff
end

function Context:onoff_start(mac)

    return _write(nil,mac,self.ep,0xD010,zcl.ENUM8,string.pack("B",self.start))
end

--------------------------------------------------------------------------------
--[[
switch  start  set
]]
function cfg.new(mac,ep)

    if(ep == 0) then
        print("ep error!!!!!",ep)
        return nil
    end

    local obj = {mac = mac,ep = ep,swtype = 0,start = 2}

    setmetatable( obj, Context )

    return obj
end

return cfg
