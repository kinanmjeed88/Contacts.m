import { useMemo, useRef, useState } from 'react';
import type { AutosaveEntry } from '../../storage/db';
import { getStorage } from '../../storage/db';
import { cloneProjectAsCopy, parseProjectFile, PROJECT_FILE_EXTENSION, PROJECT_MIME_TYPE, saveBlobWithPicker, serializeProject } from '../../storage/projectFile';
import { useEditorStore } from '../../state/editorStore';
import { BUILTIN_TEMPLATES, CATEGORY_LABELS, createProjectFromTemplate, getTemplateById } from '../../templates';
import { getTemplatePreviewProject } from '../../templates/previewCache';
import type { DocumentProject, TemplateCategory, TemplateDefinition } from '../../core/types';
import { MAX_PROJECT_FILE_BYTES } from '../../core/validation';
import { ConfirmDialog } from '../components/Modal';
import { PageThumbnail } from '../components/PageThumbnail';
import {
  IconCheck,
  IconCompare,
  IconCopy,
  IconEdit,
  IconExport,
  IconFolder,
  IconHistory,
  IconNew,
  IconPlus,
  IconSearch,
  IconSettings,
  IconStar,
  IconTemplate,
  IconTrash,
  IconUpload,
  IconWarning,
} from '../components/Icons';
import { SettingsDialog } from '../dialogs/SettingsDialog';
import { ImportDialog } from '../dialogs/ImportDialog';
import { TemplateEditorDialog } from '../dialogs/TemplateEditorDialog';

type SourceFilter = 'all' | 'original-backed' | 'user' | 'blank';

function formatDate(ts: number): string {
  return new Intl.DateTimeFormat('ar-IQ', { dateStyle: 'medium', timeStyle: 'short' }).format(new Date(ts));
}

export interface HomeData {
  projects: DocumentProject[];
  userTemplates: TemplateDefinition[];
  recovery: AutosaveEntry | null;
}

interface Props {
  data: HomeData;
  refresh: () => Promise<void>;
}

