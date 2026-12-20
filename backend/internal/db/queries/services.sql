-- name: CreateService :one
INSERT INTO services (name, unit)
VALUES (@name, @unit)
RETURNING *;

-- name: UpdateService :one
UPDATE services
SET name = @name, unit = @unit
WHERE id = @id
RETURNING *;

-- name: DeleteService :execrows
DELETE FROM services WHERE id = @id;

-- name: ListServices :many
SELECT * FROM services
ORDER BY name, id
LIMIT @page_limit OFFSET @page_offset;

-- name: CountServices :one
SELECT count(*) FROM services;
