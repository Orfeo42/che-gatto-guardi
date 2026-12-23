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
	sentinelPrefix       = "Err"
	withFunc             = "With"
	serverFile           = "server.go"
	selfTestFile         = "error_codes_test.go"
	statusVar            = "status"
	statusPrefix         = "Status"
	httpIdent            = "http"
	testFuncPrefix       = "Test"
	serverTestDir        = "."
	minHTTPStatus        = 100
	maxHTTPStatus        = 599
)

var assertIdents = []string{"assert", "require"}

var storeMethods = []string{"Put", "Get"}

var handlerPackages = []string{"users", "settings", "devices", "customers", "services", "prices", "dogs", "appointments", "invoices"}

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

func parsePackage(t *testing.T, dir string, tests bool) []*ast.FuncDecl {
	t.Helper()

	entries, err := os.ReadDir(dir)
	require.NoError(t, err)

	var funcs []*ast.FuncDecl
	fset := token.NewFileSet()
	for _, entry := range entries {
		name := entry.Name()
		if entry.IsDir() || !strings.HasSuffix(name, goSuffix) || strings.HasSuffix(name, testSuffix) != tests || name == selfTestFile {
			continue
		}
		file, err := parser.ParseFile(fset, filepath.Join(dir, name), nil, 0)
		require.NoError(t, err)
		for _, decl := range file.Decls {
			if fn, ok := decl.(*ast.FuncDecl); ok && fn.Body != nil {
				funcs = append(funcs, fn)
			}
		}
	}

	return funcs
}

func findFuncs(funcs []*ast.FuncDecl, name string, method bool) []*ast.FuncDecl {
	var found []*ast.FuncDecl
	for _, fn := range funcs {
		if fn.Name.Name == name && (fn.Recv != nil) == method {
			found = append(found, fn)
		}
	}

	return found
}

func receiverName(fn *ast.FuncDecl) string {
	if fn.Recv == nil || len(fn.Recv.List) == 0 || len(fn.Recv.List[0].Names) == 0 {
		return ""
	}

	return fn.Recv.List[0].Names[0].Name
}

func apperrName(expr ast.Expr) string {
	switch typed := expr.(type) {
	case *ast.SelectorExpr:
		if ident, ok := typed.X.(*ast.Ident); ok && ident.Name == apperrIdent {
			return typed.Sel.Name
		}
	case *ast.Ident:
		return typed.Name
	}

	return ""
}

func firstSentinel(expr ast.Expr) string {
	found := ""
	ast.Inspect(expr, func(node ast.Node) bool {
		if found != "" {
			return false
		}
		if name := apperrName(nodeExpr(node)); strings.HasPrefix(name, sentinelPrefix) {
			found = name
		}

		return found == ""
	})

	return found
}

func nodeExpr(node ast.Node) ast.Expr {
	expr, _ := node.(ast.Expr)

	return expr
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

func collectReachable(funcs []*ast.FuncDecl, root *ast.FuncDecl, constants map[string]string, external map[string][]string) reachable {
	found := reachable{reasons: make(map[string]struct{})}
	visited := map[*ast.FuncDecl]struct{}{root: {}}
	queue := []*ast.FuncDecl{root}
	for len(queue) > 0 {
		current := queue[0]
		queue = queue[1:]
		receiver := receiverName(current)
		ast.Inspect(current.Body, func(node ast.Node) bool {
			var callees []*ast.FuncDecl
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
				switch fun := typed.Fun.(type) {
				case *ast.Ident:
					callees = findFuncs(funcs, fun.Name, false)
				case *ast.SelectorExpr:
					if ident, ok := fun.X.(*ast.Ident); ok && receiver != "" && ident.Name == receiver {
						callees = findFuncs(funcs, fun.Sel.Name, true)
					}
				}
			}
			for _, callee := range callees {
				if _, seen := visited[callee]; !seen {
					visited[callee] = struct{}{}
					queue = append(queue, callee)
				}
			}

			return true
		})
	}

	return found
}

func statusByName(t *testing.T) map[string]int {
	t.Helper()

	names := make(map[string]int)
	replacer := strings.NewReplacer(" ", "", "-", "", "'", "")
	for status := minHTTPStatus; status <= maxHTTPStatus; status++ {
		if text := http.StatusText(status); text != "" {
			names[statusPrefix+replacer.Replace(text)] = status
		}
	}

	return names
}

