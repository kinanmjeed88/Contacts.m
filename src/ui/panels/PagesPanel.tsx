import { useState } from 'react';
import type { DocumentProject } from '../../core/types';
import { createPageSize, PAGE_PRESETS } from '../../core/units';
import { ConfirmDialog } from '../components/Modal';
import { PageThumbnail } from '../components/PageThumbnail';
import { IconChevronDown, IconCopy, IconPlus, IconTrash } from '../components/Icons';
import { useEditorStore } from '../../state/editorStore';

export function PagesPanel({ project }: { project: DocumentProject }) {
  const currentPageId = useEditorStore((s) => s.currentPageId);
  const setCurrentPage = useEditorStore((s) => s.setCurrentPage);
  const createPage = useEditorStore((s) => s.createPage);
  const clonePage = useEditorStore((s) => s.clonePage);
  const removePage = useEditorStore((s) => s.removePage);
  const reorderPage = useEditorStore((s) => s.reorderPage);
  const [deleteId, setDeleteId] = useState<string | null>(null);
  const [preset, setPreset] = useState<'A4' | 'A5' | 'Letter' | 'Legal'>('A4');

  return (
    <div>
      <div style={{ display: 'flex', gap: 6, marginBottom: 12 }}>
        <select value={preset} onChange={(e) => setPreset(e.target.value as typeof preset)} style={{ flex: 1, minHeight: 30 }}>
          {Object.entries(PAGE_PRESETS).map(([k, v]) => (
            <option key={k} value={k}>
              {k} ({v.widthMm}×{v.heightMm} مم)
            </option>
          ))}
        </select>
        <button className="btn btn-primary btn-sm" onClick={() => createPage(createPageSize(preset))}>
          <IconPlus size={14} /> إضافة
        </button>
      </div>

      {project.pages.map((pg, idx) => {
        const active = pg.id === currentPageId;
        return (
          <div
            key={pg.id}
            className={`page-card ${active ? 'active' : ''}`}
            onClick={() => setCurrentPage(pg.id)}
            draggable
            onDragOver={(e) => e.preventDefault()}
            onDrop={(e) => {
              e.preventDefault();
              const srcId = e.dataTransfer.getData('text/rasmi-page');
              if (srcId && srcId !== pg.id) reorderPage(srcId, idx);
            }}
            onDragStart={(e) => e.dataTransfer.setData('text/rasmi-page', pg.id)}
          >
            <div className="page-mini">
              <PageThumbnail page={pg} assets={project.assets} maxWidthPx={48} />
            </div>
            <div className="page-info">
              <strong>
                {idx + 1}. {pg.name}
              </strong>
              <small>
                {pg.size.preset} · {Math.round(pg.size.widthMm)}×{Math.round(pg.size.heightMm)} مم
              </small>
              <div style={{ display: 'flex', gap: 2, marginTop: 4 }} onClick={(e) => e.stopPropagation()}>
                <button
                  className="icon-btn"
                  style={{ width: 24, height: 24 }}
                  title="تقديم الصفحة"
                  disabled={idx === 0}
                  onClick={() => reorderPage(pg.id, idx - 1)}
                >
                  <IconChevronDown size={13} style={{ transform: 'rotate(180deg)' }} />
                </button>
                <button
                  className="icon-btn"
                  style={{ width: 24, height: 24 }}
                  title="تأخير الصفحة"
                  disabled={idx === project.pages.length - 1}
                  onClick={() => reorderPage(pg.id, idx + 1)}
                >
                  <IconChevronDown size={13} />
                </button>
                <button className="icon-btn" style={{ width: 24, height: 24 }} title="تكرار الصفحة" onClick={() => clonePage(pg.id)}>
                  <IconCopy size={13} />
                </button>
                <button
                  className="icon-btn danger"
                  style={{ width: 24, height: 24 }}
                  title="حذف الصفحة"
                  disabled={project.pages.length <= 1}
                  onClick={() => setDeleteId(pg.id)}
                >
                  <IconTrash size={13} />
                </button>
              </div>
            </div>
          </div>
        );
      })}

      <ConfirmDialog
        open={deleteId !== null}
        title="حذف الصفحة"
        danger
        confirmLabel="حذف الصفحة نهائياً"
        message="سيتم حذف هذه الصفحة وجميع عناصرها من المستند. يمكنك التراجع فوراً باستخدام Ctrl+Z."
        onCancel={() => setDeleteId(null)}
        onConfirm={() => {
          if (deleteId) removePage(deleteId);
          setDeleteId(null);
        }}
      />
    </div>
  );
}
