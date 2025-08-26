local osal        = require "osal"
local aux_core    = require "aux_core"
local zcl         = require "osal_zcl"
local mapi        = require "mqttapi"

local pcallx      = osal.pcall
local is_integer  = aux_core.IsInteger
local is_nil      = aux_core.IsNil
local is_string   = aux_core.IsString
local is_table    = aux_core.IsTable
local is_array    = aux_core.IsArray
local is_empty_table = aux_core.IsemptyTable

local is_function = aux_core.IsFunction
local str_to_hex  = aux_core.StrToHex
local hex_to_str  = aux_core.HexToStr
local to_json     = osal.json_encode
local to_table    = osal.json_decode

local bindapi     = {}
local bind_tab    = {}
local group_tab   = {}

local function _get_bind_local_index()

    for i = 1, #bind_tab ,1 do
        if  not bind_tab[i]  then
            return i
        end
    end
    return #bind_tab + 1
end

local function _get_bind_scene_index(sceneid)

    for i = 1, #bind_tab ,1 do

        local st = bind_tab[i]

        if st and st.scene and st.scene.sceneid == sceneid then
            return i
        end
	end
    return _get_bind_local_index()
end

local function _get_group_index(gpid)
 
    for i = 1, #bind_tab ,1 do

        local gt = bind_tab[i]

        if  gt and gt.group and gpid == gt.group.gpid then
            return i
        end
	end
    return _get_bind_local_index()
end

local function _get_group_scene_index(gpid,sceneid)

    for i = 1, #bind_tab ,1 do

         local gst = bind_tab[i]

        if  gst and gst.gpscene and gpid == gst.gpscene.gpid and  gpid == gst.gpscene.sceneid then
            return i
        end
	end

    return _get_bind_local_index()
end

local function _get_device_index(strmac)

    for i = 1, #bind_tab ,1 do

         local gst = bind_tab[i]

        if  gst and gst.device and gst.device.mac == strmac then
            return i
        end
	end

    return _get_bind_local_index()
end

------------------------------------------------------------------------------
local function _bind_action(cmd)

    if cmd.Group and cmd.Cmd then
        mapi.group(cmd.Group,cmd.Cmd)
        return
    end

    if cmd.Device and cmd.Endpoint and cmd.Cmd then

        local function _ackfn(control,cmd,data,rssi)

            if rssi then
                print("action ok")
            else
                print("action time out")
            end
        end

        local r = mapi.cmd(_ackfn,str_to_hex(cmd.Device),cmd.Endpoint,cmd.Cmd)

        if not r then
            print("cmd is Invalid")
        end
    end
end

local function _bind_power_action(cmd)

    if cmd.Device  and cmd.Cmd  and cmd.Cmd.TYDimmer then
    
        local dcmd = cmd.Cmd

        if  dcmd.Power  and dcmd.TYDimmer then

            if dcmd.Power == 0 then
                cmd.Cmd = {Power = 0}
                _bind_action(cmd)
            else
                cmd.Cmd = {TYDimmer = dcmd.TYDimmer}
                _bind_action(cmd)

                osal.timecall(function()
                        cmd.Cmd = {tycolorTemperatureMireds = dcmd.tycolorTemperatureMireds}
                        _bind_action(cmd)
                    end,1000)
            end
            return true
        end
    end
    return false
end

local function _bind_start_start(scene)

    local i  = 1
    local j  = 1
    local n  = 1

    if not scene[n] then

        return
    end

    osal.fork(function() 
        local is  = nil
        local output     = scene[n].output
        local groupscene = scene[n].groupscene

        if 100 > zcl.offset() then
            return 5 * osal.random(10,20)
        end

        if not is_string(output) then
            is = output[i]
            i  = i+1
        end

        if not is  and  not is_string(groupscene) then
            is = groupscene[j]
            j = j + 1
        end

        if not is then
            n = n + 1
            i = 1
            j = 1
        end

        if not scene[n] then
             return -1
        end

        if not is then
            return 30
        end

        if _bind_power_action(is) then

            return 50 + 5 * osal.random(10,20)
        end
        
        _bind_action(is)

        return 50 + 5 * osal.random(10,20)
    end,50)
end


