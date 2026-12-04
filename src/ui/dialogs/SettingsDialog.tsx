import { BUILTIN_TEMPLATES } from '../../templates';
import { FONT_REGISTRY } from '../../fonts/registry';
import { getStorage } from '../../storage/db';
import { useEditorStore } from '../../state/editorStore';
import { Modal } from '../components/Modal';

export function SettingsDialog({ open, onClose }: { open: boolean; onClose: () => void }) {
  const settings = useEditorStore((s) => s.settings);
  const updateSettings = useEditorStore((s) => s.updateSettings);
  const storage = getStorage();

  return (
    <Modal
      open={open}
      onClose={onClose}
      title="إعدادات التطبيق"
      footer={<button className="btn btn-primary" onClick={onClose}>تم</button>}
    >
      <div className="prop-section">
        <h4>المظهر والقوالب الافتراضية</h4>
        <div className="field-row">
          <label className="field">
            <span>سمة الواجهة</span>
            <select value={settings.theme} onChange={(e) => updateSettings({ theme: e.target.value as 'dark' | 'light' })}>
              <option value="dark">داكنة احترافية (مريحة للعين)</option>
              <option value="light">فاتحة</option>
            </select>
          </label>
          <label className="field">
            <span>القالب الافتراضي لـ «إنشاء كتاب جديد»</span>
            <select value={settings.defaultTemplateId} onChange={(e) => updateSettings({ defaultTemplateId: e.target.value })}>
              {BUILTIN_TEMPLATES.map((t) => (
                <option key={t.id} value={t.id}>{t.name}</option>
              ))}
            </select>
          </label>
        </div>
        <div className="field-row">
          <label className="field">
            <span>الخط الافتراضي للنصوص الجديدة</span>
            <select value={settings.defaultFontFamily} onChange={(e) => updateSettings({ defaultFontFamily: e.target.value })}>
              {FONT_REGISTRY.map((f) => (
                <option key={f.family} value={f.family}>{f.arabicLabel}</option>
              ))}
            </select>
          </label>
          <label className="field">
            <span>حجم الخط الافتراضي (pt)</span>
            <input
              type="number"
              min={7}
              max={48}
              step={0.5}
              value={settings.defaultFontSizePt}
              onChange={(e) => updateSettings({ defaultFontSizePt: Math.max(7, Math.min(48, Number(e.target.value) || 13)) })}
            />
          </label>
        </div>
      </div>

      <div className="prop-section">
        <h4>الشبكة والالتقاط الذكي وحدود الصفحة</h4>
        <div className="field-row">
          <label className="field">
            <span>حجم خلية الشبكة (مم)</span>
            <input type="number" min={1} max={50} step={1} value={settings.gridSizeMm} onChange={(e) => updateSettings({ gridSizeMm: Math.max(1, Number(e.target.value) || 5) })} />
          </label>
          <label className="field">
            <span>دقة التصدير الافتراضية (DPI)</span>
            <select value={settings.defaultDpi} onChange={(e) => updateSettings({ defaultDpi: Number(e.target.value) })}>
              {[96, 150, 200, 300, 400, 600].map((d) => (
                <option key={d} value={d}>{d} DPI</option>
              ))}
            </select>
          </label>
        </div>
        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8 }}>
          <label className="inline-field"><input type="checkbox" checked={settings.showGrid} onChange={(e) => updateSettings({ showGrid: e.target.checked })} /><span>إظهار الشبكة</span></label>
          <label className="inline-field"><input type="checkbox" checked={settings.snapToGrid} onChange={(e) => updateSettings({ snapToGrid: e.target.checked })} /><span>التقاط إلى الشبكة</span></label>
          <label className="inline-field"><input type="checkbox" checked={settings.snapToGuides} onChange={(e) => updateSettings({ snapToGuides: e.target.checked })} /><span>التقاط ذكي للعناصر والإرشادات</span></label>
          <label className="inline-field"><input type="checkbox" checked={settings.showRulers} onChange={(e) => updateSettings({ showRulers: e.target.checked })} /><span>إظهار المساطر</span></label>
          <label className="inline-field"><input type="checkbox" checked={settings.showMargins} onChange={(e) => updateSettings({ showMargins: e.target.checked })} /><span>إظهار هوامش الصفحة</span></label>
          <label className="inline-field" title="عند إيقافه يتم منع سحب العناصر خارج حدود الورقة">
            <input type="checkbox" checked={settings.allowOutOfPage} onChange={(e) => updateSettings({ allowOutOfPage: e.target.checked })} />
            <span>السماح بتحريك عناصر خارج الصفحة</span>
          </label>
        </div>
      </div>

      <div className="prop-section">
        <h4>الحفظ التلقائي والتخزين</h4>
        <label className="field">
          <span>فترة الحفظ التلقائي بعد التوقف عن الكتابة (مللي ثانية)</span>
          <input
            type="number"
            min={300}
            max={10000}
            step={100}
            value={settings.autosaveMs}
            onChange={(e) => updateSettings({ autosaveMs: Math.max(300, Math.min(10000, Number(e.target.value) || 1200)) })}
          />
        </label>
        <div style={{ fontSize: 12, color: storage.isPersistent ? 'var(--success)' : 'var(--warning)', lineHeight: 1.6 }}>
          {storage.isPersistent
            ? '✓ التخزين المحلي الدائم (IndexedDB) فعّال: تُحفظ المشاريع والقوالب والأصول وآخر 15 نسخة تاريخية محلياً على جهازك.'
            : `تنبيه: المتصفح يعمل بوضع الذاكرة المؤقتة (${storage.lastError ?? 'IndexedDB غير متاح'}). استخدم تصدير .iqdoc لحفظ عملك في ملف.`}
        </div>
      </div>
    </Modal>
  );
}
