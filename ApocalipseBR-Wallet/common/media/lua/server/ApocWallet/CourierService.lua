-- Server-only durable jobs. Never retain an IsoPlayer as a delivery dependency.
if isClient() then return end
require "ApocWallet/Protocol"
if ApocWallet.CourierService then return ApocWallet.CourierService end
local Route=require "ApocWallet/CourierRoute"
local MarketProtocol=require "ApocWallet/MarketProtocol"
local Store=require "ApocWallet/EntityStore"
local Service={ nextUpdate=0, RELEVANCE_RADIUS=64 }
local recoveryOwners
local pendingRecoveries=0
local nextRecovery=0
local announcedFlights={}
ApocWallet.CourierService=Service
local APPROACH,HOVER,DEPART=8000,2000,8000
local function hover(job) return job.kind=='pickup' and HOVER+1000 or HOVER end
local function now() return getTimestampMs() end
local function data()
    local d=Store.data()
    d.jobs=d.jobs or {}; d.receipts=d.receipts or {}; d.escrow=d.escrow or {}; d.purchases=d.purchases or {}; d.seq=d.seq or 0
    d.finished=d.finished or {}
    if not d.pendingPurchases then
        d.pendingPurchases={}
        for id,order in pairs(d.purchases) do
            if not order.invalidated and (order.state=='pending' or order.state=='paid') then d.pendingPurchases[id]=true end
        end
    end
    return d
end
function Service.persistenceReady() return Store.ready() end
local function persist(...) Store.persist(...) end
local function active(job) return not job.invalidated and job.state~='complete' end
Service.data=data
Service.persist=persist
local function idOK(id) return type(id)=='string' and #id>0 and #id<=160 and id:match('^[%w_.:%-]+$') end
local function owner(player) return player and player:getUsername() end
local function coords(player)
    local sq=player and not player:isDead() and player:getCurrentSquare()
    if not sq then return nil end
    return {x=sq:getX(),y=sq:getY(),z=sq:getZ()}
end
Service.capture=coords
local function packet(job)
    return {id=job.id,kind=job.kind,x=job.x,y=job.y,z=job.z,due=job.due,
        path=job.path,vertical=job.vertical,serverNow=now(),approach=APPROACH,hover=hover(job),depart=DEPART}
end
local function sendNearby(job,command,args)
    local players=getOnlinePlayers()
    for i=0,players:size()-1 do
        local player=players:get(i)
        -- Cover the 24-tile route and the 40-tile caption range, across floors.
        if math.abs(player:getX()-job.x)<=Service.RELEVANCE_RADIUS
            and math.abs(player:getY()-job.y)<=Service.RELEVANCE_RADIUS then
            sendServerCommand(player,'ApocWallet',command,args)
        end
    end
