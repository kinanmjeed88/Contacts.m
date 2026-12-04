import type { DocumentProject, Page } from '../../core/types';
import { patchSelectedElements, useEditorStore } from '../../state/editorStore';
import {
  IconBack,
  IconClose,
  IconCopy,
  IconEye,
  IconEyeOff,
  IconFront,
  IconLock,
  IconSettings,
  IconUnlock,
  IconWarning,
} from '../components/Icons';
import { AlignmentBar } from './AlignmentBar';
import { ImageInspector } from './ImageInspector';
import { PageInspector } from './PageInspector';
import { ShapeInspector, TableInspector } from './ShapeTableInspector';
import { TextInspector } from './TextInspector';

const TYPE_LABELS: Record<string, string> = {
  text: 'عنصر نصي',
  image: 'صورة / أصل بصري',
  shape: 'شكل هندسي / خط',
  table: 'جدول رسمي',
};

export function InspectorPanel({ project, page }: { project: DocumentProject; page: Page }) {
  const selectedIds = useEditorStore((s) => s.selectedIds);
  const panels = useEditorStore((s) => s.panels);
  const setPanels = useEditorStore((s) => s.setPanels);
  const textLayouts = useEditorStore((s) => s.textLayouts);
  const toggleLockSelection = useEditorStore((s) => s.toggleLockSelection);
  const toggleVisibilitySelection = useEditorStore((s) => s.toggleVisibilitySelection);
  const reorderSelection = useEditorStore((s) => s.reorderSelection);
  const copySelection = useEditorStore((s) => s.copySelection);
  const pasteClipboard = useEditorStore((s) => s.pasteClipboard);

  const selected = page.elements.filter((el) => selectedIds.includes(el.id));
  const first = selected[0];
  const sameType = selected.length > 0 && selected.every((el) => el.type === first.type);
  const anyUnlocked = selected.some((el) => !el.locked);
  const anyVisible = selected.some((el) => el.visible);
  const overflowIds = selected.filter((el) => (textLayouts.get(el.id)?.overflowMm ?? 0) > 0.25);

  const setNum = (key: 'x' | 'y' | 'width' | 'height' | 'rotation' | 'opacity', raw: string) => {
    const n = Number(raw);
    if (!Number.isFinite(n)) return;
    let v = n;
    if (key === 'width') v = Math.max(0.5, n);
    if (key === 'height') v = Math.max(0.2, n);
    if (key === 'rotation') v = ((n + 180) % 360 + 360) % 360 - 180;
    if (key === 'opacity') v = Math.max(0, Math.min(1, n));
    patchSelectedElements({ [key]: Math.round(v * 100) / 100 }, `insp:${key}:${selectedIds.join(',')}`);
  };

  return (
    <aside className={`side-panel right-panel ${panels.rightOpen ? '' : 'collapsed'}`} aria-label="لوحة خصائص العنصر المحدد">
      <div className="panel-header">
        <span>
          {selected.length === 0
            ? 'خصائص الصفحة'
            : selected.length === 1
              ? TYPE_LABELS[first.type]
              : `تحديد متعدد (${selected.length} عناصر)`}
        </span>
        <button className="icon-btn" style={{ width: 24, height: 24 }} title="طي لوحة الخصائص" onClick={() => setPanels({ rightOpen: false })}>
          <IconClose size={15} />
        </button>
      </div>

      <div className="panel-content">
        {selected.length === 0 ? (
          <>
            <div
              style={{
                padding: '9px 10px',
                borderRadius: 8,
                background: 'var(--bg-panel-2)',
                border: '1px solid var(--border)',
                fontSize: 11.5,
                color: 'var(--text-muted)',
                lineHeight: 1.6,
                marginBottom: 10,
              }}
            >
              <IconSettings size={14} style={{ verticalAlign: 'middle', marginLeft: 4 }} />
              انقر أي عنصر على الصفحة لتحرير خصائصه هنا، أو حرّر خصائص الصفحة الحالية أدناه.
            </div>
            <PageInspector page={page} assets={project.assets} />
          </>
        ) : (
          <>
            <label className="field">
              <span>اسم الطبقة</span>
              <input
                type="text"
                value={selected.length === 1 ? first.name : `${selected.length} عناصر محددة`}
                disabled={selected.length > 1}
                onChange={(e) => patchSelectedElements({ name: e.target.value.slice(0, 80) }, `name:${first.id}`)}
              />
            </label>

            <div style={{ display: 'flex', gap: 3, marginBottom: 10, flexWrap: 'wrap' }}>
              <button className="icon-btn" title="إلى الأمام تماماً" onClick={() => reorderSelection('front')}><IconFront size={16} /></button>
              <button className="icon-btn" title="خطوة للأمام" onClick={() => reorderSelection('forward')}><span style={{ fontSize: 11 }}>+1</span></button>
              <button className="icon-btn" title="خطوة للخلف" onClick={() => reorderSelection('backward')}><span style={{ fontSize: 11 }}>−1</span></button>
              <button className="icon-btn" title="إلى الخلف تماماً" onClick={() => reorderSelection('back')}><IconBack size={16} /></button>
              <div className="tool-sep" />
              <button className={`icon-btn ${!anyUnlocked ? 'active' : ''}`} title={anyUnlocked ? 'قفل التحديد' : 'إلغاء قفل التحديد'} onClick={toggleLockSelection}>
                {anyUnlocked ? <IconUnlock size={16} /> : <IconLock size={16} />}
              </button>
              <button className="icon-btn" title={anyVisible ? 'إخفاء التحديد' : 'إظهار التحديد'} onClick={toggleVisibilitySelection}>
                {anyVisible ? <IconEye size={16} /> : <IconEyeOff size={16} />}
              </button>
              {project.pages.length > 1 && (
                <select
                  defaultValue=""
                  title="نسخ العناصر المحددة إلى صفحة أخرى"
                  style={{ width: 'auto', minHeight: 30, fontSize: 11.5, flex: 1 }}
                  onChange={(e) => {
                    if (!e.target.value) return;
                    copySelection();
                    pasteClipboard(e.target.value);
                    e.target.value = '';
                  }}
                >
                  <option value="">نسخ إلى صفحة...</option>
                  {project.pages
                    .filter((p) => p.id !== page.id)
                    .map((p, i) => (
                      <option key={p.id} value={p.id}>
                        <IconCopy size={12} /> {p.name} ({i + 1})
                      </option>
                    ))}
                </select>
              )}
            </div>

            {overflowIds.length > 0 && (
              <div
                style={{
                  padding: '8px 10px',
                  borderRadius: 8,
                  background: 'rgba(239,68,68,0.1)',
                  border: '1px solid rgba(239,68,68,0.4)',
                  fontSize: 11.5,
                  lineHeight: 1.55,
                  marginBottom: 10,
                  display: 'flex',
                  gap: 6,
                }}
              >
                <IconWarning size={16} style={{ color: 'var(--danger)', flexShrink: 0 }} />
                <span>
                  النص يتجاوز ارتفاع الإطار بمقدار {Math.max(...overflowIds.map((el) => textLayouts.get(el.id)?.overflowMm ?? 0)).toFixed(1)} مم
                  ولن يظهر كاملاً عند التصدير. اسحب المقبض السفلي للأسفل، أو فعّل «تصغير الخط تلقائياً».
                </span>
              </div>
            )}

            <div className="prop-section">
              <h4>الموضع والأبعاد والدوران (مم)</h4>
              <div className="field-row-4">
                <label className="field">
                  <span>X</span>
                  <input type="number" step={0.5} value={Math.round(first.x * 100) / 100} onChange={(e) => setNum('x', e.target.value)} />
                </label>
                <label className="field">
                  <span>Y</span>
                  <input type="number" step={0.5} value={Math.round(first.y * 100) / 100} onChange={(e) => setNum('y', e.target.value)} />
                </label>
                <label className="field">
                  <span>العرض</span>
                  <input type="number" step={0.5} min={0.5} value={Math.round(first.width * 100) / 100} onChange={(e) => setNum('width', e.target.value)} />
                </label>
                <label className="field">
                  <span>الارتفاع</span>
                  <input type="number" step={0.5} min={0.2} value={Math.round(first.height * 100) / 100} onChange={(e) => setNum('height', e.target.value)} />
                </label>
              </div>
              <div className="field-row">
                <label className="field">
                  <span>الدوران (درجة °)</span>
                  <div style={{ display: 'flex', gap: 4 }}>
                    <input type="number" step={1} value={Math.round(first.rotation * 10) / 10} onChange={(e) => setNum('rotation', e.target.value)} />
                    <button className="btn btn-sm" style={{ padding: '3px 7px' }} title="تدوير 90°" onClick={() => setNum('rotation', String(first.rotation + 90))}>
                      90°
                    </button>
                  </div>
                </label>
                <label className="field">
                  <span>التعتيم ({Math.round(first.opacity * 100)}%)</span>
                  <input type="range" min={0.05} max={1} step={0.01} value={first.opacity} onChange={(e) => setNum('opacity', e.target.value)} />
                </label>
              </div>
              <label className="inline-field">
                <input
                  type="checkbox"
                  checked={selected.every((el) => el.includeInExport)}
                  onChange={(e) => patchSelectedElements({ includeInExport: e.target.checked })}
                />
                <span>تضمين هذا العنصر في التصدير والطباعة النهائية</span>
              </label>
            </div>

            <AlignmentBar count={selected.length} />

            {sameType && first.type === 'text' && <TextInspector element={first} />}
            {sameType && first.type === 'image' && <ImageInspector element={first} project={project} />}
            {sameType && first.type === 'shape' && <ShapeInspector element={first} />}
            {sameType && first.type === 'table' && <TableInspector element={first} />}
            {!sameType && (
              <p style={{ fontSize: 12, color: 'var(--text-muted)', lineHeight: 1.6 }}>
                التحديد يضم أنواعاً مختلفة من العناصر. استخدم أدوات المحاذاة والتوزيع والترتيب أعلاه، أو حدد عنصراً واحداً لتحرير خصائصه النوعية.
              </p>
            )}
          </>
        )}
      </div>
    </aside>
  );
}
