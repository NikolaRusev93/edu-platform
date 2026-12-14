-- Let the users API login (edu_api) read and write users, nothing else.
-- The edu_api role itself is created by Terraform (infra/users_api_db.tf)
-- before migrations run. GRANT is harmless to repeat.

GRANT USAGE ON SCHEMA app TO edu_api;
GRANT SELECT, INSERT, UPDATE, DELETE ON app.users TO edu_api;
