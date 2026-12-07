-- Task 2: let the users API login (edu_api) read and write users, nothing else.
-- Runs as edu_iam_user, which owns the app schema and app.users.
-- Safe to run more than once.

GRANT USAGE ON SCHEMA app TO edu_api;
GRANT SELECT, INSERT, UPDATE, DELETE ON app.users TO edu_api;