end
-- Presentation only: derive the manifest from existing authoritative custody.
-- Never include native item blobs or change the durable job/escrow schema.
local function announce(job)
    local counts={}
    local function add(fullType,count)
        if fullType then counts[fullType]=(counts[fullType] or 0)+count end
    end
    if job.kind=='pickup' then
        for _,entry in pairs(data().escrow) do
            if entry.jobId==job.id and (entry.state=='held' or entry.state=='market') then
                for _,item in ipairs(entry.items) do add(item.type,1) end
            end
        end
    else
        for _,item in ipairs(job.items) do add(item.type,item.count) end
    end
    local types,lines={},{}
    for fullType in pairs(counts) do types[#types+1]=fullType end
    table.sort(types)
    for _,fullType in ipairs(types) do lines[#lines+1]={code=MarketProtocol.code(fullType),count=counts[fullType]} end
    if #lines>0 then
        sendNearby(job,'CourierTransmission',{id=job.id,kind=job.kind,
            owner=job.owner,x=job.x+0.5,y=job.y+0.5,z=job.z,lines=lines})
    end
end
function Service.broadcast(job)
    sendNearby(job,'CourierFlight',packet(job))
end
function Service.notify(user, job)
    local list=getOnlinePlayers()
    for i=0,list:size()-1 do
        local player=list:get(i)
        if player:getUsername()==user then
            local message={id=job.id,kind=job.kind,
                onlineId=player:getOnlineID(),
                seconds=math.max(0,math.ceil((job.due-now())/1000))}
            if ApocWallet.MarketService then ApocWallet.MarketService.courierGossip(player,message) end
            sendServerCommand(player,'ApocWallet','CourierETA',message)
        end
    end
end
local function hasBlob(blob)
    return type(blob)=='string' and #blob>0 and #blob<=1398156
end
local function validItems(items,exact)
    if type(items)~='table' or #items<1 or #items>100 then return false end
    local count=0
    for _,sp in ipairs(items) do
        if type(sp)~='table' or type(sp.type)~='string' or not sp.type:match('^[%w_]+%.[%w_%-]+$')
            or type(sp.count)~='number' or sp.count%1~=0 or sp.count<1 or sp.count>100 then return false end
        if not ScriptManager.instance:getItem(sp.type) then return false end
        if (exact or sp.blob~=nil) and (not hasBlob(sp.blob) or sp.count~=1) then return false end
        count=count+sp.count
    end
    return count<=100
end
Service.validItems=validItems

-- Called only by trusted server fulfillment, after the debit has succeeded.
function Service.delivery(user, receipt, destination, items, exact)
    if not Service.persistenceReady() then return nil,'PERSISTENCE_API_UNAVAILABLE' end
    if not idOK(receipt) or type(user)~='string' or not destination or not validItems(items,exact) then return nil,'INVALID_DELIVERY' end
    for _,axis in ipairs({'x','y','z'}) do
        local v=destination[axis]
        if type(v)~='number' or v~=v or v%1~=0 or math.abs(v)>1000000 then return nil,'INVALID_DESTINATION' end
    end
    local d=data()
    local existing=d.receipts[receipt]
    if existing then
        if tonumber(existing)<=(d.orderResetV011 or 0) then return nil,'ORDER_INVALIDATED' end
        return existing
    end
    local units=0
    for _,sp in ipairs(items) do units=units+sp.count end
    local pending=0
    for _,j in pairs(d.jobs) do
        if active(j) then pending=pending+1 end
        if not j.invalidated and j.kind=='delivery' and j.owner==user and j.state=='waiting' and now()<j.due-APPROACH
            and j.x==destination.x and j.y==destination.y and j.z==destination.z
            and (j.units or 100)+units<=100 then
            for _,sp in ipairs(items) do j.items[#j.items+1]={type=sp.type,count=sp.count,blob=sp.blob,exact=sp.blob and true or nil} end
            j.units=j.units+units
            d.receipts[receipt]=j.id; persist('jobs',j.id,'receipts',receipt); Service.notify(user,j)
            return j.id
        end
    end
    if pending>=256 then return nil,'COURIER_QUEUE_FULL' end
    d.seq=d.seq+1
    local job={id=tostring(d.seq),kind='delivery',owner=user,x=destination.x,y=destination.y,z=destination.z,
        due=now()+ZombRand(30000,90001),state='waiting',items={},units=units,placed=0}
    for i,sp in ipairs(items) do job.items[i]={type=sp.type,count=sp.count,blob=sp.blob,exact=sp.blob and true or nil} end
    d.jobs[job.id]=job; d.receipts[receipt]=job.id
    persist('jobs',job.id,'receipts',receipt,'$','seq'); Service.notify(user,job)
    return job.id
end

local function pickupJob(player)
    local d=data(); local user=owner(player); local position=coords(player)
    if not user or not position then return nil end
    for _,j in pairs(d.jobs) do
        if not j.invalidated and j.kind=='pickup' and j.owner==user and j.state=='waiting'
            and now()<j.due-APPROACH then
            j.x,j.y,j.z=position.x,position.y,position.z
            return j
        end
    end
    d.seq=d.seq+1
    local job={id=tostring(d.seq),kind='pickup',owner=user,x=position.x,y=position.y,z=position.z,
        due=now()+ZombRand(10000,30001),state='waiting',items={},placed=0}
    d.jobs[job.id]=job
    return job
end

local function matchesCargo(item,blob)
    if not item or not ApocBrApiBridge then return false end
    if ApocBrApiBridge.matchesItem then
        local ok,matches=pcall(ApocBrApiBridge.matchesItem,item,blob)
        return ok and matches==true
    end
    local ok,current=pcall(ApocBrApiBridge.encodeItem,item)
    return ok and current==blob
end

-- Exact item instances are serialized before removal, in server-owned custody.
-- A later market publisher can consume escrow; drone arrival never removes items.
function Service.pickup(player, requestId, items)
    if not Service.persistenceReady() then return nil,'PERSISTENCE_API_UNAVAILABLE' end
    if not idOK(requestId) or not coords(player) or type(items)~='table' or #items<1 or #items>100 then return nil,'INVALID_PICKUP' end
    if not ApocBrApiBridge or not ApocBrApiBridge.encodeItem then return nil,'ITEM_CODEC_UNAVAILABLE' end
    local context=ApocBRModEntities and ApocBRModEntities.character(player)
    if not context or context.status~='OK' or type(context.characterId)~='string' then return nil,'IDENTITY_UNAVAILABLE' end
    local d=data(); local receipt='pickup:'..context.characterId..':'..requestId
    if d.escrow[receipt] then
        if d.escrow[receipt].invalidated then return nil,'ORDER_INVALIDATED' end
        if d.escrow[receipt].state=='cancelled' or d.escrow[receipt].state=='uncertain' then return nil,'ITEM_UNAVAILABLE' end
        return d.escrow[receipt].jobId
    end
    -- Finish any interrupted older removal before accepting another post of
    -- objects whose native IDs might still appear in this inventory.
    if Service.reconcilePickup then Service.reconcilePickup(player) end
    local pending=0
    for _,j in pairs(d.jobs) do if active(j) then pending=pending+1 end end
    if pending>=256 then return nil,'COURIER_QUEUE_FULL' end
    local seen,encoded,bytes={},{},0
    for i,item in ipairs(items) do
        local container=item and item:getContainer()
        if not container or container:getOutermostContainer()~=player:getInventory() or seen[item:getID()]
            or player:isEquipped(item) then return nil,'ITEM_UNAVAILABLE' end
        seen[item:getID()]=true
        local ok,blob=pcall(ApocBrApiBridge.encodeItem,item)
        if not ok or not hasBlob(blob) then return nil,'ITEM_ENCODE_FAILED' end
        bytes=bytes+#blob
        if bytes>4194304 then return nil,'PICKUP_TOO_LARGE' end
        encoded[i]={blob=blob,itemId=item:getID(),type=item:getFullType(),removed=false}
    end
    local job=pickupJob(player)
    if not job then return nil,'INVALID_PICKUP' end
    d.escrow[receipt]={owner=owner(player),characterId=context.characterId,jobId=job.id,items=encoded,state='removing'}
    persist('escrow',receipt,'jobs',job.id,'$','seq')
    -- The database acknowledgment is asynchronous. Check the exact objects again
    -- before the native handoff; no Lua event can interleave this removal loop.
    for i,item in ipairs(items) do
        local container=item:getContainer()
        if player:isDead() or getPlayerByOnlineID and getPlayerByOnlineID(player:getOnlineID())~=player
            or not container or container:getOutermostContainer()~=player:getInventory()
            or player:isEquipped(item) or not matchesCargo(item,encoded[i].blob) then
            d.escrow[receipt].state='cancelled'; persist('escrow',receipt); return nil,'ITEM_UNAVAILABLE'
        end
    end
    for i,item in ipairs(items) do
        local container=item:getContainer()
        container:DoRemoveItem(item)
        sendRemoveItemFromContainer(container,item)
        encoded[i].removed=true
    end
    d.escrow[receipt].state='held'
    persist('escrow',receipt); Service.notify(owner(player),job)
    return job.id
end

local function squareFor(job)
    local cell=getCell()
    local sq=cell and cell:getGridSquare(job.x,job.y,job.z)
    if not sq and ApocBRLobbyStreaming and ApocBRLobbyStreaming.keepCellLoaded then
        ApocBRLobbyStreaming.keepCellLoaded(job.x,job.y)
        sq=cell and cell:getGridSquare(job.x,job.y,job.z)
    end
    return sq
end
local function alreadyPlaced(square,job,index)
    local objects=square:getWorldObjects()
    for i=0,objects:size()-1 do
        local item=objects:get(i):getItem()
        local md=item and item:getModData()
        if md and md.ApocWalletCourier==job.id and md.ApocWalletCargo==index then return true end
    end
    return false
end
local function decodeCargo(spec)
    if not hasBlob(spec.blob) then return nil end
    local item=ApocBrApiBridge and ApocBrApiBridge.decodeItem and ApocBrApiBridge.decodeItem(spec.blob)
    if item and item:getFullType()==spec.type then return item end
end
function Service.canDecodeCargo(items,foreign)
    if not validItems(items,true) then return false end
    for _,spec in ipairs(items) do
        if foreign and (not ApocBrApiBridge or not ApocBrApiBridge.isPortableItem
            or not ApocBrApiBridge.isPortableItem(spec.blob)) then return false end
        if not decodeCargo(spec) then return false end
    end
    return true
end
function Service.tagLocalCargo(blob,fullType)
    if ApocBrApiBridge and ApocBrApiBridge.tagLocalItem and decodeCargo({blob=blob,type=fullType}) then
        return ApocBrApiBridge.tagLocalItem(blob)
    end
end
local function deliver(job,square)
    local index=0
    local original=job.placed
    local function finish(ok)
        if job.placed~=original then persist('jobs',job.id) end
        return ok
    end
    for _,spec in ipairs(job.items) do
        for _=1,spec.count do
            index=index+1
            if index>job.placed then
                if not alreadyPlaced(square,job,index) then
                    local item
                    if spec.exact or spec.blob then
                        item=decodeCargo(spec)
                    else item=instanceItem(spec.type) end
                    if not item then return finish(false) end
                    local md=item:getModData()
                    local stored=Store.modData('inventory',tostring(item:getID()))
                    stored.ApocWalletCourier=job.id; stored.ApocWalletCargo=index
                    md.ApocWalletCourier=job.id; md.ApocWalletCargo=index
                    local ok,result=pcall(function() return square:AddWorldInventoryItem(item,0.5,0.5,0,true) end)
                    -- The native method can place before a transmission failure.
                    if not ok or not result then
                        if not item:getWorldItem() and not alreadyPlaced(square,job,index) then return finish(false) end
                    end
                end
                job.placed=index
            end
        end
    end
    return finish(true)
end
local function recoverPickups(t)
    -- Build the pending recovery set once after persistence loads. Completed
    -- historical escrow never becomes recurring per-player work.
    if not recoveryOwners then
        recoveryOwners={}
        for _,entry in pairs(data().escrow) do
            if not entry.invalidated and entry.state=='removing' and not recoveryOwners[entry.owner] then
                recoveryOwners[entry.owner]=true
                pendingRecoveries=pendingRecoveries+1
            end
        end
    end
    if pendingRecoveries==0 or t<nextRecovery then return end
    nextRecovery=t+5000
    local players=getOnlinePlayers()
    for i=0,players:size()-1 do
        local player=players:get(i)
        local user=owner(player)
        if recoveryOwners[user] and Service.reconcilePickup(player) then
            recoveryOwners[user]=nil
            pendingRecoveries=pendingRecoveries-1
        end
    end
end
function Service.update()
    local t=now()
    if t<Service.nextUpdate then return end
    Service.nextUpdate=t+250
    if not Service.persistenceReady() then return end
    recoverPickups(t)
    if not getCell() then return end
    local streamed,routes,handoffs=0,0,0
    for _,job in pairs(data().jobs) do
        if active(job) and t>=job.due-APPROACH then
            -- Bound simultaneous forced streaming to one destination per update.
            local square=getCell():getGridSquare(job.x,job.y,job.z)
            if not square and streamed<1 then square=squareFor(job); streamed=streamed+1 end
            if square then
                if not job.path and routes<2 then
                    routes=routes+1
                    job.path,job.vertical=Route.plan(getCell(),job.x,job.y,job.z)
                end
                if job.path and not announcedFlights[job.id] and t<job.due+hover(job)+DEPART then
                    Service.broadcast(job)
                    announcedFlights[job.id]=true
                end
                if t>=job.due and job.state=='waiting' and handoffs<2 then
                    handoffs=handoffs+1
                    if job.kind=='pickup' or deliver(job,square) then
                        job.state='departing'; persist('jobs',job.id)
                        announce(job)
                    end
                end
                if job.state=='departing' and t>=job.due+hover(job)+DEPART then
                    local d=data()
                    d.finished[job.id]={kind=job.kind,x=job.x,y=job.y,z=job.z,completedAt=t}
                    d.jobs[job.id]=nil; persist('jobs',job.id,'finished',job.id)
                    announcedFlights[job.id]=nil
                end
            end
        end
    end
end
-- Recover the write-ahead custody record if the JVM stopped during removal.
-- Never expose 'removing' escrow to a market publisher as a completed post.
function Service.reconcilePickup(player)
    if not Service.persistenceReady() then return false end
    local context=ApocBRModEntities and ApocBRModEntities.character(player)
    if not context or context.status~='OK' then return false end
    for receipt,entry in pairs(data().escrow) do
        if not entry.invalidated and entry.state=='removing' and entry.characterId==context.characterId then
            local verified={}
            local valid=true
            for _,spec in ipairs(entry.items) do
                local item=player:getInventory():getItemById(spec.itemId)
                if not item or player:isEquipped(item) or not matchesCargo(item,spec.blob) then valid=false; break end
                verified[#verified+1]=item
            end
            if valid then
                for i,item in ipairs(verified) do
                    local container=item:getContainer()
                    container:DoRemoveItem(item); sendRemoveItemFromContainer(container,item)
                    entry.items[i].removed=true
                end
                entry.state='held'
            else
                -- Native inventory and SQL cannot share a transaction. Missing
                -- objects after an interrupted handoff require review, not a
                -- second sellable copy inferred from absence.
                entry.state='uncertain'
            end
            persist('escrow',receipt)
        end
    end
    return true
end
return Service
