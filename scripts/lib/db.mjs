// Shared helpers for the scripts in this folder. Plain Node.js (22+), no
// packages, so they run the same on Windows, macOS and Linux.

import { execFileSync } from "node:child_process";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

export const repoRoot = join(dirname(fileURLToPath(import.meta.url)), "..", "..");

export const DB_NAME = "edu";
export const DB_ADMIN_USER = "edu_iam_user"; // owns the app schema; used for migrations and psql

// Defaults match infra/terraform.tfvars.example; override with AWS_PROFILE / AWS_REGION.
const awsEnv = {
  ...process.env,
  AWS_PROFILE: process.env.AWS_PROFILE ?? "edu-platform",
  AWS_REGION: process.env.AWS_REGION ?? "eu-north-1",
};

/** Runs a command and returns its trimmed output, or exits with a readable error. */
function capture(command, args, { env = process.env, hint } = {}) {
  try {
    return execFileSync(command, args, {
      cwd: repoRoot,
      env,
      encoding: "utf8",
      stdio: ["ignore", "pipe", "inherit"],
    }).trim();
  } catch (err) {
    const reason = err.code === "ENOENT" ? `${command} is not installed or not on PATH` : `${command} failed`;
    fail(hint ? `${reason}. ${hint}` : `${reason}.`);
  }
}

export function fail(message) {
  console.error(`Error: ${message}`);
  process.exit(1);
}

/** Reads a Terraform output from infra/ (needs `terraform apply` to have run). */
export function terraformOutput(name) {
  const value = capture("terraform", ["-chdir=infra", "output", "-raw", name], {
    hint: `Run terraform apply in infra first.`,
  });
  if (!value) fail(`Terraform output ${name} is empty. Run terraform apply in infra first.`);
  return value;
}

/** Database host and port: DB_HOST / DB_PORT if set (Terraform sets them), else Terraform outputs. */
export function dbAddress() {
  return {
    host: process.env.DB_HOST || terraformOutput("db_endpoint"),
    port: process.env.DB_PORT || "5432",
  };
}

/** A 15-minute IAM auth token, used as the password for one connection. */
export function iamToken({ host, port }, user) {
  return capture(
    "aws",
    ["rds", "generate-db-auth-token", "--hostname", host, "--port", port, "--username", user],
    { env: awsEnv, hint: "Check your AWS CLI install and the edu-platform profile (aws sts get-caller-identity)." },
  );
}
