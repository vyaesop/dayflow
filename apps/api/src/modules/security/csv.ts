/**
 * RFC 4180 CSV with formula-injection protection: cells that a spreadsheet
 * would evaluate (leading = + - @ tab CR) are prefixed with an apostrophe —
 * audit data includes attacker-controlled strings such as user agents.
 */
export function csvCell(value: string): string {
  let v = value;
  if (/^[=+\-@\t\r]/.test(v)) v = `'${v}`;
  return /[",\r\n]/.test(v) ? `"${v.replace(/"/g, '""')}"` : v;
}

export function toCsv(rows: string[][]): string {
  return rows.map((r) => r.map(csvCell).join(',')).join('\r\n') + '\r\n';
}
