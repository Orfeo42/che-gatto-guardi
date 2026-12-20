package appointments

import (
	"net/url"
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

const (
	stopA = "Via Roma 1, 20100 Milano"
	stopB = "Via Dante 2, 20121 Milano"
	stopC = "Corso Italia 3, 20122 Milano"
	stopD = "Piazza Duomo 4, 20123 Milano"
)

func parseRoute(t *testing.T, raw string) url.Values {
	t.Helper()
	parsed, err := url.Parse(raw)
	require.NoError(t, err)
	assert.Equal(t, routeBaseURL, parsed.Scheme+"://"+parsed.Host+parsed.Path)

	return parsed.Query()
}

func TestRouteURL(t *testing.T) {
	t.Run("one stop has only a destination", func(t *testing.T) {
		query := parseRoute(t, routeURL([]string{stopA}))

		assert.Equal(t, url.Values{routeAPIParam: {routeAPIVersion}, routeDestParam: {stopA}}, query)
	})

	t.Run("two stops have origin and destination", func(t *testing.T) {
		query := parseRoute(t, routeURL([]string{stopA, stopB}))

		assert.Equal(t, url.Values{routeAPIParam: {routeAPIVersion}, routeOriginParam: {stopA}, routeDestParam: {stopB}}, query)
	})

	t.Run("middle stops become waypoints", func(t *testing.T) {
		query := parseRoute(t, routeURL([]string{stopA, stopB, stopC, stopD}))

		assert.Equal(t, stopA, query.Get(routeOriginParam))
		assert.Equal(t, stopD, query.Get(routeDestParam))
		assert.Equal(t, stopB+waypointSeparator+stopC, query.Get(routeWaypointsKey))
	})

	t.Run("consecutive duplicates collapse", func(t *testing.T) {
		query := parseRoute(t, routeURL([]string{stopA, stopA, stopB, stopB, stopA}))

		assert.Equal(t, stopA, query.Get(routeOriginParam))
		assert.Equal(t, stopA, query.Get(routeDestParam))
		assert.Equal(t, stopB, query.Get(routeWaypointsKey))
	})

	t.Run("same address for every dog is a single stop", func(t *testing.T) {
		query := parseRoute(t, routeURL([]string{stopA, stopA}))

		assert.Equal(t, url.Values{routeAPIParam: {routeAPIVersion}, routeDestParam: {stopA}}, query)
	})

	t.Run("spaces and commas are encoded", func(t *testing.T) {
		raw := routeURL([]string{stopA})

		assert.Equal(t, routeBaseURL+"?api=1&destination=Via+Roma+1%2C+20100+Milano", raw)
	})

	t.Run("waypoint separator is encoded", func(t *testing.T) {
		raw := routeURL([]string{stopA, stopB, stopC, stopD})

		assert.Contains(t, raw, "%7C")
	})
}
