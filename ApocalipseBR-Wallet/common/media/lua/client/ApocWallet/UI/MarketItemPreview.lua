require 'ISUI/ISPanel'

local Preview={}

local itemCache={}
local unknownIcon
local function scriptItem(fullType)
    if type(fullType)~='string' or fullType=='' then return nil end
    local item=getScriptManager():FindItem(fullType,false)
    return item and item:getFullName()==fullType and item or nil
end

local function fallbackIcon()
    if unknownIcon==nil then unknownIcon=getTexture('media/ui/foraging/questionMark.png') or false end
    return unknownIcon
end

local function itemDetails(fullType)
    local details=itemCache[fullType]
    if details then return details end

    local item=scriptItem(fullType)
    local texture=item and item:getNormalTexture()
    local icon=not texture and item and item:getIcon()
    if icon and icon~='' then texture=getTexture('Item_'..icon) end

    local shortType=fullType:match('([^.]+)$') or fullType
    local readable=shortType:gsub('(%u)(%u%l)','%1 %2'):gsub('([%l%d])(%u)','%1 %2'):gsub('_+',' ')
    local displayName=item and item:getDisplayName()
    if not displayName or displayName=='' or displayName==fullType or displayName==shortType then
        displayName=readable
    end

    details={script=item,icon=texture or fallbackIcon(),name=displayName,shortType=shortType,readable=readable}
    itemCache[fullType]=details
    return details
end

local function findIdentifier(name,identifier)
    local first,last=name:find(identifier,1,true)
    while first do
        local before=first>1 and name:sub(first-1,first-1) or ''
        local after=name:sub(last+1,last+1)
        if not before:match('[%w_.]') and not after:match('[%w_.]') then return first,last end
        first,last=name:find(identifier,last+1,true)
    end
end

function Preview.describe(row)
    local fullType,name=row.type,row.name
    if type(fullType)~='string' or fullType=='' then return name or '',fallbackIcon() or nil end

    local details=itemDetails(fullType)
    if not name or name=='' or name==details.shortType then
        name=details.name
    else
        local first,last=findIdentifier(name,fullType)
        if not first and details.shortType~=details.readable then
            first,last=findIdentifier(name,details.shortType)
        end
        if first then name=name:sub(1,first-1)..details.name..name:sub(last+1) end
    end
    return name,details.icon or nil
end

local function scrollLimit(content,view)
    return math.max(0,content-view)
end

function Preview.create(win)
    local pane=ISPanel:new(0,0,1,1)
    pane:initialise()
    pane:instantiate()
    pane:setVisible(false)
    win:addChild(pane)

    function pane:render()
        if not self.item then return end
        local tooltip=self.tooltip
        local width,height=self:getWidth(),self:getHeight()
        self.offsetX=math.min(self.offsetX,scrollLimit(tooltip:getWidth(),width))
        self.offsetY=math.min(self.offsetY,scrollLimit(tooltip:getHeight(),height))
        tooltip:setX(self:getAbsoluteX()-self.offsetX)
        tooltip:setY(self:getAbsoluteY()-self.offsetY)
        self:setStencilRect(0,0,width,height)
        self.item:DoTooltip(tooltip)
        self:clearStencilRect()
    end

    function pane:onMouseWheel(delta)
        if not self.item then return false end
        if isShiftKeyDown() then
            self.offsetX=math.max(0,math.min(self.offsetX+delta*24,scrollLimit(self.tooltip:getWidth(),self:getWidth())))
        else
            self.offsetY=math.max(0,math.min(self.offsetY+delta*24,scrollLimit(self.tooltip:getHeight(),self:getHeight())))
        end
        return true
    end
    return pane
end

function Preview.show(pane,row,player)
    pane.item=nil
    pane.offsetX,pane.offsetY=0,0
    local fullType=row and row.type
    local script=type(fullType)=='string' and fullType~='' and itemDetails(fullType).script
    if script then
        local ok,item=pcall(instanceItem,script)
        if ok then pane.item=item end
    end

    pane:setVisible(pane.item~=nil)
    if not pane.item then return end

    pane.tooltip=pane.tooltip or ObjectTooltip.new()
    pane.tooltip:setCharacter(player)
    pane.tooltip:setWidth(50)
    pane.tooltip:setMeasureOnly(true)
    pane.item:DoTooltip(pane.tooltip)
    pane.tooltip:setMeasureOnly(false)
end

return Preview
