
--local args = {...}
--package.path ="./lua/app/lib/?.lua"

local losal = require "osal"
local open  = losal.load_module("test")

open("123","456","789")

local alist = {11,22,33,44,55,66,77,88,99}

losal.array_foreach(alist,function(v) 
	print(v)
end)

losal.table_foreach(alist,function(k,v) 
	print(k,v)
end)


losal.start(function()


end)