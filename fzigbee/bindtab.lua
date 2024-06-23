local osal     = require "osal"
local aux_core = require "aux_core"
local zcl      = require "osal_zcl"

local pcallx      = osal.pcall

local is_integer  = aux_core.IsInteger
local is_nil      = aux_core.IsNil
local is_string   = aux_core.IsString
local is_table    = aux_core.IsTable
local is_array    = aux_core.IsArray

local is_function = aux_core.IsFunction
local str_to_hex  = aux_core.StrToHex
local hex_to_str  = aux_core.HexToStr
local to_json     = osal.json_encode
local to_table    = osal.json_decode


local bind_tab = {
    [1] = {input = {Device = "f14c006f6338c1a4",Endpoint = 1,name = "Alarm",data = 1}
         ,output = {Device = "3fc11f19cf38c1a4",Endpoint = 1,Cmd = {TTS_Girl = "C4E3BAC35B7035305DBFAACABCD0B4B4FAC2EBB0C95B7035305DD3EFD2F4C1AAB6AF5B7035305DC8C3C9FABBEEB8FCBCD3D6C7C4DC"}}},
    
    [2] = {input = {Device = "f14c006f6338c1a4",Endpoint = 1,name = "Alarm",data = 0}
    ,output = {Device = "3fc11f19cf38c1a4",Endpoint = 1,Cmd = {TTS_Girl = "BFAACABCB9A4D7F7B0C95B7035305DBCD3D3CD"}}},
}


local bindapi = {}

local function bind_action(acfn,output)

    local function _ackfn(control,cmd,data,rssi)
        if rssi then
            print("action ok")
        else
            print("action time out")
        end
    end

    local r = acfn(_ackfn,str_to_hex(output.Device),output.Endpoint,output.Cmd)

    if not r then
        print("cmd is Invalid")
    end
end

function bindapi.on_bind(acfn,mac,ep,name,code)

    osal.array_foreach(bind_tab,function(tab)
        local input = tab.input

        if input.Device == mac and input.Endpoint == ep  and input.name == name and input.data == code then

            osal.timecall(function()
                bind_action(acfn,tab.output)
            end,10)
        end
    end)
end

return bindapi
