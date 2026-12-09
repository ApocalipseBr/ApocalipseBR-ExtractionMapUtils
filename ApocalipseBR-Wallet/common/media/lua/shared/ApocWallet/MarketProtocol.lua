require 'ApocWallet/Protocol'
if ApocWallet.MarketProtocol then return ApocWallet.MarketProtocol end
local P={PAGE_SIZE=6,MAX_POST=100,LISTING_LIFETIME=7*24*60*60*1000,SALE_TAX_PERCENT=10}
P.PURCHASE_REASON='market.purchase'
P.MAX_PRICE=10000000
P.MAX_SEARCH_TYPES=512
P.MAX_SEARCH_TYPE_LENGTH=96
P.MAX_SEARCH_TYPE_BYTES=24000
ApocWallet.MarketProtocol=P
function P.code(fullType)
    local n=0
    for i=1,#fullType do n=(n*31+fullType:byte(i))%100000 end
    return string.format('CARGA-%05d',n)
end
function P.sector(x,y,z)
    return string.format('S%03d-%03d-N%d',math.floor(x/100),math.floor(y/100),z)
end
function P.pageReference(mode,page)
    local prefixes={market='MER',expired='EXP',inventory='MOC'}
    return string.format('%s-%03d',assert(prefixes[mode],'Unknown market mode'),page)
end
function P.integer(n,lo,hi) return type(n)=='number' and n==n and n%1==0 and n>=lo and n<=hi end
function P.token(s) return type(s)=='string' and #s>0 and #s<=80 and s:match('^[%w_.:%-]+$')~=nil end
function P.validSearchType(fullType)
    return type(fullType)=='string' and #fullType<=P.MAX_SEARCH_TYPE_LENGTH
        and fullType:match('^[A-Za-z0-9_]+%.[A-Za-z0-9_%-]+$')~=nil
end
function P.searchTypeSet(csv)
    if csv==nil or csv=='' then return {} end
    if type(csv)~='string' or #csv>P.MAX_SEARCH_TYPE_BYTES then return nil end
    local types,count={},0
    for fullType in (csv..','):gmatch('(.-),') do
        count=count+1
        if count>P.MAX_SEARCH_TYPES or not P.validSearchType(fullType) then return nil end
        types[fullType]=true
    end
    return types
end
return P
