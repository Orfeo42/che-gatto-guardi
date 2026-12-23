-- name: CreateCustomer :one
INSERT INTO customers (name, phone, email, notes)
VALUES (@name, @phone, @email, @notes)
RETURNING *;

-- name: GetCustomer :one
SELECT * FROM customers WHERE id = @id;

-- name: LockCustomersTable :exec
LOCK TABLE customers IN SHARE ROW EXCLUSIVE MODE;

-- name: LockCustomer :one
SELECT id FROM customers WHERE id = @id FOR UPDATE;

-- name: UpdateCustomer :one
UPDATE customers
SET name = @name, phone = @phone, email = @email, notes = @notes
WHERE id = @id
RETURNING *;

-- name: DeleteCustomer :execrows
DELETE FROM customers WHERE id = @id;

-- name: ListCustomers :many
SELECT * FROM customers
WHERE sqlc.narg(q)::text IS NULL OR position(lower(sqlc.narg(q)::text) in lower(name)) > 0
ORDER BY name, id
LIMIT @page_limit OFFSET @page_offset;

-- name: CountCustomers :one
SELECT count(*) FROM customers
WHERE sqlc.narg(q)::text IS NULL OR position(lower(sqlc.narg(q)::text) in lower(name)) > 0;
