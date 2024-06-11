
local osal        = require("osal")
local zcl         = require("osal_zcl")
local aux_core    = require("aux_core")

local pcallx      = osal.pcall

local GROUP_ADD_GROUP            = 0x00
local GROUP_REMOVE_GROUP         = 0x03


local group = {}


function group.add(mac,ep,gid)

    zcl.cmd(function(control,cmd,data,rssi)
        
        if rssi == nil then

            print("add error")
            return
        end
    end,mac,ep,0x0004,GROUP_ADD_GROUP,string.pack("<H",gid))
end


function group.remove(mac,ep,gid)

    zcl.cmd(function(control,cmd,data,rssi)
        
        if rssi == nil then

            print("remove error")
            return
        end
    end,mac,ep,0x0004,GROUP_REMOVE_GROUP,string.pack("<H",gid))
end

return group







