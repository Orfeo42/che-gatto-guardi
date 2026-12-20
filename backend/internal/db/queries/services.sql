-- name: CreateService :one
INSERT INTO services (name, unit, billing_step_minutes)
VALUES (@name, @unit, @billing_step_minutes)
RETURNING *;

-- name: UpdateService :one
UPDATE services
SET name = @name, unit = @unit, billing_step_minutes = @billing_step_minutes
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
