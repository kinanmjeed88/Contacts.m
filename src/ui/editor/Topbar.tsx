import { useEffect, useRef, useState, type ReactNode } from 'react';
import { updateElement } from '../../core/commands';
import { setProjectTemplateMode } from '../../templates';
import { getStorage } from '../../storage/db';
import { importImageFile } from '../../storage/imageImport';
import { saveProjectImmediately, useEditorStore, type EditorTool } from '../../state/editorStore';
import {
  IconChevronDown,
  IconCompare,
  IconCopy,
  IconCut,
  IconDuplicate,
  IconExport,
  IconEye,
  IconEyeOff,
  IconFrame,
  IconGrid,
  IconGroup,
  IconHistory,
  IconHome,
  IconImage,
  IconLayers,
  IconLine,
  IconLock,
  IconPan,
  IconPanelLeft,
  IconPanelRight,
  IconPaste,
  IconPrint,
  IconRect,
  IconRedo,
  IconSave,
  IconSelect,
  IconSettings,
  IconTable,
  IconTemplate,
  IconText,
  IconTrash,
  IconUndo,
  IconUnlock,
} from '../components/Icons';

function Dropdown({ label, icon, children, primary = false }: { label: string; icon?: ReactNode; children: (close: () => void) => ReactNode; primary?: boolean }) {
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (!open) return;
    const onDoc = (e: MouseEvent) => {
      if (ref.current && !ref.current.contains(e.target as Node)) setOpen(false);
    };
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setOpen(false);
    };
    document.addEventListener('mousedown', onDoc);
    document.addEventListener('keydown', onKey);
    return () => {
      document.removeEventListener('mousedown', onDoc);
      document.removeEventListener('keydown', onKey);
    };
  }, [open]);

  return (
    <div ref={ref} style={{ position: 'relative', flexShrink: 0 }}>
      <button
        className={`btn btn-sm ${primary ? 'btn-primary' : 'btn-ghost'}`}
        style={open && !primary ? { background: 'var(--bg-hover)' } : undefined}
        onClick={() => setOpen((v) => !v)}
        aria-expanded={open}
      >
        {icon}
        <span>{label}</span>
        <IconChevronDown size={13} />
      </button>
      {open && (
        <div
          style={{
            position: 'absolute', top: 'calc(100% + 5px)', right: 0, minWidth: 210, zIndex: 50,
            background: 'var(--bg-panel)', border: '1px solid var(--border-strong)', borderRadius: 8,
            boxShadow: 'var(--shadow)', padding: 5, display: 'flex', flexDirection: 'column', gap: 2,
          }}
          onClick={(e) => e.stopPropagation()}
        >
          {children(() => setOpen(false))}
        </div>
      )}
    </div>
  );
}

function MenuItem({ icon, label, shortcut, onClick, disabled }: { icon?: ReactNode; label: string; shortcut?: string; onClick: () => void; disabled?: boolean }) {
  return (
    <button
      className="btn btn-ghost btn-sm"
      disabled={disabled}
      onClick={onClick}
      style={{ justifyContent: 'flex-start', width: '100%', borderRadius: 5, padding: '6px 9px', fontSize: 12.5 }}
    >
      {icon}
      <span style={{ flex: 1, textAlign: 'right' }}>{label}</span>
      {shortcut && <span style={{ fontSize: 10.5, color: 'var(--text-dim)', direction: 'ltr' }}>{shortcut}</span>}
    </button>
  );
}

interface Props {
  onOpenExport: () => void;
  onOpenSettings: () => void;
  onOpenHistory: () => void;
  onOpenSaveTemplate: () => void;
  onPrint: () => void;
}