local function _get_bind_scene_table(sceneid)
    local index = _get_bind_scene_index(sceneid)

    local btab = bind_tab[index].scene

    if btab then
        return {output = btab.output,groupscene = btab.groupscene}
    end
    return nil
end

local function _bind_scenecall(strmac,ep)

    local index = _get_device_index(strmac)

    if not bind_tab[index]  then
        return 
    end

    local dtab = bind_tab[index].device

    if not dtab then
        return 
    end

    if not dtab.scenelist then
        return
    end

     if not dtab.scenelist[ep] then
        return
    end

    local scene = {}

    osal.array_foreach(dtab.scenelist[ep],function(s)
        if  s then
            table.insert(scene,_get_bind_scene_table(s))
        end
    end)

    _bind_start_start(scene)
end

local function _on_bind_action(strmac,ep,name,code)

    osal.array_foreach(bind_tab,function(tab)

        if not tab.scene then
            return
        end
        
        local bs = tab.scene
 
        if bs then

        local input = bs.input
        
      --  print("NAME ",name,code,input.Device,strmac)

        if input.Device == strmac and input.Endpoint == ep then

        osal.table_foreach(input.Cmd,function(k,v)
            if k == name and code == v then
        
                _bind_start_start({[1] = {output = bs.output,groupscene = bs.groupscene}})
            end
            end)
        end
        end
    end)
end

function bindapi.on_bind(strmac,ep,name,code)

    print("on bind",name,code)

    if name == "Button" and code == 0 then
        _bind_scenecall(strmac,ep)
    end

    _on_bind_action(strmac,ep,name,code)
end

function bindapi.set_tab(index,info)

    local tout = nil

    print("set tab :",info)

    if  info then
        bind_tab[index+1] = to_table(info)
    end
end

function bindapi.bind(binfo)

    local info  = nil
    local index = _get_bind_scene_index(binfo.sceneid)

    if index > 512 then
        return false
    end

    bind_tab[index] = nil

    if is_empty_table(binfo.output) and is_empty_table(binfo.groupscene) then
    
    else
        bind_tab[index] = { scene = {
                            groupscene = binfo.groupscene,
                            sceneid    = binfo.sceneid,
                            name       = binfo.name,
                            input      = binfo.input,
                            output     = binfo.output
                        }}

        if is_empty_table(binfo.output) then
            bind_tab[index].scene.output    = "nil jsonarray"
        end
        if is_empty_table(binfo.groupscene) then
            bind_tab[index].scene.groupscene = "nil jsonarray"
        end
        info = to_json(bind_tab[index])
    end

    zcl.db_bind(index-1,info)
    return true
end

function bindapi.action(sceneid)

    local index = _get_bind_scene_index(sceneid)

    if index > 512 then
        return false
    end
    local btab = bind_tab[index].scene

   -- print("action sceneid",btab.sceneid)
    if btab then
        _bind_start_start({[1] = {output = btab.output,groupscene = btab.groupscene}})
        return true
    end
    return false
end

function bindapi.bindinfo(acfn)
    
    for i = 1, #bind_tab ,1 do

        local binfo = bind_tab[i].scene

        if  binfo then
		    osal.pcall(acfn,binfo)
        end
	end
end

------------------------------------------------------------------------
local function _add_roup(ackfn,mac,ep,gpid)
    return zcl.cmd(ackfn,mac,ep,0x0004,0x00,string.pack("<H",gpid))
end

local function _del_roup(ackfn,mac,ep,gpid)
    return zcl.cmd(ackfn,mac,ep,0x0004,0x03,string.pack("<H",gpid))
end

local function _group_scene_remove(gpid,sceneid)
    mapi.group(gpid,{SceneRemove = sceneid})
end

local function _group_scene_store(gpid,sceneid)
    mapi.group(gpid,{SceneStore = sceneid})
end

local function _set_group_start(gpid,group,func)

    local g  = group
    local i  = 1
    local ie = 1

    osal.fork(function() 
        local ig = g[i]

        if not ig then
        return -1
        end

        if 300 > zcl.offset() then
            return 10 * osal.random(10,20)
        end

        local function _ackfn(control,cmd,data,rssi)
            if rssi then
                print("set group ok",ig.Device,ig.Endpoint[ie])
            else
                print("set group timeout",ig.Device,ig.Endpoint[ie])
            end
        end

        func(_ackfn,str_to_hex(ig.Device),ig.Endpoint[ie],gpid)

        ie = ie+1

        if ie > #ig.Endpoint then
            i  = i+1
            ie = 1
        end

        if i > #g then
            return -1
        end
        return 100 + 10 * osal.random(10,20)
    end,50)
