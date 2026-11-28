local Confirm=require("../src/RetryConfirm")
assert(Confirm.matches({"Retry Raid","Are you sure?"},{"Yes","Cancel"}))
assert(Confirm.matches({"Retry the same trial?"},{"Confirm","No"}))
assert(Confirm.matches({"Replay this raid?"},{"OK","Cancel"}))
assert(not Confirm.matches({"Raid completed"},{"Retry","Lobby"}))
assert(not Confirm.matches({"Retry?"},{"Yes"}))
assert(not Confirm.matches({"Retry purchase for 100 Robux?"},{"Yes","Cancel"}))
assert(not Confirm.matches({"Retry costs a key?"},{"Confirm","Cancel"}))
assert(not Confirm.matches({"Save settings?"},{"Confirm","Cancel"}))
assert(not Confirm.matches({"Retry?"},{"Yes","Cancel","Other","Other2","Other3"}))
local function object(class,parent,text)
    local self={Parent=parent,Text=text or "",Visible=true,Enabled=true,Active=true,children={}}
    function self:IsA(name)
        return name==class or name=="GuiObject" and (class=="Frame" or class=="TextLabel" or class=="TextButton") or name=="GuiButton" and class=="TextButton"
    end
    function self:QueryDescendants(selector)
        local found={}
        local function visit(node)
            for _,child in ipairs(node.children)do
                if selector:find(child.class,1,true) then table.insert(found,child)end
                visit(child)
            end
        end
        visit(self);return found
    end
    self.class=class
    if parent then table.insert(parent.children,self)end
    return self
end
local root=object("PlayerGui")
local screen=object("ScreenGui",root)
local dialog=object("Frame",screen)
object("TextLabel",dialog,"Retry this raid?")
local yes=object("TextButton",dialog,"Yes")
object("TextButton",dialog,"Cancel")
local seen={}
local clicks=0
local function activate(button)assert(button==yes);clicks+=1;return true end
dialog.Visible=false
assert(not Confirm.accept(root,activate,seen) and clicks==0)
dialog.Visible=true
assert(Confirm.accept(root,activate,seen) and clicks==1)
assert(not Confirm.accept(root,activate,seen) and clicks==1)
seen={};screen.Enabled=false
assert(not Confirm.accept(root,activate,seen) and clicks==1)
screen.Enabled=true
assert(not Confirm.accept(root,function()return false end,seen) and seen[yes]==nil)
print("Retry confirmation scoping, visibility, purchase exclusions and single-click checks passed")
