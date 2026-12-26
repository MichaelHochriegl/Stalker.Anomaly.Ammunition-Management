-- Load the profile winner before the addon. Inventory Open Lag Reducer
-- captures this factory early and supplies its own per-sort FindFreeCell.
return function(E,winning,read,script)
    local sorter=setmetatable({},{__index=E})
    E.zzz_rax_sortingplus_mcm={get_sort_kind=function() return "w_ammo" end,item_order={w_ammo=1,na=2}}
    E.seax_sortingplus_opt_sort_by_kind=script(winning("scripts/seax_sortingplus_opt_sort_by_kind.script"),sorter)
    local factory=sorter.sort_by_kind_factory
    local container={Print=function() end,Grow=function() error("unexpected extra row") end}
    local raw=read(winning("scripts/utils_ui.script"))
    for _,name in ipairs({"IsFreeRoom","TakeRoom"}) do
        local code=assert(raw:match("function UICellContainer:"..name.."%b().-\nend\n"))
        setfenv(assert(loadstring(code)),{UICellContainer=container})()
    end
    local function bag(n)
        return setmetatable({cols=n,grid={{}},row_end=0,col_end=0,sort_method="kind",
            rKind={last=-1,current=-1,row=1}},{__index=container})
    end
    local function reserve(sections,n)
        local _,find=factory(sections)
        local cc=bag(n)
        cc.FindFreeCell=find
        return cc
    end
    local get=E.SYS_GetParam
    local function pair(sec)
        local cc=reserve({sec,sec},2)
        local left=assert(cc:FindFreeCell(nil,sec))
        assert(left.w==1 and left.h==1 and left.x==1 and cc:IsFreeRoom(1,2,1,1),
            sec.." reserved "..left.w.."x"..left.h.." in the optimized sorter")
        local right=assert(cc:FindFreeCell(nil,sec))
        assert(right.x==2 and right.w==1 and right.y==1 and not cc:IsFreeRoom(1,2,1,1))
    end
    return function(variants)
        pair("ammo_20x70_buck")
        pair("ammo_9x19_fmj")
        for carton,sec in pairs(variants) do
            pair(sec)
            local one=reserve({sec},1)
            assert(one:FindFreeCell(nil,sec).w==1)
            local cc=reserve({carton},2)
            local box=assert(cc:FindFreeCell(nil,carton))
            assert(box.w==2 and box.h==1 and not cc:IsFreeRoom(1,2,1,1))
            assert(not reserve({carton},1):FindFreeCell(nil,carton))
            assert(E.SYS_GetParam==get and sorter.SYS_GetParam(2,sec,"box_size")==get(2,sec,"box_size"))
        end
        E.ini_sys.external_test={inv_grid_width=6,inv_grid_height=2,inv_grid_scale=2}
        assert(sorter.SYS_GetParam(2,"external_test","inv_grid_width")==6)
        assert(sorter.SYS_GetParam(2,"external_test","inv_grid_scale")==2)
        print("PASS native reservations for loose pairs, single cells and cartons")
    end
end