export function Topbar({ onOpenExport, onOpenSettings, onOpenHistory, onOpenSaveTemplate, onPrint }: Props) {
  const store = useEditorStore.getState();
  const projectName = useEditorStore((s) => s.project?.name ?? '');
  const page = useEditorStore((s) => s.project?.pages.find((p) => p.id === s.currentPageId) ?? s.project?.pages[0]);
  const selectedIds = useEditorStore((s) => s.selectedIds);
  const canUndo = useEditorStore((s) => s.past.length > 0);
  const canRedo = useEditorStore((s) => s.future.length > 0);
  const activeTool = useEditorStore((s) => s.activeTool);
  const showGrid = useEditorStore((s) => s.settings.showGrid);
  const snapToGuides = useEditorStore((s) => s.settings.snapToGuides);
  const leftOpen = useEditorStore((s) => s.panels.leftOpen);
  const rightOpen = useEditorStore((s) => s.panels.rightOpen);
  const hasClipboard = useEditorStore((s) => s.clipboard.length > 0);
  const fileRef = useRef<HTMLInputElement>(null);
  const [title, setTitle] = useState(projectName);

  useEffect(() => setTitle(projectName), [projectName]);

  if (!page) return null;
  const refScan = page.elements.find((el) => el.type === 'image' && el.role === 'referenceScan');
  const isOriginalMode = Boolean(refScan?.visible && refScan.includeInExport);
  const isCompareOn = Boolean(refScan?.visible && !refScan.includeInExport);
  const selected = page?.elements.filter((el) => selectedIds.includes(el.id)) ?? [];
  const anyUnlocked = selected.some((el) => !el.locked);
  const anyVisible = selected.some((el) => el.visible);
  const hasSelection = selectedIds.length > 0;

  const setMode = (mode: 'original' | 'editable') => {
    store.applyChange((p) => setProjectTemplateMode(p, mode));
  };

  const toggleCompare = () => {
    if (!refScan || !page) return;
    store.applyChange((p) =>
      updateElement(p, page.id, refScan.id, (el) =>
        el.type === 'image'
          ? { ...el, visible: !isCompareOn, includeInExport: false, opacity: !isCompareOn ? Math.min(el.opacity || 0.35, 0.6) : 0.35, locked: true }
          : el,
      ),
    );
  };

  const setCompareOpacity = (opacity: number) => {
    if (!refScan || !page) return;
    store.applyChange(
      (p) => updateElement(p, page.id, refScan.id, (el) => ({ ...el, opacity, includeInExport: false, visible: true, locked: true })),
      `ref-opacity:${refScan.id}`,
    );
  };

  const onImportImage = async (file: File | undefined) => {
    if (!file) return;
    try {
      const asset = await importImageFile(file, 'image');
      await getStorage().putAsset(asset).catch(() => undefined);
      store.setUserAssets([asset, ...store.userAssets.filter((a) => a.id !== asset.id)]);
      store.addImageAsset(asset, 'generic');
      store.showToast(`تم إدراج «${file.name}» على الصفحة`, 'success');
    } catch (err) {
      store.showToast(err instanceof Error ? err.message : 'تعذر قراءة الصورة', 'error');
    }
    if (fileRef.current) fileRef.current.value = '';
  };

  const toolBtn = (tool: EditorTool, icon: ReactNode, label: string) => (
    <button className={`icon-btn ${activeTool === tool ? 'active' : ''}`} title={label} onClick={() => store.setTool(tool)}>
      {icon}
    </button>
  );

  return (
    <header className="topbar">
      <div className="topbar-group">
        <button className="icon-btn" title="العودة للشاشة الرئيسية (يُحفظ تلقائياً)" onClick={() => store.closeProject()}>
          <IconHome size={18} />
        </button>
        <input
          className="project-title-input"
          value={title}
          aria-label="اسم المشروع"
          onChange={(e) => setTitle(e.target.value)}
          onBlur={() => title.trim() && title.trim() !== projectName && store.renameProject(title)}
          onKeyDown={(e) => {
            e.stopPropagation();
            if (e.key === 'Enter') e.currentTarget.blur();
          }}
        />
      </div>
      <div className="tool-sep" />

      <div className="topbar-group">
        <button
          className="icon-btn"
          title="حفظ الآن (Ctrl+S)"
          onClick={() => void saveProjectImmediately('manual').then(() => store.showToast('تم حفظ المشروع ونسخة مرجعية في السجل', 'success'))}
        >
          <IconSave size={17} />
        </button>
        <button className="icon-btn" title="تراجع (Ctrl+Z)" disabled={!canUndo} onClick={store.undo}>
          <IconUndo size={17} />
        </button>
        <button className="icon-btn" title="إعادة (Ctrl+Y / Ctrl+Shift+Z)" disabled={!canRedo} onClick={store.redo}>
          <IconRedo size={17} />
        </button>
        <button className="icon-btn" title="سجل النسخ والاستعادة" onClick={onOpenHistory}>
          <IconHistory size={17} />
        </button>
      </div>
      <div className="tool-sep" />

      <div className="topbar-group">
        {toolBtn('select', <IconSelect size={17} />, 'أداة التحديد والتحريك (V)')}
        {toolBtn('pan', <IconPan size={17} />, 'أداة تحريك العرض (H أو مسطرة المسافة)')}
        {toolBtn('text', <IconText size={17} />, 'إضافة نص بالسحب أو النقر على الصفحة (T)')}
      </div>
      <div className="tool-sep" />

      <Dropdown label="إدراج" icon={<IconImage size={15} />}>
        {(close) => (
          <>
            <MenuItem icon={<IconText size={15} />} label="مربع نص جديد في الوسط" onClick={() => { store.addText(); close(); }} />
            <MenuItem icon={<IconImage size={15} />} label="صورة من الجهاز..." onClick={() => { close(); fileRef.current?.click(); }} />
            <MenuItem
              icon={<IconLayers size={15} />}
              label="من مكتبة الشعارات والأختام والزخارف"
              onClick={() => { store.setPanels({ leftOpen: true, leftTab: 'assets' }); close(); }}
            />
            <div className="tool-sep" style={{ width: '100%', height: 1, margin: '3px 0' }} />
            <MenuItem icon={<IconTable size={15} />} label="جدول رسمي 3×3" onClick={() => { store.addTable(3, 3); close(); }} />
            <MenuItem icon={<IconRect size={15} />} label="مستطيل" onClick={() => { store.addShape('rect'); close(); }} />
            <MenuItem icon={<IconRect size={15} style={{ borderRadius: '50%' }} />} label="شكل بيضاوي / دائرة" onClick={() => { store.addShape('ellipse'); close(); }} />
            <MenuItem icon={<IconLine size={15} />} label="خط فاصل أفقي" onClick={() => { store.addShape('line'); close(); }} />
            <MenuItem icon={<IconFrame size={15} />} label="إطار رسمي مزدوج للصفحة" onClick={() => {
              store.addShape('frame-double', { x: 8, y: 8, width: page.size.widthMm - 16, height: page.size.heightMm - 16 });
              close();
            }} />
            <MenuItem icon={<IconFrame size={15} />} label="إطار رسمي مزخرف بزوايا" onClick={() => {
              store.addShape('frame-ornate', { x: 7, y: 7, width: page.size.widthMm - 14, height: page.size.heightMm - 14 });
              close();
            }} />
          </>
        )}
      </Dropdown>

      <Dropdown label="تحرير" icon={<IconCopy size={15} />}>
        {(close) => (
          <>
            <MenuItem icon={<IconCut size={15} />} label="قص" shortcut="Ctrl+X" disabled={!hasSelection} onClick={() => { store.cutSelection(); close(); }} />
            <MenuItem icon={<IconCopy size={15} />} label="نسخ" shortcut="Ctrl+C" disabled={!hasSelection} onClick={() => { store.copySelection(); close(); }} />
            <MenuItem icon={<IconPaste size={15} />} label="لصق" shortcut="Ctrl+V" disabled={!hasClipboard} onClick={() => { store.pasteClipboard(); close(); }} />
            <MenuItem icon={<IconDuplicate size={15} />} label="تكرار" shortcut="Ctrl+D" disabled={!hasSelection} onClick={() => { store.duplicateSelection(); close(); }} />
            <MenuItem icon={<IconGroup size={15} />} label="تجميع العناصر" shortcut="Ctrl+G" disabled={selectedIds.length < 2} onClick={() => { store.groupSelection(); close(); }} />
            <MenuItem icon={anyUnlocked ? <IconLock size={15} /> : <IconUnlock size={15} />} label={anyUnlocked ? 'قفل التحديد' : 'إلغاء قفل التحديد'} disabled={!hasSelection} onClick={() => { store.toggleLockSelection(); close(); }} />
            <MenuItem icon={anyVisible ? <IconEyeOff size={15} /> : <IconEye size={15} />} label={anyVisible ? 'إخفاء التحديد' : 'إظهار التحديد'} disabled={!hasSelection} onClick={() => { store.toggleVisibilitySelection(); close(); }} />
            <MenuItem icon={<IconTrash size={15} />} label="حذف التحديد" shortcut="Delete" disabled={!hasSelection} onClick={() => { store.deleteSelection(); close(); }} />
          </>
        )}
      </Dropdown>
      <div className="tool-sep" />

      {refScan && (
        <div className="topbar-group" style={{ gap: 4 }}>
          <div style={{ display: 'inline-flex', border: '1px solid var(--border-strong)', borderRadius: 6, overflow: 'hidden' }}>
            <button
              className="btn btn-sm"
              style={{
                border: 'none', borderRadius: 0, minHeight: 28, fontSize: 11.5,
                background: !isOriginalMode ? 'var(--accent-soft)' : 'transparent',
                color: !isOriginalMode ? 'var(--accent)' : 'var(--text-muted)',
              }}
              title="النمط 2: طبقات مستقلة قابلة للتحرير بالكامل دون المسح الأصلي"
              onClick={() => setMode('editable')}
            >
              قالب قابل للتحرير
            </button>
            <button
              className="btn btn-sm"
              style={{
                border: 'none', borderRadius: 0, minHeight: 28, fontSize: 11.5,
                background: isOriginalMode ? 'var(--accent-soft)' : 'transparent',
                color: isOriginalMode ? 'var(--accent)' : 'var(--text-muted)',
              }}
              title="النمط 1: إظهار المسح الأصلي كخلفية مقفلة مع طبقات التحرير المضافة"
              onClick={() => setMode('original')}
            >
              المطابقة الأصلية
            </button>
          </div>
          {!isOriginalMode && (
            <>
              <button
                className={`icon-btn ${isCompareOn ? 'active' : ''}`}
                title="مقارنة بصرية فوق المسح الأصلي (للعرض فقط — لا يدخل في التصدير)"
                onClick={toggleCompare}
              >
                <IconCompare size={17} />
              </button>
              {isCompareOn && (
                <input
                  type="range"
                  min={0.05}
                  max={0.95}
                  step={0.05}
                  value={refScan.opacity}
                  onChange={(e) => setCompareOpacity(Number(e.target.value))}
                  style={{ width: 64 }}
                  title="شفافية طبقة المقارنة مع الأصل"
                />
              )}
            </>
          )}
        </div>
      )}

      <div className="topbar-group" style={{ marginRight: 'auto' }}>
        <button className={`icon-btn ${showGrid ? 'active' : ''}`} title="إظهار/إخفاء الشبكة" onClick={() => store.updateSettings({ showGrid: !showGrid })}>
          <IconGrid size={17} />
        </button>
        <button
          className={`icon-btn ${snapToGuides ? 'active' : ''}`}
          title="الالتقاط الذكي (محاذاة الحواف والمراكز والهوامش والإرشادات)"
          onClick={() => store.updateSettings({ snapToGuides: !snapToGuides })}
        >
          <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
            <path d="M6 3v8a6 6 0 0 0 12 0V3" /><path d="M6 3h4v5H6zM14 3h4v5h-4z" fill={snapToGuides ? 'currentColor' : 'none'} fillOpacity="0.25" />
          </svg>
        </button>
        <button className={`icon-btn ${leftOpen ? 'active' : ''}`} title="لوحة الأدوات (الحقول/الطبقات/الصفحات/الأصول)" onClick={() => store.setPanels({ leftOpen: !leftOpen })}>
          <IconPanelLeft size={17} />
        </button>
        <button className={`icon-btn ${rightOpen ? 'active' : ''}`} title="لوحة خصائص العنصر" onClick={() => store.setPanels({ rightOpen: !rightOpen })}>
          <IconPanelRight size={17} />
        </button>
        <div className="tool-sep" />
        <button className="icon-btn" title="إعدادات التطبيق والعرض" onClick={onOpenSettings}>
          <IconSettings size={17} />
        </button>
        <button className="icon-btn" title="حفظ كنموذج رسمي جديد" onClick={onOpenSaveTemplate}>
          <IconTemplate size={17} />
        </button>
        <button className="icon-btn" title="طباعة بالحجم الفعلي 1:1 (Ctrl+P)" onClick={onPrint}>
          <IconPrint size={17} />
        </button>
        <button className="btn btn-primary btn-sm" onClick={onOpenExport} title="معاينة وفحص وتصدير (Ctrl+E)">
          <IconExport size={15} />
          <span>تصدير</span>
        </button>
      </div>

      <input ref={fileRef} type="file" accept="image/png,image/jpeg,image/webp,image/gif,image/svg+xml" hidden onChange={(e) => void onImportImage(e.target.files?.[0])} />
    </header>
  );
}
