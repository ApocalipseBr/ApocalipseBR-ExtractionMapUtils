require 'ISUI/ISButton'
require 'ISUI/ISPanel'
require 'ISUI/ISTextEntryBox'

local Client=require 'ApocWallet/MarketClient'
local P=require 'ApocWallet/MarketProtocol'
local Form={}
local border={r=0.45,g=0.65,b=0.51,a=1}
local invalidBorder={r=0.96,g=0.37,b=0.40,a=1}

local function canTrade(win)
    local s=win.marketSession
    return not win.closed and s.state=='connected'
        and not s.pending and not s.transaction and not win.marketModal
end

local function activeRow(win)
    local form=win.marketTradeForm
    local selected=win.list.items[win.list.selected]
    if form.row and canTrade(win) and win.marketSession.mode==form.mode
        and win.marketInspected==form.row and selected and selected.item==form.row then
        return form.row
    end
end

function Form.close(win)
    local form=win.marketTradeForm
    if not form or not form.row then return end
    form.row=nil
    form.entry:unfocus()
    form:setVisible(false)
    win.marketChat:setVisible(true)
end

function Form.layout(win)
    local form=win.marketTradeForm
    if not form.row then return end
    local x,y,w,h=win:R(win.L.log)
    local fontHeight=win.fontHeight
    form:setX(x+2); form:setY(y+2)
    w,h=math.max(1,w-4),math.max(1,h-4)
    form:setWidth(w); form:setHeight(h)

    local managing=form.mode=='expired'
    form.entry:setVisible(not managing)
    form.ok:setVisible(not managing)
    form.repost:setVisible(managing)
    form.recover:setVisible(managing)
    if managing then
        form.cancel:setVisible(false)
        local gap=4
        local width=math.max(1,math.floor((w-gap)/2))
        local height=math.min(h,fontHeight+14)
        local yOffset=math.floor((h-height)/2)
        for index,button in ipairs(form.manageButtons) do
            button:setX((index-1)*(width+gap)); button:setY(yOffset)
            button:setWidth(width); button:setHeight(height)
            button:setTitle(form.fit(getText(form.manageLabels[index]),width-8))
        end
        return
    end

    local tm=getTextManager()
    local selling=form.mode=='inventory'
    form.ok:setTitle(getText(selling and 'UI_ApocWallet_MarketSellConfirm' or 'UI_ApocWallet_MarketBuy'))
    local cancelWidth=selling and tm:MeasureStringX(UIFont.Small,form.cancel.title)+12 or 0
    local buttonGap=selling and 4 or 0
    form.cancel:setVisible(selling)
    local okWidth=tm:MeasureStringX(UIFont.Small,form.ok.title)+12
    local bodyWidth=math.max(1,w-okWidth-cancelWidth-buttonGap-8)
    local buttonHeight=math.min(h,fontHeight+14)
    local buttonY=math.floor((h-buttonHeight)/2)
    form.ok:setX(w-okWidth-cancelWidth-buttonGap); form.ok:setY(buttonY)
    form.ok:setWidth(okWidth); form.ok:setHeight(buttonHeight)
    form.cancel:setX(w-cancelWidth); form.cancel:setY(buttonY)
    form.cancel:setWidth(cancelWidth); form.cancel:setHeight(buttonHeight)

    local fieldWidth=math.max(1,math.min(math.floor(bodyWidth*0.45),tm:MeasureStringX(UIFont.Small,'00000000')+12))
    local fieldHeight=math.min(h,fontHeight+5)
    local twoLines=h>=fontHeight+fieldHeight
    form.fieldY=twoLines and h-fieldHeight or math.floor((h-fieldHeight)/2)
    form.fieldLabelY=form.fieldY+math.floor((fieldHeight-fontHeight)/2)
    form.entry:setX(bodyWidth-fieldWidth); form.entry:setY(form.fieldY)
    form.entry:setWidth(fieldWidth); form.entry:setHeight(fieldHeight)
    form.heading=twoLines and form.fit(getText('UI_ApocWallet_MarketYou')..': '..form.row.code,bodyWidth-4) or nil

    local max=form.count and P.MAX_PRICE or form.row.count
    local labelKey=form.count and 'UI_ApocWallet_MarketSellUnitPrice' or 'UI_ApocWallet_MarketSellQuantity'
    local width=bodyWidth-fieldWidth-7
    local label=getText(labelKey,max)
    if not form.count and tm:MeasureStringX(UIFont.Small,label)>width then
        label=getText('UI_ApocWallet_MarketSellQuantityShort',max)
    end
    form.label=form.fit(label,width)
    form.entry.borderColor=form.invalid and invalidBorder or border
    form.entry:setTooltip(getText(form.invalid and 'UI_ApocWallet_MarketSellInvalid'
        or form.count and 'UI_ApocWallet_MarketPriceFmt' or 'UI_ApocWallet_MarketQuantityFmt',max))
    form.errorHeading=form.invalid and twoLines and form.fit(getText('UI_ApocWallet_MarketSellInvalid',max),bodyWidth-4) or nil
