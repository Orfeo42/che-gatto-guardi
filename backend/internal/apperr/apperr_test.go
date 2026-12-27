package apperr_test

import (
	"errors"
	"fmt"
	"go/ast"
	"go/parser"
	"go/token"
	"io/fs"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"testing"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
)

const (
	codeUnique     = "23505"
	codeForeignKey = "23503"
	codeRestrict   = "23001"
	codeCheck      = "23514"
	codeOther      = "22001"
)

var errPlain = errors.New("plain failure")

func TestFromDB(t *testing.T) {
	t.Run("no rows", func(t *testing.T) {
		in := pgx.ErrNoRows

		got := apperr.FromDB(in)

		require.ErrorIs(t, got, apperr.ErrNotFound)
		require.ErrorIs(t, got, in)
	})

	t.Run("wrapped no rows", func(t *testing.T) {
		in := fmt.Errorf("get: %w", pgx.ErrNoRows)

		got := apperr.FromDB(in)

		require.ErrorIs(t, got, apperr.ErrNotFound)
		require.ErrorIs(t, got, in)
	})

	t.Run("unique violation", func(t *testing.T) {
		in := &pgconn.PgError{Code: codeUnique}

		got := apperr.FromDB(in)

		require.ErrorIs(t, got, apperr.ErrConflict)
		require.ErrorIs(t, got, in)
	})

	t.Run("foreign key violation", func(t *testing.T) {
		in := &pgconn.PgError{Code: codeForeignKey}

		got := apperr.FromDB(in)

		require.ErrorIs(t, got, apperr.ErrForeignKey)
		require.ErrorIs(t, got, in)
	})

	t.Run("restrict violation", func(t *testing.T) {
		in := &pgconn.PgError{Code: codeRestrict}

		got := apperr.FromDB(in)

		require.ErrorIs(t, got, apperr.ErrForeignKey)
		require.ErrorIs(t, got, in)
	})

	t.Run("check violation", func(t *testing.T) {
		in := &pgconn.PgError{Code: codeCheck}

		got := apperr.FromDB(in)

		require.ErrorIs(t, got, apperr.ErrInvalid)
		require.ErrorIs(t, got, in)
	})

	t.Run("wrapped unique violation", func(t *testing.T) {
		in := fmt.Errorf("insert: %w", &pgconn.PgError{Code: codeUnique})

		got := apperr.FromDB(in)

		require.ErrorIs(t, got, apperr.ErrConflict)
		require.ErrorIs(t, got, in)
	})

	t.Run("nil stays nil", func(t *testing.T) {
		assert.NoError(t, apperr.FromDB(nil))
	})

	t.Run("other postgres error is unchanged", func(t *testing.T) {
		in := &pgconn.PgError{Code: codeOther}

		assert.Same(t, in, apperr.FromDB(in))
	})

	t.Run("plain error is unchanged", func(t *testing.T) {
		assert.Equal(t, errPlain, apperr.FromDB(errPlain))
	})

	t.Run("already classified error is unchanged", func(t *testing.T) {
		in := fmt.Errorf("check: %w", apperr.ErrInvalid)

		assert.Equal(t, in, apperr.FromDB(in))
	})
}

func TestFromDBReasons(t *testing.T) {
	t.Run("no rows is not found", func(t *testing.T) {
		assert.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(apperr.FromDB(pgx.ErrNoRows)))
	})

	t.Run("unique violation already exists", func(t *testing.T) {
		assert.Equal(t, apperr.ReasonAlreadyExists, apperr.ReasonOf(apperr.FromDB(&pgconn.PgError{Code: codeUnique})))
	})

	t.Run("foreign key violation is still referenced", func(t *testing.T) {
		assert.Equal(t, apperr.ReasonStillReferenced, apperr.ReasonOf(apperr.FromDB(&pgconn.PgError{Code: codeForeignKey})))
	})

	t.Run("restrict violation is still referenced", func(t *testing.T) {
		assert.Equal(t, apperr.ReasonStillReferenced, apperr.ReasonOf(apperr.FromDB(&pgconn.PgError{Code: codeRestrict})))
	})

	t.Run("check violation is invalid", func(t *testing.T) {
		assert.Equal(t, apperr.ReasonInvalid, apperr.ReasonOf(apperr.FromDB(&pgconn.PgError{Code: codeCheck})))
	})

	t.Run("already reasoned error keeps its reason", func(t *testing.T) {
		in := apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid)

		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(apperr.FromDB(in)))
	})
}

