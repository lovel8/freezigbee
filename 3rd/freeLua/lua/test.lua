
--local args = {...}

print(arg[1])
print(arg[2])
print(arg[3])

local l = string.pack("<H B",0x0102,0x80)

local n = string.unpack("<H","\x00\x01")

for i = 1,#l,1 do
	
	print("date",l:byte(i))
end

local t = {hello="\x12\x13\x14"}


print("hello :",t.hello:byte(2))
print("len :",#l,n)

local m ={}
m.a = 2
--m.__index = m

print(m.a)

local k = setmetatable({},m)

print(k.a)
