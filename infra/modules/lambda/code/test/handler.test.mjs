// Run with: npm test   (from infra/modules/lambda/code). No AWS or database needed.
import { test } from "node:test";
import assert from "node:assert/strict";
import { createHandler } from "../src/handler.mjs";

const row = {
  id: "1",
  email: "ana@example.com",
  full_name: "Ana Petrova",
  role: "student",
  created_at: "2026-12-07T10:00:00.000Z",
  updated_at: "2026-12-07T10:00:00.000Z",
};

// A fake database: records every query and returns what `result` gives it.
function fakeDb(result = () => ({ rows: [row], rowCount: 1 })) {
  const calls = [];
  const query = async (text, params) => {
    calls.push({ text, params });
    return result(text, params);
  };
  return { calls, handler: createHandler({ query }) };
}

const event = (routeKey, { body, id } = {}) => ({
  routeKey,
  body: body === undefined ? undefined : typeof body === "string" ? body : JSON.stringify(body),
  pathParameters: id === undefined ? undefined : { id },
});

test("POST creates a user with the default role", async () => {
  const { calls, handler } = fakeDb();
  const res = await handler(event("POST /v1/users", { body: { email: " ana@example.com ", fullName: "Ana Petrova" } }));
  assert.equal(res.statusCode, 201);
  assert.deepEqual(JSON.parse(res.body), {
    id: 1, email: "ana@example.com", fullName: "Ana Petrova", role: "student",
    createdAt: row.created_at, updatedAt: row.updated_at,
  });
  assert.match(calls[0].text, /INSERT INTO app\.users/);
  assert.deepEqual(calls[0].params, ["ana@example.com", "Ana Petrova", null]);
});

test("POST rejects missing fields, bad values and unknown fields", async () => {
  const { calls, handler } = fakeDb();
  const res = await handler(event("POST /v1/users", { body: { email: "nope", role: "boss", full_name: "x" } }));
  assert.equal(res.statusCode, 400);
  const { details } = JSON.parse(res.body);
  assert.equal(details.length, 4);
  assert.equal(calls.length, 0);
});

test("POST rejects a body that is not JSON", async () => {
  const { handler } = fakeDb();
  const res = await handler(event("POST /v1/users", { body: "{not json" }));
  assert.equal(res.statusCode, 400);
});

test("POST accepts a base64-encoded body", async () => {
  const { handler } = fakeDb();
  const body = Buffer.from(JSON.stringify({ email: "a@b.co", fullName: "A" })).toString("base64");
  const res = await handler({ routeKey: "POST /v1/users", body, isBase64Encoded: true });
  assert.equal(res.statusCode, 201);
});

test("POST with an email that exists returns 409", async () => {
  const { handler } = fakeDb(() => { throw Object.assign(new Error("dup"), { code: "23505" }); });
  const res = await handler(event("POST /v1/users", { body: { email: "a@b.co", fullName: "A" } }));
  assert.equal(res.statusCode, 409);
});

test("GET returns a user, 404 when missing, 400 for a bad id", async () => {
  const found = fakeDb();
  assert.equal((await found.handler(event("GET /v1/users/{id}", { id: "1" }))).statusCode, 200);
  assert.deepEqual(found.calls[0].params, ["1"]);

  const missing = fakeDb(() => ({ rows: [], rowCount: 0 }));
  assert.equal((await missing.handler(event("GET /v1/users/{id}", { id: "99" }))).statusCode, 404);

  for (const id of ["abc", "0", "-1", "1.5", "1; DROP TABLE"]) {
    const bad = fakeDb();
    assert.equal((await bad.handler(event("GET /v1/users/{id}", { id }))).statusCode, 400, id);
    assert.equal(bad.calls.length, 0);
  }
});

test("PUT updates only the fields sent", async () => {
  const { calls, handler } = fakeDb();
  const res = await handler(event("PUT /v1/users/{id}", { id: "1", body: { role: "teacher" } }));
  assert.equal(res.statusCode, 200);
  assert.match(calls[0].text, /SET role = \$1, updated_at = now\(\)\s+WHERE id = \$2/);
  assert.deepEqual(calls[0].params, ["teacher", "1"]);
});

test("PUT with no fields is rejected", async () => {
  const { calls, handler } = fakeDb();
  const res = await handler(event("PUT /v1/users/{id}", { id: "1", body: {} }));
  assert.equal(res.statusCode, 400);
  assert.equal(calls.length, 0);
});

test("PUT on a missing user returns 404", async () => {
  const { handler } = fakeDb(() => ({ rows: [], rowCount: 0 }));
  const res = await handler(event("PUT /v1/users/{id}", { id: "5", body: { fullName: "B" } }));
  assert.equal(res.statusCode, 404);
});

test("DELETE returns 204, or 404 when missing", async () => {
  const ok = fakeDb(() => ({ rows: [], rowCount: 1 }));
  const res = await ok.handler(event("DELETE /v1/users/{id}", { id: "1" }));
  assert.equal(res.statusCode, 204);
  assert.equal(res.body, undefined);

  const missing = fakeDb(() => ({ rows: [], rowCount: 0 }));
  assert.equal((await missing.handler(event("DELETE /v1/users/{id}", { id: "1" }))).statusCode, 404);
});

test("unexpected database errors return 500 without details", async () => {
  const { handler } = fakeDb(() => { throw new Error("connection refused"); });
  const original = console.error;
  console.error = () => {};
  try {
    const res = await handler(event("GET /v1/users/{id}", { id: "1" }));
    assert.equal(res.statusCode, 500);
    assert.deepEqual(JSON.parse(res.body), { message: "Internal error." });
  } finally {
    console.error = original;
  }
});

test("REST API events (httpMethod + resource) are routed", async () => {
  const { calls, handler } = fakeDb();
  const res = await handler({
    httpMethod: "PUT",
    resource: "/v1/users/{id}",
    pathParameters: { id: "7" },
    body: JSON.stringify({ fullName: "Ana" }),
    isBase64Encoded: false,
  });
  assert.equal(res.statusCode, 200);
  assert.deepEqual(calls[0].params, ["Ana", "7"]);
});

test("unknown routes return 404", async () => {
  const { handler } = fakeDb();
  assert.equal((await handler(event("PATCH /v1/users/{id}", { id: "1" }))).statusCode, 404);
});
