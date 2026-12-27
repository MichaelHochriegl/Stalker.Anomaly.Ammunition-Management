-- From Inventory-Tetris project root: luajit /.../tests/tetris.lua GAMMA order hover
-- Install the addon's real wrappers inside the existing integration fixture.
-- This fixture has synthetic sections. Use simulation.lua for actual round limits.
local source=debug.getinfo(1,"S").source:sub(2):match("^(.*)/tests/tetris.lua$")
assert(source,"Pass an absolute path")
local file=assert(io.open("tests/profile.lua"))
local code=file:read("*a")
file:close()
local injection=[[
do
    E.ini_sys=E.ini_sys or {}
    E.ini_sys.section_exist=E.ini_sys.section_exist or function() return false end
    E.ui_item=E.ui_item or {}
    E.ui_item.get_obj_name=E.ui_item.get_obj_name or noop
    E.item_weapon=E.item_weapon or {ammo_aggregation=noop}
    E.treasure_manager=E.treasure_manager or {}
    E.death_manager=E.death_manager or {}
    for _,suffix in ipairs({"config","store","grid","loose","boxes","ui","world","icons"}) do
        local name="amgt_"..suffix
        execute(read(AMGT_SOURCE.."/gamedata/scripts/"..name..".script"),module(name),name)
    end
    E.amgt_store.start()
    E.amgt_loose.install()
    E.amgt_icons.start()
    E.amgt_ui.start()
    E.amgt_world.start()
end
]]
AMGT_SOURCE=os.getenv("AMGT_TEST_ROOT") or source
-- The sibling drag fixtures may request an installed build. Exercise the
-- exact scripts from the verified ZIP in those fixtures too.
code=code:gsub("local function upstream%(mod, name%)",function(header)
    return header..[[
    if mod:match("^Ammunition%-Management%-v") then
        return read(AMGT_SOURCE.."/gamedata/"..name)
    end
]]
end,1)
local result,n=code:gsub('if order=="after" then start_sections%(%) end',function(orig) return injection..orig end,1)
assert(n==1)
local regression=[=[
-- Simulate a GRIP source rectangle at scale 2 and a 1x1 RAX override.
-- The live actor projection uses ci.area whenever ci.scale is 1.
do
    local fmj,buck,box="ammo_9x19_fmj","ammo_20x70_buck","amgt_b_9x19_fmj"
    local native=E.amgt_config.ammo
    local overrides={inv_grid_width=1,inv_grid_height=1,inv_grid_scale=1,inv_grid_x=0,inv_grid_y=0}
    local function managed(sec) return sec==fmj or sec==buck end
    icon.icon_override={section_exist=function(_,sec) return managed(sec) end,
        r_float_ex=function(_,sec,key) return managed(sec) and overrides[key] end}
    E.amgt_config.ammo=function(sec)
        if managed(sec) then return {loose=60} end
        return native(sec)
    end
    for _,sec in ipairs({fmj,buck}) do
        case_params[sec]={kind="w_ammo",class="AMMO_S",inv_grid_width=4,inv_grid_height=2,inv_grid_scale=2}
    end
    case_params[box]={kind="w_ammo",class="II_ATTCH",inv_grid_width=2,inv_grid_height=1,inv_grid_scale=1}
    callbacks.load_state({inventory_tetris={version=4,cols=18,rig_rows=3,items={
        [1]={sec=fmj,x=1,y=1,w=2,h=1,manual=true},
        [2]={sec=buck,x=3,y=1,w=2,h=1,manual=true},
        [3]={sec=box,x=5,y=1,w=2,h=1,manual=true}}}})
    populate({obj(1,fmj),obj(2,buck),obj(3,box)})
    show()
    a:Update()
    local state=check()
    local function entry(id) return assert(state.board.by_index[a.indx_id[id]]) end
    for id=1,2 do
        local it=entry(id)
        assert(it.w==1 and it.h==1 and it.ci.scale==1 and it.source_w==1 and it.source_h==1,
            it.sec.." occupied "..it.w.."x"..it.h.." on Tetris board")
    end
    local carton=entry(3)
    assert(carton.w==2 and carton.h==1 and carton.source_w==2)
    assert(entry(1).ci.cell.w==entry(2).ci.cell.w and entry(1).ci.cell.w<carton.ci.cell.w)
    local data={}
    callbacks.save_state(data)
    local saved=data.inventory_tetris.items
    assert(saved[1].w==1 and saved[2].w==1 and saved[3].w==2)
    assert(saved[1].sec==fmj and saved[2].sec==buck and saved[3].sec==box and #drops==0)
    -- Both native and overhauled menus must include the RAX actions.
    -- Each lookup wraps the same underlying item in a new Lua object.
    local rounds=6
    E.amgt_config.cartons[box]={source=fmj,tare=.045}
    E.amgt_config.ammo=function(sec)
        if sec==fmj then return {shell=box,native=15,loose=60,capacity=150,mass=.01} end
    end
    E.amgt_config.accepts=function(shell,sec) return shell==box and sec==fmj end
    E.amgt_store.write(3,box,fmj,147)
    objs[1].ammo_get_count=function() return rounds end
    objs[1].ammo_set_count=function(_,n) rounds=n end
    objs[1].ammo_box_size=function() return 15 end
    objs[3].set_weight=noop
    E.level.object_by_id=function(id)
        if objs[id] then return setmetatable({},{__index=objs[id]}) end
    end
    E.alife_object=function(id)
        if objs[id] then return {parent_id=actor:id(),section_name=objs[id].section} end
    end
    gui.On_Item_Update=noop
    gui:InitProperties(E.level.object_by_id(1),"actor_bag")
    assert(menu.entries.st_amgt_pack and menu.entries.st_amgt_split and menu.entries.other_mod)
    menu:OnHide()
    gui:InitProperties(E.level.object_by_id(3),"actor_bag")
    assert(menu.entries.st_amgt_unpack and menu.entries.st_amgt_packet and menu.entries.other_mod)
    menu.clicked=assert(menu.entries.st_amgt_fill)
    U.UICellProperties.OnListItemDbClicked(menu)
    assert(rounds==3 and E.amgt_store.read(3,box).n==150)
    print("PASS Inventory Tetris live menu rows and partial carton top-up")
    hide()
    print("PASS Inventory Tetris native and projected ammo areas")
end
]=]
-- Give the regression its own window pool and save state.
local prefix=assert(result:match("^(.-)local sample_sections="))
prefix=prefix:gsub("    E.amgt_ui.start%(%)",function() return [[
    E.t2k_table=function(keys)
        local out={}
        for _,k in ipairs(keys) do out[k]=true end
        return out
    end
    local rax=module("rax_dynamic_custom_functor")
    execute(upstream("110- SortingPlus - RavenAscendant","scripts/rax_dynamic_custom_functor.script"),rax,"RAX")
    rax.on_game_start()
    E.amgt_ui.start()
]] end,1)
assert(loadstring(prefix..regression,"@tests/amgt_board.lua"))()
assert(loadstring(result,"@tests/profile.lua"))()
