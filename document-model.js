export const IMAGE_FILES = ['IMG_20261204_141835_912.jpg','IMG_20261204_141836_194.jpg','IMG_20261204_141836_299.jpg','IMG_20261204_141836_414.jpg','IMG_20261204_141836_484.jpg','IMG_20261204_141836_656.jpg','IMG_20261204_141850_150.jpg','IMG_20261204_141850_271.jpg','IMG_20261204_141850_311.jpg','IMG_20261204_141850_428.jpg','IMG_20261204_141850_471.jpg','IMG_20261204_141850_497.jpg','IMG_20261204_141850_739.jpg','IMG_20261204_141850_930.jpg','IMG_20261204_141850_956.jpg','IMG_20261204_141851_060.jpg','IMG_20261204_141855_628.jpg','IMG_20261204_141856_128.jpg','IMG_20261204_141856_186.jpg','IMG_20261204_141856_226.jpg','IMG_20261204_141856_245.jpg','IMG_20261204_141856_355.jpg','IMG_20261204_141856_380.jpg'];
export const DUPLICATES = new Set(['IMG_20261204_141836_484.jpg','IMG_20261204_141836_656.jpg','IMG_20261204_141856_380.jpg']);
const NAMES = ['مديرية التربية · كتاب رسمي','مجلس النواب · مراسلة','أمر إداري · كتاب محافظة','التربية · أمر إداري','مجلس النواب · مراسلة','أمر إداري · وزارة التربية','محافظة البصرة · كتاب إداري','أمر إداري · محافظة ميسان','كتاب محافظة · تعليم','وزارة المالية · كتاب رسمي','وزارة التربية · تعميم','نموذج رسمي · وزارة التربية','محافظة ميسان · كتاب رسمي','نموذج مقتطف','مديرية التربية · كتاب رسمي','كتاب رسمي · مديرية تعليم','أمر إداري · وزارة التربية','نموذج استمارة تعليمية','تعميم · مديرية التربية','كتاب رسمي · محافظة','نموذج تربية · كشف','نموذج كتاب رسمي','نموذج تربية · كشف'];

export function createPage(background = null) {
  return { width: 595, height: 842, background, items: [] };
}

export function templateName(_file, index) {
  return NAMES[index] || 'نموذج رسمي';
}

export function escapeText(value = '') {
  return String(value).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}
export const esc = escapeText;

export function isValidProject(project) {
  const validImageData = value => typeof value === 'string' &&
    ['data:image/png;base64,', 'data:image/jpeg;base64,', 'data:image/webp;base64,'].some(prefix => value.startsWith(prefix));
  if (!project || project.version !== 1 || !Array.isArray(project.pages) || project.pages.length < 1 || project.pages.length > 100) return false;
  return project.pages.every(page => page && Number.isFinite(page.width) && Number.isFinite(page.height) &&
    page.width >= 100 && page.height >= 100 && page.width <= 10000 && page.height <= 10000 &&
    Array.isArray(page.items) && page.items.length <= 2000 &&
    (!page.background || IMAGE_FILES.includes(page.background) || validImageData(page.background)) &&
    page.items.every(item => item && typeof item.id === 'string' && ['text', 'image'].includes(item.type) &&
      [item.x, item.y, item.w, item.h].every(Number.isFinite) && item.x >= 0 && item.y >= 0 && item.w > 0 && item.h > 0 && item.x + item.w <= page.width && item.y + item.h <= page.height && item.w <= 10000 && item.h <= 10000 &&
      (item.type === 'text' ? typeof item.text === 'string' && item.text.length <= 50000 :
        typeof item.src === 'string' && item.src.length <= 22000000 && validImageData(item.src))));
}
