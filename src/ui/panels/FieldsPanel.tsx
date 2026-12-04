import { useMemo, useRef, useState } from 'react';
import { addElements, setElementsFlag, updateElement } from '../../core/commands';
import { createTextElement } from '../../core/factory';
import { FIELD_DESCRIPTORS, findBoundElements, getAvailableFields, getFieldValue } from '../../core/fields';
import { applyStyleToRange, patchParagraphs, plainOffsetsToRange } from '../../core/richTextOps';
import type { DocumentProject, ImageRole, ListType, Page, SemanticFieldKey, TextElement, TextStyle } from '../../core/types';
import { getStorage } from '../../storage/db';
import { importImageFile } from '../../storage/imageImport';
import { useEditorStore } from '../../state/editorStore';
import {
  IconBold,
  IconEye,
  IconEyeOff,
  IconListBullet,
  IconListNumber,
  IconPlus,
  IconStamp,
  IconTrash,
  IconUnderline,
  IconUpload,
} from '../components/Icons';

const OPTIONAL_ADDABLE: SemanticFieldKey[] = [
  'doc.subject',
  'doc.closing',
  'doc.attachments',
  'doc.cc',
  'doc.notes',
  'signer.date',
  'doc.footer',
  'signature.image',
  'stamp.image',
];

const DEFAULT_OPTIONAL_TEXT: Partial<Record<SemanticFieldKey, string>> = {
  'doc.subject': 'م/ ',
  'doc.closing': 'للتفضل بالاطلاع... مع التقدير.',
  'doc.attachments': 'المرفقات:\n١- ',
  'doc.cc': 'نسخة منه إلى:\n• ',
  'doc.notes': 'ملاحظة: ',
  'signer.date': '٢٠٢٦/  /  ',
  'doc.footer': '',
};

