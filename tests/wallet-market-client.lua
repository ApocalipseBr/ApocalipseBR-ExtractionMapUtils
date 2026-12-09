local root='ApocalipseBR-Wallet/common/media/lua/'
package.path=root..'shared/?.lua;'..root..'client/?.lua;'..package.path
local checks,time,packets,said,heard,sounds,stops=0,100000,{},{},{},{},{}
local function check(v,m) checks=checks+1; assert(v,m) end
local function event() return {Add=function() end} end
Events={OnServerCommand=event(),OnTick=event(),OnDisconnect=event()}
function isServer() return false end
function isClient() return true end
function getTimestampMs() return time end
function instanceof(o,k) return o and (o.kind==k or k=='InventoryItem' and o.item) end
local uiLabels={
    UI_ApocWallet_MarketSearch='Buscar por nome',UI_ApocWallet_MarketSearchShort='Buscar',
    UI_ApocWallet_MarketClearSearch='Limpar busca',UI_ApocWallet_MarketClearSearchShort='Limpar',
    UI_ApocWallet_MarketViewListings='Ver mercado',UI_ApocWallet_MarketSellItem='Vender um item',
    UI_ApocWallet_MarketExpired='Meus itens expirados',UI_ApocWallet_MarketExpiredShort='Expirados',
    UI_ApocWallet_MarketOperatorPrompt='Canal aberto, o que deseja?',
    UI_ApocWallet_MarketBuy='Comprar',UI_ApocWallet_MarketSellConfirm='OK',UI_ApocWallet_MarketYou='VOCÊ',
    UI_ApocWallet_MarketSellQuantity='Qtd. (máx. %1):',UI_ApocWallet_MarketSellQuantityShort='Qtd. (%1):',
    UI_ApocWallet_MarketSellUnitPrice='Preço/un.:',
    UI_ApocWallet_MarketRepostShort='Republicar',UI_ApocWallet_MarketRecoverShort='Recuperar',
}
function getText(key,...)
    local out=uiLabels[key] or key
    for _,a in ipairs({...}) do out=out..' '..tostring(a) end
    return out
