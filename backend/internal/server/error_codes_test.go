package server_test

import (
	"fmt"
	"go/ast"
	"go/parser"
	"go/token"
	"maps"
	"net/http"
	"os"
	"path/filepath"
	"slices"
	"strconv"
	"strings"
	"testing"

	"github.com/getkin/kin-openapi/openapi3"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
)

const (
	errorCodesExtension  = "x-error-codes"
	errorCodesPrefix     = "Error codes: "
	problemCodeSchema    = "ProblemCode"
	problemMediaType     = "application/problem+json"
	apperrIdent          = "apperr"
	reasonPrefix         = "Reason"
	fromDBFunc           = "FromDB"
	storeField           = "store"
	storageDir           = "storage"
	goSuffix             = ".go"
	testSuffix           = "_test.go"
	reasonFile           = "reason.go"
	handlerPackagesDepth = ".."
)

var storeMethods = []string{"Put", "PresignGet"}

var handlerPackages = []string{"users", "settings", "customers", "services", "prices", "dogs", "appointments", "invoices"}

var fromDBReasons = []apperr.Reason{
	apperr.ReasonNotFound,
	apperr.ReasonAlreadyExists,
	apperr.ReasonStillReferenced,
	apperr.ReasonInvalid,
}

type specOperation struct {
	id          string
	path        string
	method      string
	operation   *openapi3.Operation
	errorCodes  map[int][]string
	declaredSet map[string]struct{}
}

func specOperations(t *testing.T, spec *openapi3.T) []specOperation {
	t.Helper()

	var operations []specOperation
	for path, item := range spec.Paths.Map() {
		for method, operation := range item.Operations() {
			extension, ok := operation.Extensions[errorCodesExtension].(map[string]any)
			require.Truef(t, ok, "%s %s (%s) lacks %s", method, path, operation.OperationID, errorCodesExtension)

			errorCodes := make(map[int][]string, len(extension))
			declaredSet := make(map[string]struct{})
			for key, value := range extension {
				status, err := strconv.Atoi(key)
				require.NoErrorf(t, err, "%s status %q", operation.OperationID, key)
				list, ok := value.([]any)
				require.Truef(t, ok, "%s status %s is not a list", operation.OperationID, key)
				for _, entry := range list {
					code, ok := entry.(string)
					require.Truef(t, ok, "%s status %s holds a non-string code", operation.OperationID, key)
					errorCodes[status] = append(errorCodes[status], code)
					declaredSet[code] = struct{}{}
				}
			}
			operations = append(operations, specOperation{
				id:          operation.OperationID,
				path:        path,
				method:      method,
				operation:   operation,
				errorCodes:  errorCodes,
				declaredSet: declaredSet,
			})
		}
	}
	slices.SortFunc(operations, func(a, b specOperation) int { return strings.Compare(a.id, b.id) })

	return operations
}

func parsePackage(t *testing.T, dir string) map[string][]*ast.FuncDecl {
	t.Helper()

	entries, err := os.ReadDir(dir)
	require.NoError(t, err)

	funcs := make(map[string][]*ast.FuncDecl)
	fset := token.NewFileSet()
	for _, entry := range entries {
		name := entry.Name()
		if entry.IsDir() || !strings.HasSuffix(name, goSuffix) || strings.HasSuffix(name, testSuffix) {
			continue
		}
		file, err := parser.ParseFile(fset, filepath.Join(dir, name), nil, 0)
		require.NoError(t, err)
		for _, decl := range file.Decls {
			if fn, ok := decl.(*ast.FuncDecl); ok && fn.Body != nil {
				funcs[fn.Name.Name] = append(funcs[fn.Name.Name], fn)
			}
		}
	}

	return funcs
}

