package main

import (
	"database/sql"
	"encoding/json"
	"errors"
	"io"
	"mime"
	"net/http"
	"strconv"
	"strings"
	"time"
	"unicode/utf8"
)

type User struct {
	ID     int64  `json:"id"`
	Number string `json:"number"`
	Name   string `json:"name"`
	Active bool   `json:"active"`
}

type Event struct {
	Time   time.Time `json:"time"`
	Admin  string    `json:"admin"`
	Action string    `json:"action"`
	UserID int64     `json:"user_id"`
}

type API struct{ db *sql.DB }

func send(w http.ResponseWriter, status int, value any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	json.NewEncoder(w).Encode(value)
}

func fail(w http.ResponseWriter, status int, message string) {
	send(w, status, map[string]string{"error": message})
}

func readJSON(w http.ResponseWriter, r *http.Request, data any) bool {
	decoder := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096))
	decoder.DisallowUnknownFields()
	if decoder.Decode(data) != nil || decoder.Decode(new(any)) != io.EOF {
		fail(w, 400, "Проверь данные запроса")
		return false
	}
	return true
}

func (api API) routes() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /admin/users", api.users)
	mux.HandleFunc("POST /admin/users", api.create)
	mux.HandleFunc("PATCH /admin/users/{id}", api.change)
	mux.HandleFunc("GET /admin/events", api.events)
	mux.HandleFunc("POST /admin/users/{id}/phone", api.link)
	phone := http.NewServeMux()
	phone.HandleFunc("POST /mobile/start", api.start)
	phone.HandleFunc("GET /mobile/me", api.me)
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Cache-Control", "no-store")
		if r.URL.Path == "/mobile/start" || r.URL.Path == "/mobile/me" {
			phone.ServeHTTP(w, r)
			return
		}
		if r.Header.Get("X-Admin-Serial") == "" {
			fail(w, 403, "Нужен сертификат администратора")
			return
		}
		if r.Method == "POST" || r.Method == "PATCH" {
			kind, _, _ := mime.ParseMediaType(r.Header.Get("Content-Type"))
			if kind != "application/json" || r.Header.Get("X-SKUD-Admin") != "1" {
				fail(w, 403, "Требуется JSON и заголовок X-SKUD-Admin")
				return
			}
		}
		mux.ServeHTTP(w, r)
	})
}

func (api API) users(w http.ResponseWriter, r *http.Request) {
	rows, err := api.db.QueryContext(r.Context(), "SELECT id,number,name,active FROM employees ORDER BY id DESC")
	if err != nil {
		fail(w, 503, "Не удалось получить сотрудников")
		return
	}
	defer rows.Close()
	users := []User{}
	for rows.Next() {
		var u User
		if rows.Scan(&u.ID, &u.Number, &u.Name, &u.Active) != nil {
			fail(w, 500, "Ошибка чтения")
			return
		}
		users = append(users, u)
	}
	if rows.Err() != nil {
		fail(w, 500, "Ошибка чтения")
		return
	}
	send(w, 200, users)
}

func (api API) create(w http.ResponseWriter, r *http.Request) {
	var data struct {
		Code   string `json:"code"`
		Number string `json:"number"`
		Name   string `json:"name"`
	}
	if !readJSON(w, r, &data) {
		return
	}
	data.Number = strings.TrimSpace(data.Number)
	data.Name = strings.TrimSpace(data.Name)
	if data.Number == "" || data.Name == "" || utf8.RuneCountInString(data.Number) > 32 || utf8.RuneCountInString(data.Name) > 120 || strings.ContainsRune(data.Number+data.Name, 0) {
		fail(w, 400, "Нужны табельный номер до 32 символов и имя до 120 символов")
		return
	}
	data.Code = strings.TrimSpace(data.Code)
	if data.Code != "" && !validCode(data.Code) {
		fail(w, 400, "Код должен содержать 8 цифр")
		return
	}
	tx, err := api.db.BeginTx(r.Context(), nil)
	if err != nil {
		fail(w, 503, "База недоступна")
		return
	}
	defer tx.Rollback()
	query := `WITH employee AS (
 INSERT INTO employees(number,name) VALUES($1,$2)
 ON CONFLICT(number) DO NOTHING RETURNING id
 )
 INSERT INTO audit(admin,action,user_id) SELECT $3,'create',id FROM employee RETURNING user_id`
	var id int64
	err = tx.QueryRowContext(r.Context(), query, data.Number, data.Name, r.Header.Get("X-Admin-Serial")).Scan(&id)
	if errors.Is(err, sql.ErrNoRows) {
		fail(w, 409, "Такой табельный номер уже есть")
		return
	}
	if err != nil {
		fail(w, 503, "Не удалось создать сотрудника")
		return
	}
	if data.Code != "" && !bindPhone(w, r, tx, id, data.Code) {
		return
	}
	if tx.Commit() != nil {
		fail(w, 503, "Ошибка сохранения")
		return
	}
	send(w, 201, User{id, data.Number, data.Name, true})
}

func (api API) change(w http.ResponseWriter, r *http.Request) {
	id, err := strconv.ParseInt(r.PathValue("id"), 10, 64)
	if err != nil || id < 1 {
		fail(w, 400, "Некорректный ID")
		return
	}
	var data struct {
		Active *bool `json:"active"`
	}
	if !readJSON(w, r, &data) {
		return
	}
	if data.Active == nil {
		fail(w, 400, "Укажи active")
		return
	}
	action := "block"
	if *data.Active {
		action = "enable"
	}
	query := `WITH employee AS (
 UPDATE employees SET active=$2 WHERE id=$1 RETURNING id
 )
 INSERT INTO audit(admin,action,user_id) SELECT $3,$4,id FROM employee RETURNING user_id`
	err = api.db.QueryRowContext(r.Context(), query, id, *data.Active, r.Header.Get("X-Admin-Serial"), action).Scan(&id)
	if errors.Is(err, sql.ErrNoRows) {
		fail(w, 404, "Сотрудник не найден")
		return
	}
	if err != nil {
		fail(w, 503, "Не удалось обновить статус")
		return
	}
	send(w, 200, data)
}

func (api API) events(w http.ResponseWriter, r *http.Request) {
	rows, err := api.db.QueryContext(r.Context(), "SELECT created_at,admin,action,user_id FROM audit ORDER BY id DESC LIMIT 50")
	if err != nil {
		fail(w, 503, "Не удалось получить журнал")
		return
	}
	defer rows.Close()
	events := []Event{}
	for rows.Next() {
		var e Event
		if rows.Scan(&e.Time, &e.Admin, &e.Action, &e.UserID) != nil {
			fail(w, 500, "Ошибка чтения")
			return
		}
		events = append(events, e)
	}
	if rows.Err() != nil {
		fail(w, 500, "Ошибка чтения")
		return
	}
	send(w, 200, events)
}
