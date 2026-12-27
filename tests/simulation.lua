-- LuaJIT integration with real RAX stacking, functors, GAMMA counter and Tetris layout.
local gamma,project,prefix=arg[1],arg[2],arg[3]
local sections=arg[4]=="sections"
if prefix=="native" then prefix=nil end
local portable=not gamma
local mods=gamma and gamma.."/mods/"
local grid=prefix=="pack_grid" and mods.."Pack-Grid-v0.18.0-alpha.5" or project
local function read(path)
    local f=assert(io.open(path,"rb"))
    local s=f:read("*a"):gsub("\r","")
    f:close()
    return s
end
local function module(name,path)
    local env=setmetatable({},{__index=_G})
    _G[name]=env
    setfenv(assert(loadfile(path or "gamedata/scripts/"..name..".script")),env)()
    return env
end
local function noop() end
local callbacks={}
function RegisterScriptCallback(name,fn)
    local last=callbacks[name]
    callbacks[name]=last and function(...) last(...); fn(...) end or fn
end
local function fire(name,...) return assert(callbacks[name],name)(...) end
function printf(...) print(string.format(...)) end
local tick=0
function time_global() tick=tick+1; return math.ceil(tick/100) end
function CreateTimeEvent(_,_,_,f) f() end
function ini_file(name)
    local rows,section={}
    for line in io.lines("gamedata/configs/"..name:gsub("\\","/")) do
        local s=line:match("^%[(.-)%]")
        if s then section=s; rows[s]={} end
        local k,v=line:match("^([%w_.]+)%s*=%s*(.+)")
        if k then table.insert(rows[section],{k,v}) end
    end
    return {section_exist=function(_,s) return rows[s]~=nil end,line_count=function(_,s) return #rows[s] end,
        r_line=function(_,s,i) return true,unpack(rows[s][i+1]) end}
end
local shell,fmj,ap="amgt_b_9x19_fmj","ammo_9x19_fmj","ammo_9x19_ap"
local fields={amgt_carton={class="II_ATTCH",inv_weight=.045,cost=120,inv_grid_width=2}}
local count=0
for line in io.lines("ammunition.csv") do
    local sec,f,n=line:match("^(ammo_[^,]+),([^,]+),(%d+),")
    if sec then
        fields["amgt_b_"..sec:sub(6)]=fields.amgt_carton
        count=count+1
        fields[sec]={class="AMMO_S",box_size=tonumber(n),inv_weight=.15,cost=1500,amgt_family=f,inv_grid_width=1}
    end
end
ini_sys={section_exist=function(_,s) return fields[s]~=nil end}
function SYS_GetParam(_,s,k,def)
    return fields[s] and fields[s][k] or def
end
local objects,servers,serial={}, {},10
-- X-Ray returns a fresh userdata wrapper even for consecutive lookups of
-- one item. Share the underlying state, never the Lua reference.
local function forbid_equal() error("compared game wrappers with ==") end
local function wrap(item)
    if item then return setmetatable({},{__index=item,__newindex=item,__eq=forbid_equal}) end
end
local function owner(id,alive)
    local o={id=function() return id end,alive=function() return alive~=false end,
        position=noop,level_vertex_id=noop,game_vertex_id=noop,item_in_slot=noop}
    function o:iterate_inventory(fn)
        for _,item in pairs(objects) do if item:parent()==self then fn(self,wrap(item)) end end
    end
    o.iterate_ruck=o.iterate_inventory
    return o
end
local actor=owner(0)
db={actor=actor}
level={object_by_id=function(id) return wrap(objects[id]) end}
function alife_object(id) return servers[id] end
local function move(o,dest)
    o.owner=dest
    servers[o:id()].parent_id=dest and dest:id() or 65535
end
local function add(o,s,n,id)
    serial=serial+1
    id=id or serial
    local it={owner=o,n=n,section=function() return s end,id=function() return id end,clsid=noop,
        condition=function() return 1 end,parent=function(self) return self.owner end,
        set_weight=function(self,w) self.weight=w end,
        ammo_box_size=function() return fields[s].box_size end,
        ammo_get_count=function(self) return self.n end,
        ammo_set_count=function(self,x) if not self.fail then self.n=x end end}
    it.name=it.section
    objects[id]=it
    servers[id]={id=id,section_name=it.section,parent_id=o:id()}
    return it
