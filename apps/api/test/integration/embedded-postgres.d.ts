// embedded-postgres only publishes an `exports` map, which the API's
// `moduleResolution: node` ignores; point the type checker at its typings.
declare module 'embedded-postgres' {
  import EmbeddedPostgres from 'embedded-postgres/dist/index';
  export default EmbeddedPostgres;
}
