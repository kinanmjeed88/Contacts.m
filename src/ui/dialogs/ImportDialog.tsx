import { useRef, useState } from 'react';
import { resolveAssetUrl } from '../../engine/imageCache';
import { MAX_PROJECT_FILE_BYTES } from '../../core/validation';
import type { TemplateCategory, TemplateMode } from '../../core/types';
import { getStorage } from '../../storage/db';
import { importImageFile } from '../../storage/imageImport';
import { parseProjectFile } from '../../storage/projectFile';
import { useEditorStore } from '../../state/editorStore';
import { createProjectFromImportedScan, projectToUserTemplate } from '../../templates';
import { Modal } from '../components/Modal';
import { IconFolder, IconUpload } from '../components/Icons';

interface Props {
  open: boolean;
  onClose: () => void;
  onImported?: () => void;
  defaultSaveAsTemplate?: boolean;
}

export function ImportDialog({ open, onClose, onImported, defaultSaveAsTemplate = false }: Props) {
  const [mode, setMode] = useState<TemplateMode>('original');
  const [saveAsTemplate, setSaveAsTemplate] = useState(defaultSaveAsTemplate);
  const [category, setCategory] = useState<TemplateCategory>('general');
  const [dragging, setDragging] = useState(false);
  const [busy, setBusy] = useState(false);
  const [preview, setPreview] = useState<{ src: string; name: string; w: number; h: number } | null>(null);
  const fileRef = useRef<HTMLInputElement>(null);
  const projRef = useRef<HTMLInputElement>(null);

  const processImage = async (file: File) => {
    setBusy(true);
    const store = useEditorStore.getState();
    try {
      const asset = await importImageFile(file, 'scan');
      setPreview({ src: resolveAssetUrl(asset.src), name: file.name, w: asset.widthPx, h: asset.heightPx });
      const baseName = file.name.replace(/\.[^.]+$/, '').slice(0, 90) || 'مستند مستورد';
      const storage = getStorage();
      await storage.putAsset({ ...asset, kind: 'image' });

      if (saveAsTemplate) {
        const proj = createProjectFromImportedScan(asset, baseName, mode);
        const tpl = projectToUserTemplate(proj, `نموذج ${baseName}`, category);
        await storage.putTemplate(tpl);
        store.showToast(`تم إنشاء النموذج الرسمي «${tpl.name}» من الصورة مع الاحتفاظ بالأصل`, 'success');
        onImported?.();
      } else {
        const proj = createProjectFromImportedScan(asset, `مستورد — ${baseName}`, mode);
        await storage.putProject(proj);
        store.loadProject(proj);
        store.showToast('تم فتح المستند المستورد: المسح الأصلي مقفل كطبقة مرجعية، وحقول التحرير جاهزة فوقه', 'success');
      }
      onClose();
    } catch (err) {
      store.showToast(err instanceof Error ? err.message : 'تعذر استيراد الصورة', 'error');
    } finally {
      setBusy(false);
      setPreview(null);
      if (fileRef.current) fileRef.current.value = '';
    }
  };

  const processProjectFile = async (file: File) => {
    const store = useEditorStore.getState();
    if (file.size > MAX_PROJECT_FILE_BYTES) {
      store.showToast('حجم ملف المشروع يتجاوز الحد الأقصى المسموح (80 ميغابايت).', 'error');
      return;
    }
    setBusy(true);
    try {
      const text = await file.text();
      const parsed = parseProjectFile(text);
      if (!parsed.ok) {
        store.showToast(`ملف المشروع غير صالح: ${parsed.errors[0]}`, 'error');
        return;
      }
      await getStorage().putProject(parsed.project);
      store.loadProject(parsed.project);
      store.showToast(`تم فتح المشروع «${parsed.project.name}» بجميع صفحاته وطبقاته`, 'success');
      onClose();
    } catch {
      store.showToast('تعذر قراءة ملف المشروع؛ تأكد أنه ملف .iqdoc سليم.', 'error');
    } finally {
      setBusy(false);
      if (projRef.current) projRef.current.value = '';
    }
  };

  return (
    <Modal
      open={open}
      onClose={onClose}
      title="استيراد صورة ممسوحة أو ملف مشروع"
      footer={<button className="btn" onClick={onClose}>إلغاء</button>}
    >
      <div
        className={`dropzone ${dragging ? 'dragging' : ''}`}
        onClick={() => fileRef.current?.click()}
        onDragOver={(e) => {
          e.preventDefault();
          setDragging(true);
        }}
        onDragLeave={() => setDragging(false)}
        onDrop={(e) => {
          e.preventDefault();
          setDragging(false);
          const file = e.dataTransfer.files[0];
          if (file) {
            if (file.name.toLowerCase().endsWith('.iqdoc') || file.type === 'application/json') void processProjectFile(file);
            else void processImage(file);
          }
        }}
      >
        <IconUpload size={30} style={{ color: 'var(--accent)' }} />
        <h3 style={{ margin: '10px 0 6px' }}>{busy ? 'جارٍ فحص الملف ومعالجته...' : 'اسحب صورة الكتاب الرسمي هنا أو انقر للاختيار'}</h3>
        <p style={{ margin: 0, color: 'var(--text-muted)', fontSize: 12.5 }}>
          PNG / JPEG / WebP / SVG حتى 20 ميغابايت — يتم التحقق من الترويسة الثنائية الفعلية (Magic Bytes) وليس الامتداد فقط.
        </p>
        {preview && (
          <div style={{ marginTop: 10, fontSize: 12 }}>
            {preview.name} ({preview.w}×{preview.h})
          </div>
        )}
      </div>

      <div className="field-row" style={{ marginTop: 14 }}>
        <label className="field">
          <span>نمط البناء الأولي</span>
          <select value={mode} onChange={(e) => setMode(e.target.value as TemplateMode)}>
            <option value="original">المطابقة الأصلية: المسح مقفل + طبقات نصية فوقه</option>
            <option value="editable">قالب قابل للتحرير: المسح مرجع شبه شفاف لإعادة البناء</option>
          </select>
        </label>
        <label className="field">
          <span>الهدف من الاستيراد</span>
          <select
            value={saveAsTemplate ? 'template' : 'project'}
            onChange={(e) => setSaveAsTemplate(e.target.value === 'template')}
          >
            <option value="project">فتح كمشروع كتاب جديد للتحرير</option>
            <option value="template">حفظ كنموذج رسمي جديد قابل لإعادة الاستخدام</option>
          </select>
        </label>
      </div>

      {saveAsTemplate && (
        <label className="field">
          <span>تصنيف النموذج الجديد</span>
          <select value={category} onChange={(e) => setCategory(e.target.value as TemplateCategory)}>
            <option value="ministries">الوزارات والدوائر المركزية</option>
            <option value="education">التربية والتعليم والجامعات</option>
            <option value="governorates">المحافظات والدوائر المحلية</option>
            <option value="presidency">الرئاسات والأمانة العامة</option>
            <option value="parliament">مجلس النواب</option>
            <option value="general">نماذج عامة</option>
          </select>
        </label>
      )}

      <p style={{ fontSize: 12, color: 'var(--text-muted)', lineHeight: 1.7 }}>
        لا يعتمد التطبيق على OCR وحده: يُحفظ المسح الأصلي كما هو دون أي تعديل أو استبدال، وتُنشأ حقول دلالية قابلة للتحريك والمحاذاة يدوياً فوقه، مع إمكانية تفعيل «المقارنة مع الأصل» لضبط كل عنصر بصرياً.
      </p>

      <div className="tool-sep" style={{ width: '100%', height: 1, margin: '10px 0' }} />
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 10, flexWrap: 'wrap' }}>
        <div>
          <strong style={{ fontSize: 13 }}>لديك ملف مشروع محفوظ سابقاً؟</strong>
          <div style={{ fontSize: 12, color: 'var(--text-muted)' }}>استيراد ملف ‎.iqdoc يستعيد جميع الصفحات والطبقات والأصول المضمنة.</div>
        </div>
        <button className="btn" onClick={() => projRef.current?.click()} disabled={busy}>
          <IconFolder size={15} /> فتح ملف .iqdoc / .json
        </button>
      </div>

      <input ref={fileRef} type="file" accept="image/png,image/jpeg,image/webp,image/gif,image/svg+xml" hidden onChange={(e) => e.target.files?.[0] && void processImage(e.target.files[0])} />
      <input ref={projRef} type="file" accept=".iqdoc,.json,application/json" hidden onChange={(e) => e.target.files?.[0] && void processProjectFile(e.target.files[0])} />
    </Modal>
  );
}
