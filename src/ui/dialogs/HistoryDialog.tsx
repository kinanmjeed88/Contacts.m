import { useEffect, useState } from 'react';
import { getStorage, type RevisionEntry } from '../../storage/db';
import { useEditorStore } from '../../state/editorStore';
import { ConfirmDialog, Modal } from '../components/Modal';
import { IconHistory } from '../components/Icons';

function formatTime(ts: number): string {
  return new Intl.DateTimeFormat('ar-IQ', { dateStyle: 'short', timeStyle: 'medium' }).format(new Date(ts));
}

const REASON_LABEL: Record<RevisionEntry['reason'], string> = {
  autosave: 'حفظ تلقائي',
  manual: 'حفظ يدوي (Ctrl+S)',
  checkpoint: 'نقطة استعادة قبل إغلاق/تصدير',
};

export function HistoryDialog({ open, onClose }: { open: boolean; onClose: () => void }) {
  const project = useEditorStore((s) => s.project);
  const [revisions, setRevisions] = useState<RevisionEntry[]>([]);
  const [restoreTarget, setRestoreTarget] = useState<RevisionEntry | null>(null);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    if (!open || !project) return;
    setLoading(true);
    void getStorage()
      .listRevisions(project.id)
      .then((list) => setRevisions(list.sort((a, b) => b.createdAt - a.createdAt)))
      .finally(() => setLoading(false));
  }, [open, project]);

  return (
    <>
      <Modal
        open={open}
        onClose={onClose}
        title="سجل النسخ المحفوظة واستعادة الإصدارات"
        footer={<button className="btn" onClick={onClose}>إغلاق</button>}
      >
        <p style={{ marginTop: 0, fontSize: 12.5, color: 'var(--text-muted)', lineHeight: 1.6 }}>
          يحتفظ التطبيق بآخر 15 نسخة كاملة من بنية المستند (الطبقات، الصفحات، الأصول) عند كل حفظ تلقائي أو يدوي. استعادة نسخة سابقة تحفظ الحالة الحالية كخطوة تراجع (Ctrl+Z).
        </p>
        {loading && <div className="empty-state">جارٍ قراءة السجل...</div>}
        {!loading && revisions.length === 0 && (
          <div className="empty-state">
            <IconHistory size={30} />
            <div>لا توجد نسخ سابقة بعد. قم بإجراء تعديل ثم انتظر الحفظ التلقائي أو اضغط Ctrl+S.</div>
          </div>
        )}
        <div className="panel-card">
          {revisions.map((rev) => (
            <div key={rev.id} className="list-row">
              <div style={{ flex: 1 }}>
                <strong style={{ fontSize: 13 }}>{REASON_LABEL[rev.reason]}</strong>
                <div style={{ fontSize: 11.5, color: 'var(--text-muted)' }}>
                  {formatTime(rev.createdAt)} · {rev.project.pages.length} صفحة · {rev.project.pages.reduce((a, p) => a + p.elements.length, 0)} عنصر
                </div>
              </div>
              <button className="btn btn-sm" onClick={() => setRestoreTarget(rev)}>استعادة هذه النسخة</button>
            </div>
          ))}
        </div>
      </Modal>

      <ConfirmDialog
        open={restoreTarget !== null}
        title="استعادة نسخة محفوظة"
        confirmLabel="استعادة النسخة"
        message={`سيتم استبدال حالة المحرر الحالية بالنسخة المحفوظة في ${restoreTarget ? formatTime(restoreTarget.createdAt) : ''}. يمكنك التراجع عن الاستعادة بضغط Ctrl+Z.`}
        onCancel={() => setRestoreTarget(null)}
        onConfirm={() => {
          if (!restoreTarget) return;
          const store = useEditorStore.getState();
          store.applyChange(() => structuredClone(restoreTarget.project));
          setRestoreTarget(null);
          onClose();
          store.showToast('تمت استعادة النسخة المحددة (يمكن التراجع بـ Ctrl+Z)', 'success');
        }}
      />
    </>
  );
}
