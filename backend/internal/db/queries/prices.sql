-- name: CreateDogPrice :one
INSERT INTO dog_prices (dog_id, service_id, amount, currency, valid_from)
VALUES (@dog_id, @service_id, @amount, @currency, @valid_from)
RETURNING *;

-- name: DeleteDogPrice :execrows
DELETE FROM dog_prices WHERE id = @id AND dog_id = @dog_id;

-- name: ListDogPrices :many
SELECT * FROM dog_prices
WHERE dog_id = @dog_id
ORDER BY service_id, valid_from DESC, id
LIMIT @page_limit OFFSET @page_offset;

-- name: CountDogPrices :one
SELECT count(*) FROM dog_prices WHERE dog_id = @dog_id;

-- name: GetDogID :one
SELECT id FROM dogs WHERE id = @id;