end

local function confirm(win)
    local form=win.marketTradeForm
    if not form.row then return end
    if form.mode=='expired' then return end
    if not activeRow(win) then Form.close(win); return end

    local max=form.count and P.MAX_PRICE or form.row.count
    local text=form.entry:getText()
    local value=text:match('^%d+$') and tonumber(text)
    if not P.integer(value,1,max) then
        form.invalid=true
        Form.layout(win)
        form.entry:focus()
        form.entry:selectAll()
        return
    end
    form.invalid=false
    if form.mode=='market' then
        local row=form.row
        Form.close(win)
        Client.buy(win.marketSession,row,value)
        return
    end
    if not form.count then
        form.count=value
        form.entry:setText('')
        Form.layout(win)
        form.entry:focus()
        return
    end

    local row,count=form.row,form.count
    Form.close(win)
    Client.post(win.marketSession,row,count,value)
end

local function manage(win,command)
    if win.marketTradeForm.mode~='expired' then return end
    local row=activeRow(win)
    if not row then return end
    Form.close(win)
    Client.manage(win.marketSession,row,command)
end

function Form.open(win,row)
    if not canTrade(win) then return end
    local form=win.marketTradeForm
    local mode=win.marketSession.mode
    if form.row~=row or form.mode~=mode then
        form.row,form.mode,form.count,form.invalid=row,mode,nil,false
        if mode~='expired' then form.entry:setText('1') end
        Form.layout(win)
        win.marketChat:setVisible(false)
        form:setVisible(true)
        if mode~='expired' then
            form.entry:focus()
            form.entry:selectAll()
        end
    elseif mode~='expired' then
        form.entry:focus()
    end
end

function Form.attach(win,fit)
    local form=ISPanel:new(0,0,1,1)
    form:initialise()
    form:instantiate()
    form.background=false
    form.fit=fit
    local function add(control)
        control:initialise()
        control:instantiate()
        form:addChild(control)
        return control
    end
    form.entry=add(ISTextEntryBox:new('',0,0,1,1))
    form.entry:setFont(UIFont.Small)
    form.entry:setOnlyNumbers(true)
    form.entry:setMaxTextLength(#tostring(P.MAX_PRICE))
    form.entry.onCommandEntered=function() confirm(win) end
    form.entry.onTextChange=function()
        if form.invalid then
            form.invalid=false
            Form.layout(win)
        end
    end

    form.ok=add(ISButton:new(0,0,1,1,getText('UI_ApocWallet_MarketSellConfirm'),win,confirm))
    form.cancel=add(ISButton:new(0,0,1,1,'X',win,Form.close))
    form.ok.borderColor=border
    form.cancel.borderColor=invalidBorder
    form.ok.backgroundColor={r=0.05,g=0.13,b=0.08,a=0.9}
    form.cancel.backgroundColor={r=0.15,g=0.04,b=0.05,a=0.9}
    form.cancel.textColor=invalidBorder
    form.cancel:setTooltip(getText('UI_ApocWallet_MarketSellCancel'))
    form.repost=add(ISButton:new(0,0,1,1,'',win,function(target) manage(target,'MarketRepost') end))
    form.recover=add(ISButton:new(0,0,1,1,'',win,function(target) manage(target,'MarketRecover') end))
    form.manageButtons={form.repost,form.recover}
    form.manageLabels={'UI_ApocWallet_MarketRepostShort','UI_ApocWallet_MarketRecoverShort'}
    form.repost:setTooltip(getText('UI_ApocWallet_MarketRepost'))
    form.recover:setTooltip(getText('UI_ApocWallet_MarketRecover'))
    for _,button in ipairs(form.manageButtons) do
        button.borderColor=border
        button.backgroundColor=form.ok.backgroundColor
    end
    function form:render()
        if self.mode=='expired' then return end
        if self.errorHeading then
            self:drawText(self.errorHeading,2,0,0.96,0.37,0.40,1,UIFont.Small)
        elseif self.heading then
            self:drawText(self.heading,2,0,0.6,0.95,0.69,1,UIFont.Small)
        end
        self:drawText(self.label,2,self.fieldLabelY,0.85,0.95,0.85,1,UIFont.Small)
    end
    form:setVisible(false)
    win.marketTradeForm=form
    win:addChild(form)
end

return Form
