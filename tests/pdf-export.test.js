const test = require('node:test');
const assert = require('node:assert/strict');
const { buildImagePdf } = require('../pdf-export.js');

test('builds a valid multipage PDF with indexed JPEG image streams', () => {
  const bytes = buildImagePdf([
    { width: 20, height: 30, pageWidth: 595, pageHeight: 842, jpeg: new Uint8Array([255,216,255,217]) },
    { width: 30, height: 20, pageWidth: 595, pageHeight: 396, jpeg: new Uint8Array([255,216,255,217]) },
  ]);
  const pdf = Buffer.from(bytes).toString('latin1');
  assert.ok(pdf.startsWith('%PDF-1.4'));
  assert.match(pdf, /\/Count 2/);
  assert.equal((pdf.match(/\/Subtype \/Image/g) || []).length, 2);
  const start = Number(pdf.match(/startxref\n(\d+)/)[1]);
  assert.equal(pdf.slice(start, start + 4), 'xref');
  const xref = pdf.slice(start).split('\n');
  for (const row of xref.slice(3, 10)) {
    if (row.endsWith(' n ')) {
      const offset = Number(row.slice(0, 10));
      assert.match(pdf.slice(offset), /^\d+ 0 obj/);
    }
  }
});

test('rejects empty or excessive page collections', () => {
  assert.throws(() => buildImagePdf([]), /عدد صفحات PDF/);
  assert.throws(() => buildImagePdf(Array(101).fill({})), /عدد صفحات PDF/);
});
