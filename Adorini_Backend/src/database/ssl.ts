import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import type { TlsOptions } from 'node:tls';

/**
 * Amazon RDS certificate bundle (all regions), from
 * https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem.
 *
 * Resolved from this file's directory rather than `process.cwd()`: `src/database`
 * (ts-node, TypeORM CLI) and `dist/database` (compiled app) sit at the same
 * depth, so both reach `<backend root>/certs`.
 */
const RDS_CA_BUNDLE_PATH = resolve(__dirname, '..', '..', 'certs', 'global-bundle.pem');

/**
 * TLS options for the Postgres connection, shared by the app (`database.module.ts`)
 * and the CLI (`data-source.ts`) so the two cannot drift apart.
 *
 * With SSL on, the server certificate is verified against the RDS bundle.
 * Node does not ship Amazon's RDS CAs, so `rejectUnauthorized: true` without
 * `ca` would refuse every RDS connection; `rejectUnauthorized: false` (what
 * this replaced) encrypted the connection but accepted any certificate, so it
 * could not tell the real database from an impersonator.
 *
 * Do not add `sslmode` to DATABASE_URL: pg parses it from the URL and it takes
 * precedence over these options.
 */
export function databaseSsl(enabled: boolean): TlsOptions | false {
  if (!enabled) return false;

  return {
    ca: readFileSync(RDS_CA_BUNDLE_PATH, 'utf8'),
    rejectUnauthorized: true,
  };
}
