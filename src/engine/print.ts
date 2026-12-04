import type { DocumentProject } from '../core/types';
import { renderPageToDataUrl } from './exportImage';

const PRINT_ROOT_ID = 'rasmi-print-root';

/**
 * Print via exact-size @page sheets populated from the shared 300-DPI renderer.
 * Never prints the UI; prints only the physical document pages at 1:1 scale.
 */
export function buildPrintStyleText(project: DocumentProject, pageIds?: string[]): { css: string; sizeNames: Map<string, string>; pages: DocumentProject['pages'] } {
  const filter = pageIds ? new Set(pageIds) : null;
  const pages = project.pages.filter((p) => !filter || filter.has(p.id));
  const sizeNames = new Map<string, string>();
  const sizeRules: string[] = [];
  for (const page of pages) {
    const key = `${page.size.widthMm.toFixed(2)}x${page.size.heightMm.toFixed(2)}`;
    if (!sizeNames.has(key)) {
      const name = `rasmi_size_${sizeNames.size}`;
      sizeNames.set(key, name);
      sizeRules.push(`
      @page ${name} { size: ${page.size.widthMm}mm ${page.size.heightMm}mm; margin: 0; }
      #${PRINT_ROOT_ID} .print-sheet.${name} { page: ${name}; width: ${page.size.widthMm}mm; height: ${page.size.heightMm}mm; }`);
    }
  }
  const css = `
    @media print {
      ${sizeRules.join('\n')}
      html, body { margin: 0 !important; padding: 0 !important; background: #fff !important; }
      #root { display: none !important; }
      #${PRINT_ROOT_ID} { display: block !important; }
      #${PRINT_ROOT_ID} .print-sheet {
        break-after: page;
        page-break-after: always;
        overflow: hidden;
        display: flex;
      }
      #${PRINT_ROOT_ID} .print-sheet:last-child { break-after: auto; page-break-after: auto; }
      #${PRINT_ROOT_ID} img { width: 100%; height: 100%; display: block; object-fit: fill; }
    }
  `;
  return { css, sizeNames, pages };
}

export async function printProject(project: DocumentProject, pageIds?: string[], dpi = 300): Promise<void> {
  const { css, sizeNames, pages } = buildPrintStyleText(project, pageIds);
  if (!pages.length) return;

  document.getElementById(PRINT_ROOT_ID)?.remove();
  const root = document.createElement('div');
  root.id = PRINT_ROOT_ID;
  const style = document.createElement('style');
  style.textContent = css;
  root.style.display = 'none';
  root.appendChild(style);

  for (const page of pages) {
    const { dataUrl } = await renderPageToDataUrl(project, page, dpi, 'png');
    const sheet = document.createElement('div');
    const sizeKey = `${page.size.widthMm.toFixed(2)}x${page.size.heightMm.toFixed(2)}`;
    sheet.className = `print-sheet ${sizeNames.get(sizeKey)}`;
    const img = document.createElement('img');
    img.src = dataUrl;
    img.alt = page.name;
    sheet.appendChild(img);
    root.appendChild(sheet);
  }
  document.body.appendChild(root);

  await new Promise<void>((resolve) => {
    const cleanup = () => {
      window.removeEventListener('afterprint', onAfter);
      setTimeout(() => {
        root.remove();
        resolve();
      }, 500);
    };
    const onAfter = () => cleanup();
    window.addEventListener('afterprint', onAfter);
    setTimeout(() => {
      window.print();
      // Fallback cleanup for browsers that don't fire afterprint reliably
      setTimeout(cleanup, 60_000);
    }, 80);
  });
}
