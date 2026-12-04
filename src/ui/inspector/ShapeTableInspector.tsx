import { useState } from 'react';
import { deleteTableCol, deleteTableRow, insertTableCol, insertTableRow, updateElement, updateTableCell } from '../../core/commands';
import { plainText, richTextToPlain } from '../../core/factory';
import type { ShapeElement, TableElement } from '../../core/types';
import { FONT_REGISTRY } from '../../fonts/registry';
import { patchSelectedElements, useEditorStore } from '../../state/editorStore';

export function ShapeInspector({ element }: { element: ShapeElement }) {
  const set = (patch: Partial<ShapeElement>, coalesce?: string) => patchSelectedElements(patch, coalesce);
  const fillVal = element.fill && element.fill !== 'transparent' ? element.fill : '#ffffff';
  const strokeVal = element.stroke ?? '#111111';
  const dashed = Boolean(element.strokeDashMm?.length);

  return (
    <div className="prop-section">
      <h4>خصائص الشكل والحدود</h4>
      <label className="field">
        <span>نوع الشكل</span>
        <select value={element.shape} onChange={(e) => set({ shape: e.target.value as ShapeElement['shape'] })}>
          <option value="rect">مستطيل</option>
          <option value="ellipse">بيضاوي / دائرة</option>
          <option value="line">خط فاصل</option>
          <option value="frame-double">إطار رسمي مزدوج</option>
          <option value="frame-ornate">إطار رسمي مزخرف بزوايا</option>
        </select>
      </label>
      {element.shape !== 'line' && !element.shape.startsWith('frame') && (
        <div style={{ display: 'flex', alignItems: 'center', gap: 6, marginBottom: 8 }}>
          <input type="color" value={fillVal} onChange={(e) => set({ fill: e.target.value })} />
          <span style={{ flex: 1, fontSize: 12, color: 'var(--text-muted)' }}>لون التعبئة</span>
          <button className="btn btn-ghost btn-sm" onClick={() => set({ fill: 'transparent' })}>شفاف</button>
        </div>
      )}
      <div style={{ display: 'flex', alignItems: 'center', gap: 6, marginBottom: 8 }}>
        <input type="color" value={strokeVal} onChange={(e) => set({ stroke: e.target.value })} />
        <span style={{ flex: 1, fontSize: 12, color: 'var(--text-muted)' }}>لون الحد / الخط</span>
        <input
          type="number"
          min={0}
          max={10}
          step={0.05}
          style={{ width: 72 }}
          title="سماكة الخط (مم)"
          value={element.strokeWidthMm}
          onChange={(e) => set({ strokeWidthMm: Math.max(0, Number(e.target.value) || 0) }, `sw:${element.id}`)}
        />
        <span style={{ fontSize: 11, color: 'var(--text-muted)' }}>مم</span>
      </div>
      <label className="inline-field" style={{ marginBottom: 8 }}>
        <input
          type="checkbox"
          checked={dashed}
          onChange={(e) => set({ strokeDashMm: e.target.checked ? [2, 1.2] : undefined })}
        />
        <span>خط متقطع (منقّط)</span>
      </label>
      {element.shape === 'rect' && (
        <label className="field">
          <span>استدارة الزوايا (مم)</span>
          <input type="number" min={0} max={40} step={0.5} value={element.cornerRadiusMm ?? 0} onChange={(e) => set({ cornerRadiusMm: Math.max(0, Number(e.target.value) || 0) })} />
        </label>
      )}
      {element.shape.startsWith('frame') && (
        <div className="field-row">
          <label className="field">
            <span>المسافة بين الإطارين (مم)</span>
            <input type="number" min={0.5} max={10} step={0.25} value={element.gapMm ?? 1.5} onChange={(e) => set({ gapMm: Math.max(0.5, Number(e.target.value) || 1.5) })} />
          </label>
          <label className="field">
            <span>حجم الزخرفة (مم)</span>
            <input type="number" min={2} max={20} step={0.5} value={element.cornerSizeMm ?? 6} onChange={(e) => set({ cornerSizeMm: Math.max(2, Number(e.target.value) || 6) })} />
          </label>
        </div>
      )}
    </div>
  );
}

