#!/usr/bin/env node
// Run Flyway against the edu database as edu_iam_user, logged in with an IAM token.
//
// Usage, from the repo root:
//   node scripts/flyway.mjs migrate     apply new migrations from infra/modules/database/migrations
//   node scripts/flyway.mjs info        list migrations and which are applied
//   node scripts/flyway.mjs validate    check applied migrations weren't edited
//
// Terraform runs `migrate` on every apply that changes those files.
// Needs: Flyway CLI, AWS CLI, Terraform (for the database host).

import { spawnSync } from "node:child_process";
import { join } from "node:path";
import { DB_ADMIN_USER, DB_NAME, dbAddress, fail, iamToken, repoRoot } from "./lib/db.mjs";

const args = process.argv.slice(2);
if (args.length === 0) fail("Pass a Flyway command, for example: node scripts/flyway.mjs migrate");

const address = dbAddress();
const token = iamToken(address, DB_ADMIN_USER);

const flywayArgs = ["-configFiles=flyway.toml", ...args];
// On Windows the Flyway CLI is flyway.cmd, which Node can only start through a
// shell, so there it is passed as one command line.
const onWindows = process.platform === "win32";
const quote = (a) => (/[\s"]/.test(a) ? `"${a.replaceAll('"', '\\"')}"` : a);

const command = onWindows ? ["flyway", ...flywayArgs].map(quote).join(" ") : "flyway";

const result = spawnSync(command, onWindows ? [] : flywayArgs, {
  cwd: join(repoRoot, "infra", "modules", "database"),
  stdio: "inherit",
  shell: onWindows,
  env: {
    ...process.env,
    // Passed through the environment so the token never shows up in a process list.
    FLYWAY_URL: `jdbc:postgresql://${address.host}:${address.port}/${DB_NAME}?sslmode=require`,
    FLYWAY_USER: DB_ADMIN_USER,
    FLYWAY_PASSWORD: token,
  },
});

if (result.error) {
  fail(result.error.code === "ENOENT" ? "flyway is not installed or not on PATH. See README.md, Prerequisites." : result.error.message);
}
process.exit(result.status ?? 1);
