local Confirm={}
local positive={yes=true,ok=true,okay=true,confirm=true,retry=true,["retry raid"]=true,["retry run"]=true,["retry trial"]=true,["retry challenge"]=true,["confirm retry"]=true,["yes retry"]=true,["yes restart"]=true,restart=true,continue=true}
local negative={no=true,cancel=true,back=true}
local function normalize(text)return (text or ""):lower():gsub("[%p%c]"," "):gsub("%s+"," "):match("^%s*(.-)%s*$")end

function Confirm.matches(texts,captions)
    if #captions<2 or #captions>4 then return false end
    local combined=table.concat(texts," "):lower()
    local topic=combined:find("retry",1,true) or combined:find("restart",1,true) or combined:find("replay",1,true)
    local question=combined:find("?",1,true) or combined:find("are you sure",1,true) or combined:find("confirm",1,true)
    if not topic or not question then return false end
    for _,word in ipairs({"robux","purchase","buy","cost","spend","payment","key","keys"})do
        if combined:find("%f[%a]"..word.."%f[%A]") then return false end
    end
    if combined:find("r$",1,true) then return false end
    local accept,cancel=false,false
    for _,caption in ipairs(captions)do
        accept=accept or positive[normalize(caption)]==true
        cancel=cancel or negative[normalize(caption)]==true
    end
    return accept and cancel
end

local function visible(object,root)
    local current=object
    while current and current~=root do
        if current:IsA("GuiObject") and not current.Visible then return false end
        if current:IsA("ScreenGui") and not current.Enabled then return false end
        current=current.Parent
    end
    return current==root
end
local function caption(button)
    if button:IsA("TextButton") and button.Text~="" then return button.Text end
    for _,label in ipairs(button:QueryDescendants("TextLabel"))do
        if label.Visible and label.Text~="" then return label.Text end
    end
    return ""
end

function Confirm.accept(root,activate,seen)
    for _,button in ipairs(root:QueryDescendants("TextButton, ImageButton"))do
        if not seen[button] and button.Active and visible(button,root) and positive[normalize(caption(button))] then
            local scope=button.Parent
            for _=1,6 do
                if not scope or scope==root or scope:IsA("ScreenGui") then break end
                if scope:IsA("GuiObject") then
                    local objects=scope:QueryDescendants("TextLabel, TextButton, ImageButton")
                    if #objects>50 then break end
                    local texts,captions={},{}
                    for _,object in ipairs(objects)do
                        if visible(object,root) then
                            if object:IsA("GuiButton") then table.insert(captions,caption(object))
                            elseif object.Text~="" then table.insert(texts,object.Text)end
                        end
                    end
                    if Confirm.matches(texts,captions) then
                        local ok,result=pcall(activate,button)
                        if ok and result~=false then seen[button]=true;return true end
                        return false
                    end
                end
                scope=scope.Parent
            end
        end
    end
    return false
end

return Confirm
