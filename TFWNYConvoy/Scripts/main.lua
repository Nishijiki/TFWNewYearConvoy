-- New Year Convoy 0.1.0 | The Forever Winter | UE4SS 4.x
-- A .pak here holds only local geometry and colour data. No executable payloads.
-- Set either field to false before launching to leave that tank stock.
local CONFIG = { T90=true, Merkava=true, glow=1.0, interval=42, scan=1900, debug=false }
local PACK_HASH = {0xcc7a7f46,0x47f453a3}
local VERSION="0.1.0"
local TAG="TFWNYConvoy_010"
local PARTS={"body","turret","main_gun_spring"}
local TANKS={
    {name="T90", class="BP_AI_Euruska_T90_C", index=1},
    {name="Merkava", class="BP_AI_Europa_Merkava_C", index=2}
}
local PMC="/Script/ProceduralMeshComponent.ProceduralMeshComponent"
local function log(s) print("[TFW-NY] "..tostring(s).."\n") end
local messages={}
local function once(k,s)
    if not messages[k] then messages[k]=true;log(s) end
end
local function check(x,msg) if not x then error(msg,2) end;return x end
local function attempt(f)
    local ok,v=pcall(f)
    if ok then return v end
end
local function valid(o)
    return o~=nil and attempt(function() return o:IsValid() end)==true
end
local function same(a,b)
    return valid(a) and valid(b) and a:GetAddress()==b:GetAddress()
end
local function sourceDir()
    local s=attempt(function() return debug.getinfo(1,"S").source end)
    if not s then return end
    s=s:gsub("^@",""):gsub("\\","/")
    return s:match("^(.*)/[Ss]cripts/[^/]+$")
