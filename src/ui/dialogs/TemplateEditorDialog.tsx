import { useEffect, useState } from 'react';
import type { TemplateCategory, TemplateDefinition } from '../../core/types';
import { createId } from '../../core/id';
import { getStorage } from '../../storage/db';
import { CATEGORY_LABELS, createProjectFromTemplate } from '../../templates';
import { useEditorStore } from '../../state/editorStore';
import { ConfirmDialog, Modal } from '../components/Modal';

interface Props {
  open: boolean;
  template: TemplateDefinition | null;
  onClose: () => void;
  onChanged: () => void;
}

export function TemplateEditorDialog({ open, template, onClose, onChanged }: Props) {
  const [name, setName] = useState('');
  const [entity, setEntity] = useState('');
  const [category, setCategory] = useState<TemplateCategory>('general');
  const [description, setDescription] = useState('');
  const [confirmDelete, setConfirmDelete] = useState(false);

  useEffect(() => {
    if (open && template) {
      setName(template.name);
      setEntity(template.entity);
      setCategory(template.category);
      setDescription(template.description);
    }
  }, [open, template]);

  if (!template) return null;
  const isUser = Boolean(template.isUserTemplate);

  const persist = async (duplicate: boolean, editLayers: boolean) => {
    const storage = getStorage();
    const store = useEditorStore.getState();
    let userProject = template.userProject;
    if (duplicate || !isUser) {
      const proj = createProjectFromTemplate(template, { mode: 'editable' });
      proj.id = createId('tplproj');
      userProject = proj;
    }
    const next: TemplateDefinition = {
      ...template,
      id: duplicate || !isUser ? createId('utpl') : template.id,
      name: name.trim() || template.name,
      entity: entity.trim() || template.entity,
      category,
      description: description.trim(),
      originalFile: duplicate || !isUser ? undefined : template.originalFile,
      build: undefined,
      isUserTemplate: true,
      isDefault: template.isDefault && !duplicate,
      createdAt: duplicate || !isUser ? Date.now() : template.createdAt,
      userProject,
    };
    await storage.putTemplate(next);
    onChanged();
    store.showToast(duplicate || !isUser ? `تم حفظ النسخة المخصصة «${next.name}»` : 'تم تحديث بيانات النموذج', 'success');
    if (editLayers && userProject) {
      const editableCopy = createProjectFromTemplate(next, { mode: 'editable' });
      editableCopy.name = `${next.name} (تعديل النموذج)`;
      store.loadProject(editableCopy);
      onClose();
    } else if (!editLayers) {
      onClose();
    }
  };

  return (
    <>
      <Modal
        open={open}
        onClose={onClose}
        title={isUser ? 'تحرير بيانات النموذج الرسمي' : 'اشتقاق نموذج مخصص من النموذج الأصلي'}
        footer={
          <>
            {isUser && (
              <button className="btn btn-danger" style={{ marginLeft: 'auto' }} onClick={() => setConfirmDelete(true)}>
                حذف النموذج
              </button>
            )}
            <button className="btn" onClick={onClose}>إلغاء</button>
            <button className="btn" onClick={() => void persist(true, false)}>
              {isUser ? 'حفظ نسخة مكررة' : 'حفظ كنسخة مخصصة'}
            </button>
            {isUser && (
              <button className="btn" onClick={() => void persist(false, false)}>حفظ البيانات</button>
            )}
            <button className="btn btn-primary" onClick={() => void persist(!isUser, true)}>
              {isUser ? 'فتح لتحرير الطبقات' : 'نسخ وفتح لتحرير الطبقات'}
            </button>
          </>
        }
      >
        {!isUser && (
          <p style={{ marginTop: 0, padding: '9px 12px', borderRadius: 8, background: 'var(--accent-soft)', fontSize: 12.5, lineHeight: 1.6 }}>
            النماذج الأصلية المستخرجة من أرشيف المستودع محمية ولا تُعدَّل أو تُحذف. سيتم إنشاء نسخة مستقلة قابلة للتخصيص الكامل مع بقاء النموذج الأصلي سليماً.
          </p>
        )}
        <label className="field">
          <span>اسم النموذج</span>
          <input type="text" value={name} onChange={(e) => setName(e.target.value)} maxLength={100} />
        </label>
        <div className="field-row">
          <label className="field">
            <span>الجهة / الدائرة</span>
            <input type="text" value={entity} onChange={(e) => setEntity(e.target.value)} maxLength={100} />
          </label>
          <label className="field">
            <span>التصنيف</span>
            <select value={category} onChange={(e) => setCategory(e.target.value as TemplateCategory)}>
              {Object.entries(CATEGORY_LABELS).map(([k, label]) => (
                <option key={k} value={k}>{label}</option>
              ))}
            </select>
          </label>
        </div>
        <label className="field">
          <span>الوصف والملاحظات</span>
          <textarea rows={3} value={description} onChange={(e) => setDescription(e.target.value)} />
        </label>
      </Modal>

      <ConfirmDialog
        open={confirmDelete}
        title="حذف النموذج المخصص نهائياً"
        danger
        requireText="حذف"
        confirmLabel="حذف نهائي"
        message={`سيتم حذف النموذج المخصص «${template.name}» من مكتبة النماذج. لن تتأثر أي مشاريع سبق إنشاؤها منه.`}
        onCancel={() => setConfirmDelete(false)}
        onConfirm={() => {
          void getStorage()
            .deleteTemplate(template.id)
            .then(() => {
              if (useEditorStore.getState().settings.defaultTemplateId === template.id) {
                useEditorStore.getState().updateSettings({ defaultTemplateId: 'blank-official' });
              }
              setConfirmDelete(false);
              onChanged();
              onClose();
              useEditorStore.getState().showToast('تم حذف النموذج المخصص', 'success');
            });
        }}
      />
    </>
  );
}
