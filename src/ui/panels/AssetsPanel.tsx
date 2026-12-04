import { useMemo, useRef, useState } from 'react';
import { BUILTIN_ASSETS } from '../../assets/builtinAssets';
import type { AssetKind, AssetRecord, ImageRole } from '../../core/types';
import { resolveAssetUrl } from '../../engine/imageCache';
import { getStorage } from '../../storage/db';
import { importImageFile } from '../../storage/imageImport';
import { useEditorStore } from '../../state/editorStore';
import { ConfirmDialog } from '../components/Modal';
import { IconTrash, IconUpload } from '../components/Icons';

type FilterKind = 'all' | 'logo' | 'stamp' | 'pattern' | 'scan' | 'mine';
const FILTERS: { id: FilterKind; label: string }[] = [
  { id: 'all', label: 'الكل' },
  { id: 'logo', label: 'شعارات' },
  { id: 'stamp', label: 'أختام مرجعية' },
  { id: 'pattern', label: 'زخارف' },
  { id: 'scan', label: 'المسوحات الأصلية' },
  { id: 'mine', label: 'أصولي المستوردة' },
];

const IMPORT_KINDS: { kind: AssetKind; role: ImageRole; label: string }[] = [
  { kind: 'image', role: 'generic', label: 'صورة عامة' },
  { kind: 'logo', role: 'logo', label: 'شعار جهة' },
  { kind: 'stamp', role: 'stamp', label: 'ختم رسمي' },
  { kind: 'signature', role: 'signature', label: 'توقيع' },
  { kind: 'photo', role: 'photo', label: 'صورة شخصية / مرفق' },
];

function defaultRole(asset: AssetRecord): ImageRole {
  if (asset.kind === 'logo') return 'logo';
  if (asset.kind === 'stamp') return 'stamp';
  if (asset.kind === 'signature') return 'signature';
  if (asset.kind === 'photo') return 'photo';
  if (asset.kind === 'pattern') return 'pattern';
  return 'generic';
}

