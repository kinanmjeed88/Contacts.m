import { useEffect, useRef, useState, type ReactNode } from 'react';
import { IconClose, IconWarning } from './Icons';

export function Modal({
  title,
  open,
  onClose,
  children,
  footer,
  wide = false,
}: {
  title: string;
  open: boolean;
  onClose: () => void;
  children: ReactNode;
  footer?: ReactNode;
  wide?: boolean;
}) {
  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        e.stopPropagation();
        onClose();
      }
    };
    window.addEventListener('keydown', onKey, true);
    return () => window.removeEventListener('keydown', onKey, true);
  }, [open, onClose]);

  if (!open) return null;
  return (
    <div className="modal-backdrop" onMouseDown={(e) => { if (e.target === e.currentTarget) onClose(); }}>
      <div className={`modal ${wide ? 'modal-wide' : ''}`} role="dialog" aria-modal="true" aria-label={title}>
        <header className="modal-header">
          <h2>{title}</h2>
          <button className="icon-btn" onClick={onClose} title="إغلاق" aria-label="إغلاق"><IconClose /></button>
        </header>
        <div className="modal-body">{children}</div>
        {footer && <footer className="modal-footer">{footer}</footer>}
      </div>
    </div>
  );
}

export function ConfirmDialog({
  open,
  title,
  message,
  confirmLabel = 'تأكيد',
  danger = false,
  requireText,
  onCancel,
  onConfirm,
}: {
  open: boolean;
  title: string;
  message: string;
  confirmLabel?: string;
  danger?: boolean;
  requireText?: string;
  onCancel: () => void;
  onConfirm: () => void;
}) {
  const [typed, setTyped] = useState('');
  const inputRef = useRef<HTMLInputElement>(null);
  useEffect(() => {
    if (open) {
      setTyped('');
      setTimeout(() => inputRef.current?.focus(), 30);
    }
  }, [open]);
  const blocked = requireText ? typed.trim() !== requireText.trim() : false;
  return (
    <Modal
      open={open}
      onClose={onCancel}
      title={title}
      footer={
        <>
          <button className="btn" onClick={onCancel}>إلغاء</button>
          <button
            className={`btn ${danger ? 'btn-danger' : 'btn-primary'}`}
            disabled={blocked}
            onClick={() => { if (!blocked) onConfirm(); }}
          >
            {confirmLabel}
          </button>
        </>
      }
    >
      <div className="confirm-content">
        <div className={`confirm-icon ${danger ? 'danger' : ''}`}><IconWarning size={24} /></div>
        <p>{message}</p>
        {requireText && (
          <label className="field">
            <span>اكتب «{requireText}» للتأكيد:</span>
            <input ref={inputRef} value={typed} onChange={(e) => setTyped(e.target.value)} />
          </label>
        )}
      </div>
    </Modal>
  );
}
