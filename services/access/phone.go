package main

import (
	"crypto/rand"
	"crypto/sha256"
	"database/sql"
	"errors"
	"fmt"
	"math/big"
	"net/http"
	"strconv"
	"strings"
)

const cookieName = "__Host-skud"

func validCode(code string) bool {
	return len(code) == 8 && strings.Trim(code, "0123456789") == ""
}

func tokenHash(token string) string {
	return fmt.Sprintf("%x", sha256.Sum256([]byte(token)))
}

func (api API) start(w http.ResponseWriter, r *http.Request) {
	if r.Header.Get("X-SKUD-Phone") != "1" {
		fail(w, 403, "Открой приложение СКУД")
		return
	}
	ctx := r.Context()
	_, err := api.db.ExecContext(ctx, "DELETE FROM phone_sessions WHERE expires_at <= now()")
	if err != nil {
		fail(w, 503, "Ошибка базы")
		return
	}
	secret := make([]byte, 32)
	rand.Read(secret)
	token := fmt.Sprintf("%x", secret)
	n, err := rand.Int(rand.Reader, big.NewInt(100000000))
	if err != nil {
		fail(w, 503, "Не удалось получить код")
		return
	}
	code := fmt.Sprintf("%08d", n)
	_, err = api.db.ExecContext(ctx,
		"INSERT INTO phone_sessions(token_hash,code,expires_at) VALUES ($1,$2,now()+interval '10 minutes')", tokenHash(token), code)
	if err != nil {
		fail(w, 503, "Повтори запрос")
		return
	}
	http.SetCookie(w, &http.Cookie{Name: cookieName, Value: token, Path: "/", HttpOnly: true, Secure: true, SameSite: http.SameSiteStrictMode, MaxAge: 8 * 86400})
	send(w, 201, map[string]string{"code": code})
}

func (api API) me(w http.ResponseWriter, r *http.Request) {
	cookie, err := r.Cookie(cookieName)
	if err != nil || len(cookie.Value) != 64 {
		fail(w, 401, "Нет сессии")
		return
	}
	var code string
	var user User
	err = api.db.QueryRowContext(r.Context(), `SELECT coalesce(s.code,''),coalesce(e.number,''),coalesce(e.name,''),coalesce(e.active,false)
 FROM phone_sessions s LEFT JOIN employees e ON e.id=s.user_id
 WHERE s.token_hash=$1 AND s.expires_at>now()`, tokenHash(cookie.Value)).Scan(&code, &user.Number, &user.Name, &user.Active)
	if errors.Is(err, sql.ErrNoRows) {
		fail(w, 401, "Сессия истекла")
		return
	}
	if err != nil {
		fail(w, 503, "Ошибка чтения")
		return
	}
	if code != "" {
		send(w, 200, map[string]string{"code": code})
		return
	}
	send(w, 200, map[string]any{"name": user.Name, "number": user.Number, "active": user.Active})
}

func bindPhone(w http.ResponseWriter, r *http.Request, tx *sql.Tx, id int64, code string) bool {
	ctx := r.Context()
	_, err := tx.ExecContext(ctx, "DELETE FROM phone_sessions WHERE user_id=$1", id)
	if err == nil {
		var linked int64
		err = tx.QueryRowContext(ctx, `UPDATE phone_sessions SET code=NULL,user_id=$1,expires_at=now()+interval '7 days'
 WHERE code=$2 AND user_id IS NULL AND expires_at>now() RETURNING user_id`, id, code).Scan(&linked)
	}
	if errors.Is(err, sql.ErrNoRows) {
		fail(w, 409, "Код неверный, использован или истёк")
		return false
	}
	if err != nil {
		fail(w, 503, "Ошибка привязки")
		return false
	}
	return true
}

func (api API) link(w http.ResponseWriter, r *http.Request) {
	id, err := strconv.ParseInt(r.PathValue("id"), 10, 64)
	var data struct {
		Code string `json:"code"`
	}
	if !readJSON(w, r, &data) {
		return
	}
	if err != nil || id < 1 || !validCode(data.Code) {
		fail(w, 400, "Проверь ID и код")
		return
	}
	tx, err := api.db.BeginTx(r.Context(), nil)
	if err != nil {
		fail(w, 503, "База недоступна")
		return
	}
	defer tx.Rollback()
	err = tx.QueryRowContext(r.Context(), "SELECT id FROM employees WHERE id=$1 FOR UPDATE", id).Scan(&id)
	if errors.Is(err, sql.ErrNoRows) {
		fail(w, 404, "Сотрудник не найден")
		return
	}
	if err != nil {
		fail(w, 503, "База недоступна")
		return
	}
	if !bindPhone(w, r, tx, id, data.Code) {
		return
	}
	_, err = tx.ExecContext(r.Context(), "INSERT INTO audit(admin,action,user_id) VALUES ($1,'link', $2)", r.Header.Get("X-Admin-Serial"), id)
	if err != nil || tx.Commit() != nil {
		fail(w, 503, "Ошибка сохранения")
		return
	}
	send(w, 200, map[string]bool{"linked": true})
}
