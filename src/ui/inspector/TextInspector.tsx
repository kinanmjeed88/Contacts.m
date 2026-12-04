import { useEffect, useState } from 'react';
import { applyTextStyleToElement, updateElement } from '../../core/commands';
import { plainToRichPreservingStyle, richTextToPlain } from '../../core/factory';
import { applyStyleToRange, patchParagraphs, setParagraphListType } from '../../core/richTextOps';
import type { ListType, TextAlign, TextDirection, TextElement, TextStyle, VerticalAlign } from '../../core/types';
import { FONT_REGISTRY } from '../../fonts/registry';
import {
  loadCustomColors,
  loadSavedTextStyles,
  makeSavedTextStyle,
  OFFICIAL_COLOR_SWATCHES,
  rememberCustomColor,
  saveSavedTextStyles,
  type SavedTextStyle,
} from '../../storage/presets';
import { patchSelectedElements, useEditorStore } from '../../state/editorStore';
import {
  IconAlignCenter,
  IconAlignJustify,
  IconAlignLeft,
  IconAlignRight,
  IconBold,
  IconItalic,
  IconListBullet,
  IconListNumber,
  IconStrike,
  IconTrash,
  IconUnderline,
} from '../components/Icons';

export function patchTextSelection(updater: (el: TextElement, useRange: boolean) => TextElement, coalesceKey?: string) {
  const store = useEditorStore.getState();
  const { currentPageId, selectedIds, project, textRange } = store;
  if (!currentPageId || !project) return;
  const page = project.pages.find((p) => p.id === currentPageId);
  if (!page) return;
  const hasRange = Boolean(textRange && (textRange.startPara !== textRange.endPara || textRange.startOffset !== textRange.endOffset));
  const ids = new Set(selectedIds);
  store.applyChange((p) => {
    let next = p;
    for (const el of page.elements) {
      if (ids.has(el.id) && el.type === 'text') {
        const updated = updater(el, hasRange);
        if (updated !== el) next = updateElement(next, currentPageId, el.id, () => updated);
      }
    }
    return next;
  }, coalesceKey);
}

