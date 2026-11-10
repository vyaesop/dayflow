/**
 * Serving policy for user-uploaded content.
 *
 * The stored MIME type is client-supplied, so it must never be echoed
 * verbatim for inline rendering — `text/html` (or SVG) served inline would
 * execute scripts on the API origin. Only a small allowlist of raster image
 * types renders inline; everything else downloads as an opaque attachment.
 *
 * The same plan applies whichever storage driver holds the bytes: the local
 * driver writes these headers itself, the S3 driver bakes them into the
 * presigned URL as response-header overrides.
 */
export const INLINE_IMAGE_TYPES = new Set([
  'image/png',
  'image/jpeg',
  'image/gif',
  'image/webp',
  'image/bmp',
]);

export const MAX_UPLOAD_BYTES = 15 * 1024 * 1024; // 15MB

/** Content is immutable per file id, so clients may cache it; `private` keeps shared caches out. */
export const CONTENT_CACHE_CONTROL = 'private, max-age=3600';

export interface ServingPlan {
  contentType: string;
  disposition: 'inline' | 'attachment';
}

export function normalizeMime(mimeType: string | null | undefined): string {
  return (mimeType ?? '').split(';')[0].trim().toLowerCase();
}

export function planServing(mimeType: string): ServingPlan {
  const normalized = normalizeMime(mimeType);
  if (INLINE_IMAGE_TYPES.has(normalized)) {
    return { contentType: normalized, disposition: 'inline' };
  }
  return { contentType: 'application/octet-stream', disposition: 'attachment' };
}

/** `inline|attachment; filename="…"` with the name percent-encoded so quotes or CRLF cannot break the header. */
export function contentDisposition(plan: ServingPlan, fileName: string): string {
  return `${plan.disposition}; filename="${encodeURIComponent(fileName)}"`;
}

/** Every header a download must carry, derived from the stored (untrusted) type and name. */
export function downloadHeaders(
  mimeType: string,
  fileName: string,
): { contentType: string; contentDisposition: string; cacheControl: string } {
  const plan = planServing(mimeType);
  return {
    contentType: plan.contentType,
    contentDisposition: contentDisposition(plan, fileName),
    cacheControl: CONTENT_CACHE_CONTROL,
  };
}

/**
 * Checks what actually landed in the bucket against what the client declared
 * when it asked for a direct-upload URL. Returns a user-facing reason when the
 * upload must be rejected, null when it is acceptable.
 *
 * The declared size is only a claim — the bucket's own record is what counts,
 * so a client cannot ask for a 1KB slot and then PUT 1GB.
 */
export function verifyDirectUpload(
  declared: { sizeBytes: number; mimeType: string },
  stored: { sizeBytes: number; contentType: string | null } | null,
): string | null {
  if (!stored) return 'Upload not found — PUT the file to the upload URL before finalizing';
  if (stored.sizeBytes <= 0) return 'The uploaded file is empty';
  if (stored.sizeBytes > MAX_UPLOAD_BYTES) return 'Files are limited to 15MB';
  if (stored.sizeBytes !== declared.sizeBytes) return 'The uploaded size does not match the declared size';
  if (stored.contentType !== null && normalizeMime(stored.contentType) !== normalizeMime(declared.mimeType)) {
    return 'The uploaded content type does not match the declared type';
  }
  return null;
}