func TestWith(t *testing.T) {
	t.Run("keeps the sentinel", func(t *testing.T) {
		got := apperr.With(apperr.ReasonInvoiceNotDraft, apperr.ErrConflict)

		require.ErrorIs(t, got, apperr.ErrConflict)
		assert.Equal(t, apperr.ErrConflict.Error(), got.Error())
	})

	t.Run("keeps the joined cause", func(t *testing.T) {
		got := apperr.With(apperr.ReasonStorageUnavailable, errors.Join(apperr.ErrUpstream, errPlain))

		require.ErrorIs(t, got, apperr.ErrUpstream)
		require.ErrorIs(t, got, errPlain)
	})

	t.Run("reason survives wrapping", func(t *testing.T) {
		got := fmt.Errorf("outer: %w", fmt.Errorf("inner: %w", apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid)))

		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(got))
		require.ErrorIs(t, got, apperr.ErrInvalid)
	})

	t.Run("outermost reason wins", func(t *testing.T) {
		got := apperr.With(apperr.ReasonInvalid, apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid))

		assert.Equal(t, apperr.ReasonInvalid, apperr.ReasonOf(got))
	})

	t.Run("bare sentinel has no reason", func(t *testing.T) {
		assert.Empty(t, apperr.ReasonOf(apperr.ErrConflict))
	})

	t.Run("nil has no reason", func(t *testing.T) {
		assert.Empty(t, apperr.ReasonOf(nil))
	})
}

func TestReasonsMatchSpec(t *testing.T) {
	spec, err := api.GetSpec()
	require.NoError(t, err)

	schema := spec.Components.Schemas["ProblemCode"]
	require.NotNil(t, schema)
	specCodes := make(map[string]struct{}, len(schema.Value.Enum))
	for _, value := range schema.Value.Enum {
		code, ok := value.(string)
		require.True(t, ok)
		specCodes[code] = struct{}{}
	}

	file, err := parser.ParseFile(token.NewFileSet(), "reason.go", nil, 0)
	require.NoError(t, err)
	goCodes := make(map[string]struct{})
	for _, decl := range file.Decls {
		gen, ok := decl.(*ast.GenDecl)
		if !ok || gen.Tok != token.CONST {
			continue
		}
		for _, spec := range gen.Specs {
			value, isValue := spec.(*ast.ValueSpec)
			if !isValue {
				continue
			}
			typeName, isIdent := value.Type.(*ast.Ident)
			if !isIdent || typeName.Name != "Reason" {
				continue
			}
			for _, expr := range value.Values {
				literal, isLiteral := expr.(*ast.BasicLit)
				require.True(t, isLiteral)
				code, unquoteErr := strconv.Unquote(literal.Value)
				require.NoError(t, unquoteErr)
				goCodes[code] = struct{}{}
			}
		}
	}

	t.Run("every Go reason is in the spec", func(t *testing.T) {
		var missing []string
		for code := range goCodes {
			if _, ok := specCodes[code]; !ok {
				missing = append(missing, code)
			}
		}

		assert.Empty(t, missing)
	})

	t.Run("every spec code has a Go reason", func(t *testing.T) {
		var missing []string
		for code := range specCodes {
			if _, ok := goCodes[code]; !ok {
				missing = append(missing, code)
			}
		}

		assert.Empty(t, missing)
	})

	t.Run("the parsed constants are not empty", func(t *testing.T) {
		assert.NotEmpty(t, goCodes)
	})
}