export function TableInspector({ element }: { element: TableElement }) {
  const applyChange = useEditorStore((s) => s.applyChange);
  const currentPageId = useEditorStore((s) => s.currentPageId);
  const [cell, setCell] = useState<{ r: number; c: number }>({ r: 0, c: 0 });
  const set = (patch: Partial<TableElement>, coalesce?: string) => patchSelectedElements(patch, coalesce);
  const r = Math.min(cell.r, element.rows - 1);
  const c = Math.min(cell.c, element.cols - 1);
  const activeCell = element.cells[r]?.[c];

  return (
    <>
      <div className="prop-section">
        <h4>بنية الجدول ({element.rows} × {element.cols})</h4>
        <div className="field-row">
          <button className="btn btn-sm" disabled={!currentPageId} onClick={() => currentPageId && applyChange((p) => insertTableRow(p, currentPageId, element.id, element.rows))}>
            + إضافة صف
          </button>
          <button
            className="btn btn-sm"
            disabled={!currentPageId || element.rows <= 1}
            onClick={() => currentPageId && applyChange((p) => deleteTableRow(p, currentPageId, element.id, element.rows - 1))}
          >
            − حذف آخر صف
          </button>
          <button className="btn btn-sm" disabled={!currentPageId} onClick={() => currentPageId && applyChange((p) => insertTableCol(p, currentPageId, element.id, element.cols))}>
            + إضافة عمود
          </button>
          <button
            className="btn btn-sm"
            disabled={!currentPageId || element.cols <= 1}
            onClick={() => currentPageId && applyChange((p) => deleteTableCol(p, currentPageId, element.id, element.cols - 1))}
          >
            − حذف آخر عمود
          </button>
        </div>
        <div className="field-row" style={{ marginTop: 8 }}>
          <label className="field">
            <span>الصف المحدد (1..{element.rows})</span>
            <input type="number" min={1} max={element.rows} value={r + 1} onChange={(e) => setCell({ r: Math.max(0, Math.min(element.rows - 1, (Number(e.target.value) || 1) - 1)), c })} />
          </label>
          <label className="field">
            <span>العمود المحدد (1..{element.cols})</span>
            <input type="number" min={1} max={element.cols} value={c + 1} onChange={(e) => setCell({ r, c: Math.max(0, Math.min(element.cols - 1, (Number(e.target.value) || 1) - 1)) })} />
          </label>
        </div>
        <label className="field">
          <span>محتوى الخلية [صف {r + 1}، عمود {c + 1}]</span>
          <textarea
            rows={2}
            value={activeCell ? richTextToPlain(activeCell.content) : ''}
            onChange={(e) =>
              currentPageId &&
              applyChange((p) => updateTableCell(p, currentPageId, element.id, r, c, plainText(e.target.value)), `cell:${element.id}:${r}:${c}`)
            }
          />
        </label>
        <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
          <input
            type="color"
            value={activeCell?.fill ?? '#f1f5f9'}
            onChange={(e) =>
              currentPageId &&
              applyChange((p) =>
                updateElement(p, currentPageId, element.id, (el) => {
                  if (el.type !== 'table') return el;
                  const cells = el.cells.map((row, ri) => row.map((cl, ci) => (ri === r && ci === c ? { ...cl, fill: e.target.value } : cl)));
                  return { ...el, cells };
                }),
              )
            }
          />
          <span style={{ flex: 1, fontSize: 12, color: 'var(--text-muted)' }}>خلفية الخلية المحددة</span>
          <button
            className="btn btn-ghost btn-sm"
            onClick={() =>
              currentPageId &&
              applyChange((p) =>
                updateElement(p, currentPageId, element.id, (el) => {
                  if (el.type !== 'table') return el;
                  const cells = el.cells.map((row, ri) => row.map((cl, ci) => (ri === r && ci === c ? { ...cl, fill: undefined } : cl)));
                  return { ...el, cells };
                }),
              )
            }
          >
            بلا لون
          </button>
        </div>
      </div>

      <div className="prop-section">
        <h4>تنسيق الجدول والخط</h4>
        <div className="field-row">
          <label className="field">
            <span>الخط</span>
            <select value={element.defaultStyle.fontFamily} onChange={(e) => set({ defaultStyle: { ...element.defaultStyle, fontFamily: e.target.value } })}>
              {FONT_REGISTRY.map((f) => (
                <option key={f.family} value={f.family}>{f.arabicLabel}</option>
              ))}
            </select>
          </label>
          <label className="field">
            <span>حجم الخط (pt)</span>
            <input
              type="number"
              min={6}
              max={36}
              step={0.5}
              value={element.defaultStyle.fontSizePt}
              onChange={(e) => set({ defaultStyle: { ...element.defaultStyle, fontSizePt: Math.max(6, Number(e.target.value) || 11) } })}
            />
          </label>
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: 6, marginBottom: 8 }}>
          <input type="color" value={element.borderColor} onChange={(e) => set({ borderColor: e.target.value })} />
          <span style={{ flex: 1, fontSize: 12, color: 'var(--text-muted)' }}>لون حدود الجدول</span>
          <input
            type="number"
            min={0.05}
            max={3}
            step={0.05}
            style={{ width: 70 }}
            value={element.borderWidthMm}
            onChange={(e) => set({ borderWidthMm: Math.max(0.05, Number(e.target.value) || 0.25) })}
          />
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
          <input
            type="color"
            value={element.headerRowFill ?? '#e2e8f0'}
            onChange={(e) => set({ headerRowFill: e.target.value })}
          />
          <span style={{ flex: 1, fontSize: 12, color: 'var(--text-muted)' }}>لون صف العنوان الأول</span>
          <label className="inline-field">
            <span>تبطين (مم)</span>
            <input
              type="number"
              min={0}
              max={8}
              step={0.25}
              style={{ width: 60 }}
              value={element.cellPaddingMm}
              onChange={(e) => set({ cellPaddingMm: Math.max(0, Number(e.target.value) || 1) })}
            />
          </label>
        </div>
      </div>
    </>
  );
}