end
local directory=sourceDir()
local function unpackPak(tank)
    local roots={}
    if directory then roots[1]=directory end
    for _,s in ipairs({"Mods/TFWNYConvoy","ue4ss/Mods/TFWNYConvoy","./TFWNYConvoy","..","."}) do roots[#roots+1]=s end
    local path,bytes
    for _,root in ipairs(roots) do
        local file=root.."/Paks/TFWNY_"..tank.name..".pak"
        local h=io.open(file,"rb")
        if h then
            local size=h:seek("end")
            if size and size>=400 and size<=4*1024*1024 then
                h:seek("set",0);bytes=h:read(size)
            end
            h:close();path=file;break
        end
    end
    check(bytes,"missing or invalid size: Paks/TFWNY_"..tank.name..".pak")
    local hash=2166136261
    for i=1,#bytes do hash=((hash ~ bytes:byte(i))*16777619)&0xffffffff end
    check(hash==PACK_HASH[tank.index],"different version or damaged file: "..path)
    local magic,ver,offset,size=string.unpack("<I4I4I8I8",bytes,#bytes-203)
    check(magic==0x5a6f12e1 and ver==8 and offset+size==#bytes-221,"invalid PAK footer")
    local p=offset+1
    local function stringField()
        local n;n,p=string.unpack("<I4",bytes,p)
        check(n>0 and n<256 and bytes:byte(p+n-1)==0,"invalid PAK name")
        local v=bytes:sub(p,p+n-2);p=p+n;return v
    end
    check(stringField()=="../../../","mount point")
    local count;count,p=string.unpack("<I4",bytes,p);check(count==4,"index length")
    local files={}
    for i=1,count do
        local key=stringField()
        local pos,z,length,method,digest,flags,blocksize
        pos,z,length,method,digest,flags,blocksize,p=string.unpack("<I8I8I8I4c20BI4",bytes,p)
        -- The 20-byte digest and the block size come after the method.
        check(z==length and method==0 and flags==0 and blocksize==0 and pos+53+length<=offset,"entry bounds")
        files[key]=bytes:sub(pos+54,pos+53+length)
    end
    check(p==offset+size+1,"index size")
    local result={}
    local tris,total=0,0
    for k,bone in ipairs(PARTS) do
        local key="ForeverWinter/Content/TFWNYConvoy/"..tank.name.."/"..bone..".nym"
        local block=check(files[key],"missing "..bone)
        local id,t,b,parts,j=string.unpack("<c4BBI2",block)
        check(id=="NYC1" and t==tank.index and b==k and parts>0 and parts<128,"invalid part")
        local group={bone=bone,raw=block}
        for m=1,parts do
            local L=block:byte(j);local label=block:sub(j+1,j+L)
            local r,g,blue,gain,nv,nt
            r,g,blue,gain,nv,nt,j=string.unpack("<ffffI2I2",block,j+1+L)
            check(nv>=3 and nv<=2350 and nt>=1 and nt<=3000 and gain>=0 and gain<=10,"section limit")
            group[m]={label=label,p=j,nv=nv,nt=nt,r=r,g=g,b=blue,gain=gain}
            j=j+nv*15+nt*6;tris=tris+nt;total=total+1
        end
        check(j==#block+1,"invalid geometry length")
        result[k]=group
    end
    log(("PAK_OK %s | parts=3 sections=%d tris=%d"):format(tank.name,total,tris))
    return result
end
local function decode(group,d)
    local v,n,f={},{},{}
    local raw,j=group.raw,d.p
    for i=1,d.nv do
        local x,y,z,u,w,t
        x,y,z,u,w,t,j=string.unpack("<fffbbb",raw,j)
        check(math.abs(x)<1000 and math.abs(y)<1000 and math.abs(z)<1000,"position limit")
        v[i]={X=x,Y=y,Z=z}
        n[i]={X=u/127,Y=w/127,Z=t/127}
    end
    for i=1,d.nt*3 do
        local idx;idx,j=string.unpack("<I2",raw,j)
        check(idx<d.nv,"index out of range")
        f[i]=idx -- array is 1-based; Unreal triangle values are 0-based
    end
    return v,n,f
end

-- Game thread only. Keep strings, numbers and raw mesh bytes between updates.
-- Actor and component handles are looked up again before touching the world.
local basePath="/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"
local emitPaths={
    "/Engine/EngineMaterials/EmissiveMeshMaterial.EmissiveMeshMaterial",
    "/Game/Environment/Materials/M_Emissive.M_Emissive",
    "/Game/Lighting/Materials/M_Emissive_Test.M_Emissive_Test"
}
local names={"Color","Base Color","BaseColor","EmissiveColor","Emissive Color","Tint","TintColor","LightColor","Light Color","Colour","DiffuseColor"}
local routes={}
local function mat(path)
    local m=StaticFindObject(path)
    if not valid(m) and type(LoadAsset)=="function" then m=attempt(function() return LoadAsset(path) end) end
    if valid(m) then return m end
end
local function vectorOK(mid,key,col)
    mid:SetVectorParameterValue(FName(key),col)
    local v=mid:K2_GetVectorParameterValue(FName(key))
    return v and type(v.R)=="number" and math.abs(v.R-col.R)<.002 and
        math.abs(v.G-col.G)<.002 and math.abs(v.B-col.B)<.002
end
local function material(c,i,d)
    local led=d.gain>0
    local typ=led and "LED" or "paint"
    local function color(scale)
        return {R=d.r*scale,G=d.g*scale,B=d.b*scale,A=1.0}
    end
    local function instance(path)
        local src=mat(path)
        if not src then return end
        local mid=c:CreateDynamicMaterialInstance(i,src,FName("None"))
        if valid(mid) then return mid end
    end
    local route=routes[typ]
    local gain=led and d.gain*CONFIG.glow or 1.0
    if route then
        local mid=instance(route.path)
        if mid then
            mid:SetVectorParameterValue(FName(route.key),color(route.flat and 1.0 or gain))
            return
        end
        routes[typ]=nil
    end
    local paths=led and emitPaths or {basePath}
    for _,path in ipairs(paths) do
        local mid=instance(path)
        if mid then
            for _,key in ipairs(names) do
                local ok=attempt(function()
                    return vectorOK(mid,key,{R=.137,G=.285,B=.531,A=1.0})
                end)
                if ok then
                    mid:SetVectorParameterValue(FName(key),color(gain))
                    routes[typ]={path=path,key=key}
                    log("MATERIAL_OK "..typ.." | "..path.." | "..key)
                    return
                end
            end
        end
    end
    -- An unknown light shader must not stop assembly. Keep failed lamps black.
    if led then
        once("LED_FALLBACK","LED_FALLBACK | no verified emissive parameter, using coloured lenses")
        local r=routes.paint
        if r then
            local mid=instance(r.path)
            if mid then
                mid:SetVectorParameterValue(FName(r.key),color(1.0))
                routes.LED={path=r.path,key=r.key,flat=true}
                return
            end
        end
    end
    local m=check(instance(basePath),"BasicShapeMaterial unavailable")
    m:SetVectorParameterValue(FName("Color"),color(1.0))
    routes[typ]={path=basePath,key="Color",flat=true}
    once("mat"..typ,"MATERIAL_UNVERIFIED "..typ.." | BasicShapeMaterial.Color")
end

local function identity()
    return {Rotation={X=0,Y=0,Z=0,W=1},Translation={X=0,Y=0,Z=0},Scale3D={X=1,Y=1,Z=1}}
end
local function actorKey(a)
    return a:GetFullName().."@"..tostring(a:GetAddress())
end
local function status(a)
    if not valid(a) or a:IsActorBeingDestroyed() then return end
    local name=a:GetFullName()
    if name:find("Default__",1,true) or name:find("SKEL_",1,true) or name:find("REINST_",1,true) then return end
    local dead=a:GetPropertyValue("IsDestroyed")
    if type(dead)~="boolean" then
        once("no_dead","SKIP | IsDestroyed unavailable")
        return
    end
    return dead
end
local function parts(a,cls)
    local list=a:GetComponentsByTag(cls,FName(TAG))
    local byBone={}
    local function collect(c)
        if not valid(c) then c=attempt(function() return c:get() end) end
        if not valid(c) or c:IsBeingDestroyed() then return end
        if not same(c:GetOwner(),a) or not c:ComponentHasTag(FName(TAG)) then return end
        local bone=c:GetAttachSocketName():ToString():lower()
        check(not byBone[bone],"duplicate tag on "..bone)
        byBone[bone]=c
    end
    if type(list)=="table" then
        for _,c in ipairs(list) do collect(c) end
    elseif list~=nil then
        list:ForEach(function(_,elem) collect(elem:get()) end)
    end
    return byBone
end
local function discard(a,c)
    if not valid(c) or not same(c:GetOwner(),a) then return end
    pcall(function() c:SetVisibility(false,false) end)
    pcall(function() c:ClearAllMeshSections() end)
    pcall(function() c:K2_DestroyComponent(a) end)
end
local function clear(a,cls)
    for _,c in pairs(parts(a,cls)) do discard(a,c) end
end
local function attach(a,mesh,cls,bone)
    local socket=FName(bone)
    check(mesh:DoesSocketExist(socket),"missing socket "..bone)
    local c=a:AddComponentByClass(cls,true,identity(),false)
    check(valid(c),"AddComponentByClass failed")
    local ok,err=pcall(function()
        check(same(c:GetOwner(),a),"component owner mismatch")
        c:SetVisibility(false,false)
        c:SetCollisionEnabled(0)
        c:SetGenerateOverlapEvents(false)
        c:SetCollisionResponseToAllChannels(0)
        c:SetCastShadow(false)
        c:SetMobility(2)
        c:SetComponentTickEnabled(false)
        c:SetPropertyValue("ComponentTags",{FName(TAG)})
        check(c:ComponentHasTag(FName(TAG)),"could not tag new component")
        check(c:K2_AttachToComponent(mesh,socket,2,2,2,false)==true,"attachment rejected")
        check(same(c:GetAttachParent(),mesh),"wrong parent")
        check(c:GetAttachSocketName():ToString():lower()==bone,"wrong bone")
        check(same(parts(a,cls)[bone],c),"tagged component not enumerable")
    end)
    if not ok then discard(a,c);error(err,0) end
    return c
end
local function verifyBuffers(c,d)
    local ok,nv,ni=pcall(function()
        local sections=c:GetPropertyValue("ProcMeshSections")
        local first=sections[1]
        return #first.ProcVertexBuffer,#first.ProcIndexBuffer
    end)
    if ok and type(nv)=="number" and type(ni)=="number" then
        check(nv==d.nv and ni==3*d.nt,"empty/incorrect TArray buffers: "..nv.."/"..ni)
        once("arrays","ARRAY_OK | "..nv.." vertices / "..ni.." indices")
    else
        once("array_read","ARRAY_COUNTS_UNAVAILABLE | checking GetNumSections only")
    end
end
local function section(c,group,i)
    local d=group[i]
    local v,n,f=decode(group,d)
    c:CreateMeshSection(i-1,v,f,n,{},{},{},false)
    check(c:GetNumSections()==i,"CreateMeshSection failed at "..group.bone.." #"..i)
    if i==1 then verifyBuffers(c,d) end
    material(c,i-1,d)
    if i==#group then
        c:SetVisibility(true,false)
        if CONFIG.debug then log("PART_OK "..group.bone.." sections="..i) end
    end
end
local function step(a,cls,t,job)
    local mesh=a:GetPropertyValue("Mesh")
    check(valid(mesh) and same(mesh:GetOwner(),a),"vehicle Mesh not ready")
    local pieces=parts(a,cls)
    local budget=2300
    for _,group in ipairs(t.groups) do
        local bone=group.bone
        local c=pieces[bone]
        if not c then c=attach(a,mesh,cls,bone) end
        check(same(c:GetAttachParent(),mesh),"mesh changed; component no longer attached")
        local count=c:GetNumSections()
        check(count>=0 and count<=#group,"unexpected section count")
        while count<#group do
            local d=group[count+1]
            if budget<2300 and d.nv>budget then return false end
            job.stage=bone.." #"..(count+1).." "..d.label
            if CONFIG.debug then log("SECTION "..t.name.." | "..job.stage) end
            section(c,group,count+1)
            count=count+1
            budget=budget-d.nv
            if budget<=0 and count<#group then return false end
        end
        c:SetVisibility(true,false)
        if budget<2300 and group~=t.groups[#t.groups] then return false end
    end
    return true
end
local active,queue=nil,{}
local known={}
local live=true
local cycle=math.ceil(CONFIG.scan/CONFIG.interval)
local idle=cycle
local timer
local failures=0
local function list(t)
    local ok,actors=pcall(FindAllOf,t.class)
    if ok and type(actors)=="table" then return actors end
    if not ok and CONFIG.debug then once("find"..t.name,"WAIT_CLASS "..t.name.." | "..tostring(actors)) end
    return {}
end
local function find(job)
    for _,a in ipairs(list(job.tank)) do
        if valid(a) and actorKey(a)==job.key then return a end
    end
end
local function report()
    local ok,bad,dead=0,0,0
    for _,s in pairs(known) do
        if s=="ok" then ok=ok+1 elseif s=="failed" then bad=bad+1 elseif s=="wreck" then dead=dead+1 end
    end
    log(("STATUS on=%s decorated=%d failed=%d wrecks=%d waiting=%d active=%s"):format(
        tostring(live),ok,bad,dead,#queue,active and active.tank.name or "-"))
end
local function scan(cls)
    local seen={}
    queue={}
    for _,t in ipairs(TANKS) do
        if t.groups then
            for _,a in ipairs(list(t)) do
                local dead=attempt(function() return status(a) end)
                if dead~=nil then
                    local key=actorKey(a)
                    if not seen[key] then
                        seen[key]=true
                        if dead or not live then
                            if known[key]~="wreck" then
                                clear(a,cls)
                                known[key]="wreck"
                            end
                        elseif known[key]~="ok" and known[key]~="failed" then
                            queue[#queue+1]={key=key,tank=t,stage="start"}
                        end
                    end
                end
            end
        end
    end
    for key in pairs(known) do if not seen[key] then known[key]=nil end end
    if CONFIG.debug then report() end
end
local function tick()
    if not active and #queue==0 and idle<cycle then idle=idle+1;return end
    local cls=StaticFindObject(PMC)
    if not valid(cls) then
        idle=0
        once("missing","NO_PMC | ProceduralMeshComponent is not loaded, waiting")
        return
    end
    if not active and #queue==0 then
        scan(cls);idle=0
    end
    if not live or (not active and #queue==0) then return end
    active=active or table.remove(queue,1)
    if not active then return end
    local job=active
    local a=find(job)
    if not valid(a) then active=nil;return end
    local dead=status(a)
    if dead~=false then
        if dead then clear(a,cls);known[job.key]="wreck" end
        active=nil;return
    end
    local t=job.tank
    if job.stage=="start" then
        local mesh=a:GetPropertyValue("Mesh")
        if not valid(mesh) then active=nil;return end
        for _,bone in ipairs(PARTS) do
            if not mesh:DoesSocketExist(FName(bone)) then
                once("socket"..t.name..bone,"SKIP "..t.name.." | socket not ready: "..bone)
                active=nil;return
            end
        end
        log("BUILD "..t.name.." | "..a:GetFName():ToString())
    end
    local ok,done=pcall(step,a,cls,t,job)
    if not ok then
        known[job.key]="failed";active=nil
        log("BUILD_FAILED "..t.name.." | "..job.stage.." | "..tostring(done))
        pcall(clear,a,cls)
    elseif done then
        known[job.key]="ok";active=nil
        log("ATTACHED "..t.name.." | body + turret + main_gun_spring | "..a:GetFName():ToString())
    end
end
local function update()
    if failures>=3 then return false end
    local ok,err=pcall(tick)
    if not ok then
        failures=failures+1;idle=0;active=nil;queue={}
        log("UPDATE_ERROR "..tostring(err))
        if failures>=3 then log("PAUSED | use nyc_retry after checking log") end
    end
    return false
end
local function cmd(key,f)
    if type(RegisterConsoleCommandHandler)=="function" then
        pcall(RegisterConsoleCommandHandler,key,function()
            ExecuteInGameThread(function()
                local ok,err=pcall(f);if not ok then log("COMMAND_ERROR "..tostring(err)) end
            end)
            return true
        end)
    end
end
local function reset(enable)
    live=enable;active=nil;queue={};known={};idle=cycle;failures=0;routes={};messages={}
    log(enable and "SCAN requested" or "OFF | removing decorations")
end
local function start()
    log("v"..VERSION.." | UE4SS 4.x | visual components only")
    local loaded=0
    for _,t in ipairs(TANKS) do
        if CONFIG[t.name] then
            local ok,result=pcall(unpackPak,t)
            if ok then t.groups=result;loaded=loaded+1
            else log("PAK_SKIP "..t.name.." | "..tostring(result)) end
        end
    end
    if loaded==0 then log("STOP | no readable PAKs");return end
    cmd("nyc_status",report)
    cmd("nyc_debug",function()
        CONFIG.debug=not CONFIG.debug
        log("DEBUG "..tostring(CONFIG.debug))
        report()
    end)
    cmd("nyc_retry",function() reset(true) end)
    cmd("nyc_off",function() reset(false) end)
    cmd("nyc_on",function() reset(true) end)
    if type(LoopInGameThreadWithDelay)=="function" then
        local ok,h=pcall(LoopInGameThreadWithDelay,CONFIG.interval,update)
        if ok and h~=false then timer=h;log("READY | game thread");return end
    end
    if type(ExecuteWithDelay)=="function" and type(ExecuteInGameThread)=="function" then
        local function later()
            ExecuteWithDelay(CONFIG.interval,function()
                ExecuteInGameThread(function() update();later() end)
            end)
        end
        later();log("READY | compatibility timer");return
    end
    log("STOP | missing UE4SS game thread timer")
end
start()
