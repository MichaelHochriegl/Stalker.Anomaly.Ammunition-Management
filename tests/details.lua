-- Invoke GAMMA's own weapon row, including its sparse [1,4,7,10] selection
-- and RAX image sizing. Stub only the native windows, XML anchors and ammo list.
return function(E,winning,read,rax)
    local ratio=.75
    E.utils_xml.screen_ratio=function() return ratio end
    E.vector2=function() return {set=function(_,x,y) return {x=x,y=y} end} end
    E.Frect=E.vector2
    local function noop() end
    local function widget(x,y,w,h)
        return {x=x,y=y,w=w,h=h,shown=true,InitTexture=noop,SetTextureRect=noop,
            SetTextureColor=noop,SetStretchTexture=noop,
            GetWidth=function(s) return s.w end,GetHeight=function(s) return s.h end,
            GetWndPos=function(s) return {x=s.x,y=s.y} end,
            SetWndPos=function(s,v) s.x,s.y=v.x,v.y end,
            SetWndSize=function(s,v) s.w,s.h=v.x,v.y end,
            TextControl=function(s) return s end,GetText=function(s) return s.text end,
            SetText=function(s,t) s.text=t end,
            AdjustWidthToText=function(s) s.w=#s.text*7*ratio end,
            IsShown=function(s) return s.shown end,Show=function(s,v) s.shown=v end}
    end
    local function run(code) return setfenv(assert(loadstring(code)),E)() end
    run("local ico_size,ico_width=0.7,nil\n"..assert(rax:match("function utils_xml%.set_icon%b().-\nend\n")))
    local ui=read(winning("scripts/utils_ui.script"))
    local block=assert(ui:match('local ammo_list = utils_item%.get_ammo%(sec, self%.id, nil%).-self%.ammo:Show%(true%)'))
    local draw=run('return function(self,sec) '..block..'\n return self:Sync_Finale(true,self.stats_dialog,self.ammo,self.frame,10) end')
    local cls={Sync_Finale=function(_,finish,_,_,_,offset) return finish,offset end}
    E.utils_ui={UIInfoItem=cls}
    local panel=setmetatable({section="wpn_vityaz",ammo=widget(0,0,363,56),
        ammo_cap=widget(12,0,99,16),ammo_txt=widget(132,0,99,16),
        ammo_ico={},ammo_ico_temp={}},{__index=cls})
    panel.ammo_cap:SetText("Ammo:")
    for i=1,10,3 do
        panel.ammo_ico[i]=widget(12+(i-1)*22,16,60,40)
        panel.ammo_ico_temp[i]=widget(0,0,60,40)
    end
    local list={[1]="ammo_9x19_fmj",[4]="ammo_9x19_pbp",[7]="ammo_9x19_ap"}
    E.utils_item={get_ammo=function() return list end}
    E.game={translate_string=function() return "original" end}
    run(read("gamedata/scripts/zzzz_amgt_details_mcm.script"))
    for _,r in ipairs({.75,1,.56}) do
        ratio=r
        local done,offset=draw(panel,panel.section)
        assert(done and offset==10)
        assert(panel.ammo_txt.text=="9x19 FMJ / HP / AP" and panel.ammo_txt.x<100)
        for i=1,7,3 do
            local image=panel.ammo_ico_temp[i]
            assert(image.shown and image.h==40 and image.w==40*ratio)
            assert(math.abs(image.x-(12+(i-1)/3*48*ratio))<.01 and image.y==16)
            assert(panel.ammo_ico[i].x==12+(i-1)*22)
        end
        assert(not panel.ammo_ico_temp[10].shown)
    end
    list={[1]="ammo_12x70_buck",[4]="ammo_12x70_buck_self",[7]="ammo_12x76_dart"}
    draw(panel,"shotgun")
    assert(panel.ammo_txt.text=="12x70 BUCK / 12x76 AP SLUG")
    assert(not panel.ammo_ico_temp[4].shown and math.abs(panel.ammo_ico_temp[7].x-12-48*ratio)<.01)
    list={[1]="ammo_9x19_ap"}
    draw(panel,"pistol")
    assert(panel.ammo_txt.text=="9x19 AP" and not panel.ammo_ico_temp[7].shown)
    E.ini_sys.external={inv_grid_width=2,inv_grid_height=1,inv_grid_x=0,inv_grid_y=0}
    list={[1]="external"}
    draw(panel,"third_party")
    assert(panel.ammo_txt.text=="original" and panel.ammo_txt.x==132 and panel.ammo_txt.w==99)
    assert(panel.ammo_ico_temp[1].h==35)
    print("PASS weapon details, Vityaz, mixed shotgun, single and unmanaged loads")
end
