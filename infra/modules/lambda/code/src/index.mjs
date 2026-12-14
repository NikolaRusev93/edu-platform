// Lambda entry point (handler setting: src/index.handler).
import { query } from "./db.mjs";
import { createHandler } from "./handler.mjs";

export const handler = createHandler({ query });
