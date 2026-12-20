package appointments

import (
	"fmt"
	"net/url"
	"strings"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const (
	routeBaseURL      = "https://www.google.com/maps/dir/"
	routeAPIParam     = "api"
	routeAPIVersion   = "1"
	routeOriginParam  = "origin"
	routeDestParam    = "destination"
	routeWaypointsKey = "waypoints"
	waypointSeparator = "|"
	minStopsForOrigin = 2
	minStopsForVia    = 3
)

func formatAddress(address db.CustomerAddress) string {
	return fmt.Sprintf("%s, %s %s", address.Street, address.Zip, address.City)
}

func routeURL(addresses []string) string {
	stops := make([]string, 0, len(addresses))
	for _, address := range addresses {
		if len(stops) == 0 || stops[len(stops)-1] != address {
			stops = append(stops, address)
		}
	}

	query := url.Values{routeAPIParam: {routeAPIVersion}}
	last := len(stops) - 1
	if len(stops) > 0 {
		query.Set(routeDestParam, stops[last])
	}
	if len(stops) >= minStopsForOrigin {
		query.Set(routeOriginParam, stops[0])
	}
	if len(stops) >= minStopsForVia {
		query.Set(routeWaypointsKey, strings.Join(stops[1:last], waypointSeparator))
	}

	return routeBaseURL + "?" + query.Encode()
}