func sentinelStatuses(t *testing.T) map[string]int {
	t.Helper()

	file, err := parser.ParseFile(token.NewFileSet(), serverFile, nil, 0)
	require.NoError(t, err)

	statuses := statusByName(t)
	result := make(map[string]int)
	ast.Inspect(file, func(node ast.Node) bool {
		clause, ok := node.(*ast.CaseClause)
		if !ok {
			return true
		}
		var sentinels []string
		for _, expr := range clause.List {
			ast.Inspect(expr, func(inner ast.Node) bool {
				if name := apperrName(nodeExpr(inner)); strings.HasPrefix(name, sentinelPrefix) {
					sentinels = append(sentinels, name)
				}

				return true
			})
		}
		status := 0
		for _, stmt := range clause.Body {
			assign, ok := stmt.(*ast.AssignStmt)
			if !ok || len(assign.Lhs) != 1 || len(assign.Rhs) != 1 {
				continue
			}
			target, ok := assign.Lhs[0].(*ast.Ident)
			selector, isSelector := assign.Rhs[0].(*ast.SelectorExpr)
			if !ok || !isSelector || target.Name != statusVar {
				continue
			}
			if base, ok := selector.X.(*ast.Ident); ok && base.Name == httpIdent {
				status = statuses[selector.Sel.Name]
			}
		}
		if status != 0 {
			for _, sentinel := range sentinels {
				result[sentinel] = status
			}
		}

		return true
	})

	return result
}

type variableReason struct {
	position int
	sentinel string
}

func paramPosition(decl *ast.FuncDecl, name string) int {
	position := 0
	for _, field := range decl.Type.Params.List {
		for _, ident := range field.Names {
			if ident.Name == name {
				return position
			}
			position++
		}
	}

	return -1
}

func reasonSentinels(t *testing.T, constants map[string]string, dirs []string) map[string]map[string]struct{} {
	t.Helper()

	paired := make(map[string]map[string]struct{})
	pair := func(reason, sentinel string) {
		if paired[reason] == nil {
			paired[reason] = make(map[string]struct{})
		}
		paired[reason][sentinel] = struct{}{}
	}
	for _, dir := range dirs {
		decls := parsePackage(t, filepath.Join(handlerPackagesDepth, dir), false)
		variableReasons := make(map[string][]variableReason)
		for _, decl := range decls {
			ast.Inspect(decl.Body, func(node ast.Node) bool {
				call, ok := node.(*ast.CallExpr)
				if !ok || len(call.Args) != 2 || apperrName(call.Fun) != withFunc {
					return true
				}
				sentinel := firstSentinel(call.Args[1])
				if sentinel == "" {
					return true
				}
				if value, isReason := constants[apperrName(call.Args[0])]; isReason {
					pair(value, sentinel)

					return true
				}
				if ident, ok := call.Args[0].(*ast.Ident); ok {
					if position := paramPosition(decl, ident.Name); position >= 0 {
						variableReasons[decl.Name.Name] = append(variableReasons[decl.Name.Name], variableReason{position: position, sentinel: sentinel})
					}
				}

				return true
			})
		}
		for _, decl := range decls {
			ast.Inspect(decl.Body, func(node ast.Node) bool {
				call, ok := node.(*ast.CallExpr)
				if !ok {
					return true
				}
				name := ""
				switch fun := call.Fun.(type) {
				case *ast.Ident:
					name = fun.Name
				case *ast.SelectorExpr:
					name = fun.Sel.Name
				}
				for _, variable := range variableReasons[name] {
					if variable.position >= len(call.Args) {
						continue
					}
					if value, isReason := constants[apperrName(call.Args[variable.position])]; isReason {
						pair(value, variable.sentinel)
					}
				}

				return true
			})
		}
	}

	return paired
}

type testReferences struct {
	calls   map[string]struct{}
	reasons map[string]struct{}
}

