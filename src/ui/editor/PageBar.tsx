import { useState } from 'react';
import { ConfirmDialog } from '../components/Modal';
import { IconCopy, IconPlus, IconTrash } from '../components/Icons';
import { useEditorStore } from '../../state/editorStore';

export function PageBar() {
  const project = useEditorStore((s) => s.project);
  const currentPageId = useEditorStore((s) => s.currentPageId);
  const setCurrentPage = useEditorStore((s) => s.setCurrentPage);
  const createPage = useEditorStore((s) => s.createPage);
  const clonePage = useEditorStore((s) => s.clonePage);
  const removePage = useEditorStore((s) => s.removePage);
  const [deleteId, setDeleteId] = useState<string | null>(null);

  if (!project) return null;

  return (
    <nav className="page-bar" aria-label="التنقل بين صفحات المستند">
      <span style={{ fontSize: 11.5, color: 'var(--text-muted)', marginLeft: 4 }}>الصفحات:</span>
      {project.pages.map((pg, i) => (
        <button key={pg.id} className={`page-pill ${pg.id === currentPageId ? 'active' : ''}`} onClick={() => setCurrentPage(pg.id)}>
          <span>صفحة {i + 1}</span>
          <span style={{ fontSize: 10, opacity: 0.75 }} dir="ltr">
            {Math.round(pg.size.widthMm)}×{Math.round(pg.size.heightMm)}
          </span>
        </button>
      ))}
      <div className="tool-sep" />
      <button className="icon-btn" style={{ width: 28, height: 28 }} title="إضافة صفحة جديدة بنفس مقاس الصفحة الحالية" onClick={() => createPage()}>
        <IconPlus size={15} />
      </button>
      <button className="icon-btn" style={{ width: 28, height: 28 }} title="تكرار الصفحة الحالية" onClick={() => currentPageId && clonePage(currentPageId)}>
        <IconCopy size={15} />
      </button>
      <button
        className="icon-btn danger"
        style={{ width: 28, height: 28 }}
        title="حذف الصفحة الحالية"
        disabled={project.pages.length <= 1}
        onClick={() => currentPageId && setDeleteId(currentPageId)}
      >
        <IconTrash size={15} />
      </button>
      <span style={{ marginRight: 'auto', fontSize: 11, color: 'var(--text-dim)', whiteSpace: 'nowrap' }}>
        الإجمالي: {project.pages.length} {project.pages.length === 1 ? 'صفحة' : 'صفحات'}
      </span>

      <ConfirmDialog
        open={deleteId !== null}
        title="حذف الصفحة الحالية"
        danger
        confirmLabel="حذف الصفحة"
        message="هل تريد حذف هذه الصفحة وكل عناصرها؟ يمكنك التراجع مباشرة بعد الحذف باستخدام Ctrl+Z."
        onCancel={() => setDeleteId(null)}
        onConfirm={() => {
          if (deleteId) removePage(deleteId);
          setDeleteId(null);
        }}
      />
    </nav>
  );
}
