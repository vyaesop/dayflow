import { HONEYPOT_FIELD, NAME_FIELD, TIMING_FIELD, type FormColumn, type FormConfig, type RawAnswer } from './forms.logic';

/**
 * Server-rendered public form pages: plain HTML + inline CSS, no scripts,
 * no third-party assets (fonts, CAPTCHAs, analytics), mobile-friendly.
 * Chrome strings in English, Spanish, Chinese and Amharic; question texts are the
 * organisation's own.
 */

export const PAGE_LANGUAGES = ['en', 'es', 'zh', 'am'] as const;
export type PageLanguage = (typeof PAGE_LANGUAGES)[number];

const STRINGS = {
  en: {
    submit: 'Submit',
    required: 'Required',
    requiredError: 'This question is required.',
    optional: 'optional',
    choose: 'Choose…',
    latitude: 'Latitude',
    longitude: 'Longitude',
    geoHint: 'Decimal degrees, e.g. 9.0301 and 38.7469.',
    thanksTitle: 'Thank you',
    thanksBody: 'Your response has been recorded.',
    another: 'Submit another response',
    closedTitle: 'This form is closed',
    closedBody: 'It is no longer accepting responses.',
    notFoundTitle: 'Form not found',
    notFoundBody: 'This link is not valid. It may have been replaced by a new one.',
    signInTitle: 'Sign in required',
    signInBody: 'This form is for members of {org}. Open it in the Dayflow app to respond.',
    rateLimitedTitle: 'Too many responses',
    rateLimitedBody: 'Please wait a few minutes before submitting again.',
    tooFast: 'That was quick! Please check your answers and submit again.',
    expired: 'This page was open for too long. Please submit again.',
    fixErrors: 'Please correct the highlighted answers.',
    failed: 'Your response could not be saved. Please try again.',
    fileTooLarge: 'Files may be at most {mb} MB.',
    poweredBy: 'Powered by Dayflow',
    language: 'Language',
  },
  es: {
    submit: 'Enviar',
    required: 'Obligatorio',
    requiredError: 'Esta pregunta es obligatoria.',
    optional: 'opcional',
    choose: 'Elegir…',
    latitude: 'Latitud',
    longitude: 'Longitud',
    geoHint: 'Grados decimales, p. ej. 9.0301 y 38.7469.',
    thanksTitle: 'Gracias',
    thanksBody: 'Hemos registrado tu respuesta.',
    another: 'Enviar otra respuesta',
    closedTitle: 'Este formulario está cerrado',
    closedBody: 'Ya no acepta respuestas.',
    notFoundTitle: 'Formulario no encontrado',
    notFoundBody: 'Este enlace no es válido. Puede que se haya sustituido por uno nuevo.',
    signInTitle: 'Inicio de sesión obligatorio',
    signInBody: 'Este formulario es para miembros de {org}. Ábrelo en la aplicación Dayflow para responder.',
    rateLimitedTitle: 'Demasiadas respuestas',
    rateLimitedBody: 'Espera unos minutos antes de volver a enviar.',
    tooFast: '¡Qué rapidez! Revisa tus respuestas y vuelve a enviarlas.',
    expired: 'Esta página estuvo abierta demasiado tiempo. Vuelve a enviar el formulario.',
    fixErrors: 'Corrige las respuestas marcadas.',
    failed: 'No se pudo guardar tu respuesta. Inténtalo de nuevo.',
    fileTooLarge: 'Los archivos pueden ocupar como máximo {mb} MB.',
    poweredBy: 'Con la tecnología de Dayflow',
    language: 'Idioma',
  },
  zh: {
    submit: '提交',
    required: '必填',
    requiredError: '此问题为必填项。',
    optional: '选填',
    choose: '请选择…',
    latitude: '纬度',
    longitude: '经度',
    geoHint: '十进制度数，例如 9.0301 和 38.7469。',
    thanksTitle: '谢谢',
    thanksBody: '您的回复已记录。',
    another: '再提交一份回复',
    closedTitle: '此表单已关闭',
    closedBody: '不再接受回复。',
    notFoundTitle: '找不到表单',
    notFoundBody: '此链接无效，可能已被新链接取代。',
    signInTitle: '需要登录',
    signInBody: '此表单仅供 {org} 的成员填写。请在 Dayflow 应用中打开以回复。',
    rateLimitedTitle: '回复过多',
    rateLimitedBody: '请稍等几分钟后再提交。',
    tooFast: '提交得太快了！请检查您的回答后再次提交。',
    expired: '此页面打开时间过长，请重新提交。',
    fixErrors: '请更正标出的回答。',
    failed: '无法保存您的回复，请重试。',
    fileTooLarge: '文件大小不能超过 {mb} MB。',
    poweredBy: '由 Dayflow 提供支持',
    language: '语言',
  },
  am: {
    submit: 'አስገባ',
    required: 'የግድ',
    requiredError: 'ይህ ጥያቄ መመለስ አለበት።',
    optional: 'አማራጭ',
    choose: 'ይምረጡ…',
    latitude: 'ኬክሮስ',
    longitude: 'ኬንትሮስ',
    geoHint: 'በአስርዮሽ ዲግሪ፣ ለምሳሌ 9.0301 እና 38.7469።',
    thanksTitle: 'እናመሰግናለን',
    thanksBody: 'ምላሽዎ ተመዝግቧል።',
    another: 'ሌላ ምላሽ ያስገቡ',
    closedTitle: 'ይህ ቅጽ ተዘግቷል',
    closedBody: 'ከዚህ በኋላ ምላሾችን አይቀበልም።',
    notFoundTitle: 'ቅጹ አልተገኘም',
    notFoundBody: 'ይህ አገናኝ ትክክል አይደለም። በአዲስ አገናኝ ተተክቶ ሊሆን ይችላል።',
    signInTitle: 'መግባት ያስፈልጋል',
    signInBody: 'ይህ ቅጽ ለ{org} አባላት ብቻ ነው። ምላሽ ለመስጠት በDayflow መተግበሪያ ውስጥ ይክፈቱት።',
    rateLimitedTitle: 'በጣም ብዙ ምላሾች',
    rateLimitedBody: 'እንደገና ከማስገባትዎ በፊት እባክዎ ጥቂት ደቂቃዎች ይጠብቁ።',
    tooFast: 'በጣም ፈጥነዋል! እባክዎ መልሶችዎን አረጋግጠው እንደገና ያስገቡ።',
    expired: 'ይህ ገጽ ለረጅም ጊዜ ተከፍቶ ቆይቷል። እባክዎ እንደገና ያስገቡ።',
    fixErrors: 'እባክዎ ምልክት የተደረገባቸውን መልሶች ያስተካክሉ።',
    failed: 'ምላሽዎን ማስቀመጥ አልተቻለም። እባክዎ እንደገና ይሞክሩ።',
    fileTooLarge: 'የፋይሎች መጠን ከ{mb} MB መብለጥ የለበትም።',
    poweredBy: 'በDayflow የቀረበ',
    language: 'ቋንቋ',
  },
} as const;

