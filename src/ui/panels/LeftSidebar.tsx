import type { DocumentProject, Page } from '../../core/types';
import { useEditorStore, type LeftPanelTab } from '../../state/editorStore';
import { IconAssets, IconClose, IconFields, IconLayers, IconPages } from '../components/Icons';
import { AssetsPanel } from './AssetsPanel';
import { FieldsPanel } from './FieldsPanel';
import { LayersPanel } from './LayersPanel';
import { PagesPanel } from './PagesPanel';

const TABS: { id: LeftPanelTab; label: string; icon: React.ReactNode }[] = [
  { id: 'fields', label: 'الحقول', icon: <IconFields size={16} /> },
  { id: 'layers', label: 'الطبقات', icon: <IconLayers size={16} /> },
  { id: 'pages', label: 'الصفحات', icon: <IconPages size={16} /> },
  { id: 'assets', label: 'الأصول', icon: <IconAssets size={16} /> },
];

export function LeftSidebar({ project, page }: { project: DocumentProject; page: Page }) {
  const panels = useEditorStore((s) => s.panels);
  const setPanels = useEditorStore((s) => s.setPanels);

  return (
    <aside className={`side-panel left-panel ${panels.leftOpen ? '' : 'collapsed'}`} aria-label="لوحة الأدوات الجانبية">
      <div className="panel-tabs">
        {TABS.map((t) => (
          <button
            key={t.id}
            className={`panel-tab ${panels.leftTab === t.id ? 'active' : ''}`}
            onClick={() => setPanels({ leftTab: t.id })}
          >
            {t.icon}
            <span>{t.label}</span>
          </button>
        ))}
      </div>
      <div className="panel-header">
        <span>{TABS.find((t) => t.id === panels.leftTab)?.label}</span>
        <button className="icon-btn" style={{ width: 24, height: 24 }} title="طي اللوحة" onClick={() => setPanels({ leftOpen: false })}>
          <IconClose size={15} />
        </button>
      </div>
      <div className="panel-content">
        {panels.leftTab === 'fields' && <FieldsPanel project={project} page={page} />}
        {panels.leftTab === 'layers' && <LayersPanel page={page} />}
        {panels.leftTab === 'pages' && <PagesPanel project={project} />}
        {panels.leftTab === 'assets' && <AssetsPanel />}
      </div>
    </aside>
  );
}
