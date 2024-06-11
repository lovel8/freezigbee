local osal        = require("osal")
local zcl         = require("osal_zcl")
local aux_core    = require("aux_core")

local str_to_hex  = aux_core.StrToHex
local hex_to_str  = aux_core.HexToStr
local pcallx      = osal.pcall
local b64_to_str  = osal.b64_encode
local b64_to_hex  = osal.b64_decode
--[[
0xFB point timer
[point timer] = 0xD003
[onoff scene] = 0xD020
]]

local ptime = {}

local function _set(ackfn,mac,ep,cmd,data)

    zcl.cmd(ackfn,mac,ep,0xe000,cmd,data)
end

local function _write(ackfn,mac,ep,attrid,dtype,date)

    zcl.write(ackfn,mac,ep,0xe000,attrid,dtype,date)
end

local function _read(ackfn,mac,ep,attrid)
    
    local data,rssi =  pcallx(zcl.read,mac,ep,0xe000,attrid)

    if(data == nil) then

    osal.ERR("read time out :%s ep:%d ",aux_core.HexToStr(mac),ep)
    return false
    end

    zcl.readack_unpack(data,function(attrid,status,atrdata)

                        if(status == 0) then
                            pcallx(ackfn,rssi,attrid,atrdata)
                        end
                        end)
    return true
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
    if cluster ~= 0xE000 then
        return false
    end
    if cmd ~= zcl.REPORT then
        return false
    end
    zcl.report_unpack(data,function(attrid,sw)
                    if attrid == 0xD003 then
                        local a,b  = string.unpack("B >H",b64_to_hex(atrdata))
                        self.ptime = b
                    end
                    end)
    return true
end

function Context:update(mac)
    return  _read(function(rssi,attrid,atrdata)

            if attrid == 0xD003 then
                local a,b  = string.unpack("B >H",b64_to_hex(atrdata))
                self.ptime = b
            end
         end,
         mac,self.ep,{0xD003})
end
-------------------------------------------------------------------------------

function Context:set(ackfn,ptime)

    local hex = string.pack("B >H",1,ptime)

    print("hex :",hex_to_str(hex))

    return _set(ackfn,self.mac,self.ep,0xfb,b64_to_str(hex))
end

function ptime.new(mac,ep)
    
    local obj = {mac = mac,ep = ep,ptime = 0}

    setmetatable( obj, Context )

    return obj
end

return ptime


