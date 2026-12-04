import { Body, Controller, Get, Param, ParseUUIDPipe, Patch, Post, Query, Req, Res, UploadedFiles, UseGuards, UseInterceptors } from '@nestjs/common';
import { AnyFilesInterceptor } from '@nestjs/platform-express';
import { ApiBearerAuth, ApiExcludeEndpoint, ApiOperation, ApiTags } from '@nestjs/swagger';
import type { Request, Response } from 'express';
import { ApiTokenScope } from '../../common/api-scopes';
import type { AuthContext } from '../../common/auth-context';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import { RequiresFeature } from '../settings/feature.guard';
import { MAX_UPLOAD_MB, type RawAnswer } from './forms.logic';
import { escapeHtml, pickLanguage, renderFormPage, renderMessagePage, stringsFor, type PageLanguage } from './forms.html';
import { FormsService, type PublicForm, type SubmitResult, type UploadedFile } from './forms.service';

function originOf(req: Request): string {
  return `${req.protocol}://${req.get('host') ?? 'localhost'}`;
}

/** Builder endpoints of a `form` view (any board viewer reads; editors change). */
@ApiTags('forms')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@RequiresFeature('forms')
@ApiTokenScope({ read: 'boards:read', write: 'boards:write' })
@Controller()
export class FormsController {
  constructor(private readonly forms: FormsService) {}

  @Get('views/:id/form')
  @ApiOperation({ summary: 'The form of a form view: questions, settings, share link, submission count' })
  get(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) viewId: string, @Req() req: Request) {
    return this.forms.get(auth, viewId, originOf(req));
  }

  @Patch('views/:id/form')
  @ApiOperation({ summary: 'Change questions, texts, target group, open/closed, close date, sign-in, uploads' })
  update(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) viewId: string, @Body() body: Record<string, unknown>, @Req() req: Request) {
    return this.forms.update(auth, viewId, body, originOf(req));
  }

  @Post('views/:id/form/rotate-token')
  @ApiOperation({ summary: 'Replace the share link (the old /f/<token> stops working)' })
  rotate(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) viewId: string, @Req() req: Request) {
    return this.forms.rotateToken(auth, viewId, originOf(req));
  }

  /** Internal forms (`requireSignIn`): members submit from the app with their session. */
  @Post('forms/:token/submissions')
  @ApiOperation({ summary: 'Submit a form as the signed-in member (JSON: answers by field, plus _t from the definition)' })
  async submitSignedIn(
    @CurrentAuth() auth: AuthContext,
    @Param('token') token: string,
    @Body() body: Record<string, unknown>,
    @Req() req: Request,
    @Res() res: Response,
  ): Promise<void> {
    const form = await this.forms.loadPublic(token);
    if (!form || form.row.accountId !== auth.accountId) {
      res.status(404).json({ statusCode: 404, code: 'form_not_found', message: 'Form not found' });
      return;
    }
    const result = await this.forms.submit(form, answersOf(body), [], { ip: req.ip ?? null, userAgent: req.get('user-agent') ?? null, user: auth });
    sendJson(res, form, result);
  }
}

/**
 * The public side: `/f/<token>` (HTML, no app needed) and its JSON twin
 * under `/v1/public/forms/<token>`. Unauthenticated; the token is the
 * capability. Rate limits are per IP and per form (Postgres buckets).
 */
@ApiTags('forms')
@Controller()
export class PublicFormsController {
  constructor(private readonly forms: FormsService) {}

  @Get('f/:token')
  @ApiExcludeEndpoint()
  async page(@Param('token') token: string, @Query('lang') lang: string | undefined, @Req() req: Request, @Res() res: Response): Promise<void> {
    const form = await this.forms.loadPublic(token);
    const language = pickLanguage(lang, req.get('accept-language'), form?.defaultLanguage);
    if (!form) return notFound(res, language, token);
    const t = stringsFor(language);
    if (form.row.requireSignIn) {
      return sendHtml(res, 403, messagePage(form, language, token, t.signInTitle, t.signInBody.replace('{org}', form.orgName)));
    }
    if (!this.accepting(form)) return sendHtml(res, 403, messagePage(form, language, token, t.closedTitle, t.closedBody));
    sendHtml(res, 200, this.formPage(form, language, token));
  }

  @Post('f/:token')
  @ApiExcludeEndpoint()
  @UseInterceptors(AnyFilesInterceptor({ limits: { fileSize: MAX_UPLOAD_MB * 1024 * 1024, files: 10 } }))
  async submitPage(
    @Param('token') token: string,
    @Body() body: Record<string, unknown>,
    @UploadedFiles() files: UploadedFile[] | undefined,
    @Req() req: Request,
    @Res() res: Response,
  ): Promise<void> {
    const form = await this.forms.loadPublic(token);
    const language = pickLanguage(body?.lang ?? req.query.lang, req.get('accept-language'), form?.defaultLanguage);
    if (!form) return notFound(res, language, token);
    const t = stringsFor(language);
    const answers = answersOf(body);
    const result = await this.forms.submit(form, answers, files ?? [], { ip: req.ip ?? null, userAgent: req.get('user-agent') ?? null });
    switch (result.kind) {
      case 'ok':
        return sendHtml(
          res,
          201,
          renderMessagePage({
            lang: language,
            brand: form.brand,
            title: t.thanksTitle,
            body: form.config.thankYouMessage ?? t.thanksBody,
            basePath: `/f/${token}`,
            link: { href: `/f/${encodeURIComponent(token)}?lang=${language}`, label: t.another },
          }),
        );
      case 'closed':
        return sendHtml(res, 403, messagePage(form, language, token, t.closedTitle, t.closedBody));
      case 'sign_in_required':
        return sendHtml(res, 403, messagePage(form, language, token, t.signInTitle, t.signInBody.replace('{org}', form.orgName)));
      case 'rate_limited':
        res.setHeader('Retry-After', String(result.retryAfter));
        return sendHtml(res, 429, messagePage(form, language, token, t.rateLimitedTitle, t.rateLimitedBody));
      case 'timing':
        return sendHtml(res, 400, this.formPage(form, language, token, answers, {}, result.verdict === 'too_fast' ? t.tooFast : t.expired));
      case 'invalid': {
        const errors = Object.fromEntries(
          Object.entries(result.errors).map(([k, v]) => [k, v.startsWith('max:') ? t.fileTooLarge.replace('{mb}', v.slice(4)) : v]),
        );
        return sendHtml(res, 400, this.formPage(form, language, token, answers, errors, t.fixErrors));
      }
      case 'failed':
        return sendHtml(res, 400, this.formPage(form, language, token, answers, {}, t.failed));
    }
  }

