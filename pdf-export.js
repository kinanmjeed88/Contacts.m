const encoder = new TextEncoder();
const ascii = value => encoder.encode(value);

export function buildImagePdf(pages) {
  if (!Array.isArray(pages) || pages.length < 1 || pages.length > 100) throw new Error('عدد صفحات PDF غير صالح');
  const parts = [];
  let offset = 0;
  const append = bytes => { parts.push(bytes); offset += bytes.length; };
  const offsets = [0];
  const object = (id, body) => { offsets[id] = offset; append(ascii(`${id} 0 obj\n`)); append(body); append(ascii('\nendobj\n')); };
  append(ascii('%PDF-1.4\n'));
  object(1, ascii('<< /Type /Catalog /Pages 2 0 R >>'));
  const pageIds = pages.map((_, index) => `${3 + index * 3} 0 R`).join(' ');
  object(2, ascii(`<< /Type /Pages /Kids [${pageIds}] /Count ${pages.length} >>`));

  pages.forEach((page, index) => {
    const pageId = 3 + index * 3, imageId = pageId + 1, contentId = pageId + 2;
    const pageWidth = page.pageWidth / page.pageHeight * 842;
    const pageHeight = 842;
    const content = ascii(`q\n${pageWidth} 0 0 ${pageHeight} 0 0 cm\n/Im0 Do\nQ\n`);
    object(pageId, ascii(`<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pageWidth} ${pageHeight}] /Resources << /XObject << /Im0 ${imageId} 0 R >> >> /Contents ${contentId} 0 R >>`));
    offsets[imageId] = offset;
    append(ascii(`${imageId} 0 obj\n<< /Type /XObject /Subtype /Image /Width ${page.width} /Height ${page.height} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length ${page.jpeg.length} >>\nstream\n`));
    append(page.jpeg);
    append(ascii('\nendstream\nendobj\n'));
    object(contentId, concat([ascii(`<< /Length ${content.length} >>\nstream\n`), content, ascii('endstream') ]));
  });
  const xrefOffset = offset;
  append(ascii(`xref\n0 ${offsets.length}\n0000000000 65535 f \n`));
  for (let id = 1; id < offsets.length; id++) append(ascii(`${String(offsets[id]).padStart(10, '0')} 00000 n \n`));
  append(ascii(`trailer\n<< /Size ${offsets.length} /Root 1 0 R >>\nstartxref\n${xrefOffset}\n%%EOF`));
  return concat(parts);
}

function concat(parts) {
  const total = parts.reduce((sum, part) => sum + part.length, 0);
  const result = new Uint8Array(total);
  let offset = 0;
  for (const part of parts) { result.set(part, offset); offset += part.length; }
  return result;
}
