import { useState } from 'react';
import { moveLayerToIndex, setElementsFlag, updateElement } from '../../core/commands';
import { elementSummary } from '../../core/factory';
import type { DocElement, Page } from '../../core/types';
import { normalizeZIndexes } from '../../core/factory';
import { useEditorStore } from '../../state/editorStore';
import {
  IconBack,
  IconCopy,
  IconEye,
  IconEyeOff,
  IconFront,
  IconGroup,
  IconImage,
  IconLayers,
  IconLine,
  IconLock,
  IconRect,
  IconTable,
  IconText,
  IconTrash,
  IconUngroup,
  IconUnlock,
} from '../components/Icons';

function TypeIcon({ el }: { el: DocElement }) {
  if (el.type === 'text') return <IconText size={14} />;
  if (el.type === 'image') return <IconImage size={14} />;
  if (el.type === 'table') return <IconTable size={14} />;
  if (el.shape === 'line') return <IconLine size={14} />;
  return <IconRect size={14} />;
}

export function LayersPanel({ page }: { page: Page }) {
  const selectedIds = useEditorStore((s) => s.selectedIds);
  const setSelection = useEditorStore((s) => s.setSelection);
  const applyChange = useEditorStore((s) => s.applyChange);
  const [dragId, setDragId] = useState<string | null>(null);
  const [overId, setOverId] = useState<string | null>(null);
  const [renamingId, setRenamingId] = useState<string | null>(null);
  const [draftName, setDraftName] = useState('');
  const [filter, setFilter] = useState('');

  const topFirst = normalizeZIndexes(page.elements).reverse();
  const visibleList = filter.trim()
    ? topFirst.filter((el) => `${el.name} ${elementSummary(el)}`.includes(filter.trim()))
    : topFirst;

  const toggleFlag = (el: DocElement, key: 'visible' | 'locked') => {
    applyChange((p) => setElementsFlag(p, page.id, [el.id], key, !el[key]));
  };

  return (
    <div>
      <div style={{ display: 'flex', gap: 4, marginBottom: 8 }}>
        <input
          type="search"
          placeholder="تصفية الطبقات..."
          value={filter}
          onChange={(e) => setFilter(e.target.value)}
          style={{ minHeight: 28, fontSize: 12 }}
        />
      </div>

      <div style={{ display: 'flex', gap: 2, flexWrap: 'wrap', marginBottom: 10 }}>
        <button className="icon-btn" style={{ width: 28, height: 28 }} title="إلى الأمام تماماً" disabled={!selectedIds.length} onClick={() => useEditorStore.getState().reorderSelection('front')}>
          <IconFront size={15} />
        </button>
        <button className="icon-btn" style={{ width: 28, height: 28 }} title="إلى الخلف تماماً" disabled={!selectedIds.length} onClick={() => useEditorStore.getState().reorderSelection('back')}>
          <IconBack size={15} />
        </button>
        <button className="icon-btn" style={{ width: 28, height: 28 }} title="تجميع (Ctrl+G)" disabled={selectedIds.length < 2} onClick={() => useEditorStore.getState().groupSelection()}>
          <IconGroup size={15} />
        </button>
        <button className="icon-btn" style={{ width: 28, height: 28 }} title="فك التجميع (Ctrl+Shift+G)" disabled={!selectedIds.length} onClick={() => useEditorStore.getState().ungroupSelection()}>
          <IconUngroup size={15} />
        </button>
        <button className="icon-btn" style={{ width: 28, height: 28 }} title="تكرار" disabled={!selectedIds.length} onClick={() => useEditorStore.getState().duplicateSelection()}>
          <IconCopy size={15} />
        </button>
        <button className="icon-btn danger" style={{ width: 28, height: 28 }} title="حذف" disabled={!selectedIds.length} onClick={() => useEditorStore.getState().deleteSelection()}>
          <IconTrash size={15} />
        </button>
      </div>

      <div className="inline-field" style={{ justifyContent: 'space-between', marginBottom: 6, fontSize: 11 }}>
        <span>{topFirst.length} طبقة (الأعلى أولاً)</span>
        <span>z-index</span>
      </div>

      {visibleList.map((el) => {
        const selected = selectedIds.includes(el.id);
        const idx = topFirst.findIndex((x) => x.id === el.id);
        return (
          <div
            key={el.id}
            className={`layer-row ${selected ? 'selected' : ''} ${!el.visible ? 'is-hidden' : ''} ${overId === el.id && dragId !== el.id ? 'drag-over' : ''}`}
            draggable={!filter.trim()}
            onDragStart={(e) => {
              setDragId(el.id);
              e.dataTransfer.effectAllowed = 'move';
            }}
            onDragOver={(e) => {
              e.preventDefault();
              setOverId(el.id);
            }}
            onDragLeave={() => setOverId(null)}
            onDrop={(e) => {
              e.preventDefault();
              if (dragId && dragId !== el.id) applyChange((p) => moveLayerToIndex(p, page.id, dragId, idx));
              setDragId(null);
              setOverId(null);
            }}
            onDragEnd={() => {
              setDragId(null);
              setOverId(null);
            }}
            onClick={(e) => setSelection([el.id], e.shiftKey || e.ctrlKey || e.metaKey)}
            onDoubleClick={(e) => {
              e.stopPropagation();
              if (el.type === 'text' && !el.locked) useEditorStore.getState().setEditingText(el.id);
            }}
            title={`${el.name}\nz=${el.zIndex} — انقر نقراً مزدوجاً لتحرير النص`}
          >
            <span style={{ color: 'var(--text-muted)', display: 'inline-flex', flexShrink: 0 }}>
              <TypeIcon el={el} />
            </span>
            {renamingId === el.id ? (
              <input
                type="text"
                value={draftName}
                autoFocus
                style={{ minHeight: 22, padding: '1px 5px', fontSize: 12 }}
                onClick={(e) => e.stopPropagation()}
                onChange={(e) => setDraftName(e.target.value)}
                onBlur={() => {
                  if (draftName.trim()) applyChange((p) => updateElement(p, page.id, el.id, (cur) => ({ ...cur, name: draftName.trim().slice(0, 80) })));
                  setRenamingId(null);
                }}
                onKeyDown={(e) => {
                  e.stopPropagation();
                  if (e.key === 'Enter') e.currentTarget.blur();
                  if (e.key === 'Escape') setRenamingId(null);
                }}
              />
            ) : (
              <span
                className="layer-name"
                onContextMenu={(e) => {
                  e.preventDefault();
                  setRenamingId(el.id);
                  setDraftName(el.name);
                }}
                title="زر الفأرة الأيمن لإعادة التسمية — اسحب لتغيير الترتيب"
              >
                {el.name || elementSummary(el)}
              </span>
            )}
            <button
              className="icon-btn"
              title={el.visible ? 'إخفاء الطبقة' : 'إظهار الطبقة'}
              onClick={(e) => {
                e.stopPropagation();
                toggleFlag(el, 'visible');
              }}
            >
              {el.visible ? <IconEye size={13} /> : <IconEyeOff size={13} />}
            </button>
            <button
              className="icon-btn"
              title={el.locked ? 'إلغاء القفل' : 'قفل الطبقة'}
              style={el.locked ? { color: 'var(--warning)' } : undefined}
              onClick={(e) => {
                e.stopPropagation();
                toggleFlag(el, 'locked');
              }}
            >
              {el.locked ? <IconLock size={13} /> : <IconUnlock size={13} />}
            </button>
          </div>
        );
      })}

      {!topFirst.length && (
        <div className="empty-state">
          <IconLayers size={28} />
          <div>لا توجد طبقات بعد. أضف نصاً أو صورة من الشريط العلوي.</div>
        </div>
      )}
    </div>
  );
}
