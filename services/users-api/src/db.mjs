// PostgreSQL connection for the Lambda.
//
// No password is stored anywhere: each new connection asks for a 15-minute
// IAM auth token, signed locally with the Lambda role's credentials (no network
// call, so it works in private subnets without a NAT gateway). The database
// user (edu_api) is a member of rds_iam, which makes RDS accept the token.

import { readFileSync } from "node:fs";
import pg from "pg";
import { Signer } from "@aws-sdk/rds-signer";

const { DB_HOST, DB_PORT = "5432", DB_NAME, DB_USER, AWS_REGION } = process.env;

const signer = new Signer({
  hostname: DB_HOST,
  port: Number(DB_PORT),
  username: DB_USER,
  region: AWS_REGION,
});

// IAM auth needs TLS. The Lambda Node.js 22 runtime doesn't trust the RDS
// certificate authorities by default, so the AWS bundle ships with the code.
const ca = readFileSync(new URL("../certs/rds-global-bundle.pem", import.meta.url), "utf8");

// One connection per Lambda instance, kept open between requests while warm.
const pool = new pg.Pool({
  host: DB_HOST,
  port: Number(DB_PORT),
  database: DB_NAME,
  user: DB_USER,
  password: () => signer.getAuthToken(),
  ssl: { ca, rejectUnauthorized: true },
  max: 1,
  idleTimeoutMillis: 60_000,
  connectionTimeoutMillis: 5_000,
});

// A connection can drop while the Lambda is frozen between requests.
// Without this handler the error would crash the function.
pool.on("error", (err) => console.warn("Idle database connection closed", err.message));

export const query = (text, params) => pool.query(text, params);