func collectTestReferences(funcs []*ast.FuncDecl, root *ast.FuncDecl, constants map[string]string) testReferences {
	found := testReferences{calls: make(map[string]struct{}), reasons: make(map[string]struct{})}
	visited := map[*ast.FuncDecl]struct{}{root: {}}
	queue := []*ast.FuncDecl{root}
	for len(queue) > 0 {
		current := queue[0]
		queue = queue[1:]
		ast.Inspect(current.Body, func(node ast.Node) bool {
			call, ok := node.(*ast.CallExpr)
			if !ok {
				return true
			}
			var callees []*ast.FuncDecl
			switch fun := call.Fun.(type) {
			case *ast.Ident:
				callees = findFuncs(funcs, fun.Name, false)
			case *ast.SelectorExpr:
				found.calls[fun.Sel.Name] = struct{}{}
				callees = findFuncs(funcs, fun.Sel.Name, true)
				if base, ok := fun.X.(*ast.Ident); ok && slices.Contains(assertIdents, base.Name) {
					for _, arg := range call.Args {
						if value, ok := constants[apperrName(arg)]; ok {
							found.reasons[value] = struct{}{}
						}
					}
				}
			}
			for _, callee := range callees {
				if _, seen := visited[callee]; !seen {
					visited[callee] = struct{}{}
					queue = append(queue, callee)
				}
			}

			return true
		})
	}

	return found
}

func operationMethod(entry specOperation) string {
	return strings.ToUpper(entry.id[:1]) + entry.id[1:]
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

	constants := reasonConstants(t)
	handlers := make(map[string][]*ast.FuncDecl, len(handlerPackages))
	for _, name := range handlerPackages {
		handlers[name] = parsePackage(t, filepath.Join(handlerPackagesDepth, name), false)
	}

	t.Run("handlers produce the declared codes (database-derived codes are only checked for being declared and produced)", func(t *testing.T) {
		external := make(map[string][]string)
		storage := parsePackage(t, filepath.Join(handlerPackagesDepth, storageDir), false)
		for _, method := range storeMethods {
			for _, root := range findFuncs(storage, method, true) {
				external[method] = slices.Sorted(maps.Keys(collectReachable(storage, root, constants, nil).reasons))
			}
		}

		fromDBSet := make(map[string]struct{}, len(fromDBReasons))
		for _, reason := range fromDBReasons {
			fromDBSet[string(reason)] = struct{}{}
		}

		var undeclared, unproduced, missing []string
		for _, entry := range operations {
			var found *reachable
			for _, funcs := range handlers {
				if roots := findFuncs(funcs, operationMethod(entry), true); len(roots) > 0 {
					result := collectReachable(funcs, roots[0], constants, external)
					found = &result

					break
				}
			}
			if found == nil {
				missing = append(missing, entry.id+" has no handler method "+operationMethod(entry))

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

	t.Run("every code is listed under the status its sentinel maps to", func(t *testing.T) {
		statuses := sentinelStatuses(t)
		require.NotEmpty(t, statuses)
		paired := reasonSentinels(t, constants, append(slices.Clone(handlerPackages), storageDir, apperrIdent))

		var violations []string
		for _, entry := range operations {
			for status, codes := range entry.errorCodes {
				for _, code := range codes {
					sentinels := paired[code]
					if len(sentinels) == 0 {
						violations = append(violations, fmt.Sprintf("%s lists %s but no sentinel is wrapped with it", entry.id, code))

						continue
					}
					allowed := make([]int, 0, len(sentinels))
					for sentinel := range sentinels {
						allowed = append(allowed, statuses[sentinel])
					}
					if !slices.Contains(allowed, status) {
						violations = append(violations, fmt.Sprintf("%s lists %s under %d, but its sentinels map to %v", entry.id, code, status, allowed))
					}
				}
			}
		}

		assert.Empty(t, violations)
	})

	t.Run("every declared code has a behavioural test", func(t *testing.T) {
		var violations []string
		for _, entry := range operations {
			method := operationMethod(entry)
			var tests []*ast.FuncDecl
			for _, name := range handlerPackages {
				if len(findFuncs(handlers[name], method, true)) > 0 {
					tests = parsePackage(t, filepath.Join(handlerPackagesDepth, name), true)
				}
			}
			tests = append(tests, parsePackage(t, serverTestDir, true)...)

			covered := make(map[string]struct{})
			for _, fn := range tests {
				if fn.Recv != nil || !strings.HasPrefix(fn.Name.Name, testFuncPrefix) {
					continue
				}
				references := collectTestReferences(tests, fn, constants)
				if _, ok := references.calls[method]; !ok {
					continue
				}
				for reason := range references.reasons {
					covered[reason] = struct{}{}
				}
			}
			for _, code := range slices.Sorted(maps.Keys(entry.declaredSet)) {
				if _, ok := covered[code]; !ok {
					violations = append(violations, fmt.Sprintf("%s declares %s but no test calls %s and asserts that reason", entry.id, code, method))
				}
			}
		}

		assert.Empty(t, violations)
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
