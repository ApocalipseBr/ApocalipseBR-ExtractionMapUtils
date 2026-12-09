require 'ISUI/ISButton'
require 'ISUI/ISTextBox'
require 'ISUI/ISContextMenu'
require 'ISUI/ISScrollingListBox'
local Client=require 'ApocWallet/MarketClient'
local Portrait=require 'ApocWallet/OperatorPortrait'
local P=require 'ApocWallet/MarketProtocol'
local Preview=require 'ApocWallet/UI/MarketItemPreview'
local Panel={}
local MARKET_VIEWS={
    {'market','UI_ApocWallet_MarketViewListings','UI_ApocWallet_MarketBrowse'},
    {'inventory','UI_ApocWallet_MarketSellItem','UI_ApocWallet_MarketInventory'},
    {'expired','UI_ApocWallet_MarketExpired','UI_ApocWallet_MarketExpiredShort'},
}
local ITEM_ICON_X=4
local ITEM_ICON_PADDING=6
local function rowTextX(win)
    return ITEM_ICON_X+win.fontHeight*2+ITEM_ICON_PADDING
end
local function speakerName(speaker,name)
    if name then return name end
    return getText(speaker=='operator' and 'UI_ApocWallet_MarketOperator' or
        speaker=='drone' and 'UI_ApocWallet_CourierDrone' or 'UI_ApocWallet_MarketYou')
end
local function fit(text,width)
    local tm=getTextManager()
    while #text>0 and tm:MeasureStringX(UIFont.Small,text)>width do
        local start=#text
        while start>1 and text:byte(start)>=128 and text:byte(start)<192 do start=start-1 end
        text=text:sub(1,start-1)
    end
    return text
end
local function buttonLabel(key,width,shortKey)
    local text=getText(key)
    if shortKey and getTextManager():MeasureStringX(UIFont.Small,text)>width then
        text=getText(shortKey)
    end
    return fit(text,width)