func reasonConstants(t *testing.T) map[string]string {
	t.Helper()

	file, err := parser.ParseFile(token.NewFileSet(), filepath.Join(handlerPackagesDepth, apperrIdent, reasonFile), nil, 0)
	require.NoError(t, err)

	values := make(map[string]string)
	for _, decl := range file.Decls {
		gen, ok := decl.(*ast.GenDecl)
		if !ok || gen.Tok != token.CONST {
			continue
		}
		for _, spec := range gen.Specs {
			valueSpec, ok := spec.(*ast.ValueSpec)
			if !ok || len(valueSpec.Names) != 1 || len(valueSpec.Values) != 1 {
				continue
			}
			literal, ok := valueSpec.Values[0].(*ast.BasicLit)
			if !ok || !strings.HasPrefix(valueSpec.Names[0].Name, reasonPrefix) {
				continue
			}
			value, err := strconv.Unquote(literal.Value)
			require.NoError(t, err)
			values[valueSpec.Names[0].Name] = value
		}
	}

	return values
}

type reachable struct {
	reasons map[string]struct{}
	fromDB  bool
}

func collectReachable(funcs map[string][]*ast.FuncDecl, root string, constants map[string]string, external map[string][]string) reachable {
	found := reachable{reasons: make(map[string]struct{})}
	visited := map[string]struct{}{root: {}}
	queue := []string{root}
	for len(queue) > 0 {
		name := queue[0]
		queue = queue[1:]
		for _, decl := range funcs[name] {
			ast.Inspect(decl.Body, func(node ast.Node) bool {
				switch typed := node.(type) {
				case *ast.SelectorExpr:
					if ident, ok := typed.X.(*ast.Ident); ok && ident.Name == apperrIdent {
						if typed.Sel.Name == fromDBFunc {
							found.fromDB = true
						}
						if value, ok := constants[typed.Sel.Name]; ok {
							found.reasons[value] = struct{}{}
						}
					}
					if field, ok := typed.X.(*ast.SelectorExpr); ok && field.Sel.Name == storeField {
						for _, reason := range external[typed.Sel.Name] {
							found.reasons[reason] = struct{}{}
						}
					}
				case *ast.CallExpr:
					callee := ""
					switch fun := typed.Fun.(type) {
					case *ast.Ident:
						callee = fun.Name
					case *ast.SelectorExpr:
						callee = fun.Sel.Name
					}
					if _, local := funcs[callee]; !local {
						return true
					}
					if _, seen := visited[callee]; seen {
						return true
					}
					visited[callee] = struct{}{}
					queue = append(queue, callee)
				}

				return true
			})
		}
	}

	return found
}

func renderErrorCodes(errorCodes map[int][]string) string {
	statuses := slices.Sorted(maps.Keys(errorCodes))
	parts := make([]string, 0, len(statuses))
	for _, status := range statuses {
		parts = append(parts, fmt.Sprintf("%d %s", status, strings.Join(errorCodes[status], ", ")))
	}

	return errorCodesPrefix + strings.Join(parts, "; ") + "."
}