end
local fail
local sim={}
function sim:create_ammo(s,_,_,_,pid,n)
    assert(pid==0 and n<=fields[s].box_size)
    if fail then fail=fail-1; if fail==0 then return end end
    return servers[add(actor,s,n):id()]
end
local trader,stash,corpse=owner(1),owner(2),owner(3,false)
local owners={[0]=actor,trader,stash,corpse}
function sim:create(s,_,_,_,pid)
    if fail==0 then return end
    return servers[add(owners[pid],s):id()]
end
function alife() return sim end
function alife_release_id(id)
    assert(objects[id])
    fire("server_entity_on_unregister",servers[id])
    objects[id],servers[id]=nil,nil
end
function IsItem(kind,sec) return kind=="ammo" and fields[sec].box_size end
function IsInvbox(o) return o==stash end
function alife_create_item(sec,o,t) return "original",t.ammo end
function t2k_table(t) local r={} for _,k in pairs(t) do r[k]=true end return r end
IsWeapon,IsHeadgear,IsOutfit=noop,noop,noop
trade_manager={get_trade_profile=function() return "trade" end,get_trade_cfg=function() return {line_exist=noop} end}
utils_item={has_upgrades=noop,get_item_trade_status=function() return 4 end}
ui_item={get_obj_name=function(obj) return obj:section() end,get_sec_name=function(s) return s end,get_obj_desc=function() return "" end}
actor_menu={set_msg=noop}
game={translate_string=function(k) return k=="st_amgt_limits" and "%d/%d" or k end}
EDDListType={iActorBag=1}
treasure_manager,death_manager={},{}
item_weapon={ammo_aggregation=function() return "old" end}
utils_xml={get_item_axis=noop,get_icons_texture=noop}
local cc={indx_id={},indx_sec={},cell={},ID="actor_bag",Print=noop}
local gui={mode="inventory",CC={actor_bag=cc},properties={},On_Item_Update=noop}
ui_inventory={GUI=gui,UIInventory={}}
setmetatable(gui,{__index=ui_inventory.UIInventory})
utils_ui={UICellContainer={},UICellItem={Check_TradeMode=noop}}
if portable then
    -- Supply only the menu registration, first cell and counter normally
    -- provided by installed UI scripts. All mod code runs unmodified.
    rax_dynamic_custom_functor={add_functor=function(name,_,can,run)
        gui.properties["DYN_FUNC_"..name]={precondition1={can},action={run}}
    end}
    function gui:execute_functor(obj,bag,fn) return fn(obj,bag,self.mode) end
    function utils_ui.UICellContainer:FindSimilar(_,sec)
        for _,cell in ipairs(self.cell) do
            if cell.section==sec then return cell end
        end
    end
    function utils_ui.UICellItem:Add_Counter(_,obj,sec)
        if IsItem("ammo",sec) then self.cnt:TextControl():SetText("x"..obj:ammo_get_count()) end
    end
else
    local hd=prefix and not os.getenv("AMGT_STOCK_UI")
    local raw=read(mods..(hd and "Obriens_GAMMA_Overhaul_v1.6.2_FOMOD" or "G.A.M.M.A. Guns Have No Condition").."/gamedata/scripts/utils_ui.script")
    for _,method in ipairs({"UICellContainer:FindSimilar","UICellContainer:GetCell_SEC","UICellItem:Add_Counter","UICellItem:HasChild"}) do
        local src=assert(raw:match("function "..method.."%b().-\nend\n"))
        setfenv(assert(loadstring(src)),setmetatable(utils_ui,{__index=_G}))()
    end
    if hd then module("rax_stacking_control",mods.."GAMMA-Mags-Reloaded-Priler-Fork/gamedata/scripts/rax_stacking_control.script") end
    module("rax_dynamic_custom_functor",mods.."110- SortingPlus - RavenAscendant/gamedata/scripts/rax_dynamic_custom_functor.script").on_game_start()
