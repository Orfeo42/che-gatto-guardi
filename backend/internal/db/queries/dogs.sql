-- name: CreateDog :one
INSERT INTO dogs (customer_id, name, breed, notes)
VALUES (@customer_id, @name, @breed, @notes)
RETURNING *;

-- name: GetDog :one
SELECT * FROM dogs WHERE id = @id;

-- name: CountDogsByID :one
SELECT count(*) FROM dogs WHERE id = ANY(@dog_ids::uuid[]);

-- name: UpdateDog :one
UPDATE dogs
SET name = @name, breed = @breed, notes = @notes
WHERE id = @id
RETURNING *;

-- name: SetDogPhotoKey :one
UPDATE dogs AS d
SET photo_key = @photo_key
FROM (SELECT id, photo_key FROM dogs WHERE dogs.id = @id FOR UPDATE) AS previous
WHERE d.id = previous.id
RETURNING previous.photo_key AS previous_photo_key;

-- name: ClearDogPhotoKey :one
UPDATE dogs AS d
SET photo_key = NULL
FROM (SELECT id, photo_key FROM dogs WHERE dogs.id = @id FOR UPDATE) AS previous
WHERE d.id = previous.id
RETURNING previous.photo_key AS previous_photo_key;

-- name: DeleteDog :one
DELETE FROM dogs WHERE id = @id
RETURNING photo_key;

-- name: ListCustomerDogs :many
SELECT * FROM dogs
WHERE customer_id = @customer_id
ORDER BY name, id
LIMIT @page_limit OFFSET @page_offset;

-- name: CountCustomerDogs :one
SELECT count(*) FROM dogs WHERE customer_id = @customer_id;

-- name: ListDogs :many
SELECT sqlc.embed(dogs), customers.name AS customer_name
FROM dogs
JOIN customers ON customers.id = dogs.customer_id
WHERE sqlc.narg(q)::text IS NULL
    OR position(lower(sqlc.narg(q)::text) in lower(dogs.name)) > 0
    OR position(lower(sqlc.narg(q)::text) in lower(customers.name)) > 0
ORDER BY dogs.name, customers.name, dogs.id
LIMIT @page_limit OFFSET @page_offset;

-- name: CountDogs :one
SELECT count(*)
FROM dogs
JOIN customers ON customers.id = dogs.customer_id
WHERE sqlc.narg(q)::text IS NULL
    OR position(lower(sqlc.narg(q)::text) in lower(dogs.name)) > 0
    OR position(lower(sqlc.narg(q)::text) in lower(customers.name)) > 0;
