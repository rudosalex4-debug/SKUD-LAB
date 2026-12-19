\getenv app_password APP_PASSWORD
CREATE ROLE access LOGIN PASSWORD :'app_password';

CREATE TABLE employees (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    number varchar(32) NOT NULL UNIQUE,
    name varchar(120) NOT NULL,
    active boolean NOT NULL DEFAULT true
);

CREATE TABLE audit (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    created_at timestamptz NOT NULL DEFAULT now(),
    admin text NOT NULL,
    action text NOT NULL CHECK (action IN ('create','block','enable')),
    user_id bigint NOT NULL REFERENCES employees(id)
);

GRANT SELECT, INSERT, UPDATE(active) ON employees TO access;
GRANT SELECT, INSERT ON audit TO access;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO access;