  @Get('public/forms/:token')
  @ApiOperation({ summary: 'Public form definition (questions, options, timing token) — no authentication' })
  async definition(@Param('token') token: string, @Res() res: Response): Promise<void> {
    const form = await this.forms.loadPublic(token);
    if (!form) {
      res.status(404).json({ statusCode: 404, code: 'form_not_found', message: 'Form not found' });
      return;
    }
    res.json(this.forms.publicDefinition(form));
  }

  @Post('public/forms/:token/submissions')
  @ApiOperation({ summary: 'Submit a public form as JSON: { answers: { <field>: value }, _t, website? }' })
  async submitJson(@Param('token') token: string, @Body() body: Record<string, unknown>, @Req() req: Request, @Res() res: Response): Promise<void> {
    const form = await this.forms.loadPublic(token);
    if (!form) {
      res.status(404).json({ statusCode: 404, code: 'form_not_found', message: 'Form not found' });
      return;
    }
    const result = await this.forms.submit(form, answersOf(body), [], { ip: req.ip ?? null, userAgent: req.get('user-agent') ?? null });
    sendJson(res, form, result);
  }

  private accepting(form: PublicForm): boolean {
    return form.row.isOpen && (!form.row.closesAt || form.row.closesAt.getTime() > Date.now());
  }

  private formPage(
    form: PublicForm,
    lang: PageLanguage,
    token: string,
    answers?: Record<string, RawAnswer>,
    errors?: Record<string, string>,
    banner?: string,
  ): string {
    return renderFormPage({
      lang,
      brand: form.brand,
      title: form.title,
      config: form.config,
      columns: form.columns,
      action: `/f/${token}`,
      timingToken: this.forms.timingToken(form),
      answers,
      errors,
      banner,
    });
  }
}

/** Answers from a body: `{answers: {...}, _t, website}` (JSON) or flat fields (HTML form). */
function answersOf(body: Record<string, unknown> | undefined): Record<string, RawAnswer> {
  const b = body ?? {};
  const nested = b.answers && typeof b.answers === 'object' && !Array.isArray(b.answers) ? (b.answers as Record<string, RawAnswer>) : null;
  const out: Record<string, RawAnswer> = nested ? { ...nested } : { ...(b as Record<string, RawAnswer>) };
  for (const key of ['_t', 'website']) if (b[key] !== undefined) out[key] = b[key] as RawAnswer;
  return out;
}

function sendHtml(res: Response, status: number, html: string): void {
  res.status(status).setHeader('Cache-Control', 'no-store').type('html').send(html);
}

function messagePage(form: PublicForm, lang: PageLanguage, token: string, title: string, body: string): string {
  return renderMessagePage({ lang, brand: form.brand, title, body, basePath: `/f/${token}` });
}

function notFound(res: Response, lang: PageLanguage, token: string): void {
  const t = stringsFor(lang);
  sendHtml(
    res,
    404,
    renderMessagePage({ lang, brand: { name: 'Dayflow', logoUrl: null, primaryColor: null }, title: t.notFoundTitle, body: t.notFoundBody, basePath: `/f/${escapeHtml(token)}` }),
  );
}

function sendJson(res: Response, form: PublicForm, result: SubmitResult): void {
  switch (result.kind) {
    case 'ok':
      res.status(201).json({ ok: true, message: form.config.thankYouMessage });
      return;
    case 'closed':
      res.status(403).json({ statusCode: 403, code: 'form_closed', message: 'This form is not accepting responses' });
      return;
    case 'sign_in_required':
      res.status(403).json({ statusCode: 403, code: 'sign_in_required', message: 'This form is for signed-in members of the organisation' });
      return;
    case 'rate_limited':
      res.setHeader('Retry-After', String(result.retryAfter));
      res.status(429).json({ statusCode: 429, code: 'rate_limited', message: 'Too many submissions', retryAfter: result.retryAfter });
      return;
    case 'timing':
      res.status(400).json({ statusCode: 400, code: `form_${result.verdict}`, message: 'Reload the form and submit again' });
      return;
    case 'invalid':
      res.status(400).json({ statusCode: 400, code: 'invalid_answers', message: 'Some answers are invalid', errors: result.errors });
      return;
    case 'failed':
      res.status(400).json({ statusCode: 400, code: 'submission_failed', message: result.message });
      return;
  }
}
