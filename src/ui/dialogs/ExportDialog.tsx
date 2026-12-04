import { useEffect, useMemo, useRef, useState } from 'react';
import { sanitizeFilename, type QualityIssue } from '../../core/validation';
import { computeExportPixelSize, renderPageForExport, renderPageToDataUrl } from '../../engine/exportImage';
import { exportProjectToPdf } from '../../engine/exportPdf';
import { printProject } from '../../engine/print';
import { runProjectPreflight } from '../../engine/preflight';
import { ensureFontsLoaded } from '../../fonts/registry';
import { downloadBlob, PROJECT_FILE_EXTENSION, PROJECT_MIME_TYPE, saveBlobWithPicker, serializeProject } from '../../storage/projectFile';
import { saveProjectImmediately, useEditorStore } from '../../state/editorStore';
import { IconCheck, IconExport, IconPrint, IconWarning } from '../components/Icons';
import { Modal } from '../components/Modal';

type ExportFormat = 'png' | 'jpeg' | 'pdf' | 'project';
type PageScope = 'current' | 'all';

const DPI_PRESETS = [96, 150, 200, 300, 400, 600];

export function ExportDialog({ open, onClose, initialTab = 'image' }: { open: boolean; onClose: () => void; initialTab?: 'image' | 'preflight' }) {
  const project = useEditorStore((s) => s.project);
  const currentPageId = useEditorStore((s) => s.currentPageId);
  const settings = useEditorStore((s) => s.settings);
  const showToast = useEditorStore((s) => s.showToast);

  const [format, setFormat] = useState<ExportFormat>('png');
  const [scope, setScope] = useState<PageScope>('current');
  const [dpi, setDpi] = useState(settings.defaultDpi || 300);
  const [jpegQuality, setJpegQuality] = useState(0.94);
  const [losslessPdf, setLosslessPdf] = useState(false);
  const [previewPageId, setPreviewPageId] = useState<string | null>(currentPageId);
  const [previewUrl, setPreviewUrl] = useState('');
  const [previewDims, setPreviewDims] = useState<{ widthPx: number; heightPx: number } | null>(null);
  const [previewLoading, setPreviewLoading] = useState(false);
  const [exporting, setExporting] = useState(false);
  const [progress, setProgress] = useState('');
  const [tab, setTab] = useState<'image' | 'preflight'>(initialTab);
  const previewSeq = useRef(0);

  useEffect(() => {
    if (open) {
      setTab(initialTab);
      setPreviewPageId(currentPageId ?? project?.pages[0]?.id ?? null);
      setDpi(settings.defaultDpi || 300);
    }
  }, [open, initialTab, currentPageId, project?.pages, settings.defaultDpi]);

  const targetPages = useMemo(() => {
    if (!project) return [];
    return scope === 'all' ? project.pages : project.pages.filter((p) => p.id === (previewPageId ?? currentPageId));
  }, [project, scope, previewPageId, currentPageId]);

  const targetIds = useMemo(() => new Set(targetPages.map((p) => p.id)), [targetPages]);
  const issues: QualityIssue[] = useMemo(
    () => (open && project ? runProjectPreflight(project, dpi, targetIds) : []),
    [open, project, dpi, targetIds],
  );
  const errors = issues.filter((i) => i.severity === 'error');
  const warnings = issues.filter((i) => i.severity === 'warning');

  const previewPage = project?.pages.find((p) => p.id === previewPageId) ?? project?.pages[0];

  const sizeCheck = useMemo(() => {
    if (!previewPage || format === 'project') return { ok: true as const, text: '' };
    try {
      const { widthPx, heightPx } = computeExportPixelSize(previewPage, dpi);
      return { ok: true as const, text: `${widthPx} × ${heightPx} بكسل (${(widthPx * heightPx / 1e6).toFixed(1)} ميغابكسل)` };
    } catch (err) {
      return { ok: false as const, text: err instanceof Error ? err.message : 'أبعاد غير صالحة' };
    }
  }, [previewPage, dpi, format]);

  // Debounced live preview via the exact shared export renderer (capped at 120 DPI for UI responsiveness)
  useEffect(() => {
    if (!open || !project || !previewPage) return;
    const seq = ++previewSeq.current;
    setPreviewLoading(true);
    const timer = setTimeout(() => {
      void (async () => {
        try {
          await ensureFontsLoaded();
          const pDpi = format === 'project' ? 72 : Math.min(120, dpi);
          const res = await renderPageToDataUrl(project, previewPage, pDpi, format === 'jpeg' ? 'jpeg' : 'png', jpegQuality);
          if (seq !== previewSeq.current) return;
          setPreviewUrl(res.dataUrl);
          setPreviewDims({ widthPx: res.widthPx, heightPx: res.heightPx });
        } catch (err) {
          if (seq === previewSeq.current) showToast(err instanceof Error ? err.message : 'تعذر توليد المعاينة', 'error');
        } finally {
          if (seq === previewSeq.current) setPreviewLoading(false);
        }
      })();
    }, 180);
    return () => clearTimeout(timer);
  }, [open, project, previewPage, dpi, format, jpegQuality, showToast]);

  if (!project) return null;

  const jumpToIssue = (issue: QualityIssue) => {
    const store = useEditorStore.getState();
    store.setCurrentPage(issue.pageId);
    if (issue.elementId) store.setSelection([issue.elementId]);
    onClose();
  };

  const runExport = async () => {
    if (!sizeCheck.ok) {
      showToast(sizeCheck.text, 'error');
      return;
    }
    setExporting(true);
    setProgress('جارٍ تحميل الخطوط والأصول...');
    try {
      await ensureFontsLoaded();
      await saveProjectImmediately('checkpoint');
      const base = sanitizeFilename(project.name, 'official-letter');

      if (format === 'project') {
        const json = serializeProject(project);
        const blob = new Blob([json], { type: PROJECT_MIME_TYPE });
        const res = await saveBlobWithPicker(blob, `${base}${PROJECT_FILE_EXTENSION}`, PROJECT_MIME_TYPE, PROJECT_FILE_EXTENSION);
        if (res === 'saved') showToast('تم حفظ ملف المشروع القابل لإعادة التحرير (.iqdoc)', 'success');
      } else if (format === 'pdf') {
        const ids = scope === 'all' ? undefined : targetPages.map((p) => p.id);
        const blob = await exportProjectToPdf(project, {
          dpi,
          lossless: losslessPdf,
          jpegQuality,
          pageIds: ids,
          onProgress: (done, total) => setProgress(`تجهيز PDF: صفحة ${done} من ${total}...`),
        });
        const res = await saveBlobWithPicker(blob, `${base}.pdf`, 'application/pdf', '.pdf');
        if (res === 'saved') showToast(`تم تصدير PDF (${targetPages.length} صفحة، ${dpi} DPI)`, 'success');
      } else {
        const mime = format === 'png' ? 'image/png' : 'image/jpeg';
        const ext = format === 'png' ? '.png' : '.jpg';
        for (let i = 0; i < targetPages.length; i++) {
          const pg = targetPages[i];
          setProgress(`تصدير ${format.toUpperCase()}: صفحة ${i + 1} من ${targetPages.length} بدقة ${dpi} DPI...`);
          const { blob } = await renderPageForExport(project, pg, { dpi, format, jpegQuality });
          const suffix = targetPages.length > 1 ? `_page_${String(i + 1).padStart(2, '0')}` : '';
          if (targetPages.length > 1) {
            // Multi-image export uses direct downloads to avoid repeated save-picker prompts being blocked
            downloadBlob(blob, `${base}${suffix}${ext}`);
            await new Promise((r) => setTimeout(r, 220));
          } else {
            const res = await saveBlobWithPicker(blob, `${base}${ext}`, mime, ext);
            if (res === 'cancelled') break;
          }
        }
        showToast(`تم تصدير ${targetPages.length} صفحة بصيغة ${format.toUpperCase()} بدقة ${dpi} DPI`, 'success');
      }
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'حدث خطأ أثناء التصدير', 'error');
    } finally {
      setExporting(false);
      setProgress('');
    }
  };

  const runPrint = async () => {
    setExporting(true);
    setProgress('تحضير صفحات الطباعة بدقة 300 DPI بالحجم الفعلي 1:1...');
    try {
      await ensureFontsLoaded();
      await printProject(project, scope === 'all' ? undefined : targetPages.map((p) => p.id), 300);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'تعذر فتح الطباعة', 'error');
    } finally {
      setExporting(false);
      setProgress('');
    }
  };

  return (
    <Modal
      open={open}
      onClose={onClose}
      title="المعاينة قبل الحفظ والفحص المسبق والتصدير"
      wide
      footer={
        <>
          <button className="btn" onClick={onClose} disabled={exporting}>إغلاق</button>
          <button className="btn" onClick={() => void runPrint()} disabled={exporting}>
            <IconPrint size={16} /> طباعة بالحجم الفعلي
          </button>
          <button
            className="btn btn-primary"
            onClick={() => void runExport()}
            disabled={exporting || !sizeCheck.ok}
            title={errors.length ? 'توجد أخطاء جودة (مثل نص مقتطع) — يُنصح بمعالجتها قبل التصدير' : undefined}
          >
            <IconExport size={16} />
            {exporting ? 'جارٍ التصدير...' : format === 'project' ? 'حفظ ملف المشروع' : `تصدير ${format.toUpperCase()}`}
          </button>
        </>
      }
    >
      <div className="chip-row" style={{ padding: '0 0 14px' }}>
        <button className={`chip ${tab === 'image' ? 'active' : ''}`} onClick={() => setTab('image')}>إعدادات الإخراج والمعاينة</button>
        <button className={`chip ${tab === 'preflight' ? 'active' : ''}`} onClick={() => setTab('preflight')}>
          الفحص المسبق للجودة
          {errors.length > 0 ? ` (${errors.length} خطأ)` : warnings.length > 0 ? ` (${warnings.length} تنبيه)` : ' ✓'}
        </button>
      </div>

      <div className="export-layout">
        <div>
          <label className="field">
            <span>صيغة الإخراج</span>
            <select value={format} onChange={(e) => setFormat(e.target.value as ExportFormat)}>
              <option value="png">PNG — صورة عالية الدقة بلا فقدان</option>
              <option value="jpeg">JPEG — صورة مضغوطة بجودة قابلة للضبط</option>
              <option value="pdf">PDF — مستند متعدد الصفحات بمقاسات مم الفعلية</option>
              <option value="project">IQDOC — مشروع قابل لإعادة الفتح والتحرير</option>
            </select>
          </label>

          <label className="field">
            <span>نطاق الصفحات</span>
            <select value={scope} onChange={(e) => setScope(e.target.value as PageScope)} disabled={format === 'project'}>
              <option value="current">الصفحة المعاَينة فقط</option>
              <option value="all">جميع صفحات المستند ({project.pages.length})</option>
            </select>
          </label>

          {format !== 'project' && (
            <>
              <label className="field">
                <span>دقة الإخراج (DPI)</span>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: 4 }}>
                  {DPI_PRESETS.map((d) => (
                    <button key={d} className={`chip ${dpi === d ? 'active' : ''}`} onClick={() => setDpi(d)}>{d}</button>
                  ))}
                  <input
                    type="number"
                    min={36}
                    max={900}
                    step={1}
                    value={dpi}
                    onChange={(e) => setDpi(Math.max(36, Math.min(900, Number(e.target.value) || 300)))}
                    style={{ width: 82, minHeight: 28 }}
                    title="دقة مخصصة (36–900 DPI)"
                  />
                </div>
              </label>

              {(format === 'jpeg' || (format === 'pdf' && !losslessPdf)) && (
                <label className="field">
                  <span>جودة الضغط ({Math.round(jpegQuality * 100)}%)</span>
                  <input type="range" min={0.5} max={1} step={0.01} value={jpegQuality} onChange={(e) => setJpegQuality(Number(e.target.value))} />
                </label>
              )}
              {format === 'pdf' && (
                <label className="inline-field" style={{ marginBottom: 10 }}>
                  <input type="checkbox" checked={losslessPdf} onChange={(e) => setLosslessPdf(e.target.checked)} />
                  <span>تضمين صفحات PNG بلا فقدان داخل PDF (حجم ملف أكبر)</span>
                </label>
              )}

              <div className="panel-card" style={{ padding: 10, fontSize: 12, lineHeight: 1.7, marginBottom: 12 }}>
                <div style={{ display: 'flex', justifyContent: 'space-between' }}>
                  <span style={{ color: 'var(--text-muted)' }}>مقاس الصفحة:</span>
                  <b dir="ltr">{previewPage ? `${previewPage.size.widthMm.toFixed(1)} × ${previewPage.size.heightMm.toFixed(1)} مم` : ''}</b>
                </div>
                <div style={{ display: 'flex', justifyContent: 'space-between', gap: 8 }}>
                  <span style={{ color: 'var(--text-muted)' }}>أبعاد الإخراج:</span>
                  <b dir="ltr" style={{ color: sizeCheck.ok ? 'var(--text)' : 'var(--danger)', textAlign: 'left' }}>{sizeCheck.text}</b>
                </div>
                {scope === 'all' && (format === 'png' || format === 'jpeg') && (
                  <div style={{ color: 'var(--text-muted)', fontSize: 11.5 }}>سيتم تنزيل ملف مستقل لكل صفحة مرقماً بالتسلسل.</div>
                )}
              </div>
            </>
          )}

          {progress && (
            <div style={{ padding: '8px 10px', borderRadius: 8, background: 'var(--accent-soft)', fontSize: 12, marginBottom: 10 }}>
              {progress}
            </div>
          )}

          <h4 style={{ margin: '8px 0', fontSize: 13, display: 'flex', alignItems: 'center', gap: 6 }}>
            {errors.length > 0 ? <IconWarning size={16} style={{ color: 'var(--danger)' }} /> : <IconCheck size={16} style={{ color: 'var(--success)' }} />}
            نتيجة الفحص المسبق ({errors.length} خطأ · {warnings.length} تنبيه)
          </h4>
          <div className="issue-list">
            {issues.length === 0 && (
              <div className="issue-item" style={{ borderColor: 'rgba(34,197,94,0.4)' }}>
                لا توجد ملاحظات على النطاق المحدد: جميع العناصر داخل حدود الصفحة، ولا يوجد نص مقتطع، ودقة الصور مناسبة.
              </div>
            )}
            {issues.map((issue) => (
              <button
                key={issue.id}
                className={`issue-item ${issue.severity}`}
                style={{ textAlign: 'right', cursor: 'pointer', color: 'var(--text)' }}
                onClick={() => jumpToIssue(issue)}
                title="انقر للانتقال إلى العنصر على الصفحة"
              >
                <div>{issue.message}</div>
                {issue.details && <small>{issue.details}</small>}
              </button>
            ))}
          </div>
        </div>

        <div>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 8, gap: 8, flexWrap: 'wrap' }}>
            <span style={{ fontSize: 12, color: 'var(--text-muted)' }}>
              {previewLoading ? 'جارٍ تحديث المعاينة...' : `معاينة مطابقة لمحرك التصدير (${previewDims?.widthPx ?? 0}×${previewDims?.heightPx ?? 0} بكسل للعرض)`}
            </span>
            <select value={previewPage?.id ?? ''} onChange={(e) => setPreviewPageId(e.target.value)} style={{ width: 'auto', minHeight: 28, fontSize: 12 }}>
              {project.pages.map((p, i) => (
                <option key={p.id} value={p.id}>صفحة {i + 1} — {p.name}</option>
              ))}
            </select>
          </div>
          <div className="export-preview">
            {previewUrl ? <img src={previewUrl} alt="معاينة الصفحة قبل التصدير" /> : <span>جارٍ توليد المعاينة...</span>}
          </div>
          <p style={{ fontSize: 11.5, color: 'var(--text-muted)', lineHeight: 1.6, marginTop: 8 }}>
            المعاينة أعلاه ناتجة عن نفس محرك الرسم المستقل (`renderer.ts`) المستخدم في التصدير الفعلي — وليست لقطة شاشة للواجهة.
            عند التصدير يُعاد الرسم من بيانات المستند مباشرة بدقة {dpi} DPI دون أي تأثير لنسبة التكبير الحالية.
          </p>
        </div>
      </div>
    </Modal>
  );
}
