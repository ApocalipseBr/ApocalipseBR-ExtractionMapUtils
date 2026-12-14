-- Bounded roster frames on the existing HumanList command. No JSON parser or
-- executable data. Large graphs split into actor/node/choice records.
local W = { MAX_FRAME = 32000, MAX_TOTAL = 1048576, MAX_PARTS = 128 }
local function size(value, depth)
    depth = depth or 0
    assert(depth <= 12, "Dialogue payload nesting limit")
    if type(value) == "string" then return #value + 8 end
    if type(value) ~= "table" then return 16 end
    local bytes = 8
    for key, child in pairs(value) do bytes = bytes + size(key, depth + 1) + size(child, depth + 1) end
    return bytes
end
W.size = size
function W.pack(actors, revision)
    local total = size(actors)
    assert(total <= W.MAX_TOTAL, "Dialogue roster exceeds byte limit")
    if total < W.MAX_FRAME then return { { actors = actors, revision = revision, protocol = 2 } } end
    local records = {}
    for _, actor in ipairs(actors) do
        local header = {}
        for key, value in pairs(actor) do if key ~= "dialogue" and key ~= "options" then header[key] = value end end
        records[#records + 1] = { kind = "actor", actor = header }
        if actor.dialogue then
            local graph = actor.dialogue
            records[#records + 1] = { kind = "graph", actorId = actor.id, id = graph.id, revision = graph.revision,
                schema = graph.schema, entryNode = graph.entryNode, rootNode = graph.rootNode, fallbackLocale = graph.fallbackLocale, locale = graph.locale, labels = graph.labels }
            for id, node in pairs(graph.nodes) do
                records[#records + 1] = { kind = "node", actorId = actor.id, id = id, texts = node.texts, text = node.text }
                for _, option in ipairs(node.options) do
                    records[#records + 1] = { kind = "choice", actorId = actor.id, nodeId = id, option = option }
                end
            end
        else
            for _, option in ipairs(actor.options or {}) do
                records[#records + 1] = { kind = "choice", actorId = actor.id, option = option }
            end
        end
    end
    local frames, frame, bytes = {}, {}, 0
    for _, record in ipairs(records) do
        local count = size(record)
        assert(count < W.MAX_FRAME - 1024, "Dialogue record exceeds frame limit")
        if bytes + count > W.MAX_FRAME - 1024 then frames[#frames + 1] = frame; frame, bytes = {}, 0 end
        frame[#frame + 1], bytes = record, bytes + count
    end
    if #frame > 0 then frames[#frames + 1] = frame end
    assert(#frames <= W.MAX_PARTS, "Dialogue roster exceeds part limit")
    local result = {}
    for i, recordsPart in ipairs(frames) do
        result[i] = { protocol = 2, revision = revision, part = i, parts = #frames, records = recordsPart }
    end
    return result
end
-- One unit validates a record, assembles a record, or finalizes an actor.
-- Keep unpublished data private until a whole multipart revision is complete.
function W.receiveStep(pending, data)
    if not data.part then
        return function() return true, nil, data.actors or {} end
    end
    if type(data.part) ~= "number" or type(data.parts) ~= "number" or data.part % 1 ~= 0 or data.parts % 1 ~= 0
        or type(data.revision) ~= "number" or type(data.records) ~= "table"
        or data.parts < 1 or data.parts > W.MAX_PARTS or data.part < 1 or data.part > data.parts
        or pending and (pending.revision > data.revision or pending.revision == data.revision
            and (pending.parts ~= data.parts or pending.received[data.part])) then
        return function() return true, pending end
    end
    if not pending or pending.revision ~= data.revision then
        pending = { revision = data.revision, parts = data.parts, received = {}, count = 0, bytes = 0 }
    end

    local sizeKey, bytes
    bytes = 8
    local recordIndex
    local actors, byId, part, actorIndex
    return function()
        if not actors then
            local key, record = next(data.records, sizeKey)
            if key ~= nil then
                sizeKey = key
                bytes = bytes + size(key, 1) + size(record, 1)
                if bytes > W.MAX_FRAME or pending.bytes + bytes > W.MAX_TOTAL then return true end
                return false
            end
            pending.received[data.part], pending.count, pending.bytes = data.records, pending.count + 1, pending.bytes + bytes
            if pending.count ~= pending.parts then return true, pending end
            actors, byId, part, recordIndex, actorIndex = {}, {}, 1, 1, 1
            return false
        end

        if part <= pending.parts then
            local record = pending.received[part][recordIndex]
            if not record then
                part, recordIndex = part + 1, 1
                return false
            end
            recordIndex = recordIndex + 1
            if record.kind == "actor" then
                local actor = {}
                for key, value in pairs(record.actor) do actor[key] = value end
                actor.options = {}
                actors[#actors + 1], byId[actor.id] = actor, actor
            else
                local actor = byId[record.actorId]
                if not actor then return true end
                if record.kind == "graph" then
                    actor.dialogue = { schema = record.schema, id = record.id, revision = record.revision,
                        entryNode = record.entryNode, rootNode = record.rootNode, fallbackLocale = record.fallbackLocale,
                        locale = record.locale, labels = record.labels, nodes = {} }
                elseif record.kind == "node" then
                    if not actor.dialogue then return true end
                    actor.dialogue.nodes[record.id] = { id = record.id, texts = record.texts, text = record.text, options = {} }
                elseif record.kind == "choice" then
                    local node = record.nodeId and actor.dialogue and actor.dialogue.nodes[record.nodeId]
                    if record.nodeId and not node then return true end
                    local options = node and node.options or actor.options
                    options[#options + 1] = record.option
                end
            end
            return false
        end

        local actor = actors[actorIndex]
        if not actor then return true, nil, actors end
        if actor.dialogue then
            local entry = actor.dialogue.nodes[actor.dialogue.entryNode]
            if not entry then return true end
            actor.options = entry.options
        end
        actorIndex = actorIndex + 1
        return false
    end
end

function W.receive(pending, data)
    local step = W.receiveStep(pending, data)
    local done, nextPending, actors = step()
    while not done do done, nextPending, actors = step() end
    return nextPending, actors
end
return W