end

function bindapi.group(gpinfo)

    local info  = nil
    local gtab  = nil
    local index = _get_group_index(gpinfo.gpid)

    print("group table",index)

    if index > 512 then
        return false
    end

    if bind_tab[index] then
        gtab = bind_tab[index].group
    end
    
    bind_tab[index] = nil

    if not is_empty_table(gpinfo.info) then

        bind_tab[index] = {group = {sceneinfo = "nil jsonarray",gpid = gpinfo.gpid,name = gpinfo.name,info = gpinfo.info}}
        info = to_json(bind_tab[index])

        _set_group_start(gpinfo.gpid,gpinfo.info,_add_roup)
    else
        _set_group_start(gtab.gpid,gtab.info,_del_roup)
    end
    zcl.db_bind(index-1,info)

    return true
end

function bindapi.groupinfo(acfn)

    for i = 1, #bind_tab ,1 do

        local gpinfo = bind_tab[i].group

        if gpinfo then
		    osal.pcall(acfn,gpinfo)
        end
	end
end

function  bindapi.SceneSet(cmd)

    local info  = nil
    local index = _get_group_index(cmd.info.gpid)

    if not bind_tab[index] then

        return false
    end

    if not bind_tab[index].group then

        return false
    end

    local gtab = bind_tab[index].group

    if cmd.action then

        if is_string(gtab.sceneinfo) then
            gtab.sceneinfo = {}
        end
        table.insert(gtab.sceneinfo, cmd.info)
        _group_scene_store(cmd.info.gpid,cmd.info.sceneid);
    else

         for i = 1, #gtab.sceneinfo ,1 do

            local gps = gtab.sceneinfo[i]

            if gps.gpid == cmd.info.gpid and gps.sceneid == cmd.info.sceneid then
                table.remove(gtab.sceneinfo,i)
                break
            end
         end

         if is_empty_table(gtab.sceneinfo) then
            gtab.sceneinfo = "nil jsonarray"
         end
         _group_scene_remove(cmd.info.gpid,cmd.info.sceneid)
    end
    zcl.db_bind(index-1,to_json(bind_tab[index]))

    return true
end

function  bindapi.devname(cmd)

    local index = _get_device_index(cmd.Device)

    bind_tab[index] =  bind_tab[index] or {device = {mac = cmd.Device}}

    if is_string(cmd.devname) then
         bind_tab[index].device.devname   = cmd.devname
    end

    if is_table(cmd.switchname) then
         bind_tab[index].device.switchname = cmd.switchname
    end

    zcl.db_bind(index-1,to_json(bind_tab[index]))
end

function bindapi.devleft(strmac)

    local index = _get_device_index(strmac)

    if bind_tab[index] then

        bind_tab[index] = nil
        zcl.db_bind(index-1,nil)
    end
end

function  bindapi.name(strmac,dn,swn)

    local index = _get_device_index(strmac)

    if not bind_tab[index]  then
        return dn,swn
    end

    local dtab = bind_tab[index].device
    return dtab.devname or dn,dtab.switchname or swn
end

function bindapi.devcfg(strmac,ep,cmd)

    local index = _get_device_index(strmac)

    bind_tab[index] =  bind_tab[index] or {device = {mac = strmac}}

    local dt = bind_tab[index].device

    if cmd.SceneList then

        if is_empty_table(cmd.SceneList) then
            cmd.SceneList = "nil jsonarray"
        end

        dt.scenelist     = dt.scenelist or {}
        dt.scenelist[ep] = cmd.SceneList

        zcl.db_bind(index-1,to_json(bind_tab[index]))
        return true
    end

    return false
end

function bindapi.sceneinfo(strmac,ep)

    local index = _get_device_index(strmac)

    if not bind_tab[index]  then
        return nil
    end

    local dtab = bind_tab[index].device

    if not dtab then
        return nil
    end

    return  dtab.scenelist[ep]
end




return bindapi