end
UIFont={Small=1}
local measures=0
function getTextManager() return {MeasureStringX=function(_,_,text) measures=measures+1; return #text*6 end} end
local textures,texturePaths=0,{}
function getTexture(path) textures=textures+1; texturePaths[path]=true; return {path=path} end
function sendClientCommand(player,module,command,args) packets[#packets+1]={player=player,command=command,args=args} end
local inv={}; function inv:getOutermostContainer() return self end
local radio={item=true,getContainer=function() return inv end,getID=function() return 99 end}
function radio:AddDeviceText(text) heard[#heard+1]=text end
local emitter={playSound=function(_,name) sounds[#sounds+1]=name; return #sounds end,stopSound=function(_,id) stops[id]=true end}
local sq={getX=function() return 1200 end,getY=function() return 3400 end,getZ=function() return 0 end}
local player={getPlayerNum=function() return 0 end,getOnlineID=function() return 7 end,getCurrentSquare=function() return sq end,
    getInventory=function() return inv end,isDead=function() return false end,getEmitter=function() return emitter end}
function player:Say(text) said[#said+1]=text end
local win={player=player,radio=radio,playerIndex=0}
local Client=require 'ApocWallet/MarketClient'
local s=Client.open(win)
Client.tune(s)
check(s.state=='tuning' and #packets==1 and packets[1].command=='MarketTune','explicit tune begins channel request')
check(packets[1].args.radio.itemId==99,'native device locator sent')
check(sounds[1]=='ApocWallet_Static','ported static while tuning')
Client.receive({onlineId=8,token=s.pending.token,ok=true,kind='page',mode='market',page=1,pages=2,rows={}})
check(s.state=='tuning' and not s.deferred,'other local player packet ignored')
local iron={key='iron_echo',name='IRON ECHO',gender='female',texturePrefix='ironcontrol_'}
Client.receive({onlineId=7,token=s.pending.token,ok=true,kind='page',mode='market',page=1,pages=2,rows={},
    operator=iron,gossip='Aqui IRON ECHO. Boletim MER-001 autorizado.'})
Client.update()
check(s.state=='tuning' and #said==1 and said[1]:find('S012%-034%-N0'),'deterministic sector spoken while tuning')
time=time+1800; Client.update()
check(s.state=='connected' and stops[1],'tune waits for handshake and stops static')
time=time+1400; Client.update()
check(#heard==1 and heard[1]=='Aqui IRON ECHO. Boletim MER-001 autorizado.','server-selected text emitted verbatim through native radio')
check(s.operator==iron and s.dialogue.history[#s.dialogue.history].name=='IRON ECHO','operator identity accompanies transcript lines')
local dialogue=s.dialogue
local before=#dialogue.queue
Client.page(s,'market',2)
check(#dialogue.queue==before+1,'page request speaks only the player until a reply arrives')
check(dialogue.queue[#dialogue.queue].args[1]=='IRON ECHO' and dialogue.queue[#dialogue.queue].args[2]=='MER-002','player requests address operator and coded bulletin')
local firstToken=s.pending.token
Client.receive({onlineId=7,token=firstToken,ok=true,kind='page',mode='market',page=2,pages=2,rows={}})
check(#dialogue.queue==before+2,'operator acknowledges the successful page response')
time=time+400
Client.page(s,'market',1)
check(#dialogue.queue==before+2,'rapid page navigation does not add gossip')
Client.receive({onlineId=7,token=s.pending.token,ok=true,kind='page',mode='market',page=1,pages=2,rows={}})
local row={id='3',type='Base.Axe',name='Axe',price=30,code='CARGA-01234',count=2,ids={1,2}}
Client.post(s,row,2,30)
local postToken=s.pending.token
check(packets[#packets].command=='MarketPost' and packets[#packets].args.price==30,'posting uses selected inventory IDs and seller terms')
local noticeCount=#s.dialogue.queue
Client.receive({onlineId=7,token=postToken,ok=false,error='STORAGE'})
check(s.pending and s.pending.token==postToken,'temporary recording failure preserves the original post intent')
check(#s.dialogue.queue==noticeCount+1,'temporary recording failure gets its own operator message')
Client.receive({onlineId=7,token=postToken,ok=false,error='STORAGE'})
check(#s.dialogue.queue==noticeCount+1,'repeated storage failures do not spam the channel')
local countPackets=#packets
time=time+10001; Client.update()
check(#packets==countPackets+1 and packets[#packets].args.token==postToken,'lost post acknowledgment reuses token')
Client.receive({onlineId=7,token=postToken,ok=true,kind='posted',code=row.code,count=2})
check(s.needsRefresh,'confirmed post schedules bulletin refresh')
time=time+350
Client.update()
Client.receive({onlineId=7,token=s.pending.token,ok=true,kind='page',mode='market',page=1,pages=1,rows={row}})
Client.buy(s,row,1)
local buyToken=s.pending.token
check(packets[#packets].command=='MarketBuy' and not packets[#packets].args.price,'buyer never sends a price')
Client.receive({onlineId=7,token=buyToken,ok=true,kind='reserved',transaction='tx1'})
check(s.transaction=='tx1','reserved purchase stays pending')
time=time+2501; Client.update()
check(s.pending.command=='MarketStatus','purchase result polled silently')
Client.receive({onlineId=7,token=s.pending.token,ok=true,kind='bought',jobId='courier1'})
check(not s.transaction and s.needsRefresh,'delivery acknowledgment only after authoritative completion')
local etaCount=#s.dialogue.queue
Client.courierETA({onlineId=7,id='courier1',kind='delivery',seconds=45})
Client.courierETA({onlineId=7,id='courier1',kind='delivery',seconds=30})
check(#s.dialogue.queue==etaCount+1,'ETA refresh does not repeatedly speak')
-- Attach the real market panel to mocked native widgets.
package.loaded['ISUI/ISScrollingListBox']=true; package.loaded['ISUI/ISContextMenu']=true; package.loaded['ISUI/ISButton']=true; package.loaded['ISUI/ISTextBox']=true
package.loaded['ISUI/ISPanel']=true
package.loaded['ISUI/ISTextEntryBox']=true
local function widget()
    local w={}
    for _,field in ipairs({'X','Y','Width','Height','Title','Tooltip','Enable','Visible'}) do w['set'..field]=function(self,v) self[field]=v end end
    function w:initialise() end; function w:instantiate() end
    return w
end
local axeIcon={path='Item_Axe'}
local scriptLookups,instances,measured,drawn=0,0,0,0
local axeScript={getFullName=function() return 'Base.Axe' end,getNormalTexture=function() return axeIcon end,getDisplayName=function() return 'Axe' end}
local torchScript={getFullName=function() return 'Base.Torch' end,getNormalTexture=function() end,
    getIcon=function() return 'Torch' end,getDisplayName=function() return 'Torch' end}
local scriptItems={['Base.Axe']=axeScript,['Base.Torch']=torchScript,['Missing.Axe']=axeScript}
local function itemScript(fullType,displayName)
    scriptItems[fullType]={
        getFullName=function() return fullType end,getNormalTexture=function() return axeIcon end,
        getDisplayName=function() return displayName end,
    }
end
itemScript('LabItems.CmpSyringeWithCure','Cura Experimental')
itemScript('LTW.LegendaryTacticalSword','Espada Tática Lendária')
itemScript('ISA.WiredCarBattery','ISA.WiredCarBattery')
itemScript('Mod.TacSuit','Traje tático')
function getScriptManager()
    return {FindItem=function(_,fullType,defaultsToBase)
        assert(defaultsToBase==false)
        scriptLookups=scriptLookups+1
        return scriptItems[fullType]
    end,getAllItems=function()
        local items={}
        for _,item in pairs(scriptItems) do items[#items+1]=item end
        return {size=function() return #items end,get=function(_,index) return items[index+1] end}
    end}
end
local previewItem={}
function previewItem:DoTooltip(tooltip)
    if tooltip.measureOnly then measured=measured+1 else drawn=drawn+1 end
    tooltip.Width,tooltip.Height=450,300
end
function instanceItem(item)
    assert(item==axeScript)
    instances=instances+1
    return previewItem
end
ObjectTooltip={new=function()
    local tooltip=widget()
    function tooltip:getWidth() return self.Width end
    function tooltip:getHeight() return self.Height end
    function tooltip:setMeasureOnly(v) self.measureOnly=v end
    function tooltip:setCharacter(v) self.character=v end
    return tooltip
end}
ISPanel={new=function()
    local pane=widget()
    function pane:addChild() end
    function pane:drawText() end
    function pane:getWidth() return self.Width end
    function pane:getHeight() return self.Height end
    function pane:getAbsoluteX() return self.X+10 end
    function pane:getAbsoluteY() return self.Y+20 end
    function pane:setStencilRect(x,y,w,h) self.clip={x,y,w,h} end
    function pane:clearStencilRect() self.clipCleared=true end
    return pane
end}
ISTextEntryBox={new=function(_,text)
    local box=widget()
    box.text=text
    function box:setFont(font) self.font=font end
    function box:setOnlyNumbers(value) self.onlyNumbers=value end
    function box:setMaxTextLength(value) self.maxLength=value end
    function box:setText(value) self.text=value; self:onTextChange() end
    function box:getText() return self.text end
    function box:focus() self.focused=true end
    function box:unfocus() self.focused=false end
    function box:selectAll() self.selectedAll=true end
    return box
end}
local shift=false
function isShiftKeyDown() return shift end
ISButton={new=function(_,x,y,w,h,title,target,onclick) local b=widget(); b.onclick=onclick; b.title=title
    function b:setTitle(value) self.title=value end
    return b
end}
ISScrollingListBox={new=function()
    local w=widget(); w.items={}; w.width=100; w.height=100; w.scroll=0
    function w:setWidth(v) self.width=v end
    function w:setHeight(v) self.height=v end
    function w:getHeight() return self.height end
    function w:getYScroll() return self.scroll end
    function w:setYScroll(v) self.scroll=v end
    function w:getScrollHeight() return self.scrollHeight or 0 end
    function w:setScrollHeight(v) self.scrollHeight=v end
    function w:clear() self.items={} end
    function w:addItem(text,item)
        self.items[#self.items+1]={text=text,item=item}
        self:setScrollHeight(self:getScrollHeight()+self.itemheight)
    end
    return w
end}
local modal
ISTextBox={new=function(_,x,y,w,h,text,default,target,callback)
    modal={entry={setOnlyNumbers=function() end,getText=function() return modal.value or '1' end},target=target,callback=callback,
        initialise=function() end,addToUIManager=function() end}; return modal
end}
win.fontHeight=14; win.L=require 'ApocWallet/UI/RadioLayout'; win.L=win.L.walkie
function win:R(r) return r[1],r[2],r[3],r[4] end
function win:getX() return 0 end; function win:getY() return 0 end
function win:addChild() end; function win:nextSkin() self.skinChanged=true end
function win:layout() end; function win:setBalanceState() end
win.refreshButton=widget(); win.skinButton=widget(); win.walletCloseButton=widget()
win.list={items={},width=450}
function win.list:clear() self.items={} end
function win.list:setScrollHeight() end
function win.list:setOnMouseDownFunction(target,callback)
    self.click=function(row)
        for index,entry in ipairs(self.items) do
            if entry.item==row then self.selected=index; break end
        end
        callback(target,row)
    end
end
function win.list:drawRect() end
function win.list:drawTextureScaledAspect(texture,x,y,w,h) self.iconDraw={texture,x,y,w,h} end
function win.list:drawText(text,x) self.textDraw={text,x} end
function win.list:addItem(name,row) self.items[#self.items+1]={text=name,item=row} end
for _,method in ipairs({'drawText','drawTextCentre','drawRect','drawTextureScaled','drawTextureScaledAspect'}) do win[method]=function() end end
win.actions={refresh=function() end}
local menuOptions,menuPosition
local mouseX,mouseY=1250,740
function getMouseX() return mouseX end
function getMouseY() return mouseY end
ISContextMenu={get=function(index,x,y)
    menuPosition={playerIndex=index,x=x,y=y}
    menuOptions={}
    return {addOption=function(_,label,target,fn) menuOptions[#menuOptions+1]={label=label,target=target,fn=fn} end}
end}
local Panel=require 'ApocWallet/UI/MarketPanel'
Panel.attach(win)
check(win.marketPrev and win.marketNext and win.marketClearSearch,'six physical keys have market controls')
s.pending=nil; s.needsRefresh=nil; s.rows={row}; s.mode='market'; row.name='Axe'; row.price=30
Panel.populate(win)
local beforeMeasure=measures
Panel.render(win); Panel.render(win)
check(measures==beforeMeasure,'market render performs no text measurement or network work')
check(textures==16,'ported operator frames cached once')
check(texturePaths['media/textures/ApocWallet/operator/ironcontrol_00.png'] and texturePaths['media/textures/ApocWallet/operator/ironcontrol_15.png'],'selected female portrait uses the full ironcontrol sequence')
check(win.marketOperatorDisplay=='IRON ECHO','operator name replaces generic display label')
check(win.marketChat.X==win.L.log[1]+2 and win.marketChat.Y==win.L.log[2]+2,
    'the transcript occupies the original last-message strip')
check(win.marketPreview.X==win.L.feed[1]+4 and win.marketPreview.Y>win.L.feed[2],
    'the inspection panel occupies the radio feed')
check(instances==0 and not win.marketPreview.Visible and not win.marketPreviewClose.Visible,
    'the operator screen starts with the item preview and its close button hidden')
local beforeIcons=scriptLookups
for _,mode in ipairs({'market','inventory','expired'}) do
    s.mode=mode
    Panel.populate(win)
    win.list:doDrawItem(4,win.list.items[1])
    check(win.list.iconDraw[1]==axeIcon and win.list.iconDraw[2]<win.list.textDraw[2],
        mode..' draws the item icon to the left of both text lines')
end
check(scriptLookups==beforeIcons,'reusing item icons requires no new script lookup across views')
s.mode='market'
local beforeClickPackets=#packets
win.list.click(row)
check(win.marketInspected==row and win.marketPreview.Visible and instances==1 and measured==1
    and win.marketPreview.tooltip.character==win.player,'click measures the native base-item tooltip and binds the player')
local buyForm=win.marketTradeForm
check(buyForm.Visible and not buyForm.cancel.Visible and buyForm.ok.title=='Comprar'
    and not win.marketChat.Visible and buyForm.entry:getText()=='1',
    'clicking a listing opens quantity and Comprar in the transcript strip without an X button')
buyForm.entry:setText('3')
buyForm.ok.onclick(win)
check(buyForm.invalid and #packets==beforeClickPackets and not s.pending,
    'a quantity above available stock cannot submit a buy')
buyForm.entry:setText('1')
local previewClose=win.marketPreviewClose
check(not win.marketViews[1].Visible and not win.marketViews[2].Visible and not win.marketViews[3].Visible,
    'operator navigation is hidden behind the item preview')
check(previewClose.Visible and previewClose.title=='UI_ApocWallet_Close'
    and previewClose.X+previewClose.Width < win.L.feed[1]+win.L.feed[3],
    'the preview shows the localized Fechar button inside the top right of the feed')
check(getTextManager():MeasureStringX(UIFont.Small,win.marketPreviewHeading)+win.L.feed[1]+win.fontHeight*2+12 <= previewClose.X,
    'the item title leaves space for Fechar')
check(#packets==beforeClickPackets,'inspection never sends a transaction request')
local pane=win.marketPreview
check(pane:onMouseWheel(1) and pane.offsetY==24,'long details scroll vertically')
shift=true
check(pane:onMouseWheel(1) and pane.offsetX==8,'wide details scroll horizontally and clamp to the content')
shift=false
pane:render()
check(drawn==1 and pane.clip[3]==pane.Width and pane.clipCleared
    and pane.tooltip.X==pane:getAbsoluteX()-pane.offsetX and pane.tooltip.Y==pane:getAbsoluteY()-pane.offsetY,
    'native details draw within a clipped panel at the scrolled position')
win:layout()
check(pane.Visible and previewClose.Visible and win.marketInspected==row and instances==1,'radio reflow keeps the inspected item')
local selectedPage,selectedRow,history,savedPending=s.page,win.list.selected,s.dialogue.history,s.pending
previewClose.onclick(win)
check(not pane.Visible and not previewClose.Visible and not win.marketInspected and not pane.item
    and not buyForm.Visible and win.marketChat.Visible,'Fechar dismisses the preview and inline buy form')
local operatorDrawn=false
local drawText=win.drawText
function win:drawText(text,...) if text==self.marketOperatorDisplay then operatorDrawn=true end end
Panel.render(win)
win.drawText=drawText
check(win.marketViews[1].Visible and win.marketViews[2].Visible and win.marketViews[3].Visible,
    'Fechar restores the three operator navigation buttons')
check(operatorDrawn and s.state=='connected' and s.page==selectedPage and win.list.selected==selectedRow
    and s.dialogue.history==history and s.pending==savedPending and #packets==beforeClickPackets,
    'Fechar restores the operator without a network request or changes to market selection or session')
win.list.click(row)
check(pane.Visible and previewClose.Visible,'the same item can be inspected again')
s.rows={}; Panel.populate(win)
check(not pane.Visible and not previewClose.Visible and not win.marketInspected,'a different page clears stale item details')
s.rows={row}; Panel.populate(win)
local Portrait=require 'ApocWallet/OperatorPortrait'
Portrait.draw(win,0,0,50,60,'connected',0,{texturePrefix='control_'})
Portrait.draw(win,0,0,50,60,'connected',0,iron)
check(textures==32 and texturePaths['media/textures/ApocWallet/operator/control_00.png'],'portrait caches both operators independently')
local unknown={type='Missing.Axe',name='AF AF',code='CARGA-00000',count=1}
local torch={type='Base.Torch',name='Torch',code='CARGA-00001',count=1}
s.rows={row,unknown,torch}; Panel.populate(win)
check(unknown.icon.path=='media/ui/foraging/questionMark.png' and torch.icon.path=='Item_Torch',
    'missing mod definitions use a question mark and script icon names provide a fallback')
win.list.click(unknown)
check(not pane.Visible and previewClose.Visible and instances==2 and win.marketInspected==unknown,
    'missing mod definitions cannot preview a different item with the same short name')
s.rows={row}; Panel.populate(win)
local syringe={type='LabItems.CmpSyringeWithCure',name='LabItems.CmpSyringeWithCure',code='CARGA-21007',count=4}
local sword={type='LTW.LegendaryTacticalSword',name='LTW.LegendaryTacticalSword (Ensanguentado)',code='CARGA-26238',count=1}
local battery={type='ISA.WiredCarBattery',name='WiredCarBattery',code='CARGA-79873',count=4}
local powerBank={type='Missing.PowerBank',name='PowerBank',code='CARGA-64682',count=1}
local custom={type='LabItems.CmpSyringeWithCure',name='Seringa da equipe',code='CARGA-21007',count=1}
s.rows={syringe,sword,battery,powerBank,custom}
for _,mode in ipairs({'market','inventory','expired'}) do
    s.mode=mode
    Panel.populate(win)
    check(win.list.items[1].text=='Cura Experimental'
        and win.list.items[2].text=='Espada Tática Lendária (Ensanguentado)',
        mode..' shows localized names and preserves item condition labels')
    check(win.list.items[3].text=='Wired Car Battery' and win.list.items[4].text=='Power Bank'
        and win.list.items[5].text=='Seringa da equipe',
        mode..' makes untranslated identifiers readable and preserves custom names')
end
check(syringe.name=='LabItems.CmpSyringeWithCure' and sword.type=='LTW.LegendaryTacticalSword',
    'display name lookup keeps the authoritative item identity and listing name')
win.list.click(syringe)
check(win.marketPreviewHeading=='Cura Experimental','item preview uses the same localized heading as the list')
s.mode='market'; s.rows={row}; Panel.populate(win)
s.pending=nil; s.transaction=nil; s.nextNavigation=0
local operatorButtons=win.marketViews
check(operatorButtons[1].title=='Ver mercado' and operatorButtons[2].title=='Vender um item'
    and operatorButtons[3].title=='Meus itens expirados',
    'the operator screen shows the requested three action labels')
check(operatorButtons[1].X==operatorButtons[3].X and operatorButtons[1].Y+operatorButtons[1].Height < operatorButtons[2].Y
    and operatorButtons[3].Y+operatorButtons[3].Height < win.L.feed[2]+win.L.feed[4]-win.fontHeight,
    'the operator actions stack beside the portrait above the balance')
check(win.skinButton.Title=='Buscar por nome' and win.marketClearSearch.title=='Limpar busca',
    'the original Menu and Boletim keys now display search and clear')
local originalR=win.R
function win:R(rect)
    return math.floor(rect[1]*0.4),math.floor(rect[2]*0.4),math.floor(rect[3]*0.4),math.floor(rect[4]*0.4)
end
Panel.layout(win)
check(win.skinButton.Title=='Buscar' and win.skinButton.Tooltip=='Buscar por nome'
    and win.marketClearSearch.title=='Limpar' and win.marketClearSearch.Tooltip=='Limpar busca',
    'compact radio keys keep readable labels and provide the full action in their tooltips')
check(operatorButtons[3].Height>=win.fontHeight and operatorButtons[3].title=='Expirados',
    'the compact handheld layout fits all three operator buttons')
win.R=originalR
s.state='offline'
Panel.layout(win)
win.skinButton.onclick(win)
check(win.skinChanged and not operatorButtons[1].Visible and not win.marketClearSearch.Enable,
    'the disconnected radio keeps the skin control and hides operator navigation')
s.state='connected'
Panel.layout(win)
check(not win.marketClearSearch.Enable,'clear search is disabled until there is a filter')
for index,mode in ipairs({'market','inventory','expired'}) do
    time=time+500
    operatorButtons[index].onclick(win)
    check(s.pending.args.mode==mode and s.pending.args.page==1,'operator button opens the first '..mode..' page')
    check(not operatorButtons[1].Enable,'operator navigation is disabled while awaiting a page')
    Client.receive({onlineId=7,token=s.pending.token,ok=true,kind='page',mode=mode,page=1,pages=2,rows={row}})
end
win.skinButton.onclick(win)
check(win.marketModal==modal,'Buscar por nome opens the filter directly')
modal.value='Traje'
time=time+500
modal.callback(win,{internal='OK',parent=modal})
check(s.pending.args.query=='Traje' and s.pending.args.page==1 and s.pending.args.mode=='expired'
    and s.pending.args.nameTypes=='Mod.TacSuit',
    'search resolves a localized item type even when it is absent from the current page')
Client.receive({onlineId=7,token=s.pending.token,ok=true,kind='page',mode='expired',query='Traje',page=1,pages=2,rows={row}})
time=time+500
check(win.marketClearSearch.Enable,'a nonempty query enables Limpar busca')
win.marketClearSearch.onclick(win)
check(s.pending.args.query=='' and not s.pending.args.nameTypes and s.pending.args.page==1 and s.pending.args.mode=='expired',
    'Limpar busca returns to the unfiltered first page of the current view')
Client.receive({onlineId=7,token=s.pending.token,ok=true,kind='page',mode='expired',query='',page=1,pages=2,rows={row}})
check(not win.marketClearSearch.Enable,'clear search disables after an unfiltered page arrives')
time=time+500
win.skinButton.onclick(win)
modal.value='aXe'
modal.callback(win,{internal='OK',parent=modal})
Client.receive({onlineId=7,token=s.pending.token,ok=true,kind='page',mode='expired',query='aXe',page=1,pages=2,rows={row}})
time=time+500; Client.page(s,'expired',2)
check(s.pending.args.query=='aXe' and s.pending.args.nameTypes=='Base.Axe','filter and resolved type set preserved across page navigation')
s.pending=nil; s.mode='expired'; s.rows={row}; Panel.populate(win)
mouseX,mouseY=1870,1030
Panel.action(win)
check(#menuOptions==2,'expired item offers recovery and repost')
check(menuPosition.playerIndex==win.playerIndex and menuPosition.x==mouseX and menuPosition.y==mouseY,
    'expired actions use current cursor position after mouse moves')
local expiredForm=win.marketTradeForm
local beforeExpiredClick=#packets
win.list.click(row)
check(win.marketInspected==row and win.marketPreview.Visible and expiredForm.Visible and not win.marketChat.Visible
    and expiredForm.repost.Visible and expiredForm.recover.Visible
    and not expiredForm.entry.Visible and not expiredForm.ok.Visible and not expiredForm.cancel.Visible
    and #packets==beforeExpiredClick,'selecting expired stock opens its preview and two inline actions without sending a request')
check(expiredForm.repost.title=='Republicar' and expiredForm.recover.title=='Recuperar'
    and expiredForm.repost.X+expiredForm.repost.Width<expiredForm.recover.X
    and expiredForm.recover.X+expiredForm.recover.Width<=expiredForm.Width,
    'the localized expired actions fit side by side in the transcript strip')
win.marketPreviewClose.onclick(win)
check(not expiredForm.Visible and win.marketChat.Visible and not win.marketInspected
    and #packets==beforeExpiredClick,'closing the expired preview restores the transcript without changing stock')
win.list.click(row)
expiredForm.repost.onclick(win)
check(s.pending.command=='MarketRepost' and s.pending.args.listingId==row.id
    and not expiredForm.Visible and win.marketChat.Visible,'inline repost uses the selected authoritative listing id')
expiredForm.repost.onclick(win)
check(#packets==beforeExpiredClick+1,'repeated clicks cannot submit a second repost')
local retryToken=s.pending.token
time=time+10001; Client.update()
check(s.pending.token==retryToken,'management retry keeps original token')
Client.receive({onlineId=7,token=retryToken,ok=true,kind='reposted'})
check(s.needsRefresh,'repost acknowledgment refreshes stock')
local refreshPackets=#packets
Client.update()
check(#packets==refreshPackets and s.needsRefresh,'fast repost acknowledgment waits before automatic refresh')
time=time+349; Client.update()
check(#packets==refreshPackets,'refresh stays deferred until navigation cooldown expires')
time=time+1; Client.update()
check(s.pending and s.pending.command=='MarketPage' and s.pending.args.mode=='expired'
    and s.pending.args.query=='aXe' and s.pending.args.nameTypes=='Base.Axe' and s.pending.args.page==1 and s.pending.args.silent,
    'automatic repost refresh preserves expired view, page and search silently')
local refreshToken=s.pending.token
local refreshArgs=s.pending.args
local refreshLines=#s.dialogue.queue
Client.receive({onlineId=7,token=refreshToken,ok=false,error='WAIT'})
check(s.pending and s.pending.token==refreshToken,'rate-limited automatic refresh remains pending')
check(#s.dialogue.queue==refreshLines,'automatic refresh backpressure adds no operator chatter')
refreshPackets=#packets
time=time+349; Client.update()
check(#packets==refreshPackets,'automatic refresh retry observes cooldown')
time=time+1; Client.update()
check(#packets==refreshPackets+1 and packets[#packets].args==refreshArgs,
    'automatic refresh retry reuses the same request and token')
Client.receive({onlineId=7,token=refreshToken,ok=true,kind='page',mode='expired',query='aXe',page=1,pages=1,rows={}})
check(not s.pending and #s.rows==0 and #win.list.items==0,'reposted item disappears from expired UI after refresh')
s.rows={row}; Panel.populate(win); win.list.click(row); expiredForm.recover.onclick(win)
check(s.pending.command=='MarketRecover' and s.pending.args.listingId==row.id
    and not expiredForm.Visible and win.marketChat.Visible,'inline recovery requests a courier return for the selected listing')
check(s.dialogue.queue[#s.dialogue.queue].args[2]==row.code and s.dialogue.queue[#s.dialogue.queue].args[3]:find('EXP%-001'),'expired management transmits cargo and coded page')
Client.receive({onlineId=7,token=s.pending.token,ok=false,error='WAIT'})
check(not s.pending,'management WAIT does not automatically repeat a user action')
Client.manage(s,row,'MarketRecover')
Client.receive({onlineId=7,token=s.pending.token,ok=true,kind='recovered'})
time=time+350; Client.update()
check(s.pending and s.pending.command=='MarketPage','recovery still schedules automatic refresh')
Client.receive({onlineId=7,token=s.pending.token,ok=true,kind='page',mode='expired',query='aXe',page=1,pages=1,rows={}})
check(not s.pending and #s.rows==0,'recovered item disappears from expired list')

s.mode='market'; s.rows={row}; Panel.populate(win)
local previousBuys=#packets
local existingModal=modal
Panel.action(win)
check(buyForm.Visible and modal==existingModal and buyForm.mode=='market'
    and buyForm.entry.Visible and not buyForm.repost.Visible and not buyForm.recover.Visible,
    'Comprar opens the quantity field and hides the expired-stock actions')
buyForm.entry:setText(tostring(row.count))
buyForm.ok.onclick(win)
check(#packets==previousBuys+1 and s.pending.command=='MarketBuy' and s.pending.args.count==row.count
    and s.pending.args.listingId==row.id and not buyForm.Visible and win.marketChat.Visible,
    'confirming the available maximum buys from the selected listing and restores the transcript')
buyForm.ok.onclick(win)
check(#packets==previousBuys+1,'repeated confirmation cannot submit a second purchase')
s.pending=nil

local saleRows={row,{type='Base.Torch',name='Torch',code='CARGA-67890',count=1,ids={9}}}
s.mode='inventory'; s.rows=saleRows; s.needsRefresh=nil; Panel.populate(win)
local form=win.marketTradeForm
local previousModal=modal
local origScroll=win.marketChat.scroll
local previousPackets=#packets
win.list.click(row)
check(form.Visible and not win.marketChat.Visible and form.row==row and win.marketInspected==row
    and form.entry.focused and form.entry.font==UIFont.Small and form.entry.onlyNumbers,
    'selecting a backpack item shows its detail and opens the inline quantity field')
check(form.X==win.L.log[1]+2 and form.Y==win.L.log[2]+2 and form.entry:getText()=='1'
    and form.heading:find(row.code,1,true) and modal==previousModal,
    'the quantity stays in the transcript strip and identifies the selected cargo')
local fieldX,fieldY,fieldW,fieldH=form.entry.X,form.entry.Y,form.entry.Width,form.entry.Height
form.entry:setText('3')
form.ok.onclick(win)
check(form.invalid and not form.count and #packets==previousPackets and form.Visible,
    'quantity above available stock gives inline feedback without posting')
form.entry:setText('2')
form.entry.onCommandEntered()
check(not form.invalid and form.count==2 and form.entry:getText()=='' and not win.marketChat.Visible
    and form.entry.X==fieldX and form.entry.Y==fieldY and form.entry.Width==fieldW and form.entry.Height==fieldH
    and #packets==previousPackets and modal==previousModal,
    'confirming quantity swaps the same field to an empty unit price without posting')
function win:R(rect)
    return math.floor(rect[1]*0.4),math.floor(rect[2]*0.4),math.floor(rect[3]*0.4),math.floor(rect[4]*0.4)
end
win:layout()
check(form.count==2 and form.Visible and not form.heading and form.entry.Y+form.entry.Height<=form.Height
    and form.cancel.X+form.cancel.Width<=form.Width,
    'compact radio reflow fits the inline controls and preserves the current step')
win.R=originalR
win:layout()
form.entry:setText('0')
form.ok.onclick(win)
check(form.invalid and form.count==2 and #packets==previousPackets,'invalid price leaves the seller on the price step')
local historyCount=#s.dialogue.history
s.dialogue:record('drone','transcript kept while entering a price')
check(#s.dialogue.history==historyCount+1 and form.Visible and not win.marketChat.Visible,
    'new dialogue is retained while the inline form covers it')
form.cancel.onclick(win)
check(not form.Visible and win.marketChat.Visible and not form.entry.focused and win.marketInspected==row
    and #packets==previousPackets and win.marketChat.scroll<=origScroll,
    'X cancels the form and restores the transcript without closing the preview or posting')

Panel.action(win)
check(form.Visible and form.row==row and form.entry:getText()=='1','Anunciar opens the selected item in the same form')
form.ok.onclick(win)
win.list.click(saleRows[2])
check(form.row==saleRows[2] and not form.count and form.entry:getText()=='1',
    'switching items discards the previous quantity and starts a new draft')
win.marketPreviewClose.onclick(win)
check(not form.Visible and win.marketChat.Visible and not win.marketInspected,'Fechar also cancels the draft')
win.list.click(row)
form.entry:setText('2')
form.ok.onclick(win)
form.entry:setText('27')
form.ok.onclick(win)
check(#packets==previousPackets+1 and s.pending.command=='MarketPost' and s.pending.args.price==27
    and #s.pending.args.itemIds==2 and s.pending.args.itemIds[1]==1 and s.pending.args.itemIds[2]==2
    and not form.Visible and win.marketChat.Visible and not form.entry.focused,
    'confirming price submits a single post with both values and returns to the transcript')
form.ok.onclick(win)
check(#packets==previousPackets+1,'a repeated confirmation cannot submit a second post')
s.pending=nil
win.list.click(row)
s.rows={}; Panel.populate(win)
check(not form.Visible and win.marketChat.Visible and not form.entry.focused,
    'replacing the market page clears a stale draft')

for i=1,30 do s.dialogue:record(i%2==0 and 'operator' or 'player','long message '..i..string.rep(' cargo',20)) end
check(#s.dialogue.history>12 and #win.marketChat.items>30,'transcript preserves all session exchanges and wraps long lines')
check(win.marketChat.scroll==win.marketChat:getHeight()-win.marketChat:getScrollHeight(),
    'transcript follows the newest line at the bottom of the narrow strip')
check(win.marketChat:getScrollHeight()==#win.marketChat.items*win.marketChat.itemheight,
    'rebuilding the transcript does not accumulate stale scroll height')
win.marketChat.scroll=0
s.dialogue:record('drone','CARGA-12345')
check(win.marketChat.scroll==0,'reading older messages preserves scroll position')
local oldCount=#win.marketChat.items
Panel.layout(win)
check(#win.marketChat.items==oldCount,'layout rewrap keeps complete transcript')
win.marketChat.width=88
Panel.chat(win)
local firstNewLine=#win.marketChat.items+1
s.dialogue:record('operator','carga  Árvore CARGA-12345','Ops')
local items=win.marketChat.items
check(#items==firstNewLine+2 and items[firstNewLine].text=='Ops: carga'
    and items[firstNewLine+1].text=='Árvore' and items[firstNewLine+2].text=='CARGA-12345',
    'normal words, accents and cargo codes wrap intact at whitespace')
firstNewLine=#items+1
local longWord=string.rep('á',11)
s.dialogue:record('operator',longWord..' fim','Ops')
items=win.marketChat.items
check(#items==firstNewLine+3 and items[firstNewLine].text=='Ops:'
    and items[firstNewLine+1].text==string.rep('á',5)
    and items[firstNewLine+2].text==string.rep('á',5)
    and items[firstNewLine+3].text=='á fim',
    'oversized tokens split only at complete UTF-8 characters and retain subsequent words')
Client.close(s)
check(not Client.sessions[0] and packets[#packets].command=='MarketHangup','closing releases dialogue and channel')
print('Passed '..checks..' market client handshake, coded dialogue, rate limiting, retry, portrait and UI checks.')
