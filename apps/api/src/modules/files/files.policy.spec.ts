import { describe, expect, it } from 'vitest';
import {
  contentDisposition,
  downloadHeaders,
  MAX_UPLOAD_BYTES,
  normalizeMime,
  planServing,
  verifyDirectUpload,
} from './files.policy';

describe('planServing', () => {
  it('renders allowlisted raster images inline with their own type', () => {
    expect(planServing('image/png')).toEqual({ contentType: 'image/png', disposition: 'inline' });
    expect(planServing('image/jpeg')).toEqual({ contentType: 'image/jpeg', disposition: 'inline' });
    expect(planServing('IMAGE/PNG')).toEqual({ contentType: 'image/png', disposition: 'inline' });
    expect(planServing('image/png; charset=binary')).toEqual({ contentType: 'image/png', disposition: 'inline' });
  });

  it('forces active content to download as an opaque attachment', () => {
    for (const dangerous of ['text/html', 'image/svg+xml', 'application/xhtml+xml', 'text/javascript']) {
      expect(planServing(dangerous)).toEqual({ contentType: 'application/octet-stream', disposition: 'attachment' });
    }
  });

  it('treats unknown, empty, and malformed types as attachments', () => {
    expect(planServing('application/pdf').disposition).toBe('attachment');
    expect(planServing('').disposition).toBe('attachment');
    expect(planServing('not-a-mime').disposition).toBe('attachment');
  });
});

describe('normalizeMime', () => {
  it('lowercases and strips parameters', () => {
    expect(normalizeMime('Image/PNG; charset=utf-8')).toBe('image/png');
    expect(normalizeMime(undefined)).toBe('');
    expect(normalizeMime(null)).toBe('');
  });
});

describe('downloadHeaders', () => {
  it('keeps allowlisted images inline and percent-encodes the file name', () => {
    expect(downloadHeaders('image/png', 'my "photo".png')).toEqual({
      contentType: 'image/png',
      contentDisposition: 'inline; filename="my%20%22photo%22.png"',
      cacheControl: 'private, max-age=3600',
    });
  });

  it('forces everything else to an opaque attachment, whatever the stored type claims', () => {
    const headers = downloadHeaders('text/html', 'x.html');
    expect(headers.contentType).toBe('application/octet-stream');
    expect(headers.contentDisposition).toBe('attachment; filename="x.html"');
  });

  it('cannot be broken out of with CRLF in the name', () => {
    expect(contentDisposition({ contentType: 'x', disposition: 'attachment' }, 'a\r\nSet-Cookie: x')).not.toMatch(/[\r\n]/);
  });
});

describe('verifyDirectUpload', () => {
  const declared = { sizeBytes: 1024, mimeType: 'application/pdf' };

  it('accepts an object matching the declaration', () => {
    expect(verifyDirectUpload(declared, { sizeBytes: 1024, contentType: 'application/pdf' })).toBeNull();
    expect(verifyDirectUpload(declared, { sizeBytes: 1024, contentType: 'Application/PDF; charset=binary' })).toBeNull();
    // Stores that keep no type (local disk) are judged on size alone.
    expect(verifyDirectUpload(declared, { sizeBytes: 1024, contentType: null })).toBeNull();
  });

  it('rejects a missing, empty, oversized, resized or retyped object', () => {
    const big = MAX_UPLOAD_BYTES + 1;
    expect(verifyDirectUpload(declared, null)).toMatch(/not found/);
    expect(verifyDirectUpload(declared, { sizeBytes: 0, contentType: 'application/pdf' })).toMatch(/empty/);
    expect(verifyDirectUpload({ ...declared, sizeBytes: big }, { sizeBytes: big, contentType: 'application/pdf' })).toMatch(/15MB/);
    expect(verifyDirectUpload(declared, { sizeBytes: 4096, contentType: 'application/pdf' })).toMatch(/size/);
    expect(verifyDirectUpload(declared, { sizeBytes: 1024, contentType: 'text/html' })).toMatch(/content type/);
  });
});