end
setmetatable(cc,{__index=utils_ui.UICellContainer})
local state={live=true}
local locked={}
local function rebuild(cols,rows)
    if not prefix then return end
    local entries={}
    state.members={}
    cc.cell,cc.indx_id={},{}
    actor:iterate_ruck(function(_,o)
        local id,s=o:id(),o:section()
        local i=#entries+1
        local w=fields[s].inv_grid_width
        local ci={ID=id,section=s,area={w=w,h=1},container=cc,cell={IsShown=function() return true end}}
        cc.cell[i],cc.indx_id[id]=ci,i
        entries[i]={index=i,ci=ci,sec=s,w=w,h=1,source_w=w,source_h=1,ids={id}}
        state.members[id]=s
    end)
    state.board=_G[prefix.."_layout"].arrange(entries,cols or 16,rows or 16,{},0,false,0)
    assert(#state.board.excess==0)
end
if prefix then
    cc[prefix.."_state"]=state
    _G[prefix.."_wrist"]={mark=noop}
    _G[prefix.."_equipment"]={hip_key=noop,rig_id=noop}
    _G[prefix.."_storage"]={pinned=function(id) return locked[id] end}
    for _,suffix in ipairs({"layout","inventory"}) do
        local name=prefix.."_"..suffix
        module(name,grid.."/gamedata/scripts/"..name..".script")
    end
end
for _,name in ipairs({"config","store","grid","loose","boxes","ui","world","icons"}) do module("amgt_"..name) end
seax_sortingplus_opt_sort_by_kind=setmetatable({},{__index=_G})
z_item_icon_info={Add_Ammo_Short_Name_Text=function(_,_,_,s) return "host",s end}
utils_xml.get_icons_texture=function(s)
    if s==fmj then return "ui\\amgt_cartridges" end
    return "ui\\external"
end
module("zzzzz_ammunition_management").on_game_start()
do
    local hidden=0
    local w={Show=function(_,v) assert(not v); hidden=hidden+1 end}
    local ci={ammo_name={w,w},ammo_name_bg={w,w}}
    local draw=z_item_icon_info.Add_Ammo_Short_Name_Text
    assert(not draw(ci,nil,nil,fmj) and hidden==4)
    for _,s in ipairs({ap,shell,"other"}) do
        local result,sec=draw(ci,nil,nil,s)
        assert(result=="host" and sec==s and hidden==4)
    end
end
fire("load_state",{})
if not portable then fire("GUI_on_show","UIInventory") end
local cfg,boxes,store=amgt_config,amgt_boxes,amgt_store
assert(count==133 and cfg.ammo(fmj).loose==60)
-- Confirm a real config lookup overrides only the sorter's geometry.
do
    local get=seax_sortingplus_opt_sort_by_kind.SYS_GetParam
    local f=fields[fmj]
    f.inv_grid_width,f.inv_grid_height,f.inv_grid_scale=4,2,2
    assert(get(2,fmj,"inv_grid_width")==1 and get(2,fmj,"inv_grid_height")==1)
    assert(get(2,fmj,"inv_grid_scale")==1 and get(2,shell,"inv_grid_width")==2)
    assert(SYS_GetParam(2,fmj,"inv_grid_width")==4 and get(2,fmj,"cost")==f.cost)
    f.inv_grid_width,f.inv_grid_height,f.inv_grid_scale=1,nil,nil
end
for sec,f in pairs(fields) do
    if f.box_size then
        local d=assert(cfg.ammo(sec),sec)
        assert(d.capacity>2*d.loose and d.loose>=f.box_size,sec)
    end
end
local function check(sec)
    local n=0
    for id,o in pairs(objects) do
        if o:section()==sec then
            assert(o.n>0 and o.n<=o:ammo_box_size())
            n=n+o.n
        elseif cfg.cartons[o:section()] then
            local r=assert(store.read(id,o:section()))
            if r.sec==sec then n=n+r.n end
        end
    end
    return n
end
local function clear()
    objects,servers={},{}
    fire("load_state",{})
    fail=nil
end
local function use(o,action)
    local props=assert(gui.properties["DYN_FUNC_amgt_"..action])
    tick=tick+100
    assert(gui:execute_functor(wrap(o),"actor_bag",unpack(props.precondition1)),action)
    return gui:execute_functor(portable and wrap(o) or o:id(),"actor_bag",unpack(props.action))
end
local function box_for(sec)
    for id,obj in pairs(objects) do
        local r=store.read(id,obj:section())
        if r and r.sec==sec then return obj,r.n end
    end
end
local function loose(sec)
    for _,o in pairs(objects) do if o:section()==sec then return o end end
end
-- Exercise the reported .45 ACP packet, then the actual carton rows.
-- Bind the installed Sections properties alongside the AMGT actions.
local function native_menu()
    local ui=read(mods.."G.A.M.M.A. Accurate Defense Values/gamedata/scripts/ui_inventory.script")
    for _,name in ipairs({"UIInventory:InitProperties","func_index"}) do
        local src=assert(ui:match("function "..name.."%b().-\nend\n"))
        setfenv(assert(loadstring(src)),setmetatable(ui_inventory,{__index=_G}))()
    end
    function spairs(t,cmp)
        local keys={}
        for k in pairs(t) do keys[#keys+1]=k end
        table.sort(keys,function(a,b) return cmp(t,a,b) end)
        local i=0
        return function() i=i+1; if keys[i] then return keys[i],t[keys[i]] end end
    end
    GetCursorPosition=noop
    function is_not_empty(t) return next(t)~=nil end
    local labels
    gui.item_props={Reset=function(_,pos,actions,names)
        assert(#actions==#names)
        labels=t2k_table(names)
    end}
    gui.Print,gui.PlaySND=noop,noop
    gui.possible_kind={s_all=true}
    if sections then
        local dir=mods..(os.getenv("IT_TEST_SECTIONS") or "Inventory-Sections-v1.0.0-beta.1").."/gamedata/scripts/"
        module("inventory_sections_layout",dir.."inventory_sections_layout.script")
        inventory_sections_rules={pin=noop}
        cc.inv_sections={live=true,groups={},placed={}}
        function cc:IsShown() return true end
        function cc:GetCell_ID(id) return self.cell[self.indx_id[id]] end
        module("inventory_sections_controls",dir.."inventory_sections_controls.script").bind(gui)
    end
    return function(o)
        tick=tick+100
        labels={}
        if sections then
            local ci=cc:GetCell_ID(o:id())
            if not prefix then
                ci={ID=o:id(),section=o:section()}
                cc.cell[1],cc.indx_id[o:id()]=ci,1
            end
            cc.inv_sections.placed[ci]={section=o:section(),base=inventory_sections_layout.category("w_ammo")}
        end
        gui:InitProperties(level.object_by_id(o:id()),"actor_bag")
        if sections then assert(labels.st_invsec_pin and labels.st_invsec_assign) end
        return labels
    end
end
do
    local menu=not portable and native_menu()
    local sec="ammo_11.43x23_fmj"
    local a=add(actor,sec,6,22827)
    assert(not rawequal(level.object_by_id(22827),level.object_by_id(22827)))
    rebuild()
    if menu then
        local rows=menu(a)
        assert(rows.st_amgt_pack and rows.st_amgt_split and not rows.st_amgt_unpack)
    end
    assert(use(a,"pack"))
    local box,n=box_for(sec)
    assert(n==6)
    rebuild()
    if menu then
        local rows=menu(box)
        assert(rows.st_amgt_unpack and not rows.st_amgt_fill and not rows.st_amgt_packet)
    end
    add(actor,sec,14)
    rebuild()
    if menu then assert(menu(box).st_amgt_fill) end
    assert(use(box,"fill"))
    rebuild()
    if menu then assert(menu(box).st_amgt_packet) end
    assert(use(box,"packet"))
    rebuild()
    assert(use(box,"unpack") and check(sec)==20)
    clear()
    local full=objects[boxes.carton(actor,sec,105).id]
    local partial=objects[boxes.carton(actor,sec,23).id]
    add(actor,sec,9)
    rebuild()
    if menu then
        local rows=menu(full)
        assert(not rows.st_amgt_fill and rows.st_amgt_unpack and rows.st_amgt_combine)
        assert(menu(partial).st_amgt_fill)
    end
    assert(use(partial,"combine") and check(sec)==137)
    clear()
    print("PASS fresh wrappers and .45 ACP loose, partial and full menus",prefix or "native",sections and "Sections" or "plain")
end
-- Replace either the clicked packet or another donor with an identical one
-- while the board, id, type, actor and count all remain unchanged.
do
    local props=gui.properties.DYN_FUNC_amgt_pack
    for _,id in ipairs({901,902}) do
        local clicked=add(actor,fmj,7,901)
        add(actor,fmj,7,902)
        rebuild()
        tick=tick+100
        assert(gui:execute_functor(wrap(clicked),"actor_bag",unpack(props.precondition1)))
        alife_release_id(id)
        add(actor,fmj,7,id)
        collectgarbage()
        assert(not gui:execute_functor(level.object_by_id(901),"actor_bag",unpack(props.action)))
        assert(check(fmj)==14 and not box_for(fmj))
        clear()
    end
    local carton=objects[boxes.carton(actor,fmj,17).id]
    rebuild()
    local before=assert(boxes.inspect(wrap(carton)))
    store.write(carton:id(),carton:section(),fmj,17)
    assert(not boxes.same(before,boxes.inspect(wrap(carton))))
    local saved={}
    fire("save_state",saved)
    before=assert(boxes.inspect(wrap(carton)))
    fire("load_state",saved)
    assert(not boxes.same(before,boxes.inspect(wrap(carton))))
    local donor=add(actor,fmj,8)
    rebuild()
    local fill=gui.properties.DYN_FUNC_amgt_fill
    tick=tick+100
    assert(gui:execute_functor(wrap(carton),"actor_bag",unpack(fill.precondition1)))
    donor.n=7
    assert(not gui:execute_functor(wrap(carton),"actor_bag",unpack(fill.action)))
    assert(store.read(carton:id(),carton:section()).n==17 and donor.n==7)
    local cid=carton:id()
    before=assert(boxes.inspect(wrap(carton)))
    alife_release_id(cid)
    carton=add(actor,shell,nil,cid)
    store.write(cid,shell,fmj,17)
    assert(not boxes.same(before,boxes.inspect(wrap(carton))))
    servers[carton:id()].parent_id=stash:id()
    assert(not boxes.inspect(wrap(carton)))
    clear()
end
local a=add(actor,fmj,7)
local b=add(actor,fmj,13)
local other=add(actor,ap,6)
rebuild()
assert(item_weapon.ammo_aggregation(a)==true and item_weapon.ammo_aggregation(a,corpse)=="old")
local old=boxes.inspect(a)
move(b,stash)
rebuild()
assert(not boxes.same(old,boxes.inspect(a)))
move(b,actor)
rebuild()
b.fail=true
assert(not use(a,"pack") and check(fmj)==20 and not box_for(fmj))
b.fail=false
fail=0
assert(not use(a,"pack") and check(fmj)==20)
fail=nil
if prefix then
    rebuild(3,1)
    assert(not use(a,"pack") and check(fmj)==20)
    rebuild()
    state.partial=true
    assert(not boxes.inspect(a))
    state.partial=nil
    locked[a:id()]=true
    assert(not boxes.inspect(a))
    locked[a:id()]=nil
end
assert(use(a,"merge") and a.n==15 and b.n==5)
rebuild()
fail=1
assert(not use(a,"split") and a.n==15 and check(fmj)==20)
fail=nil
assert(use(a,"split") and a.n==8 and check(fmj)==20)
rebuild()
assert(use(a,"pack"))
local box,n=box_for(fmj)
assert(n==20 and check(fmj)==20 and check(ap)==6)
-- Hide a just-issued server object from the client and reload during the gap.
objects[box:id()]=nil
rebuild()
local delayed={}
fire("save_state",delayed)
fire("load_state",delayed)
assert(not boxes.inspect(other))
objects[box:id()]=box
rebuild()
assert(boxes.inspect(other))
fire("game_object_on_net_spawn",box)
assert(math.abs(box.weight-.245)<1e-6 and ui_item.get_obj_name(box):find("20/150"))
assert(ui_item.get_obj_desc(other):find("60/150"))
local cell=setmetatable({section=shell,ID=box:id(),showcase=0,Print=noop,cx="cell",path="actor_bag"},{__index=utils_ui.UICellItem})
local label
cell:Add_Counter({InitStatic=function() return {Show=noop,TextControl=function()
    return {SetText=function(_,s) label=s end} end} end},box,shell)
assert(label=="20/150")
cell:Add_Counter(nil,{ammo_get_count=function() return 13 end},fmj)
assert(label=="x13")
local data={}
fire("save_state",data)
for _,dest in ipairs({trader,corpse,stash,false,actor}) do
    move(box,dest or nil)
    fire("load_state",data)
    fire("actor_on_first_update")
    rebuild()
    assert(check(fmj)==20 and (boxes.inspect(box)~=nil)==(dest==actor))
end
local id=box:id()
local ret={}
fire("on_get_item_cost",nil,box,{discount=.5,mode=1},120,ret)
assert(ret.new_cost==1000)
fire("on_get_item_cost",nil,box,{discount=2,mode=2},120,ret)
assert(ret.new_cost==4240)
fire("ActorMenu_on_item_drag_drop",other,box,1,1)
assert(check(ap)==6 and store.read(id,shell).n==20)
local more=add(actor,fmj,11)
rebuild()
fire("ActorMenu_on_item_drag_drop",wrap(more),wrap(box),1,1)
assert(store.read(id,shell).n==31)
if prefix then
    rebuild(3,1)
    assert(not use(box,"unpack") and check(fmj)==31)
end
rebuild()
fail=2
assert(use(box,"unpack") and store.read(id,shell).n==16 and check(fmj)==31)
fail=nil
rebuild()
assert(use(box,"fill") and store.read(id,shell).n==31)
rebuild()
assert(use(box,"packet") and check(fmj)==31 and store.read(id,shell).n==16)
rebuild()
assert(use(box,"unpack") and not objects[id] and check(fmj)==31)
add(actor,shell,nil,id)
assert(not store.read(id,shell))
clear()
for i=1,16 do add(actor,fmj,15) end
rebuild()
assert(use(loose(fmj),"pack"))
assert(select(2,box_for(fmj))==150 and check(fmj)==240)
rebuild()
assert(use(loose(fmj),"pack"))
rebuild()
assert(use(box_for(fmj),"combine") and check(fmj)==240)
clear()
local left=boxes.carton(actor,fmj,57)
local right=boxes.carton(actor,fmj,32)
local third=boxes.carton(actor,ap,8)
rebuild()
assert(use(objects[left.id],"combine") and check(fmj)==89 and not objects[right.id])
assert(check(ap)==8 and store.read(third.id,cfg.ammo(ap).shell).n==8)
local savedLimit=cfg.ammo(fmj).capacity
cfg.ammo(fmj).capacity=10
rebuild()
assert(use(objects[left.id],"unpack") and check(fmj)==89)
cfg.ammo(fmj).capacity=savedLimit
clear()
local spawn=treasure_manager.alife_create_item
local packed=spawn(fmj,stash,{ammo=17})
assert(type(packed)=="table" and check(fmj)==17)
assert(death_manager.alife_create_item(fmj,corpse,{ammo=7}) and check(fmj)==24)
assert(spawn("ammo_9x19_ap_bad",stash,{ammo=5})=="original")
assert(spawn(fmj,actor,{ammo=11})=="original")
add(trader,ap,15); add(trader,ap,15)
fire("trader_on_restock",trader)
assert(check(ap)==30 and box_for(ap))
clear()
local root=add(actor,fmj,15)
local incoming=add(actor,fmj,15)
local ci={ID=root:id(),section=fmj,childs={[101]=15,[102]=15},container=cc}
cc.indx_sec[fmj]={[root:id()]=1}
cc.cell={ci}
assert(cc:FindSimilar(incoming,fmj)==ci)
ci.childs[103]=15
assert(not cc:FindSimilar(incoming,fmj))
local alt=add(actor,fmj,3)
cc.cell[2]={ID=alt:id(),section=fmj,container=cc,showcase=0,indx=2}
amgt_loose.updated(cc.cell[2],alt,fmj)
cc.indx_sec[fmj][alt:id()]=2
assert(cc:FindSimilar(incoming,fmj)==cc.cell[2])
cc.indx_sec[fmj][alt:id()]=nil
local started=os.clock()
for i=1,50000 do assert(not cc:FindSimilar(incoming,fmj)) end
print("50k full-cell checks",os.clock()-started)
clear()
math.randomseed(1729)
for sec,f in pairs(fields) do
    if f.box_size then
        clear()
        for i=1,10 do add(actor,sec,math.random(1,f.box_size)) end
        local expected=check(sec)
        for i=1,12 do
            rebuild()
            local o=loose(sec)
            if o then assert(use(o,"pack")) else assert(use(box_for(sec),"unpack")) end
            assert(check(sec)==expected,sec)
            local state1={}
            fire("save_state",state1)
            fire("load_state",state1)
            assert(check(sec)==expected)
        end
    end
end
local bad={version=7}
fire("load_state",{amgt_v1=bad})
local saved={}
fire("save_state",saved)
assert(saved.amgt_v1==bad and not store.enabled())
print("PASS",prefix or (portable and "portable" or "GAMMA"),count,"variants, 1596 operations and save/load cycles")
