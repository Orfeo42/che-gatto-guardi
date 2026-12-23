package dogs

import (
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/storage"
)

func NewQueryHandlers(queries *db.Queries, store storage.Storage) *Handlers {
	return &Handlers{queries: queries, store: store}
}
