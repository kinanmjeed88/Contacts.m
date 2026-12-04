import { useCallback, useEffect, useState } from 'react';
import { getStorage, loadSettings, type AutosaveEntry } from './storage/db';
import { useEditorStore } from './state/editorStore';
import type { DocumentProject, TemplateDefinition } from './core/types';
import { EditorScreen } from './ui/editor/EditorScreen';
import { HomeScreen } from './ui/home/HomeScreen';
import { IconCheck, IconClose, IconWarning } from './ui/components/Icons';
import { saveProjectImmediately } from './state/editorStore';
import { initNativeHost } from './platform/nativeHost';
import { initPwa } from './platform/pwa';
import { getDesktopBridge } from './platform/host';

export default function App() {
  const project = useEditorStore((s) => s.project);
  const theme = useEditorStore((s) => s.settings.theme);
  const toast = useEditorStore((s) => s.toast);
  const [applyPwaUpdate, setApplyPwaUpdate] = useState<(() => Promise<void>) | null>(null);
  const [ready, setReady] = useState(false);
  const [projects, setProjects] = useState<DocumentProject[]>([]);
  const [userTemplates, setUserTemplates] = useState<TemplateDefinition[]>([]);
  const [recovery, setRecovery] = useState<AutosaveEntry | null>(null);

  const refreshHomeData = useCallback(async () => {
    const storage = getStorage();
    const [projs, tpls, autosaveEntry] = await Promise.all([
      storage.listProjects().catch(() => [] as DocumentProject[]),
      storage.listTemplates().catch(() => [] as TemplateDefinition[]),
      storage.getAutosave().catch(() => undefined),
    ]);
    const sortedProjects = projs.sort((a, b) => b.updatedAt - a.updatedAt);
    setProjects(sortedProjects);
    setUserTemplates(tpls.sort((a, b) => (b.createdAt ?? 0) - (a.createdAt ?? 0)));

    // Surface recovery only if the autosave slot is strictly newer than the committed project record
    if (autosaveEntry) {
      const committed = sortedProjects.find((p) => p.id === autosaveEntry.projectId);
      if (!committed || autosaveEntry.project.updatedAt > committed.updatedAt + 1500) {
        setRecovery(autosaveEntry);
      } else {
        setRecovery(null);
      }
    } else {
      setRecovery(null);
    }
  }, []);

  useEffect(() => {
    let cancelled = false;
    void (async () => {
      const [settings, assets] = await Promise.all([
        loadSettings(),
        getStorage().listAssets().catch(() => []),
      ]);
      if (cancelled) return;
      useEditorStore.setState({ settings });
      useEditorStore.getState().setUserAssets(assets.filter((a) => a.kind !== 'scan'));
      await refreshHomeData();
      if (!cancelled) setReady(true);
    })();
    return () => {
      cancelled = true;
    };
  }, [refreshHomeData]);

  useEffect(() => {
    document.documentElement.setAttribute('data-theme', theme);
  }, [theme]);

  // Refresh Home lists whenever returning from the editor
  useEffect(() => {
    if (!project && ready) void refreshHomeData();
  }, [project, ready, refreshHomeData]);

  // Native desktop menu / file-association / graceful-close bridge (once app storage is ready)
  useEffect(() => {
    if (!ready) return;
    return initNativeHost(() => {
      void saveProjectImmediately('checkpoint').finally(() => window.location.reload());
    });
  }, [ready]);

  // Offline PWA registration on web builds only (never inside Electron / Android local bundles)
  useEffect(() => {
    if (!ready) return;
    initPwa({
      onOfflineReady: () => useEditorStore.getState().showToast('التطبيق جاهز للعمل دون اتصال ويمكن تثبيته على الجهاز', 'success'),
      onNeedRefresh: (applyUpdate) => setApplyPwaUpdate(() => applyUpdate),
    });
  }, [ready]);

  const handleApplyPwaUpdate = () => {
    if (!applyPwaUpdate) return;
    void saveProjectImmediately('checkpoint').finally(() => void applyPwaUpdate());
  };

  return (
    <>
      {!ready ? (
        <div style={{ height: '100%', display: 'grid', placeItems: 'center', color: 'var(--text-muted)' }}>
          جارٍ تهيئة محرك الكتب الرسمية والخطوط المحلية...
        </div>
      ) : project ? (
        <EditorScreen />
      ) : (
        <HomeScreen data={{ projects, userTemplates, recovery }} refresh={refreshHomeData} />
      )}

      {toast && (
        <div className={`toast ${toast.kind}`} role="status" onClick={() => useEditorStore.setState({ toast: null })}>
          {toast.kind === 'success' ? (
            <IconCheck size={17} style={{ color: 'var(--success)' }} />
          ) : toast.kind === 'error' ? (
            <IconWarning size={17} style={{ color: 'var(--danger)' }} />
          ) : (
            <IconClose size={0} style={{ display: 'none' }} />
          )}
          <span>{toast.message}</span>
        </div>
      )}

      {applyPwaUpdate && (
        <div className="pwa-update-bar" role="status">
          <span>يتوفر إصدار جديد من رَسمي</span>
          <button type="button" className="btn btn-primary btn-sm" onClick={handleApplyPwaUpdate}>
            تحديث الآن
          </button>
          <button type="button" className="btn btn-ghost btn-sm" onClick={() => setApplyPwaUpdate(null)}>
            لاحقاً
          </button>
        </div>
      )}

      {getDesktopBridge() && <span className="sr-only" data-host="electron" />}
    </>
  );
}
