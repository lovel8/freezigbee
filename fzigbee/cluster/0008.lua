

local osal        = require("osal")
local zcl         = require("osal_zcl")
local aux_core    = require("aux_core")

local pcallx      = osal.pcall
--[[
    [ "level"              ] = 0x0000,
    [ "level_1000"]          = 0xF000
]]

local MOVE_TO_LEVEL           =  0x00
local MOVE_TO_LEVEL_TY        =  0xF0

local level = {}

-- {ep = ep,level = 0}

local function _set(ackfn,mac,ep,cmd,data)
   return zcl.cmd(ackfn,mac,ep,0x0008,cmd,data)
end


local function _read(ackfn,mac,ep)
   return zcl.read(ackfn,mac,ep,0x0008,{0x0000,0xF000})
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
    if cluster ~= 0x0008 then
        return false
    end
    if cmd ~= zcl.REPORT then
        return false
    end

    zcl.report_unpack(data,function(attrid,sw)

            if(attrid == 0x0000) then
                self.level = string.unpack("B",sw)
            end

            if(attrid == 0xF000) then
                self.tylevel = string.unpack("<H",sw)
            end
        end)
    return true
end

function Context:unpackread(data)

    zcl.readack_unpack(data,function(attrid,status,atrdata)

        if status == 0 then

            if attrid == 0x0000  then
                self.level = string.unpack("B",atrdata)
            end

            if attrid == 0xF000  then
                self.tylevel = string.unpack("<H",atrdata)
            end
        end
    end)
end

function Context:update(ackfn)
    
    return _read(ackfn,self.mac,self.ep)
end

-------------------------------------------------------------------------------

function Context:set(ackfn,level)
    return _set(ackfn,self.mac,self.ep,MOVE_TO_LEVEL,string.pack("B <H",level,10))
end

function Context:tyset(ackfn,level)
    return _set(ackfn,self.mac,self.ep,MOVE_TO_LEVEL_TY,string.pack("<H",level))
end

function Context:gp_set(gid,level)
    zcl.group_cmd(gid,self.ep,0x0008,MOVE_TO_LEVEL,string.pack("B <H",level,10))
end

function Context:gp_tyset(gid,level)
    zcl.group_cmd(gid,self.ep,0x0008,MOVE_TO_LEVEL_TY,string.pack("<H",level))
end

function level.new(mac,ep)

    if(ep == 0) then
        print("ep error!!!!!",ep)
        return nil
    end

    local obj = {mac = mac,ep = ep,level = 0,tylevel=0}

    setmetatable( obj, Context )

    return obj
end

return level