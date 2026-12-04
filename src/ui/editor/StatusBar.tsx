import { useEffect, useState } from 'react';
import { getSelectionBounds } from '../../core/commands';
import { runProjectPreflight } from '../../engine/preflight';
import { getStorage } from '../../storage/db';
import { useEditorStore } from '../../state/editorStore';
import { IconCheck, IconWarning } from '../components/Icons';

export function StatusBar({ onOpenPreflight }: { onOpenPreflight: () => void }) {
  const project = useEditorStore((s) => s.project);
  const currentPageId = useEditorStore((s) => s.currentPageId);
  const selectedIds = useEditorStore((s) => s.selectedIds);
  const viewport = useEditorStore((s) => s.viewport);
  const saveState = useEditorStore((s) => s.saveState);
  const lastSavedAt = useEditorStore((s) => s.lastSavedAt);
  const saveError = useEditorStore((s) => s.saveError);
  const [issueCounts, setIssueCounts] = useState({ errors: 0, warnings: 0 });

  useEffect(() => {
    if (!project) return;
    const t = setTimeout(() => {
      const issues = runProjectPreflight(project, 300);
      setIssueCounts({
        errors: issues.filter((i) => i.severity === 'error').length,
        warnings: issues.filter((i) => i.severity === 'warning').length,
      });
    }, 450);
    return () => clearTimeout(t);
  }, [project]);

  if (!project) return null;
  const page = project.pages.find((p) => p.id === currentPageId) ?? project.pages[0];
  const pageIndex = project.pages.findIndex((p) => p.id === page.id) + 1;
  const bounds = getSelectionBounds(page, selectedIds);
  const persistent = getStorage().isPersistent;

  const saveLabel =
    saveState === 'saving'
      ? 'جارٍ الحفظ التلقائي...'
      : saveState === 'error'
        ? `تعذر الحفظ: ${saveError ?? 'خطأ تخزين'}`
        : lastSavedAt
          ? `محفوظ ${new Intl.DateTimeFormat('ar-IQ', { hour: '2-digit', minute: '2-digit', second: '2-digit' }).format(new Date(lastSavedAt))}`
          : persistent
            ? 'جاهز للحفظ التلقائي'
            : 'وضع ذاكرة مؤقتة — صدّر .iqdoc';

  return (
    <footer className="statusbar">
      <div className="status-group">
        <span title={saveLabel}>
          <span className={`status-dot ${saveState}`} />
          {saveLabel}
        </span>
        <span>
          صفحة {pageIndex} من {project.pages.length}
        </span>
        <span dir="ltr">
          {page.size.preset} · {Math.round(page.size.widthMm * 10) / 10} × {Math.round(page.size.heightMm * 10) / 10} mm
        </span>
      </div>

      <div className="status-group">
        {selectedIds.length > 0 && bounds && (
          <span>
            محدد: {selectedIds.length} ·{' '}
            <span dir="ltr">
              {bounds.width.toFixed(1)} × {bounds.height.toFixed(1)} mm @ ({bounds.x.toFixed(1)}, {bounds.y.toFixed(1)})
            </span>
          </span>
        )}
        <span>الوحدة: مم / pt (فعلي 1:1)</span>
        <span dir="ltr">Zoom: {Math.round(viewport.zoom * 100)}%</span>
        <button
          className={`status-btn ${issueCounts.errors ? 'has-error' : issueCounts.warnings ? 'has-warn' : ''}`}
          onClick={onOpenPreflight}
          title="فتح الفحص المسبق للجودة والمعاينة قبل التصدير"
        >
          {issueCounts.errors || issueCounts.warnings ? <IconWarning size={13} /> : <IconCheck size={13} />}
          {issueCounts.errors
            ? `${issueCounts.errors} خطأ جودة · ${issueCounts.warnings} تنبيه`
            : issueCounts.warnings
              ? `${issueCounts.warnings} تنبيه جودة`
              : 'فحص الجودة سليم'}
        </button>
      </div>
    </footer>
  );
}
