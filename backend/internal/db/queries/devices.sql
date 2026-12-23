-- name: RegisterDevice :one
INSERT INTO devices (user_id, token, platform, locale)
VALUES (@user_id, @token, @platform, @locale)
ON CONFLICT (md5(token)) DO UPDATE
SET user_id = EXCLUDED.user_id, platform = EXCLUDED.platform, locale = EXCLUDED.locale, updated_at = now()
RETURNING *;

-- name: ListUserDevices :many
SELECT * FROM devices WHERE user_id = @user_id ORDER BY created_at, id;

-- name: DeleteUserDevice :one
DELETE FROM devices WHERE id = @id AND user_id = @user_id
RETURNING id;

-- name: DeleteDevice :exec
DELETE FROM devices WHERE id = @id;