export function HomeScreen({ data, refresh }: Props) {
  const settings = useEditorStore((s) => s.settings);
  const updateSettings = useEditorStore((s) => s.updateSettings);
  const [query, setQuery] = useState('');
  const [category, setCategory] = useState<TemplateCategory | 'all'>('all');
  const [source, setSource] = useState<SourceFilter>('all');
  const [mode, setMode] = useState<'editable' | 'original'>('editable');
  const [settingsOpen, setSettingsOpen] = useState(false);
  const [importOpen, setImportOpen] = useState(false);
  const [importAsTpl, setImportAsTpl] = useState(false);
  const [editTpl, setEditTpl] = useState<TemplateDefinition | null>(null);
  const [deleteProject, setDeleteProject] = useState<DocumentProject | null>(null);
  const [renamingId, setRenamingId] = useState<string | null>(null);
  const [renameDraft, setRenameDraft] = useState('');
  const galleryRef = useRef<HTMLDivElement>(null);
  const projectsRef = useRef<HTMLDivElement>(null);
  const searchRef = useRef<HTMLInputElement>(null);
  const openFileRef = useRef<HTMLInputElement>(null);

  const allTemplates = useMemo(() => [...data.userTemplates, ...BUILTIN_TEMPLATES], [data.userTemplates]);
  const defaultTplId = settings.defaultTemplateId;

  const filteredTemplates = useMemo(() => {
    const q = query.trim().toLowerCase();
    return allTemplates.filter((t) => {
      if (category !== 'all' && t.category !== category) return false;
      if (source === 'original-backed' && !t.originalFile) return false;
      if (source === 'user' && !t.isUserTemplate) return false;
      if (source === 'blank' && !t.id.startsWith('blank-')) return false;
      if (q && !`${t.name} ${t.entity} ${t.description} ${t.tags.join(' ')} ${t.originalFile ?? ''}`.toLowerCase().includes(q)) return false;
      return true;
    });
  }, [allTemplates, query, category, source]);

  const openProject = (project: DocumentProject) => {
    void getStorage()
      .putProject(project)
      .catch(() => undefined)
      .finally(() => useEditorStore.getState().loadProject(project));
  };

  const createFromTemplate = (tpl: TemplateDefinition, buildMode: 'editable' | 'original') => {
    try {
      const proj = createProjectFromTemplate(tpl, { mode: buildMode });
      openProject(proj);
    } catch (err) {
      useEditorStore.getState().showToast(err instanceof Error ? err.message : 'تعذر إنشاء المشروع من النموذج', 'error');
    }
  };

  const createNew = () => {
    const tpl = getTemplateById(defaultTplId, data.userTemplates) ?? BUILTIN_TEMPLATES.find((t) => t.id === 'blank-official')!;
    createFromTemplate(tpl, 'editable');
  };

  const continueLast = () => {
    const last = data.projects[0];
    if (last) openProject(last);
    else {
      useEditorStore.getState().showToast('لا توجد مشاريع محفوظة بعد — تم فتح كتاب جديد.', 'info');
      createNew();
    }
  };

  const setDefault = (tpl: TemplateDefinition) => {
    updateSettings({ defaultTemplateId: tpl.id });
    useEditorStore.getState().showToast(`تم تعيين «${tpl.name}» كنموذج افتراضي لإنشاء كتاب جديد`, 'success');
  };

  const duplicateProject = async (p: DocumentProject) => {
    const copy = cloneProjectAsCopy(p);
    await getStorage().putProject(copy);
    await refresh();
    useEditorStore.getState().showToast(`تم إنشاء نسخة مستقلة: «${copy.name}»`, 'success');
  };

  const saveRename = async (p: DocumentProject) => {
    const clean = renameDraft.trim().slice(0, 120);
    if (clean && clean !== p.name) {
      const updated = { ...p, name: clean, updatedAt: Date.now() };
      await getStorage().putProject(updated);
      await refresh();
    }
    setRenamingId(null);
  };

  const onOpenProjectFile = async (file: File | undefined) => {
    if (!file) return;
    const store = useEditorStore.getState();
    if (file.size > MAX_PROJECT_FILE_BYTES) {
      store.showToast('حجم الملف يتجاوز الحد الأقصى (80 ميغابايت).', 'error');
      return;
    }
    const parsed = parseProjectFile(await file.text());
    if (!parsed.ok) {
      store.showToast(`تعذر فتح المشروع: ${parsed.errors[0]}`, 'error');
    } else {
      await getStorage().putProject(parsed.project);
      await refresh();
      store.loadProject(parsed.project);
    }
    if (openFileRef.current) openFileRef.current.value = '';
  };

  const lastProject = data.projects[0];
  const defaultTemplate = getTemplateById(defaultTplId, data.userTemplates);

  return (
    <div className="home-screen">
      <div className="home-wrap">
        <header className="home-header">
          <div className="brand">
            <div className="brand-mark">ر</div>
            <div>
              <h1>رَسْمي — محرر الكتب الرسمية العراقية</h1>
              <p>إنشاء وتحرير بصري مباشر بدقة المليمتر · 19 نموذجاً مستخرجاً من مسوحات المستودع الأصلية + 3 قوالب فارغة</p>
            </div>
          </div>
          <div style={{ display: 'flex', gap: 8, alignItems: 'center', flexWrap: 'wrap' }}>
            <button className="btn" onClick={() => openFileRef.current?.click()}>
              <IconFolder size={16} /> فتح ملف مشروع (.iqdoc)
            </button>
            <button className="btn" onClick={() => setSettingsOpen(true)}>
              <IconSettings size={16} /> الإعدادات
            </button>
            <button className="btn btn-primary" onClick={createNew}>
              <IconPlus size={16} /> كتاب جديد
            </button>
          </div>
        </header>

        {data.recovery && (
          <div className="recovery-banner">
            <div style={{ display: 'flex', gap: 10, alignItems: 'center' }}>
              <IconWarning size={20} style={{ color: 'var(--warning)' }} />
              <div>
                <strong>وُجدت نسخة استرداد تلقائي أحدث من آخر حفظ</strong>
                <div style={{ fontSize: 12, color: 'var(--text-muted)' }}>
                  «{data.recovery.project.name}» — حُفظت في {formatDate(data.recovery.savedAt)}
                </div>
              </div>
            </div>
            <div style={{ display: 'flex', gap: 8 }}>
              <button className="btn btn-sm" onClick={() => void refresh()}>تجاهل</button>
              <button className="btn btn-primary btn-sm" onClick={() => openProject(data.recovery!.project)}>
                <IconHistory size={14} /> استرداد ومتابعة التحرير
              </button>
            </div>
          </div>
        )}

        <section className="quick-grid" aria-label="إجراءات سريعة">
          <button className="quick-card primary" onClick={createNew}>
            <div className="quick-icon"><IconNew size={22} /></div>
            <div>
              <h3>إنشاء كتاب جديد</h3>
              <p>يبدأ من: {defaultTemplate?.name ?? 'كتاب إداري رسمي فارغ'}</p>
            </div>
          </button>
          <button
            className="quick-card"
            onClick={() => {
              galleryRef.current?.scrollIntoView({ behavior: 'smooth', block: 'start' });
              setTimeout(() => searchRef.current?.focus(), 350);
            }}
          >
            <div className="quick-icon"><IconTemplate size={22} /></div>
            <div>
              <h3>استخدام نموذج جاهز</h3>
              <p>وزارات، رئاسات، مجلس النواب، محافظات وتشكيلات تربوية</p>
            </div>
          </button>
          <button
            className="quick-card"
            onClick={() => projectsRef.current?.scrollIntoView({ behavior: 'smooth', block: 'start' })}
          >
            <div className="quick-icon"><IconFolder size={22} /></div>
            <div>
              <h3>مشاريعي المحفوظة</h3>
              <p>{data.projects.length} مشروع محفوظ محلياً مع كامل الطبقات</p>
            </div>
          </button>
          <button
            className="quick-card"
            onClick={() => {
              setSource('user');
              setCategory('all');
              galleryRef.current?.scrollIntoView({ behavior: 'smooth', block: 'start' });
            }}
          >
            <div className="quick-icon"><IconStar size={22} /></div>
            <div>
              <h3>النماذج الرسمية</h3>
              <p>{data.userTemplates.length} نموذج مخصص — إنشاء، تعديل، تكرار وتصنيف</p>
            </div>
          </button>
          <button
            className="quick-card"
            onClick={() => {
              setImportAsTpl(false);
              setImportOpen(true);
            }}
          >
            <div className="quick-icon"><IconUpload size={22} /></div>
            <div>
              <h3>استيراد صورة أو مستند</h3>
              <p>مسح ضوئي جديد أو ملف .iqdoc مع الحفاظ على الأصل سليماً</p>
            </div>
          </button>
          <button className="quick-card" onClick={continueLast}>
            <div className="quick-icon"><IconHistory size={22} /></div>
            <div>
              <h3>متابعة آخر المشاريع</h3>
              <p>{lastProject ? lastProject.name : 'لا يوجد مشروع سابق — ابدأ الآن'}</p>
            </div>
          </button>
          <button className="quick-card" onClick={() => setSettingsOpen(true)}>
            <div className="quick-icon"><IconSettings size={22} /></div>
            <div>
              <h3>إعدادات التطبيق</h3>
              <p>الخط الافتراضي، DPI، الشبكة والالتقاط، الحفظ التلقائي والمظهر</p>
            </div>
          </button>
        </section>

        <div className="home-cols">
          <section ref={galleryRef} className="panel-card" style={{ scrollMarginTop: 16 }}>
            <div className="filter-bar">
              <div style={{ position: 'relative', flex: 1, minWidth: 200, display: 'flex', alignItems: 'center' }}>
                <IconSearch size={16} style={{ position: 'absolute', right: 10, color: 'var(--text-dim)', pointerEvents: 'none' }} />
                <input
                  ref={searchRef}
                  type="search"
                  placeholder="ابحث باسم الجهة، الوزارة، المحافظة أو نوع الكتاب..."
                  value={query}
                  onChange={(e) => setQuery(e.target.value)}
                  style={{ paddingRight: 34 }}
                />
              </div>
              <select value={mode} onChange={(e) => setMode(e.target.value as 'editable' | 'original')} style={{ width: 'auto' }} title="نمط الإنشاء الافتراضي عند النقر">
                <option value="editable">إنشاء: قالب قابل للتحرير</option>
                <option value="original">إنشاء: مطابقة أصلية فوق المسح</option>
              </select>
              <button
                className="btn btn-sm"
                onClick={() => {
                  setImportAsTpl(true);
                  setImportOpen(true);
                }}
                title="إنشاء نموذج رسمي جديد من صورة ممسوحة"
              >
                <IconPlus size={14} /> نموذج من صورة
              </button>
            </div>

            <div className="chip-row">
              <button className={`chip ${source === 'all' ? 'active' : ''}`} onClick={() => setSource('all')}>كل المصادر ({allTemplates.length})</button>
              <button className={`chip ${source === 'original-backed' ? 'active' : ''}`} onClick={() => setSource('original-backed')}>مبنية على مسوحات أصلية (19)</button>
              <button className={`chip ${source === 'user' ? 'active' : ''}`} onClick={() => setSource('user')}>نماذجي المخصصة ({data.userTemplates.length})</button>
              <button className={`chip ${source === 'blank' ? 'active' : ''}`} onClick={() => setSource('blank')}>صفحات فارغة (3)</button>
            </div>
            <div className="chip-row" style={{ paddingBottom: 4 }}>
              <button className={`chip ${category === 'all' ? 'active' : ''}`} onClick={() => setCategory('all')}>كل التصنيفات</button>
              {Object.entries(CATEGORY_LABELS).map(([k, label]) => (
                <button key={k} className={`chip ${category === k ? 'active' : ''}`} onClick={() => setCategory(k as TemplateCategory)}>
                  {label}
                </button>
              ))}
            </div>

            <div className="tpl-grid">
              {filteredTemplates.map((tpl) => {
                const preview = getTemplatePreviewProject(tpl);
                const pg = preview.pages[0];
                const isDefault = tpl.id === defaultTplId;
                return (
                  <article key={tpl.id} className="tpl-card">
                    <div className="tpl-thumb">
                      {pg && <PageThumbnail page={pg} assets={preview.assets} maxWidthPx={140} />}
                      <span className={`badge ${tpl.isUserTemplate ? 'badge-accent' : ''}`}>
                        {tpl.isUserTemplate ? 'نموذجي' : tpl.originalFile ? 'مطابق لمسح أصلي' : 'قالب فارغ'}
                      </span>
                    </div>
                    <div className="tpl-info">
                      <span className="entity">{tpl.entity}</span>
                      <h4>{tpl.name}</h4>
                      <span className="entity">{CATEGORY_LABELS[tpl.category]} · {tpl.primaryFont}</span>
                    </div>
                    <div className="tpl-actions">
                      <button className="btn btn-primary btn-sm" onClick={() => createFromTemplate(tpl, tpl.originalFile ? mode : 'editable')}>
                        استخدام النموذج
                      </button>
                      {tpl.originalFile && (
                        <button
                          className="icon-btn"
                          title="فتح بنمط المطابقة الأصلية (المسح كخلفية مقفلة)"
                          onClick={() => createFromTemplate(tpl, 'original')}
                        >
                          <IconCompare size={15} />
                        </button>
                      )}
                      <button
                        className={`icon-btn ${isDefault ? 'active' : ''}`}
                        title={isDefault ? 'النموذج الافتراضي الحالي' : 'تعيين كنموذج افتراضي'}
                        onClick={() => setDefault(tpl)}
                      >
                        <IconStar size={15} filled={isDefault} />
                      </button>
                      <button className="icon-btn" title={tpl.isUserTemplate ? 'تحرير / تكرار / حذف النموذج' : 'تخصيص نسخة من النموذج'} onClick={() => setEditTpl(tpl)}>
                        <IconEdit size={15} />
                      </button>
                    </div>
                  </article>
                );
              })}
            </div>
            {!filteredTemplates.length && (
              <div className="empty-state">
                <IconSearch size={32} />
                <div>لا توجد نماذج مطابقة. جرّب تغيير التصنيف أو كلمة البحث، أو أنشئ نموذجاً جديداً من صورة.</div>
              </div>
            )}
          </section>

          <aside ref={projectsRef} className="panel-card" style={{ scrollMarginTop: 16 }}>
            <div className="panel-header" style={{ padding: '14px 16px', fontSize: 14 }}>
              <span>مشاريعي المحفوظة ({data.projects.length})</span>
              <button className="btn btn-ghost btn-sm" onClick={() => openFileRef.current?.click()}>
                <IconUpload size={14} /> استيراد
              </button>
            </div>
            <div style={{ maxHeight: 720, overflowY: 'auto' }}>
              {data.projects.map((p) => (
                <div key={p.id} className="list-row">
                  {renamingId === p.id ? (
                    <input
                      type="text"
                      value={renameDraft}
                      autoFocus
                      onChange={(e) => setRenameDraft(e.target.value)}
                      onBlur={() => void saveRename(p)}
                      onKeyDown={(e) => {
                        if (e.key === 'Enter') e.currentTarget.blur();
                        if (e.key === 'Escape') setRenamingId(null);
                      }}
                    />
                  ) : (
                    <button className="list-main" onClick={() => openProject(p)} title="فتح المشروع للتحرير">
                      <strong>{p.name}</strong>
                      <small>
                        {formatDate(p.updatedAt)} · {p.pages.length} {p.pages.length === 1 ? 'صفحة' : 'صفحات'}
                      </small>
                    </button>
                  )}
                  <div style={{ display: 'flex', gap: 1 }}>
                    <button
                      className="icon-btn"
                      style={{ width: 28, height: 28 }}
                      title="إعادة تسمية"
                      onClick={() => {
                        setRenamingId(p.id);
                        setRenameDraft(p.name);
                      }}
                    >
                      <IconEdit size={14} />
                    </button>
                    <button className="icon-btn" style={{ width: 28, height: 28 }} title="تكرار المشروع" onClick={() => void duplicateProject(p)}>
                      <IconCopy size={14} />
                    </button>
                    <button
                      className="icon-btn"
                      style={{ width: 28, height: 28 }}
                      title="تنزيل نسخة .iqdoc قابلة للنقل"
                      onClick={() =>
                        void saveBlobWithPicker(
                          new Blob([serializeProject(p)], { type: PROJECT_MIME_TYPE }),
                          `${p.name}${PROJECT_FILE_EXTENSION}`,
                          PROJECT_MIME_TYPE,
                          PROJECT_FILE_EXTENSION,
                        )
                      }
                    >
                      <IconExport size={14} />
                    </button>
                    <button className="icon-btn danger" style={{ width: 28, height: 28 }} title="حذف المشروع" onClick={() => setDeleteProject(p)}>
                      <IconTrash size={14} />
                    </button>
                  </div>
                </div>
              ))}
              {!data.projects.length && (
                <div className="empty-state">
                  <IconFolder size={32} />
                  <p style={{ margin: '6px 0', fontSize: 13 }}>لم تحفظ أي مشاريع بعد.</p>
                  <p style={{ margin: 0, fontSize: 12 }}>اختر نموذجاً من المعرض؛ سيُحفظ عملك تلقائياً هنا مع كل صفحاته وطبقاته.</p>
                </div>
              )}
            </div>
            <div style={{ padding: '12px 14px', borderTop: '1px solid var(--border)', fontSize: 11.5, color: 'var(--text-muted)', lineHeight: 1.65 }}>
              <IconCheck size={13} style={{ color: 'var(--success)', verticalAlign: 'middle' }} /> جميع المسوحات الأصلية الـ 23 في جذر المستودع محفوظة دون أي تعديل. التحليل الكامل موثق في <code dir="ltr">docs/TEMPLATE_ANALYSIS.ar.md</code>.
            </div>
          </aside>
        </div>
      </div>

      <SettingsDialog open={settingsOpen} onClose={() => setSettingsOpen(false)} />
      <ImportDialog open={importOpen} defaultSaveAsTemplate={importAsTpl} onClose={() => setImportOpen(false)} onImported={() => void refresh()} />
      <TemplateEditorDialog open={editTpl !== null} template={editTpl} onClose={() => setEditTpl(null)} onChanged={() => void refresh()} />

      <ConfirmDialog
        open={deleteProject !== null}
        title="حذف المشروع نهائياً"
        danger
        requireText="حذف"
        confirmLabel="حذف المشروع"
        message={`سيتم حذف المشروع «${deleteProject?.name ?? ''}» وجميع نسخه التاريخية من التخزين المحلي. لا يمكن التراجع عن هذا الإجراء بعد إغلاق الحوار.`}
        onCancel={() => setDeleteProject(null)}
        onConfirm={() => {
          if (!deleteProject) return;
          void getStorage()
            .deleteProject(deleteProject.id)
            .then(refresh)
            .then(() => {
              setDeleteProject(null);
              useEditorStore.getState().showToast('تم حذف المشروع نهائياً', 'success');
            });
        }}
      />

      <input ref={openFileRef} type="file" accept=".iqdoc,.json,application/json" hidden onChange={(e) => void onOpenProjectFile(e.target.files?.[0])} />
    </div>
  );
}
