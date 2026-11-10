import { ConsoleLogger, type LoggerService, type LogLevel } from '@nestjs/common';
import { currentRequestId } from './request-context';

type Level = 'fatal' | 'error' | 'warn' | 'info' | 'debug' | 'verbose';

export interface LogRecord {
  time: string;
  level: Level;
  msg: string;
  context?: string;
  requestId?: string;
  stack?: string;
  data?: unknown;
}

/**
 * One JSON object per line, for log pipelines (Fly/Render/Vercel log drains,
 * Loki, Datadog) that index fields instead of grepping text. Every line written
 * while a request is in flight carries its `requestId`.
 *
 * Follows Nest's LoggerService calling convention: the last string argument is
 * the context (logger name); for `error`, a string before it is the stack.
 */
export class JsonLogger implements LoggerService {
  private enabled: Set<string> | null = null;

  constructor(
    private readonly write: (line: string, level: Level) => void = (line, level) =>
      (level === 'error' || level === 'fatal' ? process.stderr : process.stdout).write(`${line}\n`),
  ) {}

  log(message: unknown, ...params: unknown[]): void {
    this.emit('info', 'log', message, params);
  }
  error(message: unknown, ...params: unknown[]): void {
    this.emit('error', 'error', message, params, true);
  }
  warn(message: unknown, ...params: unknown[]): void {
    this.emit('warn', 'warn', message, params);
  }
  debug(message: unknown, ...params: unknown[]): void {
    this.emit('debug', 'debug', message, params);
  }
  verbose(message: unknown, ...params: unknown[]): void {
    this.emit('verbose', 'verbose', message, params);
  }
  fatal(message: unknown, ...params: unknown[]): void {
    this.emit('fatal', 'fatal', message, params, true);
  }
  setLogLevels(levels: LogLevel[]): void {
    this.enabled = new Set(levels);
  }

  private emit(level: Level, nestLevel: LogLevel, message: unknown, params: unknown[], withStack = false): void {
    if (this.enabled && !this.enabled.has(nestLevel)) return;
    const rest = [...params];
    const record: LogRecord = { time: new Date().toISOString(), level, msg: '' };
    if (rest.length && typeof rest[rest.length - 1] === 'string') record.context = rest.pop() as string;
    if (withStack && rest.length && (typeof rest[0] === 'string' || rest[0] === undefined)) {
      const stack = rest.shift();
      if (stack) record.stack = stack as string;
    }

    if (message instanceof Error) {
      record.msg = message.message;
      record.stack ??= message.stack;
    } else if (typeof message === 'string') {
      record.msg = message;
    } else {
      record.msg = '';
      record.data = message;
    }
    if (rest.length) record.data = record.data === undefined ? rest : [record.data, ...rest];

    const requestId = currentRequestId();
    if (requestId) record.requestId = requestId;

    let line: string;
    try {
      line = JSON.stringify(record);
    } catch {
      line = JSON.stringify({ ...record, data: '[unserializable]' });
    }
    this.write(line, level);
  }
}

/**
 * JSON in production (or LOG_FORMAT=json), Nest's readable console lines
 * otherwise. Reads process.env directly because it is needed before the
 * config module has validated anything — the first log lines are Nest's own
 * bootstrap messages.
 */
export function createAppLogger(env: NodeJS.ProcessEnv = process.env): LoggerService {
  const format = env.LOG_FORMAT?.trim() || (env.NODE_ENV === 'production' ? 'json' : 'text');
  return format === 'json' ? new JsonLogger() : new ConsoleLogger();
}
