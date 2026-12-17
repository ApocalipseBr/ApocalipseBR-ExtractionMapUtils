-- Run on game_runtime after stopping Wallet servers and before restarting on 0.1.1.
-- Includes listings from dormant worlds. The Wallet resets each world's local orders at startup.
BEGIN;

WITH retired AS (
    UPDATE mod_data.entity_document_record AS listing
    SET payload = jsonb_set(listing.payload, '{value}',
        (listing.payload->'value') || jsonb_build_object(
            'previousState', listing.payload #> '{value,state}',
            'state', 'invalidated'))
    WHERE listing.document_id = 'ApocWallet.Couriers.v2'
      AND listing.collection = 'market.listings'
      AND listing.payload #>> '{value,state}' IS DISTINCT FROM 'invalidated'
      AND NOT EXISTS (
          SELECT 1 FROM mod_data.entity_document_record AS marker
          WHERE (marker.server_id, marker.world, marker.document_id) =
                (listing.server_id, listing.world, listing.document_id)
            AND marker.collection = '$'
            AND marker.record_id = 'orderResetV011')
    RETURNING listing.server_id, listing.world, listing.document_id
)
UPDATE mod_data.entity_document_state AS document
SET revision = document.revision + 1, last_mutation = NULL, last_hash = NULL
FROM (SELECT DISTINCT server_id, world, document_id FROM retired) AS scope
WHERE (document.server_id, document.world, document.document_id) =
      (scope.server_id, scope.world, scope.document_id);

COMMIT;
