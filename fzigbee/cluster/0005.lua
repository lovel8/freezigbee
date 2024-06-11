local osal        = require("osal")
local zcl         = require("osal_zcl")
local aux_core    = require("aux_core")

local scene = {}

local STORE_SCENE                        = 0x04
local RECALL_SCENE                       = 0x05

function scene.store(gid,sid)

    zcl.group_cmd(gid,0xff,0x0005,STORE_SCENE,string.pack("B",sid))
end

function scene.recall(gid,sid)

    zcl.group_cmd(gid,0xff,0x0005,RECALL_SCENE,string.pack("B",sid))
end

return scene
