import { useEffect, useState } from 'react';
import { parseZoomInput, stepZoom } from '../../engine/viewport';
import { useEditorStore } from '../../state/editorStore';
import { IconFitPage, IconFitWidth, IconMinus, IconPlus } from '../components/Icons';

export function ZoomHud() {
  const zoom = useEditorStore((s) => s.viewport.zoom);
  const fitViewport = useEditorStore((s) => s.fitViewport);
  const setViewport = useEditorStore((s) => s.setViewport);
  const wheelMode = useEditorStore((s) => s.wheelMode);
  const setWheelMode = useEditorStore((s) => s.setWheelMode);
  const [draft, setDraft] = useState(`${Math.round(zoom * 100)}%`);
  const [editing, setEditing] = useState(false);

  useEffect(() => {
    if (!editing) setDraft(`${Math.round(zoom * 100)}%`);
  }, [zoom, editing]);

  const commit = () => {
    const parsed = parseZoomInput(draft);
    if (parsed !== null) setViewport({ zoom: parsed });
    else setDraft(`${Math.round(zoom * 100)}%`);
    setEditing(false);
  };

  return (
    <div className="zoom-hud" onPointerDown={(e) => e.stopPropagation()} onDoubleClick={(e) => e.stopPropagation()}>
      <button className="icon-btn" style={{ width: 28, height: 28 }} title="تصغير" onClick={() => setViewport({ zoom: stepZoom(zoom, -1) })}>
        <IconMinus size={15} />
      </button>
      <input
        type="text"
        value={draft}
        aria-label="نسبة التكبير"
        onFocus={(e) => {
          setEditing(true);
          e.currentTarget.select();
        }}
        onChange={(e) => setDraft(e.target.value)}
        onBlur={commit}
        onKeyDown={(e) => {
          e.stopPropagation();
          if (e.key === 'Enter') {
            commit();
            e.currentTarget.blur();
          } else if (e.key === 'Escape') {
            setDraft(`${Math.round(zoom * 100)}%`);
            setEditing(false);
            e.currentTarget.blur();
          }
        }}
      />
      <button className="icon-btn" style={{ width: 28, height: 28 }} title="تكبير" onClick={() => setViewport({ zoom: stepZoom(zoom, 1) })}>
        <IconPlus size={15} />
      </button>
      <div className="tool-sep" />
      <button className="btn btn-ghost btn-sm" onClick={() => fitViewport('page')} title="ملاءمة الصفحة كاملة">
        <IconFitPage size={15} />
        <span>ملاءمة</span>
      </button>
      <button className="icon-btn" style={{ width: 28, height: 28 }} onClick={() => fitViewport('width')} title="ملاءمة العرض">
        <IconFitWidth size={15} />
      </button>
      <button className="btn btn-ghost btn-sm" onClick={() => fitViewport('100')} title="الحجم الفعلي 100%">
        100%
      </button>
      <button
        className={`btn btn-ghost btn-sm ${wheelMode === 'zoom' ? 'active' : ''}`}
        style={wheelMode === 'zoom' ? { color: 'var(--accent)' } : undefined}
        onClick={() => setWheelMode(wheelMode === 'zoom' ? 'scroll' : 'zoom')}
        title="تبديل سلوك عجلة الفأرة بين التمرير والتكبير"
      >
        {wheelMode === 'zoom' ? 'العجلة: تكبير' : 'العجلة: تمرير'}
      </button>
    </div>
  );
}
