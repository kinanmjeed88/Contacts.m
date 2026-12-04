import { useRef } from 'react';
import type { DocumentProject, ImageElement, ImageRole } from '../../core/types';
import { effectiveImageDpi } from '../../core/units';
import { resolveProjectAsset } from '../../core/validation';
import { getStorage } from '../../storage/db';
import { importImageFile } from '../../storage/imageImport';
import { patchSelectedElements, useEditorStore } from '../../state/editorStore';
import { IconUpload } from '../components/Icons';

const ROLES: { id: ImageRole; label: string }[] = [
  { id: 'logo', label: 'شعار جهة' },
  { id: 'stamp', label: 'ختم رسمي' },
  { id: 'signature', label: 'توقيع' },
  { id: 'watermark', label: 'علامة مائية' },
  { id: 'photo', label: 'صورة / مرفق' },
  { id: 'pattern', label: 'زخرفة / إطار' },
  { id: 'referenceScan', label: 'مسح أصلي مرجعي' },
  { id: 'generic', label: 'صورة عامة' },
];

export function ImageInspector({ element, project }: { element: ImageElement; project: DocumentProject }) {
  const fileRef = useRef<HTMLInputElement>(null);
  const asset = resolveProjectAsset(project, element.assetId);
  const dpi = asset
    ? effectiveImageDpi(asset.widthPx * element.crop.width, asset.heightPx * element.crop.height, element.width, element.height)
    : 0;

  const set = (patch: Partial<ImageElement>, coalesce?: string) => patchSelectedElements(patch, coalesce);

  const setCrop = (side: 'x' | 'y' | 'width' | 'height', val: number) => {
    const c = { ...element.crop, [side]: Math.max(0.01, Math.min(1, val)) };
    c.width = Math.min(c.width, 1 - c.x);
    c.height = Math.min(c.height, 1 - c.y);
    if (c.width < 0.02) c.width = 0.02;
    if (c.height < 0.02) c.height = 0.02;
    set({ crop: c }, `crop:${element.id}`);
  };

  const replaceImage = async (file: File | undefined) => {
    if (!file) return;
    const store = useEditorStore.getState();
    try {
      const kind = element.role === 'stamp' ? 'stamp' : element.role === 'logo' ? 'logo' : element.role === 'signature' ? 'signature' : 'image';
      const rec = await importImageFile(file, kind);
      await getStorage().putAsset(rec);
      store.setUserAssets([rec, ...store.userAssets.filter((a) => a.id !== rec.id)]);
      // Replace while preserving position & box; reset crop so the new image isn't pre-clipped
      for (const id of store.selectedIds) {
        store.replaceElementImage(id, rec);
      }
      set({ crop: { x: 0, y: 0, width: 1, height: 1 } });
      store.showToast('تم استبدال الصورة مع الحفاظ على الموقع والأبعاد', 'success');
    } catch (err) {
      store.showToast(err instanceof Error ? err.message : 'تعذر استبدال الصورة', 'error');
    }
    if (fileRef.current) fileRef.current.value = '';
  };

  return (
    <>
      <div className="prop-section">
        <h4>
          <span>مصدر الصورة والدقة</span>
          <span className={`badge ${dpi < 150 ? 'badge-error' : dpi < 220 ? 'badge-warn' : ''}`}>
            {Math.round(dpi)} DPI فعلي
          </span>
        </h4>
        {dpi < 150 && (
          <p style={{ fontSize: 11.5, color: 'var(--warning)', margin: '0 0 8px', lineHeight: 1.5 }}>
            الدقة الفعلية منخفضة للطباعة عند هذا الحجم ({Math.round(dpi)} DPI). صغّر أبعاد الصورة على الصفحة أو استبدلها بنسخة أوضح.
          </p>
        )}
        <div style={{ fontSize: 11.5, color: 'var(--text-muted)', marginBottom: 8, wordBreak: 'break-all' }}>
          {asset?.name ?? 'أصل مفقود'} — {asset ? `${asset.widthPx}×${asset.heightPx} بكسل` : 'غير متوفر'}
        </div>
        <div className="field-row">
          <label className="field">
            <span>دور العنصر</span>
            <select value={element.role} onChange={(e) => set({ role: e.target.value as ImageRole })}>
              {ROLES.map((r) => (
                <option key={r.id} value={r.id}>{r.label}</option>
              ))}
            </select>
          </label>
          <label className="field">
            <span>ملاءمة داخل الإطار</span>
            <select value={element.fit} onChange={(e) => set({ fit: e.target.value as ImageElement['fit'] })}>
              <option value="contain">احتواء كامل (Contain)</option>
              <option value="cover">تغطية مع قص (Cover)</option>
              <option value="fill">تمدد لملء الإطار</option>
            </select>
          </label>
        </div>
        <input ref={fileRef} type="file" accept="image/png,image/jpeg,image/webp,image/svg+xml" hidden onChange={(e) => void replaceImage(e.target.files?.[0])} />
        <button className="btn btn-sm" style={{ width: '100%' }} onClick={() => fileRef.current?.click()}>
          <IconUpload size={14} /> استبدال الصورة مع الحفاظ على الموقع والحجم
        </button>
      </div>

      <div className="prop-section">
        <h4>
          <span>قص الصورة (Crop %)</span>
          <button className="btn btn-ghost btn-sm" onClick={() => set({ crop: { x: 0, y: 0, width: 1, height: 1 } })}>
            إعادة ضبط القص
          </button>
        </h4>
        {(
          [
            ['x', 'بداية أفقية (يسار)'],
            ['y', 'بداية عمودية (أعلى)'],
            ['width', 'العرض المتبقي'],
            ['height', 'الارتفاع المتبقي'],
          ] as ['x' | 'y' | 'width' | 'height', string][]
        ).map(([k, label]) => (
          <label className="field" key={k} style={{ marginBottom: 6 }}>
            <span style={{ display: 'flex', justifyContent: 'space-between' }}>
              <span>{label}</span>
              <b dir="ltr">{Math.round(element.crop[k] * 100)}%</b>
            </span>
            <input type="range" min={k === 'x' || k === 'y' ? 0 : 0.02} max={1} step={0.01} value={element.crop[k]} onChange={(e) => setCrop(k, Number(e.target.value))} />
          </label>
        ))}
      </div>

      <div className="prop-section">
        <h4>الإضاءة واللون والانعكاس</h4>
        {(
          [
            ['brightness', 'السطوع', 0.2, 2, 0.05],
            ['contrast', 'التباين', 0.2, 2, 0.05],
            ['grayscale', 'أبيض وأسود (رمادي)', 0, 1, 0.05],
            ['borderRadiusMm', 'استدارة الزوايا (مم)', 0, 30, 0.5],
          ] as ['brightness' | 'contrast' | 'grayscale' | 'borderRadiusMm', string, number, number, number][]
        ).map(([k, label, min, max, step]) => (
          <label className="field" key={k} style={{ marginBottom: 6 }}>
            <span style={{ display: 'flex', justifyContent: 'space-between' }}>
              <span>{label}</span>
              <b dir="ltr">{element[k]}</b>
            </span>
            <input type="range" min={min} max={max} step={step} value={element[k]} onChange={(e) => set({ [k]: Number(e.target.value) }, `img:${element.id}:${k}`)} />
          </label>
        ))}
        <div style={{ display: 'flex', gap: 6 }}>
          <label className="inline-field" style={{ flex: 1 }}>
            <input type="checkbox" checked={element.flipH} onChange={(e) => set({ flipH: e.target.checked })} />
            <span>انعكاس أفقي</span>
          </label>
          <label className="inline-field" style={{ flex: 1 }}>
            <input type="checkbox" checked={element.flipV} onChange={(e) => set({ flipV: e.target.checked })} />
            <span>انعكاس عمودي</span>
          </label>
        </div>
        <button
          className="btn btn-ghost btn-sm"
          style={{ marginTop: 6 }}
          onClick={() => set({ brightness: 1, contrast: 1, grayscale: 0, flipH: false, flipV: false, borderRadiusMm: 0 })}
        >
          استعادة مظهر الصورة الأصلي
        </button>
      </div>
    </>
  );
}