export function TextInspector({ element }: { element: TextElement }) {
  const textRange = useEditorStore((s) => s.textRange);
  const editingTextId = useEditorStore((s) => s.editingTextId);
  const [savedStyles, setSavedStyles] = useState<SavedTextStyle[]>([]);
  const [customColors, setCustomColors] = useState<string[]>([]);
  const [styleName, setStyleName] = useState('');

  useEffect(() => {
    void loadSavedTextStyles().then(setSavedStyles);
    void loadCustomColors().then(setCustomColors);
  }, []);

  const st = element.defaultStyle;
  const rangeActive = Boolean(
    editingTextId === element.id && textRange && (textRange.startPara !== textRange.endPara || textRange.startOffset !== textRange.endOffset),
  );

  const setStyle = (patch: Partial<TextStyle>, coalesceKey?: string) => {
    patchTextSelection(
      (el, useRange) =>
        useRange && textRange
          ? { ...el, content: applyStyleToRange(el.content, textRange, patch) }
          : applyTextStyleToElement(el, patch, true),
      coalesceKey,
    );
  };

  const setProp = <K extends keyof TextElement>(key: K, value: TextElement[K], coalesceKey?: string) => {
    patchSelectedElements({ [key]: value } as Partial<TextElement>, coalesceKey);
  };

  const setPadding = (side: 'top' | 'right' | 'bottom' | 'left', value: number) => {
    patchSelectedElements(
      { paddingMm: { ...element.paddingMm, [side]: Math.max(0, value) } } as Partial<TextElement>,
      `pad:${element.id}:${side}`,
    );
  };

  const setList = (listType: ListType) => {
    patchTextSelection((el) => {
      if (rangeActive && textRange) {
        const cur = el.content.paragraphs[textRange.startPara]?.listType ?? 'none';
        return {
          ...el,
          content: patchParagraphs(el.content, textRange.startPara, textRange.endPara, {
            listType: cur === listType ? 'none' : listType,
          }),
        };
      }
      return { ...el, content: setParagraphListType(el.content, listType) };
    });
  };

  const onColorPicked = (color: string) => {
    setStyle({ color }, `color:${element.id}`);
    void rememberCustomColor(color).then(setCustomColors);
  };

  const applySavedStyle = (id: string) => {
    const preset = savedStyles.find((s) => s.id === id);
    if (!preset) return;
    patchTextSelection((el) => ({
      ...applyTextStyleToElement(el, preset.style, true),
      lineHeight: preset.lineHeight,
      align: preset.align,
    }));
    useEditorStore.getState().showToast(`تم تطبيق النمط «${preset.name}»`, 'success');
  };

  const saveCurrentStyle = async () => {
    const item = makeSavedTextStyle(styleName || `نمط ${st.fontFamily} ${st.fontSizePt}`, st, element.lineHeight, element.align);
    const next = [...savedStyles, item];
    setSavedStyles(next);
    setStyleName('');
    await saveSavedTextStyles(next);
    useEditorStore.getState().showToast(`تم حفظ النمط «${item.name}» في مكتبة الأنماط`, 'success');
  };

  const selectedFont = FONT_REGISTRY.some((f) => f.family === st.fontFamily) ? st.fontFamily : st.fontFamily === 'Times New Roman' ? 'Noto Serif' : st.fontFamily;
  const plain = richTextToPlain(element.content);

  return (
    <>
      <div className="prop-section">
        <h4>
          <span>النمط والخط</span>
          {rangeActive && <span className="badge badge-accent">يُطبَّق على النص المحدد</span>}
        </h4>
        <label className="field">
          <span>الأنماط النصية المحفوظة</span>
          <select defaultValue="" onChange={(e) => applySavedStyle(e.target.value)}>
            <option value="">اختر نمطاً جاهزاً...</option>
            {savedStyles.map((s) => (
              <option key={s.id} value={s.id}>
                {s.name}
              </option>
            ))}
          </select>
        </label>
        <div className="field-row">
          <label className="field">
            <span>نوع الخط</span>
            <select
              value={FONT_REGISTRY.some((f) => f.family === selectedFont) ? selectedFont : 'Amiri'}
              onChange={(e) => setStyle({ fontFamily: e.target.value })}
            >
              {!FONT_REGISTRY.some((f) => f.family === selectedFont) && <option value="Amiri">{selectedFont} (احتياطي)</option>}
              {FONT_REGISTRY.map((f) => (
                <option key={f.family} value={f.family} style={{ fontFamily: f.family }}>
                  {f.arabicLabel}
                </option>
              ))}
            </select>
          </label>
          <label className="field">
            <span>الحجم (نقطة pt)</span>
            <input
              type="number"
              min={5}
              max={96}
              step={0.5}
              value={st.fontSizePt}
              onChange={(e) => setStyle({ fontSizePt: Math.max(5, Math.min(96, Number(e.target.value) || 12)) }, `fs:${element.id}`)}
            />
          </label>
        </div>

        <div style={{ display: 'flex', gap: 3, marginBottom: 8, flexWrap: 'wrap' }}>
          <button className={`icon-btn ${st.bold ? 'active' : ''}`} title="غامق (Ctrl+B)" onClick={() => setStyle({ bold: !st.bold })}>
            <IconBold size={16} />
          </button>
          <button className={`icon-btn ${st.italic ? 'active' : ''}`} title="مائل" onClick={() => setStyle({ italic: !st.italic })}>
            <IconItalic size={16} />
          </button>
          <button className={`icon-btn ${st.underline ? 'active' : ''}`} title="تسطير" onClick={() => setStyle({ underline: !st.underline })}>
            <IconUnderline size={16} />
          </button>
          <button className={`icon-btn ${st.strike ? 'active' : ''}`} title="يتوسطه خط" onClick={() => setStyle({ strike: !st.strike })}>
            <IconStrike size={16} />
          </button>
          <div className="tool-sep" />
          {(
            [
              ['right', 'محاذاة لليمين', <IconAlignRight key="r" size={16} />],
              ['center', 'توسيط', <IconAlignCenter key="c" size={16} />],
              ['left', 'محاذاة لليسار', <IconAlignLeft key="l" size={16} />],
              ['justify', 'ضبط (تناسق الكشيدة)', <IconAlignJustify key="j" size={16} />],
            ] as [TextAlign, string, React.ReactNode][]
          ).map(([align, title, icon]) => (
            <button key={align} className={`icon-btn ${element.align === align ? 'active' : ''}`} title={title} onClick={() => setProp('align', align)}>
              {icon}
            </button>
          ))}
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginBottom: 6 }}>
          <input type="color" value={st.color} onChange={(e) => onColorPicked(e.target.value)} title="لون الخط" />
          <span className="field-label" style={{ flex: 1 }}>لون الخط {st.color.toUpperCase()}</span>
          <input
            type="color"
            value={st.highlightColor ?? '#ffff00'}
            onChange={(e) => setStyle({ highlightColor: e.target.value })}
            title="لون تظليل الخلفية للنص المحدد"
          />
          <button className="btn btn-ghost btn-sm" disabled={!st.highlightColor} onClick={() => setStyle({ highlightColor: undefined })}>
            بلا تظليل
          </button>
        </div>
        <div style={{ display: 'flex', flexWrap: 'wrap', gap: 4, marginBottom: 6 }}>
          {[...OFFICIAL_COLOR_SWATCHES, ...customColors.filter((c) => !OFFICIAL_COLOR_SWATCHES.includes(c))].map((c) => (
            <button
              key={c}
              title={c}
              onClick={() => onColorPicked(c)}
              style={{
                width: 20, height: 20, borderRadius: 4, background: c,
                border: st.color.toLowerCase() === c.toLowerCase() ? '2px solid var(--accent)' : '1px solid var(--border-strong)',
              }}
            />
          ))}
        </div>

        <div style={{ display: 'flex', gap: 5 }}>
          <input type="text" placeholder="اسم النمط لحفظه..." value={styleName} onChange={(e) => setStyleName(e.target.value)} style={{ minHeight: 28, fontSize: 12 }} />
          <button className="btn btn-sm" onClick={() => void saveCurrentStyle()}>حفظ كنمط</button>
        </div>
        {savedStyles.some((s) => !s.id.startsWith('preset-')) && (
          <div style={{ display: 'flex', gap: 4, flexWrap: 'wrap', marginTop: 6 }}>
            {savedStyles.filter((s) => !s.id.startsWith('preset-')).map((s) => (
              <span key={s.id} className="badge">
                {s.name}
                <button
                  style={{ background: 'none', border: 'none', color: 'var(--danger)', padding: 0, display: 'inline-flex' }}
                  title="حذف هذا النمط المحفوظ"
                  onClick={() => {
                    const next = savedStyles.filter((x) => x.id !== s.id);
                    setSavedStyles(next);
                    void saveSavedTextStyles(next);
                  }}
                >
                  <IconTrash size={11} />
                </button>
              </span>
            ))}
          </div>
        )}
      </div>

      <div className="prop-section">
        <h4>الفقرات والتدفق</h4>
        <div className="field-row-4" style={{ marginBottom: 8 }}>
          <label className="field">
            <span>ارتفاع السطر</span>
            <input type="number" min={0.8} max={3} step={0.05} value={element.lineHeight} onChange={(e) => setProp('lineHeight', Math.max(0.8, Number(e.target.value) || 1.3), `lh:${element.id}`)} />
          </label>
          <label className="field">
            <span>تباعد الأحرف pt</span>
            <input type="number" min={-2} max={10} step={0.1} value={element.letterSpacingPt} onChange={(e) => setProp('letterSpacingPt', Number(e.target.value) || 0, `ls:${element.id}`)} />
          </label>
          <label className="field">
            <span>بين الفقرات pt</span>
            <input type="number" min={0} max={40} step={0.5} value={element.paragraphSpacingPt} onChange={(e) => setProp('paragraphSpacingPt', Math.max(0, Number(e.target.value) || 0), `ps:${element.id}`)} />
          </label>
          <label className="field">
            <span>الاتجاه</span>
            <select value={element.direction} onChange={(e) => setProp('direction', e.target.value as TextDirection)}>
              <option value="rtl">RTL</option>
              <option value="ltr">LTR</option>
              <option value="auto">تلقائي</option>
            </select>
          </label>
        </div>
        <div className="field-row">
          <label className="field">
            <span>المحاذاة العمودية</span>
            <select value={element.verticalAlign} onChange={(e) => setProp('verticalAlign', e.target.value as VerticalAlign)}>
              <option value="top">أعلى الإطار</option>
              <option value="middle">منتصف الإطار</option>
              <option value="bottom">أسفل الإطار</option>
            </select>
          </label>
          <label className="field">
            <span>القوائم والترقيم</span>
            <div style={{ display: 'flex', gap: 3 }}>
              <button className="icon-btn" title="قائمة نقطية" onClick={() => setList('bullet')}><IconListBullet size={15} /></button>
              <button className="icon-btn" title="ترقيم عربي ١، ٢" onClick={() => setList('arabic-indic')}><IconListNumber size={15} /></button>
              <button className="icon-btn" title="ترقيم لاتيني 1. 2." onClick={() => setList('decimal')}><span style={{ fontSize: 11 }}>1.</span></button>
              <button className="icon-btn" title="بدون قائمة" onClick={() => setList('none')}><span style={{ fontSize: 11 }}>—</span></button>
            </div>
          </label>
        </div>
        <label className="inline-field" style={{ marginBottom: 6 }}>
          <input type="checkbox" checked={element.wrap} onChange={(e) => setProp('wrap', e.target.checked)} />
          <span>التفاف تلقائي للنص داخل عرض الإطار</span>
        </label>
        <label className="inline-field" style={{ marginBottom: 8 }}>
          <input type="checkbox" checked={element.autoFit === 'shrink'} onChange={(e) => setProp('autoFit', e.target.checked ? 'shrink' : 'none')} />
          <span>تصغير الخط تلقائياً ليتناسب مع ارتفاع الإطار (Fit-to-box)</span>
        </label>
        <span className="field-label">الهوامش الداخلية للإطار (مم): أعلى / يمين / أسفل / يسار</span>
        <div className="field-row-4">
          {(['top', 'right', 'bottom', 'left'] as const).map((side) => (
            <input
              key={side}
              type="number"
              min={0}
              step={0.5}
              value={element.paddingMm?.[side] ?? 0}
              title={side}
              onChange={(e) => setPadding(side, Number(e.target.value) || 0)}
            />
          ))}
        </div>
      </div>

      <div className="prop-section">
        <h4>الخلفية والفاصل السفلي</h4>
        <div style={{ display: 'flex', alignItems: 'center', gap: 6, marginBottom: 6 }}>
          <input
            type="color"
            value={element.backgroundColor && element.backgroundColor !== 'transparent' ? element.backgroundColor : '#ffffff'}
            onChange={(e) => setProp('backgroundColor', e.target.value)}
          />
          <span style={{ flex: 1, fontSize: 12, color: 'var(--text-muted)' }}>لون خلفية إطار النص</span>
          <button className="btn btn-ghost btn-sm" onClick={() => setProp('backgroundColor', undefined)}>شفاف</button>
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
          <input
            type="color"
            value={element.borderBottom?.color ?? '#111111'}
            onChange={(e) =>
              setProp('borderBottom', { color: e.target.value, widthMm: element.borderBottom?.widthMm || 0.4 })
            }
          />
          <span style={{ flex: 1, fontSize: 12, color: 'var(--text-muted)' }}>خط فاصل أسفل النص</span>
          <input
            type="number"
            min={0}
            step={0.1}
            style={{ width: 64 }}
            value={element.borderBottom?.widthMm ?? 0}
            onChange={(e) => {
              const w = Math.max(0, Number(e.target.value) || 0);
              setProp('borderBottom', w > 0 ? { color: element.borderBottom?.color ?? '#111111', widthMm: w } : undefined);
            }}
            title="سماكة الخط بالمم (0 = بدون)"
          />
        </div>
      </div>

      <div className="prop-section">
        <h4>
          <span>محتوى النص الكامل</span>
          <button className="btn btn-ghost btn-sm" onClick={() => useEditorStore.getState().setEditingText(element.id)}>
            تحرير على الصفحة
          </button>
        </h4>
        <textarea
          rows={Math.min(8, Math.max(2, plain.split('\n').length + 1))}
          value={plain}
          onChange={(e) =>
            patchTextSelection((el) => ({ ...el, content: plainToRichPreservingStyle(e.target.value, el.content) }), `insp-text:${element.id}`)
          }
          style={{ fontFamily: `"${st.fontFamily}", serif`, fontSize: 14, lineHeight: 1.6 }}
        />
      </div>
    </>
  );
}
