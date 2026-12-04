import { useEffect, useState } from 'react';
import type { TemplateCategory } from '../../core/types';
import { getStorage } from '../../storage/db';
import { CATEGORY_LABELS, projectToUserTemplate } from '../../templates';
import { saveProjectImmediately, useEditorStore } from '../../state/editorStore';
import { Modal } from '../components/Modal';

export function SaveTemplateDialog({ open, onClose }: { open: boolean; onClose: () => void }) {
  const project = useEditorStore((s) => s.project);
  const [name, setName] = useState('');
  const [category, setCategory] = useState<TemplateCategory>('general');
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (open && project) setName(`${project.name.replace(/ — كتاب جديد$/, '')} — قالب مخصص`);
  }, [open, project]);

  if (!project) return null;

  const save = async () => {
    if (!name.trim()) return;
    setBusy(true);
    try {
      await saveProjectImmediately('checkpoint');
      const fresh = useEditorStore.getState().project!;
      const tpl = projectToUserTemplate(fresh, name.trim(), category);
      await getStorage().putTemplate(tpl);
      useEditorStore.getState().showToast(`تم حفظ «${tpl.name}» في النماذج الرسمية المخصصة`, 'success');
      onClose();
    } catch (err) {
      useEditorStore.getState().showToast(err instanceof Error ? err.message : 'تعذر حفظ القالب', 'error');
    } finally {
      setBusy(false);
    }
  };

  return (
    <Modal
      open={open}
      onClose={onClose}
      title="حفظ المستند الحالي كنموذج رسمي قابل لإعادة الاستخدام"
      footer={
        <>
          <button className="btn" onClick={onClose}>إلغاء</button>
          <button className="btn btn-primary" disabled={!name.trim() || busy} onClick={() => void save()}>
            {busy ? 'جارٍ الحفظ...' : 'حفظ النموذج'}
          </button>
        </>
      }
    >
      <label className="field">
        <span>اسم النموذج</span>
        <input type="text" value={name} onChange={(e) => setName(e.target.value)} maxLength={100} autoFocus />
      </label>
      <label className="field">
        <span>التصنيف</span>
        <select value={category} onChange={(e) => setCategory(e.target.value as TemplateCategory)}>
          {Object.entries(CATEGORY_LABELS).map(([k, label]) => (
            <option key={k} value={k}>{label}</option>
          ))}
        </select>
      </label>
      <p style={{ fontSize: 12.5, color: 'var(--text-muted)', lineHeight: 1.7 }}>
        يُحفظ النموذج منفصلاً عن المستند في «النماذج الرسمية»، مع الاحتفاظ بجميع الطبقات والأبعاد والخطوط والأصول المستوردة.
        تُستبعد طبقة المسح الأصلي المرجعي من الإخراج الافتراضي للنموذج حتى لا تظهر المسوحات الشخصية القديمة فوق الكتب الجديدة.
      </p>
    </Modal>
  );
}