end
local function addChatMessage(chat,message)
    local width=chat.width-22
    if width<=0 then return end

    local tm=getTextManager()
    local speaker={speaker=message.speaker}
    local text=speakerName(message.speaker,message.name)..': '..message.text
    local line=''
    for word in text:gmatch('%S+') do
        local candidate=line=='' and word or line..' '..word
        if tm:MeasureStringX(UIFont.Small,candidate)<=width then
            line=candidate
        else
            if line~='' then chat:addItem(line,speaker) end
            -- Split only tokens that exceed the full line width.
            while tm:MeasureStringX(UIFont.Small,word)>width do
                local part=fit(word,width)
                if part=='' then part=word:match('^.[\128-\191]*') end
                chat:addItem(part,speaker)
                word=word:sub(#part+1)
            end
            line=word
        end
    end
    if line~='' then chat:addItem(line,speaker) end
end
local function selected(win)
    local row=win.list.items[win.list.selected]
    return row and row.item or nil
end
function Panel.chat(win)
    local chat=win.marketChat
    if not chat then return end
    local scroll=chat:getYScroll()
    local bottom=-scroll>=math.max(0,chat:getScrollHeight()-chat:getHeight())-win.fontHeight
    chat:clear()
    chat:setScrollHeight(0)
    for _,message in ipairs(win.marketSession.dialogue.history) do
        addChatMessage(chat,message)
    end
    local maxScroll=math.max(0,chat:getScrollHeight()-chat:getHeight())
    chat:setYScroll(bottom and -maxScroll or math.max(-maxScroll,scroll))
end
local function prompt(win,key,max,callback)
    if win.marketModal then return end
    local box
    box=ISTextBox:new(win:getX(),win:getY(),340,180,getText(key,max),'1',win,function(target,button)
        target.marketModal=nil
        if button.internal~='OK' or target.closed then return end
        local value=tonumber(button.parent.entry:getText())
        if not P.integer(value,1,max) then
            target.marketSession.dialogue:enqueue('operator','UI_ApocWallet_MarketInvalidAmount'); return
        end
        callback(value)
    end,win.playerIndex)
    win.marketModal=box
    box:initialise(); box:addToUIManager()
    box.entry:setOnlyNumbers(true)
    box.maxChars=10
end
function Panel.action(win)
    local s=win.marketSession
    if s.pending or s.transaction then return end
    if s.state~='connected' then Client.tune(s); return end
    local row=selected(win)
    if not row then return end
    if s.mode=='expired' then
        local menu=ISContextMenu.get(win.playerIndex,getMouseX(),getMouseY())
        menu:addOption(getText('UI_ApocWallet_MarketRecover'),s,function() Client.manage(s,row,'MarketRecover') end)
        menu:addOption(getText('UI_ApocWallet_MarketRepost'),s,function() Client.manage(s,row,'MarketRepost') end)
        return
    end
    prompt(win,'UI_ApocWallet_MarketQuantityFmt',row.count,function(count)
        if s.mode=='inventory' then
            prompt(win,'UI_ApocWallet_MarketPriceFmt',10000000,function(price) Client.post(s,row,count,price) end)
        else Client.buy(s,row,count) end
    end)
end
function Panel.search(win)
    local s=win.marketSession
    if s.state~='connected' then win:nextSkin(); return end
    if s.pending or s.transaction or win.marketModal then return end
    local box=ISTextBox:new(win:getX(),win:getY(),340,180,getText('UI_ApocWallet_MarketSearchHint'),s.query,win,function(target,button)
        target.marketModal=nil
        if button.internal~='OK' or target.closed then return end
        Client.page(s,s.mode,1,button.parent.entry:getText():gsub('[%c]',''):sub(1,100))
    end,win.playerIndex)
    win.marketModal=box; box:initialise(); box:addToUIManager(); box.maxChars=100
end
local function setMarketViewsVisible(win,visible)
    for _,button in ipairs(win.marketViews) do button:setVisible(visible) end
end
local function closePreview(win)
    win.marketInspected=nil
    Preview.show(win.marketPreview,nil,win.player)
    win.marketPreviewClose:setVisible(false)
    setMarketViewsVisible(win,win.marketSession.state=='connected')
end
function Panel.layout(win)
    local s=win.marketSession
    if not s then return end
    local connected=s.state=='connected'
    local keys={
        {win.refreshButton,1,connected and (s.mode=='inventory' and 'UI_ApocWallet_MarketPost' or s.mode=='expired' and 'UI_ApocWallet_MarketManage' or 'UI_ApocWallet_MarketBuy') or 'UI_ApocWallet_MarketTune'},
        {win.skinButton,2,connected and 'UI_ApocWallet_MarketSearch' or 'UI_ApocWallet_Skin',connected and 'UI_ApocWallet_MarketSearchShort'},
        {win.marketPrev,3,'UI_ApocWallet_MarketPrevious'}, {win.marketNext,4,'UI_ApocWallet_MarketNext'},
        {win.marketClearSearch,5,'UI_ApocWallet_MarketClearSearch','UI_ApocWallet_MarketClearSearchShort'},
        {win.walletCloseButton,6,'UI_ApocWallet_MarketHangup'},
    }
    for _,pair in ipairs(keys) do
        local b,slot=pair[1],pair[2]
        local x,y,w,h=win:R(win.L.keys[slot])
        b:setX(x); b:setY(y); b:setWidth(w); b:setHeight(h)
        b:setTitle(buttonLabel(pair[3],w-6,pair[4]))
    end
    win.skinButton:setTooltip(getText(connected and 'UI_ApocWallet_MarketSearch' or 'UI_ApocWallet_SkinTooltip'))
    local busy=s.pending~=nil or s.transaction~=nil
    win.refreshButton:setEnable(not busy)
    win.skinButton:setEnable(not busy)
    win.marketPrev:setEnable(connected and not busy and s.page>1)
    win.marketNext:setEnable(connected and not busy and s.page<s.pages)
    win.marketClearSearch:setEnable(connected and not busy and s.query~='')
    local _,_,w=win:R(win.L.list)
    win.marketHeading=fit(getText(s.mode=='inventory' and 'UI_ApocWallet_MarketInventory' or s.mode=='expired' and 'UI_ApocWallet_MarketExpired' or 'UI_ApocWallet_MarketBrowse')..'  '..P.pageReference(s.mode,s.page)..' / '..s.pages..(s.query~='' and ' ['..s.query..']' or ''),w-8)
    win.marketStatus=getText(s.state=='connected' and 'UI_ApocWallet_MarketConnected' or s.state=='tuning' and 'UI_ApocWallet_MarketTuning' or 'UI_ApocWallet_MarketOffline')
    local fx,fy,fw,fh=win:R(win.L.feed)
    local ph=math.max(16,math.min(fh-win.fontHeight*2-14,fw*0.43))
    local pw=ph*17/21
    win.marketStatusDisplay=connected and buttonLabel('UI_ApocWallet_MarketOperatorPrompt',fw-pw-18,'UI_ApocWallet_MarketConnected')
        or fit(win.marketStatus,fw-pw-18)
    win.marketBalanceDisplay=fit(win.balanceText or '',fw-12)
    win.marketOperatorDisplay=fit(s.operator and s.operator.name or getText('UI_ApocWallet_MarketOperator'),fw-pw-18)
    local viewTop=fy+win.fontHeight*2+17
    local viewWidth=math.max(1,math.min(224,fw-pw-18))
    local viewHeight=math.max(1,math.min(win.fontHeight+10,math.floor((fy+fh-win.fontHeight-12-viewTop-8)/#MARKET_VIEWS)))
    for index,button in ipairs(win.marketViews) do
        local view=MARKET_VIEWS[index]
        button:setX(fx+pw+12); button:setY(viewTop+(index-1)*(viewHeight+4))
        button:setWidth(viewWidth); button:setHeight(viewHeight)
        button:setTitle(buttonLabel(view[2],viewWidth-8,view[3]))
        button:setEnable(not busy)
    end
    setMarketViewsVisible(win,connected and not win.marketInspected)
    local preview=win.marketPreview
    local detailTop=win.fontHeight*3+14
    preview:setX(fx+4); preview:setY(fy+detailTop)
    preview:setWidth(math.max(1,fw-8)); preview:setHeight(math.max(1,fh-detailTop-win.fontHeight-8))
    local close=win.marketPreviewClose
    local closeWidth=getTextManager():MeasureStringX(UIFont.Small,close.title)+16
    close:setX(fx+fw-closeWidth-6); close:setY(fy+5)
    close:setWidth(closeWidth); close:setHeight(win.fontHeight+8)
    close:setVisible(win.marketInspected~=nil)
    win.marketPreviewHeading=win.marketInspected and fit(win.marketInspected.displayName,fw-win.fontHeight*2-closeWidth-24) or nil
    win.marketPreviewCaption=fit(getText(preview.item and 'UI_ApocWallet_MarketBaseStats' or 'UI_ApocWallet_MarketNoPreview'),fw-12)
    local chat=win.marketChat
    local gx,gy,gw,gh=win:R(win.L.log)
    chat:setX(gx+2); chat:setY(gy+2)
    chat:setWidth(math.max(1,gw-4)); chat:setHeight(math.max(1,gh-4))
    chat.itemheight=win.fontHeight+2
    Panel.chat(win)
end
function Panel.populate(win)
    local s=win.marketSession
    local inspectedIndex
    win.list:clear()
    win.list:setScrollHeight(0)
    local width=math.max(0,win.list.width-rowTextX(win)-8)
    for index,row in ipairs(s.rows) do
        row.displayName,row.icon=Preview.describe(row)
        row.label=fit(row.displayName,width)
        row.detail=fit(row.code..'  x'..row.count..(row.price and '  $'..row.price or ''),width)
        win.list:addItem(row.displayName,row)
        if row==win.marketInspected then inspectedIndex=index end
    end
    if win.marketInspected and (not inspectedIndex or s.state~='connected') then
        closePreview(win)
        inspectedIndex=nil
    end
    win.list.selected=inspectedIndex or (#s.rows>0 and 1 or -1)
    Panel.layout(win)
end
function Panel.render(win)
    local s=win.marketSession
    local x,y,w,h=win:R(win.L.feed)
    local fh=win.fontHeight
    local ph=math.max(16,math.min(h-fh*2-14,w*0.43))
    local pw=ph*17/21
    local inspected=win.marketInspected
    if inspected then
        if inspected.icon then win:drawTextureScaledAspect(inspected.icon,x+6,y+6,fh*2,fh*2,1,1,1,1) end
        win:drawText(win.marketPreviewHeading,x+fh*2+12,y+8,0.5,1,0.65,1,UIFont.Small)
        win:drawText(win.marketPreviewCaption,x+6,y+12+fh*2,0.6,0.8,0.65,1,UIFont.Small)
    else
        Portrait.draw(win,x+5,y+5,pw,ph,s.state,s.dialogue.talkingUntil,s.operator)
        local tx=x+pw+12
        win:drawText(win.marketOperatorDisplay,tx,y+8,0.5,1,0.65,1,UIFont.Small)
        win:drawText(win.marketStatusDisplay,tx,y+12+fh,0.6,0.8,0.65,1,UIFont.Small)
    end
    win:drawText(win.marketBalanceDisplay,x+6,y+h-fh-6,0.5,1,0.65,1,UIFont.Small)
    local lx,ly,lw,lh=win:R(win.L.list)
    win:drawText(win.marketHeading or '',lx+4,ly+4,0.5,1,0.65,1,UIFont.Small)
    if #s.rows==0 then
        win:drawTextCentre(getText(s.state=='connected' and 'UI_ApocWallet_MarketEmpty' or 'UI_ApocWallet_MarketTuneHint'),lx+lw/2,ly+lh/2,0.6,0.8,0.65,1,UIFont.Small)
    end
    if #s.dialogue.history==0 and win.courierDisplay then
        local gx,gy=win:R(win.L.log)
        win:drawText(win.courierDisplay,gx+4,gy+2,0.6,0.9,0.65,1,UIFont.Small)
    end
end
function Panel.attach(win)
    if win.marketSession then return win end
    local s=Client.open(win); win.marketSession=s
    local chat=ISScrollingListBox:new(0,0,100,100)
    chat:initialise(); chat:instantiate(); win:addChild(chat)
    chat.drawBorder=false; chat.backgroundColor={r=0,g=0,b=0,a=0.2}
    chat.doDrawItem=function(list,y,item)
        local visibleY=y+list:getYScroll()
        if visibleY < -list.itemheight or visibleY>list:getHeight() then return y+list.itemheight end
        local drone=item.item.speaker=='drone'
        list:drawText(item.text,2,y+1,drone and 0.9 or 0.6,0.95,drone and 0.5 or 0.7,1,UIFont.Small)
        return y+list.itemheight
    end
    win.marketChat=chat
    win.marketPreview=Preview.create(win)
    local function button(fn)
        local b=ISButton:new(0,0,10,10,'',win,fn)
        b.displayBackground=false; b:initialise(); b:instantiate(); win:addChild(b); return b
    end
    win.marketPreviewClose=button(closePreview)
    win.marketPreviewClose:setTitle(getText('UI_ApocWallet_Close'))
    win.marketPreviewClose.displayBackground=true
    win.marketPrev=button(function() Client.page(s,s.mode,s.page-1) end)
    win.marketNext=button(function() Client.page(s,s.mode,s.page+1) end)
    win.marketClearSearch=button(function()
        if s.query~='' then Client.page(s,s.mode,1,'') end
    end)
    win.marketClearSearch:setTooltip(getText('UI_ApocWallet_MarketClearSearch'))
    win.marketViews={}
    for index,view in ipairs(MARKET_VIEWS) do
        local mode=view[1]
        local viewButton=button(function() Client.page(s,mode,1) end)
        viewButton.displayBackground=true
        viewButton.titleLeft=true
        viewButton.backgroundColor={r=0.05,g=0.10,b=0.08,a=0.9}
        viewButton.borderColor={r=0.83,g=0.93,b=0.87,a=0.95}
        viewButton:setTooltip(getText(view[2]))
        win.marketViews[index]=viewButton
    end
    win.refreshButton.onclick=Panel.action
    win.skinButton.onclick=Panel.search
    win.refreshButton:setTooltip(getText('UI_ApocWallet_MarketTerms'))
    win.list.itemheight=win.fontHeight*2+6
    win.list:setOnMouseDownFunction(win,function(target,row)
        if target.marketSession.state~='connected' then return end
        target.marketInspected=row
        Preview.show(target.marketPreview,row,target.player)
        Panel.layout(target)
    end)
    win.list.doDrawItem=function(list,y,item)
        local row=item.item
        if item.index==list.selected then list:drawRect(0,y,list.width,list.itemheight,0.3,0.2,0.5,0.25) end
        local iconSize=win.fontHeight*2
        if row.icon then list:drawTextureScaledAspect(row.icon,ITEM_ICON_X,y+3,iconSize,iconSize,1,1,1,1) end
        local textX=rowTextX(win)
        list:drawText(row.label,textX,y+2,0.85,0.95,0.85,1,UIFont.Small)
        list:drawText(row.detail,textX,y+win.fontHeight+3,0.55,0.8,0.6,1,UIFont.Small)
        return y+list.itemheight
    end
    s.refreshBalance=function() if not win.closed then win.actions.refresh(win) end end
    s.onChange=function() Panel.populate(win) end
    s.dialogue.onLine=function() Panel.chat(win) end
    win.marketLayout=Panel.layout; win.marketRender=Panel.render
    local oldLayout=win.layout
    win.layout=function(self) oldLayout(self); self.list.itemheight=self.fontHeight*2+6; Panel.populate(self) end
    local oldBalance=win.setBalanceState
    win.setBalanceState=function(self,state) oldBalance(self,state); Panel.layout(self) end
    Panel.populate(win)
    return win
end
return Panel
