package.path ="./lualib/?.lua"

local osal     = require "osal"
local aux_core = require "aux_core"
local lua_tcp  = require("osal_tcp") 
local rpc      = require("osal_rpc") 

osal.start(function()

    local cli = lua_tcp.cli_new("tcp://127.0.0.1:12345")


    if(cli~=nil) then
        
        cli:bind(function(fd,data)
            print("-----msg recv",data)
            end,function()
            print("-----cli net")
            
                lua_tcp.cli_free(cli)
                --cli:reset()
         end)
    end
end)