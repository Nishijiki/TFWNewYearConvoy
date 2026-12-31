-- Lua 5.4. Run from the repository root. No game files are modified.
local frame, commands, actors = nil, {}, {}
local function obj()
    local o={}
    function o:IsValid() return not self.gone end
    function o:GetAddress() return self end
    function o:GetPropertyValue(k) return self[k] end
    function o:SetPropertyValue(k,v) self[k]=v end
    return o
end
local function name(n) return {ToString=function() return n end} end
function FName(n) return n end
function StaticFindObject() return obj() end
function RegisterConsoleCommandHandler(k,f) commands[k]=f end
function ExecuteInGameThread(f) f() end
function LoopInGameThreadWithDelay(ms,f) assert(ms>0);frame=f;return 1 end
function FindAllOf(k) return actors[k] end
local function nop() end
local function vehicle(id)
    local a=obj()
    a.Mesh=obj();a.IsDestroyed=false;a.parts={}
    function a:GetFullName() return id end
    function a:GetFName() return name(id) end
    function a:IsActorBeingDestroyed() return false end
    function a.Mesh:GetOwner() return a end
    function a.Mesh:DoesSocketExist(n) return n=='body' or n=='turret' or n=='main_gun_spring' end
    function a:GetComponentsByTag(_,tag)
        local found={}
        for _,c in ipairs(self.parts) do if c:IsValid() and c:ComponentHasTag(tag) then table.insert(found,c) end end
        return found
    end
    function a:AddComponentByClass()
        local c=obj();table.insert(self.parts,c);c.n=0;c.tris=0
        function c:GetOwner() return a end
        function c:IsBeingDestroyed() return self.gone end
        function c:ComponentHasTag(k) return self.ComponentTags[1]==k end
        function c:K2_AttachToComponent(p,k) self.p=p;self.bone=k;return true end
        function c:GetAttachParent() return self.p end
        function c:GetAttachSocketName() return name(self.bone) end
        function c:SetVisibility(v) self.visible=v end
        function c:SetCollisionEnabled(i) assert(i==0) end
        function c:SetGenerateOverlapEvents(v) assert(not v) end
        c.SetCollisionResponseToAllChannels=nop;c.SetCastShadow=nop;c.SetMobility=nop;c.SetComponentTickEnabled=nop
        function c:GetNumSections() return self.n end
        function c:CreateMeshSection(i,v,f,n,u,col,t,phys)
            assert(not phys and i==self.n and #v==#n and #f%3==0)
            for _,x in ipairs(f) do assert(x>=0 and x<#v) end
            self.n=self.n+1;self.tris=self.tris+#f//3
        end
        function c:CreateDynamicMaterialInstance()
            local m=obj()
            function m:SetVectorParameterValue(_,v) self.color=v end
            function m:K2_GetVectorParameterValue() return self.color end
            return m
        end
        c.ClearAllMeshSections=nop
        function c:K2_DestroyComponent() self.gone=true end
        return c
    end
    return a
end
local function check(a,expected)
    local n,t=0,0
    for _,c in ipairs(a.parts) do if c:IsValid() then
        assert(c.visible and c.n>0);n=n+1;t=t+c.tris
    end end
    assert(n==(expected>0 and 3 or 0) and t==expected, a:GetFullName()..' triangles '..t)
end
local function run() for _=1,350 do frame() end end
local t,m=vehicle('T90'),vehicle('Merkava')
actors.BP_AI_Euruska_T90_C={t}
actors.BP_AI_Europa_Merkava_C={}
dofile('TFWNYConvoy/Scripts/main.lua')
run();check(t,53468);check(m,0)
actors.BP_AI_Europa_Merkava_C={m};run();check(t,53468);check(m,61124)
commands.nyc_off();run();check(t,0);check(m,0)
commands.nyc_on();run();check(t,53468);check(m,61124)
t.IsDestroyed=true;run();check(t,0);check(m,61124)
commands.nyc_status()
print('PASS')
