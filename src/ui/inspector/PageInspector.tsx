import { useState } from 'react';
import { updatePageProps } from '../../core/commands';
import type { AssetRecord, Page } from '../../core/types';
import { PAGE_PRESETS, createPageSize } from '../../core/units';
import { BUILTIN_ASSETS } from '../../assets/builtinAssets';
import { getStorage } from '../../storage/db';
import { importImageFile } from '../../storage/imageImport';
import { useEditorStore } from '../../state/editorStore';

export function PageInspector({ page, assets }: { page: Page; assets: Record<string, AssetRecord> }) {
  const setPageSize = useEditorStore((s) => s.setPageSize);
  const setPageMargins = useEditorStore((s) => s.setPageMargins);
  const setPageBackground = useEditorStore((s) => s.setPageBackground);
  const applyChange = useEditorStore((s) => s.applyChange);
  const [scaleContent, setScaleContent] = useState(false);

  const setCustomDim = (dim: 'widthMm' | 'heightMm', val: number) => {
    const v = Math.max(30, Math.min(1200, val || 210));
    setPageSize(page.id, { ...page.size, preset: 'Custom', [dim]: v }, scaleContent);
  };

  const patterns = Object.values(BUILTIN_ASSETS).filter((a) => a.kind === 'pattern');

  return (
    <>
      <div className="prop-section">
        <h4>مقاس الصفحة الفعلي (مستقل عن التكبير)</h4>
        <label className="field">
          <span>المقاس القياسي</span>
          <select
            value={page.size.preset}
            onChange={(e) => {
              const p = e.target.value;
              if (p in PAGE_PRESETS) setPageSize(page.id, createPageSize(p as keyof typeof PAGE_PRESETS), scaleContent);
            }}
          >
            {Object.entries(PAGE_PRESETS).map(([k, v]) => (
              <option key={k} value={k}>{k} — {v.widthMm} × {v.heightMm} مم</option>
            ))}
            {page.size.preset === 'Custom' && <option value="Custom">مخصص</option>}
            {page.size.preset === 'Original' && <option value="Original">أبعاد المسح الأصلي</option>}
          </select>
        </label>
        <div className="field-row">
          <label className="field">
            <span>العرض (مم)</span>
            <input type="number" min={30} max={1200} step={1} value={Math.round(page.size.widthMm * 100) / 100} onChange={(e) => setCustomDim('widthMm', Number(e.target.value))} />
          </label>
          <label className="field">
            <span>الارتفاع (مم)</span>
            <input type="number" min={30} max={1200} step={1} value={Math.round(page.size.heightMm * 100) / 100} onChange={(e) => setCustomDim('heightMm', Number(e.target.value))} />
          </label>
        </div>
        <label className="inline-field">
          <input type="checkbox" checked={scaleContent} onChange={(e) => setScaleContent(e.target.checked)} />
          <span>تحجيم العناصر غير المقفلة تناسبياً عند تغيير المقاس</span>
        </label>
      </div>

      <div className="prop-section">
        <h4>هوامش الصفحة (مم)</h4>
        <div className="field-row">
          {(
            [
              ['top', 'الهامش العلوي'],
              ['bottom', 'الهامش السفلي'],
              ['right', 'الهامش الأيمن'],
              ['left', 'الهامش الأيسر'],
            ] as ['top' | 'bottom' | 'right' | 'left', string][]
          ).map(([k, label]) => (
            <label className="field" key={k}>
              <span>{label}</span>
              <input
                type="number"
                min={0}
                max={100}
                step={1}
                value={page.margins[k]}
                onChange={(e) => setPageMargins(page.id, { ...page.margins, [k]: Math.max(0, Math.min(100, Number(e.target.value) || 0)) })}
              />
            </label>
          ))}
        </div>
        <p style={{ fontSize: 11, color: 'var(--text-muted)', margin: 0, lineHeight: 1.5 }}>
          تظهر الهوامش كخط وردي متقطع عند تفعيل «إظهار الهوامش» وتعمل كأهداف للالتقاط الذكي.
        </p>
      </div>

      <div className="prop-section">
        <h4>خلفية الصفحة والعلامة المائية</h4>
        <div style={{ display: 'flex', alignItems: 'center', gap: 6, marginBottom: 8 }}>
          <input type="color" value={page.backgroundColor || '#ffffff'} onChange={(e) => setPageBackground(page.id, e.target.value)} />
          <span style={{ flex: 1, fontSize: 12, color: 'var(--text-muted)' }}>لون ورق الصفحة</span>
          <button className="btn btn-ghost btn-sm" onClick={() => setPageBackground(page.id, '#ffffff')}>أبيض</button>
        </div>
        <label className="field">
          <span>نقش / علامة مائية مدمجة</span>
          <select
            value={page.backgroundAssetId ?? ''}
            onChange={(e) => applyChange((p) => updatePageProps(p, page.id, { backgroundAssetId: e.target.value || undefined }))}
          >
            <option value="">بدون</option>
            {patterns.map((a) => (
              <option key={a.id} value={a.id}>{a.name}</option>
            ))}
            {Object.values(assets)
              .filter((a) => !a.builtin)
              .map((a) => (
                <option key={a.id} value={a.id}>{a.name}</option>
              ))}
          </select>
        </label>
        {page.backgroundAssetId && (
          <label className="field">
            <span>شفافية الخلفية ({Math.round(page.backgroundOpacity * 100)}%)</span>
            <input
              type="range"
              min={0.02}
              max={1}
              step={0.01}
              value={page.backgroundOpacity}
              onChange={(e) => applyChange((p) => updatePageProps(p, page.id, { backgroundOpacity: Number(e.target.value) }), `bg-op:${page.id}`)}
            />
          </label>
        )}
        <label className="btn btn-sm" style={{ width: '100%', cursor: 'pointer' }}>
          رفع صورة خلفية مخصصة
          <input
            type="file"
            accept="image/png,image/jpeg,image/webp,image/svg+xml"
            hidden
            onChange={async (e) => {
              const file = e.target.files?.[0];
              if (!file) return;
              try {
                const rec = await importImageFile(file, 'image');
                await getStorage().putAsset(rec);
                const store = useEditorStore.getState();
                store.registerAssetInProject(rec);
                store.applyChange((p) => updatePageProps(p, page.id, { backgroundAssetId: rec.id, backgroundOpacity: 0.18 }));
              } catch (err) {
                useEditorStore.getState().showToast(err instanceof Error ? err.message : 'تعذر رفع الخلفية', 'error');
              }
              e.target.value = '';
            }}
          />
        </label>
      </div>

      <div className="prop-section">
        <h4>خطوط الإرشاد اليدوية ({page.guides?.length ?? 0})</h4>
        <p style={{ fontSize: 11.5, color: 'var(--text-muted)', lineHeight: 1.6 }}>
          اسحب من المسطرة العلوية أو الجانبية لإنشاء خط إرشاد جديد. انقر نقراً مزدوجاً على أي خط إرشاد لحذفه.
        </p>
        {(page.guides?.length ?? 0) > 0 && (
          <button
            className="btn btn-sm"
            style={{ width: '100%' }}
            onClick={() => applyChange((p) => updatePageProps(p, page.id, { guides: [] }))}
          >
            مسح جميع خطوط الإرشاد في هذه الصفحة
          </button>
        )}
      </div>
    </>
  );
}
