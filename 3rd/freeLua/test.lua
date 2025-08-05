

package.path ="./lua/app/lib/?.lua"

local coap= require "osal_coap"
local mqtt= require "osal_mqtt"

local arg = {...}
print(arg[1])
print(arg[2])
print(arg[3])

local l = string.pack("<H B",0x0102,0x80)

local str = "\x00\x01\x02\x03"
local stri = "helloworld"

local n = string.unpack("<H","\x00\x01")

print("str :",string.unpack(">H","\x00\x01\x02\x03",2))

print("str :",stri:sub(2,5))

for i = 1,#l,1 do
	
	print("date",l:byte(i))
end

local t = {hello="\x12\x13\x14"}


print("hello :",t.hello:byte(2))
print("len :",#l,n)

local m ={}
m.a = 2
m.__index = m

print(m.a)
local k = setmetatable({},m)

print(k.a)
--[[
osal.timecall(function()
	print("tim out lua")
end，2000)
]]
local tab = {1,2,3,4,5}

local pdu = {
	V = 1,
	T = 3,
	C = 0,
	ID = 3250,
	token = "012345678",
	opt = {
		[11] = "helloword",
		[12] = "1234567"
	},
	payload = "1111111111111111"
}

local coap_data = coap.encode(pdu)

print("coap encode :",#coap_data)

local coap_pdu = coap.decode(coap_data)

for k,v in pairs(coap_pdu)
do
	print(k,v)
end

print("---------------------")
function p_string()
	local str_py = {}
	for i=1 ,5,1 do
		table.insert(str_py,"0123456789")
	end
	return table.concat(str_py)
end

local mqtt_str = mqtt.encode(1,1,0,0,p_string())

print("mqtt",#mqtt_str,mqtt.decode(mqtt_str))
--table.concat(tab,"")
--print(tab:concat(""))
-- print(string.pack(">B",tab))


