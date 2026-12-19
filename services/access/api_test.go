package main

import (
	"net/http/httptest"
	"strings"
	"testing"
)

func TestRejectedRequests(t *testing.T) {
	handler := API{}.routes()
	cases := []struct {
		method, path, body, serial, header string
		status                             int
	}{
		{"GET", "/admin/users", "", "", "", 403},
		{"POST", "/admin/users", "{}", "admin", "", 403},
		{"POST", "/admin/users", "{}", "admin", "1", 400},
		{"POST", "/admin/users", "{\"active\":true}", "admin", "1", 400},
		{"POST", "/admin/users", "{}{}", "admin", "1", 400},
		{"PATCH", "/admin/users/0", "{}", "admin", "1", 400},
		{"PATCH", "/admin/users/5", "{}", "admin", "1", 400},
		{"GET", "/mobile/users", "", "admin", "", 404},
		{"GET", "/mobile/me", "", "", "", 401},
		{"POST", "/mobile/start", "", "", "", 403},
		{"GET", "/mobile/start", "", "", "", 405},
		{"GET", "/mobile/me/../admin/users", "", "", "", 403},
		{"POST", "/admin/users/1/phone", "{}", "", "", 403},
		{"POST", "/admin/users/1/phone", "{\"code\":\"1234\"}", "admin", "1", 400},
		{"POST", "/admin/users", "{\"number\":\"1\",\"name\":\"A\",\"code\":\"0000X000\"}", "admin", "1", 400},
		{"DELETE", "/admin/users/5", "", "admin", "", 405},
	}
	for _, c := range cases {
		req := httptest.NewRequest(c.method, c.path, strings.NewReader(c.body))
		req.Header.Set("X-Admin-Serial", c.serial)
		req.Header.Set("X-SKUD-Admin", c.header)
		req.Header.Set("Content-Type", "application/json")
		response := httptest.NewRecorder()
		handler.ServeHTTP(response, req)
		if response.Code != c.status {
			t.Errorf("%s %s got %d expected %d", c.method, c.path, response.Code, c.status)
		}
	}
}
func TestPairingCode(t *testing.T) {
	if !validCode("00001234") || validCode("123456789") || validCode("1234567 ") || validCode("1234567X") {
		t.Fatal("code format")
	}
}
