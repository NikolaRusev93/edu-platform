#!/usr/bin/env node
// Open psql on the edu database as edu_iam_user, logged in with an IAM token.
// The token is valid for 15 minutes and is only used to open the connection.
//
// Usage, from the repo root:
//   node scripts/connect-db.mjs                          interactive session
//   node scripts/connect-db.mjs -c "SELECT * FROM app.users"   any psql options

import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
import { DB_ADMIN_USER, DB_NAME, dbAddress, fail, iamToken } from "./lib/db.mjs";

// The Windows installer doesn't add psql to PATH, so fall back to its default location.
const windowsPsql = "C:\\Program Files\\PostgreSQL\\17\\bin\\psql.exe";

const address = dbAddress();
const token = iamToken(address, DB_ADMIN_USER);

const conninfo = `host=${address.host} port=${address.port} dbname=${DB_NAME} user=${DB_ADMIN_USER} sslmode=require`;
const options = {
  stdio: "inherit",
  env: { ...process.env, PGPASSWORD: token }, // never on the command line
};

let result = spawnSync("psql", [conninfo, ...process.argv.slice(2)], options);
if (result.error?.code === "ENOENT" && process.platform === "win32" && existsSync(windowsPsql)) {
  result = spawnSync(windowsPsql, [conninfo, ...process.argv.slice(2)], options);
}
if (result.error) {
  fail(result.error.code === "ENOENT" ? "psql is not installed or not on PATH. See README.md, Prerequisites." : result.error.message);
}
process.exit(result.status ?? 1);
