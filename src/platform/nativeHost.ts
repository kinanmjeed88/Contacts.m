import { getDesktopBridge, type OpenedProjectPayload } from './host';
import { parseProjectFile, saveBlobWithPicker, serializeProject, PROJECT_FILE_EXTENSION, PROJECT_MIME_TYPE } from '../storage/projectFile';
import { getStorage } from '../storage/db';
import { saveProjectImmediately, useEditorStore } from '../state/editorStore';
import { ensureFontsLoaded } from '../fonts/registry';
import { printProject } from '../engine/print';

async function openProjectPayload(doc: OpenedProjectPayload): Promise<void> {
  const store = useEditorStore.getState();
  const parsed = parseProjectFile(doc.text);
  if (!parsed.ok) {
    store.showToast(`تعذر فتح المشروع (${doc.name}): ${parsed.errors[0]}`, 'error');
    return;
  }
  // Commit any open project's pending edits before switching documents
  await saveProjectImmediately('checkpoint');
  await getStorage().putProject(parsed.project);
  store.loadProject(parsed.project);
  store.showToast(`تم فتح المشروع: ${parsed.project.name}`, 'success');
}

async function exportCurrentProjectFile(): Promise<void> {
  const store = useEditorStore.getState();
  const project = store.project;
  if (!project) {
    store.showToast('افتح مشروعاً أولاً لحفظ نسخة .iqdoc', 'info');
    return;
  }
  await saveProjectImmediately('checkpoint');
  const blob = new Blob([serializeProject(project)], { type: PROJECT_MIME_TYPE });
  const name = `${project.name}${PROJECT_FILE_EXTENSION}`;
  const result = await saveBlobWithPicker(blob, name, PROJECT_MIME_TYPE, PROJECT_FILE_EXTENSION);
  if (result === 'saved') store.showToast('تم حفظ ملف المشروع (.iqdoc)', 'success');
}

async function printCurrentProject(): Promise<void> {
  const store = useEditorStore.getState();
  const project = store.project;
  if (!project) {
    store.showToast('افتح مشروعاً أولاً للطباعة', 'info');
    return;
  }
  try {
    await ensureFontsLoaded();
    await saveProjectImmediately('checkpoint');
    await printProject(project, undefined, 300);
  } catch (err) {
    store.showToast(err instanceof Error ? err.message : 'تعذر بدء الطباعة', 'error');
  }
}

/**
 * Connects native Electron menu commands, Windows Explorer .iqdoc launches and graceful-close flushing
 * to the exact same store/persistence actions used by the web UI.
 */
export function initNativeHost(onRequestReload: () => void): () => void {
  const bridge = getDesktopBridge();
  if (!bridge) return () => undefined;

  let disposed = false;
  const handleDoc = (doc: OpenedProjectPayload) => {
    if (!disposed) void openProjectPayload(doc);
  };

  const unsubs = [
    bridge.onOpenProjectText(handleDoc),
    bridge.onMenuCommand((cmd) => {
      if (cmd === 'print') void printCurrentProject();
      else if (cmd === 'export-project') void exportCurrentProjectFile();
      else if (cmd === 'reload-request') onRequestReload();
    }),
    bridge.onBeforeClose(() => {
      void saveProjectImmediately('checkpoint').finally(() => bridge.notifyCloseReady());
    }),
  ];

  // Handshake drains any .iqdoc file passed on cold-start argv before React finished mounting
  void bridge.ready().then((docs) => {
    for (const doc of docs) handleDoc(doc);
  });

  return () => {
    disposed = true;
    for (const unsub of unsubs) unsub();
  };
}