func TestSentinelsAreTagged(t *testing.T) {
	const (
		apperrPackage   = "apperr"
		withFunc        = "With"
		errorsPackage   = "errors"
		joinFunc        = "Join"
		isFunc          = "Is"
		generatedMarker = "Code generated"
		goSuffix        = ".go"
		testSuffix      = "_test.go"
		apperrDir       = "apperr"
	)
	sentinelNames := map[string]struct{}{
		"ErrNotFound":         {},
		"ErrConflict":         {},
		"ErrInvalid":          {},
		"ErrForeignKey":       {},
		"ErrTooLarge":         {},
		"ErrUnsupportedMedia": {},
		"ErrUpstream":         {},
	}
	roots := []string{"..", filepath.Join("..", "..", "cmd")}

	isPackageCall := func(call *ast.CallExpr, pkg, name string) bool {
		selector, ok := call.Fun.(*ast.SelectorExpr)
		if !ok || selector.Sel.Name != name {
			return false
		}
		ident, ok := selector.X.(*ast.Ident)
		return ok && ident.Name == pkg
	}
	asSentinel := func(expr ast.Expr) *ast.SelectorExpr {
		selector, ok := expr.(*ast.SelectorExpr)
		if !ok {
			return nil
		}
		ident, ok := selector.X.(*ast.Ident)
		if !ok || ident.Name != apperrPackage {
			return nil
		}
		if _, known := sentinelNames[selector.Sel.Name]; !known {
			return nil
		}
		return selector
	}

	var violations []string
	fset := token.NewFileSet()
	for _, root := range roots {
		walkErr := filepath.WalkDir(root, func(path string, entry fs.DirEntry, err error) error {
			if err != nil {
				return err
			}
			if entry.IsDir() {
				if entry.Name() == apperrDir {
					return filepath.SkipDir
				}
				return nil
			}
			if !strings.HasSuffix(path, goSuffix) || strings.HasSuffix(path, testSuffix) {
				return nil
			}
			source, readErr := os.ReadFile(path)
			if readErr != nil {
				return readErr
			}
			if strings.Contains(string(source), generatedMarker) {
				return nil
			}
			file, parseErr := parser.ParseFile(fset, path, source, 0)
			if parseErr != nil {
				return parseErr
			}

			allowed := make(map[*ast.SelectorExpr]struct{})
			ast.Inspect(file, func(node ast.Node) bool {
				call, ok := node.(*ast.CallExpr)
				if !ok {
					return true
				}
				switch {
				case isPackageCall(call, apperrPackage, withFunc):
					for _, arg := range call.Args {
						if selector := asSentinel(arg); selector != nil {
							allowed[selector] = struct{}{}
						}
						joined, isCall := arg.(*ast.CallExpr)
						if !isCall || !isPackageCall(joined, errorsPackage, joinFunc) {
							continue
						}
						for _, joinArg := range joined.Args {
							if selector := asSentinel(joinArg); selector != nil {
								allowed[selector] = struct{}{}
							}
						}
					}
				case isPackageCall(call, errorsPackage, isFunc):
					for _, arg := range call.Args {
						if selector := asSentinel(arg); selector != nil {
							allowed[selector] = struct{}{}
						}
					}
				}
				return true
			})

			ast.Inspect(file, func(node ast.Node) bool {
				selector, ok := node.(*ast.SelectorExpr)
				if !ok || asSentinel(selector) == nil {
					return true
				}
				if _, isAllowed := allowed[selector]; !isAllowed {
					violations = append(violations, fset.Position(selector.Pos()).String())
				}
				return true
			})
			return nil
		})
		require.NoError(t, walkErr)
	}

	t.Run("every sentinel is wrapped with a reason", func(t *testing.T) {
		assert.Empty(t, violations)
	})
}
