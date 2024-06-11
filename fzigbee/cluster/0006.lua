
local osal        = require("osal")
local zcl         = require("osal_zcl")
local aux_core    = require("aux_core")

local pcallx      = osal.pcall
--[[
    [ "OnOff"              ] = 0x0000,
	[ "GlobalSceneControl" ] = 0x4000,
	[ "OnTime"             ] = 0x4001,
	[ "OffWaitTime"        ] = 0x4002,
    [ "StartUpOnOff"       ] = 0x4003
    [lock ]                  = 0x8000
    [START_UP_ONOFF]         = 0x8002
]]

--[[
    ackfn(data,rssi)
]]
local onoff = {}


local function _set(ackfn,mac,ep,cmd,data)

    return zcl.cmd(ackfn,mac,ep,0x0006,cmd,data)
end

local function _write(ackfn,mac,ep,attrid,dtype,date)

    return zcl.write(ackfn,mac,ep,0x0006,attrid,dtype,date)
end

local function _read(ackfn,mac,ep,attrid)
 
    return zcl.read(ackfn,mac,ep,0x0006,attrid)
end

-----------------------------------------------------------------------------
-- {ep = ep,onoff = 0}

local Context = {}
Context.__index = Context


--------------------------------------------------------------------
--[[
    ackfn(attrid,bool)
]]
function Context:report(ep,control,cmd,cluster,data)

    if(self.ep ~= ep) then
        return false
    end

    if(control == 1) then
        return false
    end
    if cluster ~= 0x0006 then
        return false
    end
    if cmd ~= zcl.REPORT then
        return false
    end

    zcl.report_unpack(data,function(attrid,atrdata)

            if attrid == 0x0000  then
                self.onoff = string.unpack("B",atrdata)
            end
            if attrid == 0x8000 then
                self.lock = string.unpack("B",atrdata)   
            end

            if attrid == 0x8002 then
                self.start = string.unpack("B",atrdata)
            end

            if attrid == 0x4001 then
                self.onofftime = string.unpack("<H",atrdata)
            end
        end)
    return true
end

function Context:unpackread(data)
    
    zcl.readack_unpack(data,function(attrid,status,atrdata)

        if status == 0 then
            if attrid == 0x0000  then
                self.onoff = string.unpack("B",atrdata)
            end
            if attrid == 0x8000 then
                self.lock = string.unpack("B",atrdata)   
            end

            if attrid == 0x8002 then
                self.start = string.unpack("B",atrdata)
            end

            if attrid == 0x4001 then
                self.onofftime = string.unpack("<H",atrdata)
            end
        end
    end)
end
-- ackfn(attrid ,data)
function Context:update(ackfn)
    _read(ackfn,self.mac,self.ep,{0x0000,0x8000,0x8002,0x4001})
end
--------------------------------------------------------------

function Context:group(gid,onoff)

    pcallx(zcl.group_cmd,gid,self.ep,0x0006,onoff,nil)
end

function Context:set(ackfn,onoff)

     _set(ackfn,self.mac,self.ep,onoff,nil)
end

function Context:allset(ackfn,onoff)

    _set(ackfn,self.mac,0xff,onoff,nil)
end

--100ms
function Context:delay(ackfn,t)

    _set(ackfn,self.mac,self.ep,0x42,string.pack("<B H H",0,t,t))
end
--point switch s
function Context:psw(ackfn,t)

    _set(ackfn,self.mac,self.ep,0xf0,string.pack("<I",t))
end

function Context:lock_set(ackfn,lock)

    _write(ackfn,self.mac,self.ep,0x8000,zcl.BOOLEAN,string.pack("B",lock))
end

function Context:start_set(ackfn,start)

    _write(ackfn,self.mac,self.ep,0x8002,zcl.ENUM8,string.pack("B",start))
end

function Context:black_light(ackfn,onoff)

    _write(ackfn,self.mac,self.ep,0x8001,zcl.ENUM8,string.pack("B",onoff))
end

--[[
    plug   box  start set 
]]
function onoff.new(mac,ep)

    local obj = {mac = mac,ep = ep ,onoff = 0,lock = 0,start = 0}

    setmetatable( obj, Context )

    return obj
end
----------------------------------------------------------------


return onoff