local osal        = require("osal")
local zcl         = require("osal_zcl")
local aux_core    = require("aux_core")


local pcallx      = osal.pcall


--[[
    [ "temp"              ]  = 0x0007,
    [ "temp_1000"]           = 0xE000,
    [ "COLOR_CFG_TUYA"]      = 0xF00E,  onoff time
    [ "CHANGE_CFG_TUYA"]     = 0xF013,  change time
    [ "MODE_TUYA"]           = 0xF000,
    [ "SCENE_TUYA"]          = 0xF003
]]

local color = {}

local MOVE_TO_COLOR_TEMPERATURE     		= 0x0A
local SET_TUYA_TEMP                         = 0xE0
local SET_TUYA_MODE                         = 0xF0
local SET_TUYA_SCENE                        = 0xF1

-- onoff
local SET_TUYA_ONOFF_CHANGE                 = 0xFB
local SET_TUYA_CHANGE                       = 0xFD

--"night","read","work","leisure","jump","breath","ladder","rhythm"

color["rhythm"]  = "\x22\x33\x0F\x54\x54\x00\x00\x00\x00\x0A\x00\x54\x54\x00\x04\x00\x00\x1C\x00\x54\x54\x00\x0C\x00\x00\xE8\x00\x54\x54\x00\x00\x00\x00\x0A\x00"
color["ladder"]  = "\x22\x32\x00\xE4\x64\x00\x00\x00\x00\x0A\x00\xE4\x64\x00\x04\x00\x00\xF4\x00\xE4\x64\x00\x0C\x00\x00\xE8\x00\xE4\x64\x00\x04\x00\x00\xF4\x00"
color["breath"]  = "\x12\x31\x03\x46\x46\x00\x0C\x00\x00\xE8\x00\x46\x46\x00\x00\x00\x00\x0A\x00"
color["jump"]    = "\x12\x2C\x00\xE4\x64\x00\x00\x00\x00\x0A\x00\xE4\x64\x00\x0C\x00\x00\xE8\x00"
color["leisure"] = "\x0A\x03\x00\x0E\x0D\x00\x05\x00\x00\xF4\xF4"
color["work"]    = "\x0A\x02\x00\x0E\x0D\x00\x0F\x00\x00\xE8\xE8"
color["read"]    = "\x0A\x01\x00\x0E\x0D\x00\x0D\x00\x00\xE8\xF4"
color["night"]   = "\x0A\x00\x00\x0E\x0D\x00\x00\x00\x00\xC8\x00"

------------------------------------------------------------------------------------
local function _set(ackfn,mac,ep,cmd,code)
    return zcl.cmd(ackfn,mac,ep,0x0300,cmd,code)
end

local function _read(ackfn,mac,ep,list)
    
    local data,rssi =  zcl.read(mac,ep,0x0300,list)

    if(data == nil) then

        osal.ERR("read time out :%s ep:%d ",aux_core.HexToStr(mac),ep)
        return  false
    end

    zcl.readack_unpack(data,function(attrid,status,atrdata)
        
                                if(status == 0) then
                                    pcallx(ackfn,rssi,attrid,atrdata)
                                end
                            end)
    return true
end

-----------------------------------------------------------------------------
-- {ep = ep,temp = 0,nowtemp = 0,ontime =0 ,offtime = 0}

local Context = {}
Context.__index = Context


function Context:report(ep,control,cmd,cluster,data)

    if(self.ep ~= ep) then
        return false
    end

    if(control == 1) then
        return false
    end
    if cluster ~= 0x0300 then
        return false
    end
    if cmd ~= zcl.REPORT then
        return false
    end
    zcl.report_unpack(data,function(attrid,sw)
                            if(attrid == 0xE000) then
                                self.tytemp = string.unpack("<H",sw)
                            end
                            if(attrid == 0x0007) then
                                self.temp = string.unpack("<H",sw)
                            end

                            if(attrid == 0xF00E) then
                                local a,b,on,c,off = string.unpack("B B >H B >H",sw)
                                self.ontime  = on/1000
                                self.offtime = off/1000
                            end
                    end)
    return true
end

function Context:settime(ackfn,time)
    
    return _set(ackfn,self.mac,self.ep,SET_TUYA_ONOFF_CHANGE,string.pack("B B >H B >H",0,0,time*1000,0,time*1000))
end

function Context:scene(ackfn,scene)

    return _set(ackfn,self.mac,self.ep,SET_TUYA_SCENE,color[scene])
end

function Context:set(ackfn,temp)

    return _set(ackfn,self.mac,self.ep,MOVE_TO_COLOR_TEMPERATURE,string.pack("<H <H",temp,10))
end

function Context:tyset(ackfn,temp)

    return _set(ackfn,self.mac,self.ep,SET_TUYA_TEMP,string.pack("<H",temp))
end

function Context:gp_temp(gid,temp)
    
    zcl.group_cmd(gid,self.ep,0x0300,MOVE_TO_COLOR_TEMPERATURE,string.pack("<H <H",temp,8))
end

function Context:gp_tytemp(gid,temp)
    
    zcl.group_cmd(gid,self.ep,0x0300,SET_TUYA_TEMP,string.pack("<H",temp))
end

function Context:gp_settime(gid,time)
    
    zcl.group_cmd(gid,self.ep,0x0300,SET_TUYA_ONOFF_CHANGE,string.pack("B B >H B >H",0,0,time*1000,0,time*1000))
end

function Context:update(mac)

    return _read(function(rssi,attrid,atrdata)

                    if(attrid == 0x0007) then
                        self.temp      = string.unpack("<H",atrdata)
                    end

                    if(attrid == 0xF00E) then
                        local a,b,on,c,off = string.unpack("B B >H B >H",sw)
                        self.ontime  = on/1000
                        self.offtime = off/1000
                    end
                end,
                mac,self.ep,{0x0007,0xF00E})
end


function color.newtemp(mac,ep)

    if(ep == 0) then
        print("ep error!!!!!",ep)
        return nil
    end

    local obj = {mac= mac,ep = ep,tytemp = 0,temp = 143,ontime = 3,offtime = 3}

    setmetatable( obj, Context )

    return obj
end

return color