export function AssetsPanel() {
  const userAssets = useEditorStore((s) => s.userAssets);
  const [filter, setFilter] = useState<FilterKind>('all');
  const [query, setQuery] = useState('');
  const [importKind, setImportKind] = useState<AssetKind>('image');
  const [busy, setBusy] = useState(false);
  const [deleteAsset, setDeleteAsset] = useState<AssetRecord | null>(null);
  const fileRef = useRef<HTMLInputElement>(null);

  const list = useMemo(() => {
    const builtins = Object.values(BUILTIN_ASSETS);
    const all = filter === 'mine' ? userAssets : [...userAssets, ...builtins];
    return all
      .filter((a) => (filter === 'all' || filter === 'mine' ? true : a.kind === filter))
      .filter((a) => !query.trim() || `${a.name} ${a.sourceFile ?? ''}`.toLowerCase().includes(query.trim().toLowerCase()));
  }, [userAssets, filter, query]);

  const addToCanvas = (asset: AssetRecord) => {
    const store = useEditorStore.getState();
    const role = defaultRole(asset);
    if (asset.kind === 'scan') {
      store.addImageAsset(asset, 'referenceScan');
      store.showToast('أُضيف المسح الأصلي كطبقة مرجعية — اضبط التعتيم والقفل من لوحة الخصائص', 'info');
      return;
    }
    store.addImageAsset(asset, role);
    store.showToast(`أُضيف «${asset.name}» إلى وسط الصفحة`, 'success');
  };

  const handleFiles = async (files: FileList | null) => {
    if (!files?.length) return;
    setBusy(true);
    const store = useEditorStore.getState();
    const role = IMPORT_KINDS.find((k) => k.kind === importKind)?.role ?? 'generic';
    for (const file of Array.from(files)) {
      try {
        const asset = await importImageFile(file, importKind);
        await getStorage().putAsset(asset);
        const fresh = useEditorStore.getState().userAssets;
        useEditorStore.getState().setUserAssets([asset, ...fresh.filter((a) => a.id !== asset.id)]);
        store.addImageAsset(asset, role);
        store.showToast(`تم استيراد «${file.name}» وإضافته للصفحة`, 'success');
      } catch (err) {
        store.showToast(err instanceof Error ? err.message : 'تعذر استيراد الصورة', 'error');
      }
    }
    setBusy(false);
    if (fileRef.current) fileRef.current.value = '';
  };

  return (
    <div>
      <div className="field">
        <span>استيراد من الجهاز وإضافة مباشرة</span>
        <select value={importKind} onChange={(e) => setImportKind(e.target.value as AssetKind)} style={{ minHeight: 30 }}>
          {IMPORT_KINDS.map((k) => (
            <option key={k.kind} value={k.kind}>
              {k.label}
            </option>
          ))}
        </select>
        <input
          ref={fileRef}
          type="file"
          accept="image/png,image/jpeg,image/webp,image/gif,image/svg+xml"
          multiple
          hidden
          onChange={(e) => void handleFiles(e.target.files)}
        />
        <button className="btn btn-primary btn-sm" disabled={busy} onClick={() => fileRef.current?.click()}>
          <IconUpload size={14} /> {busy ? 'جارٍ الفحص والاستيراد...' : 'اختيار صورة من الجهاز'}
        </button>
      </div>

      <input
        type="search"
        placeholder="ابحث في الشعارات والأختام والزخارف..."
        value={query}
        onChange={(e) => setQuery(e.target.value)}
        style={{ minHeight: 30, marginBottom: 8, fontSize: 12 }}
      />

      <div className="asset-tabs">
        {FILTERS.map((f) => (
          <button key={f.id} className={`chip ${filter === f.id ? 'active' : ''}`} onClick={() => setFilter(f.id)}>
            {f.label}
          </button>
        ))}
      </div>

      {filter === 'stamp' && (
        <p style={{ fontSize: 11, color: 'var(--warning)', lineHeight: 1.6, margin: '4px 0 8px' }}>
          الأختام هنا مستخرجة من المسوحات الأصلية لأغراض المطابقة البصرية والأرشفة فقط. استبدلها أو احذفها قبل إصدار كتاب رسمي فعلي.
        </p>
      )}

      <div className="asset-grid">
        {list.map((asset) => (
          <div
            key={asset.id}
            className="asset-tile"
            draggable
            onDragStart={(e) => {
              e.dataTransfer.setData('application/x-rasmi-asset', asset.id);
              e.dataTransfer.setData('application/x-rasmi-role', asset.kind === 'scan' ? 'referenceScan' : defaultRole(asset));
              e.dataTransfer.effectAllowed = 'copy';
            }}
            onDoubleClick={() => addToCanvas(asset)}
            title="انقر نقراً مزدوجاً للإضافة أو اسحب إلى المكان المطلوب على الصفحة"
          >
            {!asset.builtin && (
              <button
                className="icon-btn danger"
                style={{ position: 'absolute', top: 2, left: 2, width: 22, height: 22, background: 'var(--bg-panel)' }}
                title="حذف من مكتبتي"
                onClick={(e) => {
                  e.stopPropagation();
                  setDeleteAsset(asset);
                }}
              >
                <IconTrash size={12} />
              </button>
            )}
            <img src={resolveAssetUrl(asset.src)} alt={asset.name} loading="lazy" />
            <span>{asset.name.replace('أصل ممسوح: ', '')}</span>
            <small style={{ fontSize: 9.5, color: 'var(--text-dim)', direction: 'ltr', display: 'block' }}>
              {asset.widthPx}×{asset.heightPx}
            </small>
            <button
              className="btn btn-ghost btn-sm"
              style={{ width: '100%', marginTop: 4, minHeight: 22, fontSize: 11 }}
              onClick={() => addToCanvas(asset)}
            >
              + إدراج
            </button>
          </div>
        ))}
      </div>

      {!list.length && (
        <div className="empty-state" style={{ padding: '20px 8px', fontSize: 12 }}>
          {filter === 'mine' ? 'لم تستورد أي صور بعد. استخدم زر «اختيار صورة من الجهاز» بالأعلى.' : 'لا توجد نتائج مطابقة للبحث.'}
        </div>
      )}

      <ConfirmDialog
        open={deleteAsset !== null}
        title="حذف الأصل المستورد"
        danger
        confirmLabel="حذف من المكتبة"
        message={`سيتم حذف «${deleteAsset?.name ?? ''}» من مكتبة الأصول المحفوظة. لن تتأثر المشاريع التي سبق وأدرجت نسخة منه داخلها.`}
        onCancel={() => setDeleteAsset(null)}
        onConfirm={() => {
          if (!deleteAsset) return;
          void getStorage().deleteAsset(deleteAsset.id);
          useEditorStore.getState().setUserAssets(useEditorStore.getState().userAssets.filter((a) => a.id !== deleteAsset.id));
          setDeleteAsset(null);
        }}
      />
    </div>
  );
}
