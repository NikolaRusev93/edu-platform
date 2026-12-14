-- Users of the educational app.
--
-- IF NOT EXISTS is only here because databases created before Flyway was
-- introduced already have this table. New migrations don't need it.

CREATE TABLE IF NOT EXISTS app.users (
    id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    email       text        NOT NULL,
    full_name   text        NOT NULL,
    role        text        NOT NULL DEFAULT 'student'
                            CHECK (role IN ('student', 'teacher', 'admin')),
    created_at  timestamptz NOT NULL DEFAULT now(),
    updated_at  timestamptz NOT NULL DEFAULT now()
);

-- Emails are unique regardless of letter case.
CREATE UNIQUE INDEX IF NOT EXISTS users_email_lower_key ON app.users (lower(email));
