function loadImage(src) {
  return new Promise((resolve, reject) => {
    const image = new Image();
    image.onload = () => resolve(image);
    image.onerror = () => reject(new Error('تعذر تحميل صورة المستند'));
    image.src = src;
    if (image.decode) image.decode().then(() => resolve(image)).catch(() => {});
  });
}

function wrapText(context, text, width) {
  const lines = [];
  for (const paragraph of String(text || '').split('\n')) {
    let line = '';
    for (const word of paragraph.split(/\s+/)) {
      const candidate = line ? `${line} ${word}` : word;
      if (line && context.measureText(candidate).width > width) {
        lines.push(line);
        line = word;
      } else line = candidate;
    }
    lines.push(line);
  }
  return lines;
}

export async function renderPageCanvas(page, scale = 1) {
  const width = Math.round(page.width * scale), height = Math.round(page.height * scale);
  if (!width || !height || width * height > 40000000) {
    throw new Error('الدقة المختارة تنتج صورة كبيرة جداً؛ قلل الدقة أو حجم الصفحة');
  }
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const context = canvas.getContext('2d');
  if (!context) throw new Error('محرك الرسم غير متاح في هذا المتصفح');
  context.fillStyle = '#fff';
  context.fillRect(0, 0, canvas.width, canvas.height);

  if (page.background) {
    try {
      const background = await loadImage(page.background);
      context.drawImage(background, 0, 0, canvas.width, canvas.height);
    } catch { /* Preserve exportability if a removed reference image cannot load. */ }
  }
  const assets = new Map();
  await Promise.all(page.items.filter(item => item.type === 'image' && !item.hidden).map(async item => {
    try { assets.set(item.id, await loadImage(item.src)); } catch { /* Skip only the unreadable asset. */ }
  }));

  for (const item of page.items) {
    if (item.hidden) continue;
    context.save();
    context.globalAlpha = item.opacity ?? 1;
    context.translate(item.x * scale, item.y * scale);
    context.rotate((item.rotation || 0) * Math.PI / 180);
    if (item.type === 'text') {
      context.fillStyle = item.color || '#111';
      context.textAlign = item.align === 'left' ? 'left' : item.align === 'center' ? 'center' : 'right';
      context.direction = item.direction || 'rtl';
      context.font = `${item.weight || 400} ${item.size * scale}px ${item.font || 'Tahoma, Arial, sans-serif'}`;
      if ('letterSpacing' in context) context.letterSpacing = `${(item.letterSpacing || 0) * scale}px`;
      const lineSpacing = item.lineSpacing || 1.55;
      const width = item.w * scale;
      const lines = wrapText(context, item.text, width);
      context.beginPath();
      context.rect(0, 0, width, item.h * scale);
      context.clip();
      lines.forEach((line, index) => context.fillText(line,
        context.textAlign === 'right' ? width : context.textAlign === 'center' ? width / 2 : 0,
        (item.size * .95 + index * item.size * lineSpacing) * scale, width));
    } else if (assets.has(item.id)) {
      const image = assets.get(item.id);
      const fit = Math.min(item.w * scale / image.naturalWidth, item.h * scale / image.naturalHeight);
      const width = image.naturalWidth * fit, height = image.naturalHeight * fit;
      context.drawImage(image, (item.w * scale - width) / 2, (item.h * scale - height) / 2, width, height);
    }
    context.restore();
  }
  return canvas;
}