func TestSpecErrorCodes(t *testing.T) {
	spec, err := api.GetSpec()
	require.NoError(t, err)
	operations := specOperations(t, spec)
	require.NotEmpty(t, operations)

	t.Run("every code is a problem code", func(t *testing.T) {
		schema := spec.Components.Schemas[problemCodeSchema]
		require.NotNil(t, schema)
		problemCodes := make(map[string]struct{}, len(schema.Value.Enum))
		for _, value := range schema.Value.Enum {
			problemCodes[fmt.Sprint(value)] = struct{}{}
		}

		var violations []string
		for _, entry := range operations {
			for status, codes := range entry.errorCodes {
				for _, code := range codes {
					if _, ok := problemCodes[code]; !ok {
						violations = append(violations, fmt.Sprintf("%s lists %q for %d, which is not a %s", entry.id, code, status, problemCodeSchema))
					}
				}
			}
		}

		assert.Empty(t, violations)
	})

	t.Run("every status is a declared response", func(t *testing.T) {
		var violations []string
		for _, entry := range operations {
			for status := range entry.errorCodes {
				if entry.operation.Responses.Status(status) == nil {
					violations = append(violations, fmt.Sprintf("%s lists status %d without declaring that response", entry.id, status))
				}
			}
		}

		assert.Empty(t, violations)
	})

	t.Run("no code is listed twice for one operation", func(t *testing.T) {
		var violations []string
		for _, entry := range operations {
			total := 0
			for _, codes := range entry.errorCodes {
				total += len(codes)
			}
			if total != len(entry.declaredSet) {
				violations = append(violations, entry.id+" lists a code more than once")
			}
		}

		assert.Empty(t, violations)
	})

	t.Run("the description ends with the rendering of the codes", func(t *testing.T) {
		var violations []string
		for _, entry := range operations {
			description := entry.operation.Description
			if len(entry.errorCodes) == 0 {
				if strings.Contains(description, errorCodesPrefix) {
					violations = append(violations, entry.id+" describes error codes but lists none")
				}

				continue
			}
			rendering := renderErrorCodes(entry.errorCodes)
			if !strings.HasSuffix(description, rendering) || strings.Count(description, errorCodesPrefix) != 1 {
				violations = append(violations, fmt.Sprintf("%s description does not end with %q", entry.id, rendering))
			}
		}

		assert.Empty(t, violations)
	})

	t.Run("operations with a path parameter list not found", func(t *testing.T) {
		var violations []string
		for _, entry := range operations {
			if !strings.Contains(entry.path, "{") {
				continue
			}
			if !slices.Contains(entry.errorCodes[http.StatusNotFound], string(apperr.ReasonNotFound)) {
				violations = append(violations, fmt.Sprintf("%s %s (%s) does not list %d %s", entry.method, entry.path, entry.id, http.StatusNotFound, apperr.ReasonNotFound))
			}
		}

		assert.Empty(t, violations)
	})

	t.Run("handlers produce exactly the declared codes", func(t *testing.T) {
		constants := reasonConstants(t)

		external := make(map[string][]string)
		storage := parsePackage(t, filepath.Join(handlerPackagesDepth, storageDir))
		for _, method := range storeMethods {
			external[method] = slices.Sorted(maps.Keys(collectReachable(storage, method, constants, nil).reasons))
		}

		handlers := make(map[string]map[string][]*ast.FuncDecl, len(handlerPackages))
		for _, name := range handlerPackages {
			handlers[name] = parsePackage(t, filepath.Join(handlerPackagesDepth, name))
		}

		fromDBSet := make(map[string]struct{}, len(fromDBReasons))
		for _, reason := range fromDBReasons {
			fromDBSet[string(reason)] = struct{}{}
		}

		var undeclared, unproduced, missing []string
		for _, entry := range operations {
			method := strings.ToUpper(entry.id[:1]) + entry.id[1:]
			var found *reachable
			for _, funcs := range handlers {
				if _, ok := funcs[method]; ok {
					result := collectReachable(funcs, method, constants, external)
					found = &result

					break
				}
			}
			if found == nil {
				missing = append(missing, entry.id+" has no handler method "+method)

				continue
			}

			for _, reason := range slices.Sorted(maps.Keys(found.reasons)) {
				if _, ok := entry.declaredSet[reason]; !ok {
					undeclared = append(undeclared, fmt.Sprintf("%s can return %s but does not declare it", entry.id, reason))
				}
			}
			for _, code := range slices.Sorted(maps.Keys(entry.declaredSet)) {
				if _, ok := found.reasons[code]; ok {
					continue
				}
				if _, derived := fromDBSet[code]; derived && found.fromDB {
					continue
				}
				unproduced = append(unproduced, fmt.Sprintf("%s declares %s but its handler never returns it", entry.id, code))
			}
		}

		assert.Empty(t, missing)
		assert.Empty(t, undeclared)
		assert.Empty(t, unproduced)
	})

	t.Run("responses of the mapped statuses use the problem body", func(t *testing.T) {
		var violations []string
		for _, entry := range operations {
			for status := range entry.errorCodes {
				response := entry.operation.Responses.Status(status)
				if response == nil || response.Value == nil {
					continue
				}
				if response.Value.Content.Get(problemMediaType) == nil {
					violations = append(violations, fmt.Sprintf("%s response %d has no %s body", entry.id, status, problemMediaType))
				}
			}
		}

		assert.Empty(t, violations)
	})
}
