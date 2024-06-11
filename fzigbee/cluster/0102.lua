local osal        = require("osal")
local zcl         = require("osal_zcl")
local aux_core    = require("aux_core")

local pcallx      = osal.pcall
--[[

    ZCL_CMD_UP_OPEN
    ZCL_CMD_DOWN_CLOSE
    ZCL_CMD_STOP
    ZCL_CMD_GO_TO_LIFT_PERCENTAGE

    [0x0000]  = state
    [0x0008]  = lift
    [0x0009]  = TILT
]]


local cover = {}

cover.UP_OPEN                                  = 0x00
cover.DOWN_CLOSE                               = 0x01
cover.STOP                                     = 0x02
cover.LIFT_PERCENTAGE				 	       = 0x05
cover.TILT_PERCENTAGE					       = 0x08

local function _set(ackfn,mac,ep,cmd,data)
    zcl.cmd(ackfn,mac,ep,0x0102,cmd,data)
end

-- return rssi,data

local function _read(ackfn,mac,ep)
    
    local list = {0x0000,0x0008}
    local data,rssi =  zcl.read(mac,ep,0x0102,list)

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

-- {ep = ep,state = 0,percent = 0}

local Context = {}
Context.__index = Context

function Context:report(ep,control,cmd,cluster,data)

    if(self.ep ~= ep) then
        return false
    end

    if(control == 1) then
        return false
    end

    if cluster ~= 0x0102 then
        return false
    end

    if cmd ~= zcl.REPORT then
        return false
    end

    zcl.report_unpack(data,function(attrid,atrdata)

        if(attrid == 0x0000) then
            self.state = string.unpack("B",atrdata)
        end
        if(attrid == 0x0008) then
            self.percent = string.unpack("B",atrdata)
        end
        end)
    return true
end

function Context:update(mac)
   return  _read(function(rssi,attrid,atrdata)
                if(attrid == 0x0000) then
                    self.state = string.unpack("B",atrdata)
                end
                if(attrid == 0x0008) then
                    self.percent = string.unpack("B",atrdata)
                end
                end,
                mac,self.ep)
end

function Context:set(ackfn,state)

    return _set(ackfn, self.mac,self.ep,state,nil)
end


function Context:start(ackfn,percent)
   return _set(ackfn, self.mac,self.ep,cover.LIFT_PERCENTAGE,percent)
end


function cover.new(mac,ep)

    if(ep == 0) then
        print("ep error!!!!!",ep)
        return nil
    end

    local obj = {mac = mac,ep = ep,state = 0,percent = 0}

    setmetatable( obj, Context )

    return obj
end
-------------------------------------------------------------------------


return cover




