-- name: CreateCustomerAddress :one
INSERT INTO customer_addresses (customer_id, label, street, city, zip, notes, is_default)
VALUES (@customer_id, @label, @street, @city, @zip, @notes, @is_default)
RETURNING *;

-- name: GetCustomerAddress :one
SELECT * FROM customer_addresses WHERE id = @id AND customer_id = @customer_id;

-- name: UpdateCustomerAddress :one
UPDATE customer_addresses
SET label = @label, street = @street, city = @city, zip = @zip, notes = @notes, is_default = @is_default
WHERE id = @id AND customer_id = @customer_id
RETURNING *;

-- name: DeleteCustomerAddress :execrows
DELETE FROM customer_addresses WHERE id = @id AND customer_id = @customer_id;

-- name: ListCustomerAddresses :many
SELECT * FROM customer_addresses
WHERE customer_id = @customer_id
ORDER BY is_default DESC, label, id
LIMIT @page_limit OFFSET @page_offset;

-- name: CountCustomerAddresses :one
SELECT count(*) FROM customer_addresses WHERE customer_id = @customer_id;

-- name: ClearDefaultCustomerAddress :exec
UPDATE customer_addresses SET is_default = false WHERE customer_id = @customer_id AND is_default;
