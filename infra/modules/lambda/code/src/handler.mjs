// Request handling for the users API, kept free of AWS and database setup so it
// can be tested with a fake `query` function (see test/handler.test.mjs).
//
// Routes (API Gateway REST API, Lambda proxy integration). API Gateway already
// checks request bodies against JSON schemas
// (infra/modules/api_gateway/main.tf); these checks stay as a second layer and
// cover what the gateway can't:
//   POST   /v1/users        create a user          -> 201 + user
//   GET    /v1/users/{id}   read a user            -> 200 + user
//   PUT    /v1/users/{id}   edit some or all fields -> 200 + user
//   DELETE /v1/users/{id}   delete a user          -> 204
// (the {id} format, trimming, and bodies sent without a JSON content type).

const ROLES = ["student", "teacher", "admin"];

// API field name -> database column. Only these can be written.
const FIELDS = { email: "email", fullName: "full_name", role: "role" };

const COLUMNS = "id, email, full_name, role, created_at, updated_at";

const json = (statusCode, body) => ({
  statusCode,
  headers: { "content-type": "application/json" },
  body: JSON.stringify(body),
});

const error = (statusCode, message, details) =>
  json(statusCode, details ? { message, details } : { message });

class HttpError extends Error {
  constructor(statusCode, message, details) {
    super(message);
    this.statusCode = statusCode;
    this.details = details;
  }
}

const toUser = (row) => ({
  id: Number(row.id), // bigint comes back as a string; ids stay far below 2^53
  email: row.email,
  fullName: row.full_name,
  role: row.role,
  createdAt: row.created_at,
  updatedAt: row.updated_at,
});

function parseBody(event) {
  if (!event.body) throw new HttpError(400, "Request body is required.");
  const raw = event.isBase64Encoded
    ? Buffer.from(event.body, "base64").toString("utf8")
    : event.body;
  let body;
  try {
    body = JSON.parse(raw);
  } catch {
    throw new HttpError(400, "Request body must be valid JSON.");
  }
  if (body === null || typeof body !== "object" || Array.isArray(body)) {
    throw new HttpError(400, "Request body must be a JSON object.");
  }
  return body;
}

function parseId(event) {
  const raw = event.pathParameters?.id ?? "";
  if (!/^[1-9][0-9]{0,15}$/.test(raw)) {
    throw new HttpError(400, "User id must be a positive whole number.");
  }
  return raw;
}

// Checks the fields that are present. With `requireAll`, email and fullName
// must be there too (creating a user). Returns the cleaned values.
export function validateUser(body, { requireAll }) {
  const problems = [];
  const values = {};

  for (const key of Object.keys(body)) {
    if (!(key in FIELDS)) problems.push(`Unknown field "${key}". Allowed: ${Object.keys(FIELDS).join(", ")}.`);
  }

  if ("email" in body) {
    const email = typeof body.email === "string" ? body.email.trim() : "";
    if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      problems.push("email must be a valid email address.");
    } else values.email = email;
  } else if (requireAll) problems.push("email is required.");

  if ("fullName" in body) {
    const fullName = typeof body.fullName === "string" ? body.fullName.trim() : "";
    if (fullName.length < 1 || fullName.length > 200) {
      problems.push("fullName must be 1 to 200 characters.");
    } else values.fullName = fullName;
  } else if (requireAll) problems.push("fullName is required.");

  if ("role" in body) {
    if (!ROLES.includes(body.role)) problems.push(`role must be one of: ${ROLES.join(", ")}.`);
    else values.role = body.role;
  }

  if (!requireAll && problems.length === 0 && Object.keys(values).length === 0) {
    problems.push(`Send at least one of: ${Object.keys(FIELDS).join(", ")}.`);
  }

  if (problems.length) throw new HttpError(400, "Invalid user.", problems);
  return values;
}

// Turns known PostgreSQL errors into client errors.
function fromDbError(err) {
  if (err?.code === "23505") return new HttpError(409, "A user with this email already exists.");
  if (err?.code === "23514") return new HttpError(400, "A value is not allowed by the database.");
  return err;
}

export function createHandler({ query }) {
  async function createUser(event) {
    const user = validateUser(parseBody(event), { requireAll: true });
    const { rows } = await query(
      `INSERT INTO app.users (email, full_name, role)
       VALUES ($1, $2, COALESCE($3, 'student'))
       RETURNING ${COLUMNS}`,
      [user.email, user.fullName, user.role ?? null]
    );
    return json(201, toUser(rows[0]));
  }

  async function getUser(event) {
    const id = parseId(event);
    const { rows } = await query(`SELECT ${COLUMNS} FROM app.users WHERE id = $1`, [id]);
    if (!rows.length) throw new HttpError(404, "User not found.");
    return json(200, toUser(rows[0]));
  }

  async function updateUser(event) {
    const id = parseId(event);
    const changes = validateUser(parseBody(event), { requireAll: false });
    // Column names come only from FIELDS, never from the request.
    const keys = Object.keys(changes);
    const sets = keys.map((key, i) => `${FIELDS[key]} = $${i + 1}`);
    const { rows } = await query(
      `UPDATE app.users SET ${sets.join(", ")}, updated_at = now()
       WHERE id = $${keys.length + 1}
       RETURNING ${COLUMNS}`,
      [...keys.map((key) => changes[key]), id]
    );
    if (!rows.length) throw new HttpError(404, "User not found.");
    return json(200, toUser(rows[0]));
  }

  async function deleteUser(event) {
    const id = parseId(event);
    const { rowCount } = await query("DELETE FROM app.users WHERE id = $1", [id]);
    if (!rowCount) throw new HttpError(404, "User not found.");
    return { statusCode: 204 };
  }

  const routes = {
    "POST /v1/users": createUser,
    "GET /v1/users/{id}": getUser,
    "PUT /v1/users/{id}": updateUser,
    "DELETE /v1/users/{id}": deleteUser,
  };

  return async function handler(event) {
    // REST API events carry the method and resource template separately
    // ("PUT" + "/v1/users/{id}"); HTTP API events carry a routeKey.
    const routeKey = event.routeKey ?? `${event.httpMethod} ${event.resource}`;
    const route = routes[routeKey];
    if (!route) return error(404, "Not found.");
    try {
      return await route(event);
    } catch (caught) {
      const err = fromDbError(caught);
      if (err instanceof HttpError) return error(err.statusCode, err.message, err.details);
      console.error("Unhandled error", { routeKey, err });
      return error(500, "Internal error.");
    }
  };
}
