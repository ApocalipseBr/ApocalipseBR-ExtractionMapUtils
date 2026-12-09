local P=require 'ApocWallet/MarketProtocol'
local Names={}

function Names.forScript(item,fullType)
    local shortType=fullType:match('([^.]+)$') or fullType
    local readable=shortType:gsub('(%u)(%u%l)','%1 %2'):gsub('([%l%d])(%u)','%1 %2'):gsub('_+',' ')
    local displayName=item and item:getDisplayName()
    if not displayName or displayName=='' or displayName==fullType or displayName==shortType then
        displayName=readable
    end
    return displayName,shortType,readable
end

function Names.searchTypes(query)
    if query=='' then return '' end
    local items=getScriptManager():getAllItems()
    local matches,seen={},{}
    local needle=query:lower()
    local bytes=0
    for index=0,items:size()-1 do
        local item=items:get(index)
        local fullType=item:getFullName()
        local label=Names.forScript(item,fullType)
        if not seen[fullType] and P.validSearchType(fullType) and label:lower():find(needle,1,true) then
            bytes=bytes+#fullType+(#matches>0 and 1 or 0)
            if #matches>=P.MAX_SEARCH_TYPES or bytes>P.MAX_SEARCH_TYPE_BYTES then return nil end
            matches[#matches+1]=fullType
            seen[fullType]=true
        end
    end
    table.sort(matches)
    return table.concat(matches,',')
end

return Names
