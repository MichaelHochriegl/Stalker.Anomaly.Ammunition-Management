-- Use installed RAX icon getters from each profile with the original LTX
-- rectangles and, for CUSTOM, the actual GRIP patch. No texture extraction.
local mods=arg[1].."/mods/"
local function read(path)
    local f=assert(io.open(path,"rb"))
    local s=f:read("*a"):gsub("\r","")
    f:close()
    return s
end
local function parse(ini,path)
    local sec
    for line in read(path):gmatch("[^\n]+") do
        line=line:match("^%s*([^;]*)")
        if line:match("^!?%[") then
            local name,parent=line:match("^!?%[([^%]]+)%]%s*:?([^%s]*)")
            sec=ini[name] or {}
            ini[name]=sec
            if parent~="" then setmetatable(sec,{__index=ini[parent:match("([^,]+)$")]}) end
        elseif sec then
            local key,v=line:match("^([%w_.-]+)%s*=%s*(%S+)")
            if key then sec[key]=key:match("^amgt_") and v or tonumber(v) or v end
        end
    end
end
local function get(self,s,k) return self[s] and self[s][k] end
local function ini()
    return {section_exist=function(self,s) return self[s]~=nil end,r_float_ex=get,r_string_ex=get}
end
local function script(path,env)
    local fn=assert(loadfile(path))
    setfenv(fn,env)()
    return env
end
for _,mode in ipairs({"stock","HD"}) do
    local hd=mode=="HD"
    local E=setmetatable({ini_sys=ini(),icon_override=ini(),utils_xml={},amgt_config={cartons={}},
        zzzz_loot_searching={}},{__index=_G})
    E._G=E
    local sys=E.ini_sys
    local function winning(filename)
        for line in read(arg[1].."/profiles/"..(hd and (os.getenv("AMGT_CUSTOM_PROFILE") or "CUSTOM") or "G.A.M.M.A").."/modlist.txt"):gmatch("[^\n]+") do
            if line:sub(1,1)=="+" then
                local path=mods..line:sub(2).."/gamedata/"..filename
                local f=io.open(path,"rb")
                if f then f:close(); return path end
            end
        end
        error(filename)
    end
    for _,file in ipairs({"items/weapons/weapon_ammo.ltx","items/weapons/w_ammo_bas.ltx","mod_system_no_old_ammo_comp.ltx"}) do
        parse(sys,winning("configs/"..file))
    end
    if hd then parse(sys,winning("configs/mod_system_zzzzzzz_GRIP_ammo.ltx")) end
    parse(sys,"gamedata/configs/mod_system_amgt_carton.ltx")
    parse(sys,"gamedata/configs/mod_system_zzzzzzzzzzzz_amgt_loose.ltx")
    parse(E.icon_override,"gamedata/configs/icon_override/ico_amgt_loose.ltx")
    local variants={}
    parse(variants,"gamedata/configs/ammunition_management/variants.ltx")
    E.SYS_GetParam=function(t,s,k,f) return get(sys,s,k) or f end
    E.amgt_config.ammo=function(s) return sys[s] and sys[s].amgt_family end
    E.aaa_rax_icon_override_mcm=E
    local rax=read(winning("scripts/aaa_rax_icon_override_mcm.script"))
    for _,fn in ipairs({"get_icons_texture","get_item_axis"}) do
        local text=assert(rax:match("function utils_xml%."..fn.."%b().-\nend\n"))
        setfenv(assert(loadstring(text)),E)()
    end
    local xml=E.utils_xml
    local num,scaled=0,0
    local images={}
    for shell,s in pairs(variants.variants) do E.amgt_config.cartons[shell]={source=s} end
    local folder=debug.getinfo(1,"S").source:sub(2):match("^(.*)/icons.lua$")
    local reservations=assert(loadfile(folder.."/reservations.lua"))()(E,winning,read,script)
    local module=setmetatable({},{__index=E})
    script("gamedata/scripts/amgt_icons.script",module).start()
    reservations(variants.variants)
    local pg=script(arg[2].."/gamedata/scripts/inventory_tetris_inventory.script",setmetatable({},{__index=E}))
    for shell,s in pairs(variants.variants) do
        local item=assert(sys[s],s)
        assert(sys[shell].amgt_source==s and sys[shell].class=="II_ATTCH")
        local w,h=pg.footprint(s)
        assert(w==1 and h==1 and xml.get_item_axis(s,1).w==1)
        assert(E.zzzz_loot_searching.SYS_GetParam(2,s,"inv_grid_width")==1)
        assert(xml.get_icons_texture(s)=="ui\\amgt_cartridges")
        w,h=pg.footprint(shell)
        assert(w==2 and h==1 and xml.get_item_axis(shell,1).w==2)
        local a=xml.get_item_axis(shell)
        local x,y,x2,y2=xml.get_item_axis(shell,nil,true)
        if (item.inv_grid_height<(item.inv_grid_scale or 1)) or item.inv_grid_x>81 then
            item=sys[(s:gsub("_verybad$",""):gsub("_bad$",""):gsub("_self$",""))]
        end
        assert(x==item.inv_grid_x*50 and x==a.x1 and y==item.inv_grid_y*50 and y==a.y1)
        assert(x2-x==item.inv_grid_width*50 and y2-y==item.inv_grid_height*50)
        local texture=xml.get_icons_texture(shell)
        assert(texture==item.icons_texture,s)
        if not images[texture] then
            local path=texture:gsub("\\","/"):gsub("%.dds$","")
            local file=assert(io.open(winning("textures/"..path..".dds"),"rb"))
            local header=file:read(20)
            file:close()
            local function u32(i)
                local a,b,c,d=header:byte(i,i+3)
                return a+256*b+65536*c+16777216*d
            end
            images[texture]={w=u32(17),h=u32(13)}
        end
        local size=images[texture]
        assert(x>=0 and y>=0 and x2<=size.w and y2<=size.h,s)
        num=num+1
        if texture:lower():find("grip") then scaled=scaled+1 end
    end
    assert(num==133 and (hd and scaled>0 or not hd and scaled==0))
    assert(loadfile(folder.."/details.lua"))()(E,winning,read,rax)
    print("PASS",mode,num,"loose and box rectangles",scaled,"GRIP")
end
