import { useEffect, useState } from 'react';
import { printProject } from '../../engine/print';
import { ensureFontsLoaded } from '../../fonts/registry';
import { saveProjectImmediately, useEditorStore } from '../../state/editorStore';
import { ExportDialog } from '../dialogs/ExportDialog';
import { HistoryDialog } from '../dialogs/HistoryDialog';
import { SaveTemplateDialog } from '../dialogs/SaveTemplateDialog';
import { SettingsDialog } from '../dialogs/SettingsDialog';
import { InspectorPanel } from '../inspector/InspectorPanel';
import { LeftSidebar } from '../panels/LeftSidebar';
import { CanvasWorkspace } from '../workspace/CanvasWorkspace';
import { PageBar } from './PageBar';
import { StatusBar } from './StatusBar';
import { Topbar } from './Topbar';

function isTypingTarget(target: EventTarget | null): boolean {
  const el = target as HTMLElement | null;
  if (!el) return false;
  return Boolean(el.isContentEditable || el.closest('[contenteditable="true"]') || /^(INPUT|TEXTAREA|SELECT)$/.test(el.tagName));
}

export function EditorScreen() {
  const project = useEditorStore((s) => s.project);
  const currentPageId = useEditorStore((s) => s.currentPageId);
  const [exportOpen, setExportOpen] = useState(false);
  const [exportTab, setExportTab] = useState<'image' | 'preflight'>('image');
  const [historyOpen, setHistoryOpen] = useState(false);
  const [settingsOpen, setSettingsOpen] = useState(false);
  const [tplOpen, setTplOpen] = useState(false);

  // Ensure local Arabic webfonts are loaded before first canvas measurement
  useEffect(() => {
    void ensureFontsLoaded();
  }, []);

  // Flush pending autosave when the tab hides or closes
  useEffect(() => {
    const onHide = () => {
      if (document.visibilityState === 'hidden') void saveProjectImmediately('checkpoint');
    };
    const onBeforeUnload = (e: BeforeUnloadEvent) => {
      void saveProjectImmediately('checkpoint');
      if (useEditorStore.getState().saveState === 'saving') {
        e.preventDefault();
      }
    };
    document.addEventListener('visibilitychange', onHide);
    window.addEventListener('beforeunload', onBeforeUnload);
    return () => {
      document.removeEventListener('visibilitychange', onHide);
      window.removeEventListener('beforeunload', onBeforeUnload);
    };
  }, []);

  // Global keyboard shortcuts (ignored while typing in inputs/contentEditable)
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      const store = useEditorStore.getState();
      if (!store.project) return;
      const typing = isTypingTarget(e.target);
      const mod = e.ctrlKey || e.metaKey;
      const key = e.key.toLowerCase();

      if (mod && key === 's') {
        e.preventDefault();
        void saveProjectImmediately('manual').then(() => store.showToast('تم حفظ المشروع يدوياً', 'success'));
        return;
      }
      if (typing) return;

      if (mod && key === 'z' && !e.shiftKey) {
        e.preventDefault();
        store.undo();
      } else if ((mod && key === 'z' && e.shiftKey) || (mod && key === 'y')) {
        e.preventDefault();
        store.redo();
      } else if (mod && key === 'c') {
        e.preventDefault();
        store.copySelection();
      } else if (mod && key === 'x') {
        e.preventDefault();
        store.cutSelection();
      } else if (mod && key === 'v') {
        e.preventDefault();
        store.pasteClipboard();
      } else if (mod && key === 'd') {
        e.preventDefault();
        store.duplicateSelection();
      } else if (mod && key === 'a') {
        e.preventDefault();
        store.selectAll();
      } else if (mod && key === 'g' && !e.shiftKey) {
        e.preventDefault();
        store.groupSelection();
      } else if (mod && key === 'g' && e.shiftKey) {
        e.preventDefault();
        store.ungroupSelection();
      } else if (mod && key === 'e') {
        e.preventDefault();
        setExportTab('image');
        setExportOpen(true);
      } else if (mod && key === 'p') {
        e.preventDefault();
        void handlePrint();
      } else if (e.key === 'Delete' || e.key === 'Backspace') {
        if (store.selectedIds.length) {
          e.preventDefault();
          store.deleteSelection();
        }
      } else if (e.key === 'Escape') {
        if (store.editingTextId) store.setEditingText(null);
        else if (store.activeTool !== 'select') store.setTool('select');
        else store.clearSelection();
      } else if (e.key === 'Enter' && store.selectedIds.length === 1) {
        const page = store.project.pages.find((p) => p.id === store.currentPageId);
        const el = page?.elements.find((x) => x.id === store.selectedIds[0]);
        if (el?.type === 'text' && !el.locked) {
          e.preventDefault();
          store.setEditingText(el.id);
        }
      } else if (['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'].includes(e.key) && store.selectedIds.length) {
        e.preventDefault();
        const step = e.altKey ? 0.1 : e.shiftKey ? 5 : 0.5;
        const dx = e.key === 'ArrowLeft' ? -step : e.key === 'ArrowRight' ? step : 0;
        const dy = e.key === 'ArrowUp' ? -step : e.key === 'ArrowDown' ? step : 0;
        store.moveSelectionBy(dx, dy);
      } else if (!mod && !e.altKey) {
        if (key === 'v') store.setTool('select');
        else if (key === 'h') store.setTool('pan');
        else if (key === 't') store.setTool('text');
        else if (key === '0') store.fitViewport('100');
        else if (key === '1') store.fitViewport('page');
        else if (e.key === '+' || e.key === '=') store.setViewport({ zoom: Math.min(8, store.viewport.zoom * 1.2) });
        else if (e.key === '-') store.setViewport({ zoom: Math.max(0.1, store.viewport.zoom / 1.2) });
        else if (e.key === ']') store.reorderSelection('forward');
        else if (e.key === '[') store.reorderSelection('backward');
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, []);

  if (!project) return null;
  const page = project.pages.find((p) => p.id === currentPageId) ?? project.pages[0];

  async function handlePrint() {
    const store = useEditorStore.getState();
    const proj = store.project;
    if (!proj) return;
    try {
      await ensureFontsLoaded();
      await saveProjectImmediately('checkpoint');
      await printProject(proj, undefined, 300);
    } catch (err) {
      store.showToast(err instanceof Error ? err.message : 'تعذر بدء الطباعة', 'error');
    }
  }

  return (
    <div className="editor-screen">
      <Topbar
        onOpenExport={() => {
          setExportTab('image');
          setExportOpen(true);
        }}
        onOpenSettings={() => setSettingsOpen(true)}
        onOpenHistory={() => setHistoryOpen(true)}
        onOpenSaveTemplate={() => setTplOpen(true)}
        onPrint={() => void handlePrint()}
      />

      <div className="editor-body">
        <LeftSidebar project={project} page={page} />
        <CanvasWorkspace />
        <InspectorPanel project={project} page={page} />
      </div>

      <PageBar />
      <StatusBar
        onOpenPreflight={() => {
          setExportTab('preflight');
          setExportOpen(true);
        }}
      />

      <ExportDialog open={exportOpen} initialTab={exportTab} onClose={() => setExportOpen(false)} />
      <HistoryDialog open={historyOpen} onClose={() => setHistoryOpen(false)} />
      <SettingsDialog open={settingsOpen} onClose={() => setSettingsOpen(false)} />
      <SaveTemplateDialog open={tplOpen} onClose={() => setTplOpen(false)} />
    </div>
  );
}