export type PageStrings = Record<keyof (typeof STRINGS)['en'], string>;

export function stringsFor(lang: PageLanguage): PageStrings {
  return STRINGS[lang];
}

/**
 * The page language: `?lang=`, else the best Accept-Language match, else the
 * organisation's default language, else English.
 */
export function pickLanguage(query: unknown, acceptLanguage: string | undefined, orgDefault: string | undefined): PageLanguage {
  const supported = (v: unknown): v is PageLanguage => typeof v === 'string' && (PAGE_LANGUAGES as readonly string[]).includes(v);
  if (supported(query)) return query;
  const ranked = (acceptLanguage ?? '')
    .split(',')
    .map((part) => {
      const [tag, ...params] = part.trim().split(';');
      const q = params.map((p) => /^q=([\d.]+)$/.exec(p.trim())?.[1]).find(Boolean);
      return { lang: tag.toLowerCase().split('-')[0], q: q ? Number(q) : 1 };
    })
    .filter((x) => x.lang && x.q > 0)
    .sort((a, b) => b.q - a.q);
  const hit = ranked.find((x) => supported(x.lang));
  if (hit) return hit.lang as PageLanguage;
  if (supported(orgDefault)) return orgDefault;
  return 'en';
}

export function escapeHtml(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

const e = escapeHtml;

export interface PageBrand {
  name: string;
  /** Only same-origin logos are shown (no third-party requests from the page). */
  logoUrl: string | null;
  primaryColor: string | null;
}

function shell(lang: PageLanguage, title: string, brand: PageBrand, body: string, switcher: string): string {
  const color = brand.primaryColor && /^#[0-9A-F]{6}$/i.test(brand.primaryColor) ? brand.primaryColor : '#5B5BD6';
  const logo = brand.logoUrl && /^\/v1\/files\/[0-9a-f-]{36}\/content$/.test(brand.logoUrl)
    ? `<img class="logo" src="${e(brand.logoUrl)}" alt="${e(brand.name)}">`
    : `<p class="org">${e(brand.name)}</p>`;
  return `<!doctype html>
<html lang="${lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<meta name="referrer" content="no-referrer">
<title>${e(title)}</title>
<style>
  :root { --brand: ${color}; }
  * { box-sizing: border-box; }
  body { margin: 0; font-family: -apple-system, 'Segoe UI', Roboto, 'Noto Sans', 'PingFang SC', 'Microsoft YaHei',
    'Noto Sans Ethiopic', 'Abyssinica SIL', Nyala, Ebrima, sans-serif;
         background: #F7F8FA; color: #1B1D29; line-height: 1.5; }
  main { max-width: 640px; margin: 0 auto; padding: 24px 16px 48px; }
  .card { background: #fff; border: 1px solid #E9EAF0; border-radius: 14px; padding: 24px 20px; margin-bottom: 16px; }
  .top { border-top: 6px solid var(--brand); }
  .logo { max-height: 56px; max-width: 200px; display: block; margin-bottom: 12px; }
  .org { font-weight: 700; color: var(--brand); margin: 0 0 8px; }
  h1 { font-size: 24px; margin: 0 0 8px; }
  .desc { white-space: pre-wrap; color: #4A4D5C; margin: 0; }
  label.q { display: block; font-weight: 600; margin-bottom: 4px; }
  .req { color: #C62828; margin-left: 2px; }
  .help { font-size: 14px; color: #6B6F80; margin: 0 0 8px; }
  input[type=text], input[type=email], input[type=tel], input[type=url], input[type=number], input[type=date], select, textarea {
    width: 100%; font: inherit; padding: 10px 12px; border: 1px solid #C9CCD6; border-radius: 8px; background: #fff; color: inherit; }
  textarea { min-height: 110px; resize: vertical; }
  input:focus, select:focus, textarea:focus { outline: 2px solid var(--brand); outline-offset: 1px; }
  .choice { display: flex; align-items: center; gap: 8px; padding: 6px 0; }
  .row { display: flex; gap: 12px; } .row > div { flex: 1; }
  .error { color: #C62828; font-size: 14px; margin: 6px 0 0; }
  .card.invalid { border-color: #C62828; }
  .banner { background: #FDECEA; color: #8A1C1C; border-radius: 10px; padding: 12px 14px; margin-bottom: 16px; }
  button { background: var(--brand); color: #fff; border: 0; border-radius: 10px; font: inherit; font-weight: 600;
           padding: 12px 28px; cursor: pointer; }
  a.button { display: inline-block; background: var(--brand); color: #fff; text-decoration: none; border-radius: 10px;
             padding: 10px 20px; font-weight: 600; }
  .hp { position: absolute; left: -10000px; width: 1px; height: 1px; overflow: hidden; }
  footer { text-align: center; font-size: 13px; color: #9CA0AF; margin-top: 24px; }
  footer a { color: #6B6F80; margin: 0 4px; }
</style>
</head>
<body>
<main>
  <div class="card top">${logo}</div>
  ${body}
  <footer>${switcher}<div>${e(stringsFor(lang).poweredBy)}</div></footer>
</main>
</body>
</html>`;
}

function switcherFor(lang: PageLanguage, basePath: string): string {
  const names: Record<PageLanguage, string> = { en: 'English', es: 'Español', zh: '中文', am: 'አማርኛ' };
  return `<div>${e(stringsFor(lang).language)}: ${PAGE_LANGUAGES.map((l) =>
    l === lang ? `<strong>${names[l]}</strong>` : `<a href="${e(basePath)}?lang=${l}">${names[l]}</a>`,
  ).join(' ')}</div>`;
}

/** A message page (thank you, closed, not found, sign-in required, rate limited). */
export function renderMessagePage(input: {
  lang: PageLanguage;
  brand: PageBrand;
  title: string;
  body: string;
  basePath: string;
  link?: { href: string; label: string };
}): string {
  const link = input.link ? `<p><a class="button" href="${e(input.link.href)}">${e(input.link.label)}</a></p>` : '';
  return shell(
    input.lang,
    input.title,
    input.brand,
    `<div class="card"><h1>${e(input.title)}</h1><p class="desc">${e(input.body)}</p>${link}</div>`,
    switcherFor(input.lang, input.basePath),
  );
}

interface Option {
  id: string;
  label: string;
}

function optionsOf(column: FormColumn, key: 'labels' | 'options'): Option[] {
  const list = (column.settings as Record<string, unknown> | null)?.[key];
  return Array.isArray(list)
    ? list.filter((o): o is Option => typeof o?.id === 'string').map((o) => ({ id: o.id, label: String(o.label ?? '') }))
    : [];
}

function str(raw: RawAnswer): string {
  if (Array.isArray(raw)) return raw[0] ?? '';
  return typeof raw === 'string' ? raw : '';
}

function control(column: FormColumn | null, field: string, raw: RawAnswer, answers: Record<string, RawAnswer>, t: PageStrings, required: boolean): string {
  const id = `q_${field}`;
  const name = e(field);
  const req = required ? ' required' : '';
  const value = e(str(raw));
  const type = column?.type ?? 'text';
  switch (field === NAME_FIELD ? 'text' : type) {
    case 'long_text':
      return `<textarea id="${id}" name="${name}" maxlength="20000"${req}>${value}</textarea>`;
    case 'email':
      return `<input type="email" id="${id}" name="${name}" value="${value}" autocomplete="email"${req}>`;
    case 'phone':
      return `<input type="tel" id="${id}" name="${name}" value="${value}" autocomplete="tel"${req}>`;
    case 'link':
      return `<input type="url" id="${id}" name="${name}" value="${value}" placeholder="https://"${req}>`;
    case 'number':
      return `<input type="number" step="any" id="${id}" name="${name}" value="${value}"${req}>`;
    case 'date':
      return `<input type="date" id="${id}" name="${name}" value="${value}"${req}>`;
    case 'rating': {
      const max = Number((column?.settings as { max?: unknown } | null)?.max) || 5;
      return Array.from({ length: Math.min(10, Math.max(1, max)) }, (_, i) => i + 1)
        .map((n) => `<label class="choice"><input type="radio" name="${name}" value="${n}"${str(raw) === String(n) ? ' checked' : ''}${req}> ${'★'.repeat(n)}</label>`)
        .join('');
    }
    case 'status': {
      const opts = optionsOf(column!, 'labels')
        .map((o) => `<option value="${e(o.id)}"${str(raw) === o.id ? ' selected' : ''}>${e(o.label || o.id)}</option>`)
        .join('');
      return `<select id="${id}" name="${name}"${req}><option value="">${e(t.choose)}</option>${opts}</select>`;
    }
    case 'dropdown':
    case 'tags': {
      const chosen = new Set(Array.isArray(raw) ? raw : typeof raw === 'string' ? [raw] : []);
      return optionsOf(column!, 'options')
        .map((o) => `<label class="choice"><input type="checkbox" name="${name}" value="${e(o.id)}"${chosen.has(o.id) ? ' checked' : ''}> ${e(o.label || o.id)}</label>`)
        .join('');
    }
    case 'checkbox':
      return `<label class="choice"><input type="checkbox" id="${id}" name="${name}" value="on"${str(raw) ? ' checked' : ''}${req}> ${e(column?.title ?? '')}</label>`;
    case 'geo':
      return `<div class="row">
        <div><label for="${id}_lat">${e(t.latitude)}</label><input type="number" step="any" min="-90" max="90" id="${id}_lat" name="${name}__lat" value="${e(str(answers[`${field}__lat`]))}"${req}></div>
        <div><label for="${id}_lng">${e(t.longitude)}</label><input type="number" step="any" min="-180" max="180" id="${id}_lng" name="${name}__lng" value="${e(str(answers[`${field}__lng`]))}"${req}></div>
      </div><p class="help">${e(t.geoHint)}</p>`;
    case 'files':
      return `<input type="file" id="${id}" name="${name}" multiple${req}>`;
    default:
      return `<input type="text" id="${id}" name="${name}" value="${value}" maxlength="5000"${req}>`;
  }
}

/** The form itself (also re-rendered with answers and errors after a failed submit). */
export function renderFormPage(input: {
  lang: PageLanguage;
  brand: PageBrand;
  title: string;
  config: FormConfig;
  columns: FormColumn[];
  action: string;
  timingToken: string;
  answers?: Record<string, RawAnswer>;
  errors?: Record<string, string>;
  banner?: string;
}): string {
  const t = stringsFor(input.lang);
  const answers = input.answers ?? {};
  const errors = input.errors ?? {};
  const byId = new Map(input.columns.map((c) => [c.id, c]));
  const questions = input.config.questions.filter((q) => q.field === NAME_FIELD || byId.has(q.field));
  const multipart = questions.some((q) => byId.get(q.field)?.type === 'files');

  const blocks = questions.map((q) => {
    const column = q.field === NAME_FIELD ? null : byId.get(q.field)!;
    const label = q.label ?? column?.title ?? 'Name';
    const err = errors[q.field];
    const message = err === 'required' ? t.requiredError : err;
    const grouped = column && ['rating', 'dropdown', 'tags', 'geo'].includes(column.type);
    const labelTag = grouped
      ? `<p class="q label q-label"><strong>${e(label)}</strong>${q.required ? `<span class="req" title="${e(t.required)}">*</span>` : ''}</p>`
      : `<label class="q" for="q_${e(q.field)}">${e(label)}${q.required ? `<span class="req" title="${e(t.required)}">*</span>` : ''}</label>`;
    return `<div class="card${err ? ' invalid' : ''}">
      ${labelTag}
      ${q.help ? `<p class="help">${e(q.help)}</p>` : ''}
      ${control(column, q.field, answers[q.field], answers, t, q.required && column?.type !== 'checkbox' && !grouped)}
      ${message ? `<p class="error" role="alert">${e(message)}</p>` : ''}
    </div>`;
  });

  const header = `<div class="card"><h1>${e(input.title)}</h1>${input.config.description ? `<p class="desc">${e(input.config.description)}</p>` : ''}</div>`;
  const banner = input.banner ? `<div class="banner" role="alert">${e(input.banner)}</div>` : '';
  const body = `${header}${banner}
  <form method="post" action="${e(input.action)}"${multipart ? ' enctype="multipart/form-data"' : ''} novalidate>
    <input type="hidden" name="${TIMING_FIELD}" value="${e(input.timingToken)}">
    <input type="hidden" name="lang" value="${input.lang}">
    <div class="hp" aria-hidden="true"><label>Website<input type="text" name="${HONEYPOT_FIELD}" tabindex="-1" autocomplete="off"></label></div>
    ${blocks.join('\n')}
    <button type="submit">${e(t.submit)}</button>
  </form>`;
  return shell(input.lang, input.title, input.brand, body, switcherFor(input.lang, input.action));
}