export function FieldsPanel({ project, page }: { project: DocumentProject; page: Page }) {
  const updateBoundField = useEditorStore((s) => s.updateBoundField);
  const applyChange = useEditorStore((s) => s.applyChange);
  const [addKey, setAddKey] = useState<SemanticFieldKey | ''>('');
  const [collapsedHeaders, setCollapsedHeaders] = useState(true);
  const fileInputRef = useRef<HTMLInputElement>(null);
  const imageTargetRef = useRef<{ key: string; role: ImageRole } | null>(null);
  const bodyAreaRef = useRef<HTMLTextAreaElement>(null);

  const pageIndex = project.pages.findIndex((p) => p.id === page.id);
  const fields = useMemo(() => getAvailableFields(project, pageIndex), [project, pageIndex]);
  const presentKeys = new Set(fields.map((f) => f.key));

  const mainFields = fields.filter((f) => !f.key.startsWith('header.') && f.key !== 'reference.scan');
  const headerFields = fields.filter((f) => f.key.startsWith('header.'));
  const hasEndorsements = page.elements.some(
    (el) => el.bindKey === 'signature.stroke' || (el.type === 'image' && el.role === 'stamp' && el.bindKey === 'stamp.image' && el.y > page.size.heightMm * 0.2),
  );

  const toggleFieldVisibility = (key: string) => {
    const els = findBoundElements(project, pageIndex, key);
    if (!els.length) return;
    const anyVisible = els.some((el) => el.visible);
    applyChange((p) => setElementsFlag(p, page.id, els.map((el) => el.id), 'visible', !anyVisible));
  };

  const addOptionalField = (key: SemanticFieldKey) => {
    if (!key) return;
    const desc = FIELD_DESCRIPTORS[key];
    if (desc.kind === 'image') {
      imageTargetRef.current = { key, role: desc.imageRole ?? 'generic' };
      fileInputRef.current?.click();
      return;
    }
    const m = page.margins;
    let y = page.size.heightMm * 0.7;
    if (key === 'doc.cc' || key === 'doc.attachments' || key === 'doc.footer' || key === 'doc.notes') {
      y = page.size.heightMm - m.bottom - (key === 'doc.footer' ? 10 : 28);
    } else if (key === 'doc.subject') {
      y = page.size.heightMm * 0.36;
    }
    const el = createTextElement(
      { x: m.left, y, width: page.size.widthMm - m.left - m.right, height: key === 'doc.cc' ? 22 : 10 },
      DEFAULT_OPTIONAL_TEXT[key] ?? '',
      {
        name: desc.label,
        bindKey: key,
        align: 'right',
        defaultStyle: { ...project.defaultTextStyle, fontSizePt: key === 'doc.cc' || key === 'doc.footer' ? 9 : 13 },
      },
    );
    applyChange((p) => addElements(p, page.id, [el]));
    useEditorStore.getState().setSelection([el.id]);
    setAddKey('');
  };

  const handleImagePicked = async (file: File | undefined) => {
    const target = imageTargetRef.current;
    if (!file || !target) return;
    const store = useEditorStore.getState();
    try {
      const kind = target.role === 'signature' ? 'signature' : target.role === 'stamp' ? 'stamp' : target.role === 'logo' ? 'logo' : 'photo';
      const asset = await importImageFile(file, kind);
      await getStorage().putAsset(asset);
      store.setUserAssets([asset, ...store.userAssets.filter((a) => a.id !== asset.id)]);
      const bound = findBoundElements(project, pageIndex, target.key).find((el) => el.type === 'image');
      if (bound) {
        store.replaceElementImage(bound.id, asset);
        applyChange((p) => setElementsFlag(p, page.id, [bound.id], 'visible', true));
      } else {
        const id = store.addImageAsset(asset, target.role);
        if (id) {
          applyChange((p) => updateElement(p, page.id, id, (el) => ({ ...el, bindKey: target.key })));
        }
      }
      store.showToast(`تم تحديث «${FIELD_DESCRIPTORS[target.key as SemanticFieldKey]?.label ?? target.key}»`, 'success');
    } catch (err) {
      store.showToast(err instanceof Error ? err.message : 'تعذر استيراد الصورة', 'error');
    }
    imageTargetRef.current = null;
    if (fileInputRef.current) fileInputRef.current.value = '';
  };

  const patchBodySelection = (style: Partial<TextStyle>) => {
    const area = bodyAreaRef.current;
    const els = findBoundElements(project, pageIndex, 'doc.body').filter((el): el is TextElement => el.type === 'text');
    if (!els.length) return;
    const value = getFieldValue(project, pageIndex, 'doc.body');
    const range = area
      ? plainOffsetsToRange(value, area.selectionStart, area.selectionEnd)
      : { startPara: 0, startOffset: 0, endPara: 999, endOffset: 999 };
    applyChange((p) => {
      let next = p;
      for (const el of els) {
        const hasSelection = range.startPara !== range.endPara || range.startOffset !== range.endOffset;
        next = updateElement(next, page.id, el.id, (cur) => {
          if (cur.type !== 'text') return cur;
          if (!hasSelection) {
            return {
              ...cur,
              defaultStyle: { ...cur.defaultStyle, ...style },
              content: {
                paragraphs: cur.content.paragraphs.map((para) => ({
                  ...para,
                  runs: para.runs.map((r) => ({ ...r, style: { ...r.style, ...style } })),
                })),
              },
            };
          }
          return { ...cur, content: applyStyleToRange(cur.content, range, style) };
        });
      }
      return next;
    });
  };

  const setBodyList = (listType: ListType) => {
    const area = bodyAreaRef.current;
    const value = getFieldValue(project, pageIndex, 'doc.body');
    const range = area ? plainOffsetsToRange(value, area.selectionStart, area.selectionEnd) : { startPara: 0, endPara: 999 };
    const els = findBoundElements(project, pageIndex, 'doc.body').filter((el): el is TextElement => el.type === 'text');
    applyChange((p) => {
      let next = p;
      for (const el of els) {
        next = updateElement(next, page.id, el.id, (cur) => {
          if (cur.type !== 'text') return cur;
          const first = cur.content.paragraphs[range.startPara];
          const nextType = first?.listType === listType ? 'none' : listType;
          return { ...cur, content: patchParagraphs(cur.content, range.startPara, range.endPara, { listType: nextType }) };
        });
      }
      return next;
    });
  };

  const renderField = (key: string, label: string, kind: string) => {
    const bound = findBoundElements(project, pageIndex, key);
    const visible = bound.some((el) => el.visible);
    if (kind === 'image') {
      const img = bound.find((el) => el.type === 'image');
      return (
        <div key={key} className="prop-section">
          <h4>
            <span>{label}</span>
            {img && (
              <button className="icon-btn" style={{ width: 24, height: 24 }} onClick={() => toggleFieldVisibility(key)} title={visible ? 'إخفاء' : 'إظهار'}>
                {visible ? <IconEye size={14} /> : <IconEyeOff size={14} />}
              </button>
            )}
          </h4>
          <div style={{ display: 'flex', gap: 6 }}>
            <button
              className="btn btn-sm"
              style={{ flex: 1 }}
              onClick={() => {
                imageTargetRef.current = { key, role: FIELD_DESCRIPTORS[key as SemanticFieldKey]?.imageRole ?? 'generic' };
                fileInputRef.current?.click();
              }}
            >
              <IconUpload size={13} /> {img ? 'استبدال الصورة' : 'إرفاق صورة'}
            </button>
            {img && (
              <button
                className="icon-btn danger"
                title="حذف العنصر من الصفحة"
                onClick={() => applyChange((p) => setElementsFlag(p, page.id, [img.id], 'visible', false))}
              >
                <IconTrash size={14} />
              </button>
            )}
          </div>
        </div>
      );
    }

    const value = getFieldValue(project, pageIndex, key);
    const isBody = kind === 'body';
    return (
      <div key={key} className="prop-section">
        <h4>
          <span>{label}</span>
          <button className="icon-btn" style={{ width: 24, height: 24 }} onClick={() => toggleFieldVisibility(key)} title={visible ? 'إخفاء الحقل من الصفحة' : 'إظهار الحقل'}>
            {visible ? <IconEye size={14} /> : <IconEyeOff size={14} />}
          </button>
        </h4>
        {isBody ? (
          <div className="body-editor-box">
            <div className="body-editor-toolbar">
              <button className="icon-btn" title="غامق للنص المحدد (أو الكل إن لم يوجد تحديد)" onMouseDown={(e) => e.preventDefault()} onClick={() => patchBodySelection({ bold: true })}>
                <IconBold size={14} />
              </button>
              <button className="icon-btn" title="عادي" onMouseDown={(e) => e.preventDefault()} onClick={() => patchBodySelection({ bold: false })}>
                <span style={{ fontSize: 11, fontWeight: 700 }}>ع</span>
              </button>
              <button className="icon-btn" title="تسطير" onMouseDown={(e) => e.preventDefault()} onClick={() => patchBodySelection({ underline: true })}>
                <IconUnderline size={14} />
              </button>
              <button className="icon-btn" title="إزالة التسطير" onMouseDown={(e) => e.preventDefault()} onClick={() => patchBodySelection({ underline: false })}>
                <span style={{ fontSize: 11 }}>إزالة ـ</span>
              </button>
              <input
                type="color"
                defaultValue="#991b1b"
                title="تلوين النص المحدد"
                style={{ width: 26, height: 26 }}
                onChange={(e) => patchBodySelection({ color: e.target.value })}
              />
              <button className="icon-btn" title="تكبير الخط المحدد" onMouseDown={(e) => e.preventDefault()} onClick={() => patchBodySelection({ fontSizePt: 15 })}>
                <span style={{ fontSize: 11 }}>أ+</span>
              </button>
              <button className="icon-btn" title="قائمة نقطية" onMouseDown={(e) => e.preventDefault()} onClick={() => setBodyList('bullet')}>
                <IconListBullet size={14} />
              </button>
              <button className="icon-btn" title="ترقيم عربي (١، ٢، ٣)" onMouseDown={(e) => e.preventDefault()} onClick={() => setBodyList('arabic-indic')}>
                <IconListNumber size={14} />
              </button>
            </div>
            <textarea
              ref={bodyAreaRef}
              className="body-textarea"
              value={value}
              onChange={(e) => updateBoundField(key, e.target.value)}
            />
          </div>
        ) : kind === 'textarea' ? (
          <textarea rows={2} value={value} onChange={(e) => updateBoundField(key, e.target.value)} style={{ fontSize: 13 }} />
        ) : (
          <input type="text" value={value} onChange={(e) => updateBoundField(key, e.target.value)} />
        )}
      </div>
    );
  };

  return (
    <div>
      <div
        style={{
          padding: '9px 10px',
          borderRadius: 8,
          background: 'rgba(14,165,233,0.08)',
          border: '1px solid rgba(14,165,233,0.25)',
          fontSize: 11.5,
          lineHeight: 1.6,
          color: 'var(--text-muted)',
          marginBottom: 10,
        }}
      >
        هذه الحقول مرتبطة مباشرة بطبقات الصفحة. يمكنك أيضاً النقر نقراً مزدوجاً على أي نص داخل الصفحة لتحريره في مكانه.
      </div>

      {hasEndorsements && (
        <button
          className="btn btn-sm"
          style={{ width: '100%', marginBottom: 10, borderColor: 'rgba(245,158,11,0.45)', color: 'var(--warning)' }}
          onClick={() => useEditorStore.getState().clearReferenceEndorsements()}
          title="يحذف خطوط التوقيع والأختام المستخرجة من المسح الأصلي لتجهيز كتاب نظيف للتوقيع الفعلي"
        >
          <IconStamp size={14} /> إزالة التواقيع والأختام المرجعية
        </button>
      )}

      <div className="field" style={{ marginBottom: 8 }}>
        <span>إضافة حقل اختياري غير موجود</span>
        <div style={{ display: 'flex', gap: 5 }}>
          <select value={addKey} onChange={(e) => setAddKey(e.target.value as SemanticFieldKey | '')} style={{ minHeight: 30, fontSize: 12 }}>
            <option value="">اختر حقلاً...</option>
            {OPTIONAL_ADDABLE.filter((k) => !presentKeys.has(k)).map((k) => (
              <option key={k} value={k}>
                {FIELD_DESCRIPTORS[k].label}
              </option>
            ))}
          </select>
          <button className="btn btn-sm" disabled={!addKey} onClick={() => addKey && addOptionalField(addKey)}>
            <IconPlus size={14} />
          </button>
        </div>
      </div>

      {mainFields.map((f) => renderField(f.key, f.label, f.kind))}

      {headerFields.length > 0 && (
        <div className="prop-section">
          <h4
            style={{ cursor: 'pointer' }}
            onClick={() => setCollapsedHeaders((v) => !v)}
            title="إظهار / إخفاء حقول الترويسة"
          >
            <span>حقول الترويسة الرسمية ({headerFields.length})</span>
            <span style={{ fontSize: 11, color: 'var(--accent)' }}>{collapsedHeaders ? 'إظهار ▾' : 'إخفاء ▴'}</span>
          </h4>
          {!collapsedHeaders && headerFields.map((f) => renderField(f.key, f.label, f.kind))}
        </div>
      )}

      <input
        ref={fileInputRef}
        type="file"
        accept="image/png,image/jpeg,image/webp,image/svg+xml"
        hidden
        onChange={(e) => void handleImagePicked(e.target.files?.[0])}
      />
    </div>
  );
}
