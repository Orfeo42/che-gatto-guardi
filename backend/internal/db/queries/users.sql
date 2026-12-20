-- name: UpsertUser :one
INSERT INTO users (oidc_subject, name, email, role)
VALUES (@oidc_subject, @name, @email, @role)
ON CONFLICT (oidc_subject) DO UPDATE
SET name = EXCLUDED.name, email = EXCLUDED.email
RETURNING *;

-- name: GetUser :one
SELECT * FROM users WHERE id = @id;

-- name: ListUsers :many
SELECT * FROM users ORDER BY name, id LIMIT @page_limit OFFSET @page_offset;

-- name: CountUsers :one
SELECT count(*) FROM users;
