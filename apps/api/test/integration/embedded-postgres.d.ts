/**
 * `embedded-postgres` only publishes its types through package `exports`,
 * which `moduleResolution: node` (needed by Nest's CommonJS build) cannot
 * see. This ambient declaration covers the surface the harness and the
 * query-layer benchmarks use.
 */
declare module 'embedded-postgres' {
  interface EmbeddedPostgresOptions {
    databaseDir?: string;
    port?: number;
    user?: string;
    password?: string;
    persistent?: boolean;
    initdbFlags?: string[];
    postgresFlags?: string[];
    onLog?: (message: string) => void;
    onError?: (messageOrError: unknown) => void;
  }

  export default class EmbeddedPostgres {
    constructor(options?: EmbeddedPostgresOptions);
    initialise(): Promise<void>;
    start(): Promise<void>;
    stop(): Promise<void>;
    createDatabase(name: string): Promise<void>;
    dropDatabase(name: string): Promise<void>;
  }
}
