#!/usr/bin/env node
// Try every /v1/users route against the deployed API.
// Usage, from the repo root, after terraform apply:  node scripts/test-users-api.mjs
// Set API_URL to test another deployment without Terraform.
//
// Checks that API Gateway rejects a bad body, then creates a test user, reads it,
// edits it, deletes it, and checks it is gone.

import { randomInt } from "node:crypto";
import { fail, terraformOutput } from "./lib/db.mjs";

const api = (process.env.API_URL || terraformOutput("api_url")).replace(/\/+$/, "");
const email = `test-${randomInt(1e9)}@example.com`;

async function call(method, path, body) {
  console.log(`${method.padEnd(6)} ${api}${path}`);
  const res = await fetch(`${api}${path}`, {
    method,
    headers: body ? { "content-type": "application/json" } : {},
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let parsed = text || null;
  try { parsed = text ? JSON.parse(text) : null; } catch { /* keep the raw text */ }
  return { status: res.status, body: parsed };
}

function expect(res, status, what) {
  if (res.status !== status) {
    fail(`${what}: expected ${status}, got ${res.status} ${JSON.stringify(res.body)}`);
  }
  if (res.body) console.log(JSON.stringify(res.body, null, 2));
}

expect(await call("POST", "/v1/users", { email: "not-an-email", nickname: "x" }), 400,
  "Invalid body should be rejected by API Gateway");

const created = await call("POST", "/v1/users", { email, fullName: "Test Student" });
expect(created, 201, "Create user");
const id = created.body.id;

expect(await call("GET", `/v1/users/${id}`), 200, "Read user");
expect(await call("PUT", `/v1/users/${id}`, { fullName: "Test Teacher", role: "teacher" }), 200, "Edit user");
expect(await call("DELETE", `/v1/users/${id}`), 204, "Delete user");
expect(await call("GET", `/v1/users/${id}`), 404, "Read deleted user");

console.log("GET after DELETE returned 404 as expected. All routes work.");
