import { useEditorStore, type AlignmentMode, type DistributionMode } from '../../state/editorStore';
import { IconGroup, IconUngroup } from '../components/Icons';

const ALIGN_LABELS: { mode: AlignmentMode; label: string; glyph: string }[] = [
  { mode: 'right', label: 'محاذاة إلى اليمين', glyph: '⇥|' },
  { mode: 'hcenter', label: 'توسيط أفقي', glyph: '↔' },
  { mode: 'left', label: 'محاذاة إلى اليسار', glyph: '|⇤' },
  { mode: 'top', label: 'محاذاة إلى الأعلى', glyph: '⤒' },
  { mode: 'vcenter', label: 'توسيط عمودي', glyph: '↕' },
  { mode: 'bottom', label: 'محاذاة إلى الأسفل', glyph: '⤓' },
];

export function AlignmentBar({ count }: { count: number }) {
  const alignSelection = useEditorStore((s) => s.alignSelection);
  const distributeSelection = useEditorStore((s) => s.distributeSelection);
  const groupSelection = useEditorStore((s) => s.groupSelection);
  const ungroupSelection = useEditorStore((s) => s.ungroupSelection);

  return (
    <div className="prop-section">
      <h4>المحاذاة والتوزيع والتجميع</h4>
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(6, 1fr)', gap: 4 }}>
        {ALIGN_LABELS.map((a) => (
          <button
            key={a.mode}
            className="icon-btn"
            style={{ width: '100%', height: 30, border: '1px solid var(--border)', fontSize: 14 }}
            title={count > 1 ? `${a.label} (ضمن التحديد)` : `${a.label} (بالنسبة للصفحة)`}
            onClick={() => alignSelection(a.mode, count <= 1)}
          >
            {a.glyph}
          </button>
        ))}
      </div>
      <div style={{ display: 'flex', gap: 5, marginTop: 6 }}>
        <button
          className="btn btn-sm"
          style={{ flex: 1 }}
          disabled={count < 3}
          title={count < 3 ? 'حدد 3 عناصر أو أكثر للتوزيع المتساوي' : 'توزيع أفقي بمسافات متساوية'}
          onClick={() => distributeSelection('horizontal' satisfies DistributionMode)}
        >
          توزيع أفقي ⋯
        </button>
        <button
          className="btn btn-sm"
          style={{ flex: 1 }}
          disabled={count < 3}
          title={count < 3 ? 'حدد 3 عناصر أو أكثر للتوزيع المتساوي' : 'توزيع عمودي بمسافات متساوية'}
          onClick={() => distributeSelection('vertical' satisfies DistributionMode)}
        >
          توزيع عمودي ⋮
        </button>
      </div>
      <div style={{ display: 'flex', gap: 5, marginTop: 6 }}>
        <button className="btn btn-sm" style={{ flex: 1 }} disabled={count < 2} onClick={groupSelection}>
          <IconGroup size={14} /> تجميع
        </button>
        <button className="btn btn-sm" style={{ flex: 1 }} onClick={ungroupSelection}>
          <IconUngroup size={14} /> فك التجميع
        </button>
      </div>
      <div style={{ display: 'flex', gap: 5, marginTop: 6 }}>
        <button className="btn btn-ghost btn-sm" style={{ flex: 1, fontSize: 11 }} onClick={() => alignSelection('hcenter', true)}>
          توسيط أفقي بالصفحة
        </button>
        <button className="btn btn-ghost btn-sm" style={{ flex: 1, fontSize: 11 }} onClick={() => alignSelection('vcenter', true)}>
          توسيط عمودي بالصفحة
        </button>
      </div>
    </div>
  );
}
