import type { SVGProps } from 'react';

type IconProps = SVGProps<SVGSVGElement> & { size?: number };

function Base({ size = 18, children, ...rest }: IconProps) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth={1.8}
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
      {...rest}
    >
      {children}
    </svg>
  );
}

export const IconNew = (p: IconProps) => <Base {...p}><path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z" /><path d="M14 2v6h6M12 18v-6M9 15h6" /></Base>;
export const IconTemplate = (p: IconProps) => <Base {...p}><rect x="3" y="3" width="18" height="18" rx="2" /><path d="M3 9h18M9 21V9" /></Base>;
export const IconFolder = (p: IconProps) => <Base {...p}><path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z" /></Base>;
export const IconSave = (p: IconProps) => <Base {...p}><path d="M19 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11l5 5v11a2 2 0 0 1-2 2z" /><path d="M17 21v-8H7v8M7 3v5h8" /></Base>;
export const IconUndo = (p: IconProps) => <Base {...p}><path d="M9 14 4 9l5-5" /><path d="M4 9h10.5a5.5 5.5 0 0 1 0 11H11" /></Base>;
export const IconRedo = (p: IconProps) => <Base {...p}><path d="m15 14 5-5-5-5" /><path d="M20 9H9.5a5.5 5.5 0 0 0 0 11H13" /></Base>;
export const IconCut = (p: IconProps) => <Base {...p}><circle cx="6" cy="6" r="3" /><circle cx="6" cy="18" r="3" /><path d="M20 4 8.12 15.88M14.47 14.48 20 20M8.12 8.12 12 12" /></Base>;
export const IconCopy = (p: IconProps) => <Base {...p}><rect x="9" y="9" width="13" height="13" rx="2" /><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1" /></Base>;
export const IconPaste = (p: IconProps) => <Base {...p}><path d="M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2" /><rect x="8" y="2" width="8" height="4" rx="1" /></Base>;
export const IconDuplicate = (p: IconProps) => <Base {...p}><rect x="8" y="8" width="12" height="12" rx="2" /><path d="M16 8V6a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v8a2 2 0 0 0 2 2h2M14 11v6M11 14h6" /></Base>;
export const IconTrash = (p: IconProps) => <Base {...p}><path d="M3 6h18M8 6V4h8v2M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6M10 11v6M14 11v6" /></Base>;
export const IconText = (p: IconProps) => <Base {...p}><path d="M4 7V4h16v3M9 20h6M12 4v16" /></Base>;
export const IconImage = (p: IconProps) => <Base {...p}><rect x="3" y="3" width="18" height="18" rx="2" /><circle cx="8.5" cy="8.5" r="1.5" /><path d="m21 15-5-5L5 21" /></Base>;
export const IconStamp = (p: IconProps) => <Base {...p}><circle cx="12" cy="12" r="9" /><circle cx="12" cy="12" r="5.5" strokeDasharray="2 2" /></Base>;
export const IconSignature = (p: IconProps) => <Base {...p}><path d="M3 17c4-1 5-9 7-9s-1 9 2 9 4-6 6-6-1 6 3 6" /><path d="M3 21h18" /></Base>;
export const IconLogo = (p: IconProps) => <Base {...p}><path d="M12 3l7 4v5c0 4.5-3 7.5-7 9-4-1.5-7-4.5-7-9V7z" /><path d="m9 12 2 2 4-4" /></Base>;
export const IconTable = (p: IconProps) => <Base {...p}><rect x="3" y="4" width="18" height="16" rx="1" /><path d="M3 10h18M9 4v16M15 4v16" /></Base>;
export const IconRect = (p: IconProps) => <Base {...p}><rect x="4" y="5" width="16" height="14" rx="1" /></Base>;
export const IconLine = (p: IconProps) => <Base {...p}><path d="M4 17 20 7" /></Base>;
export const IconFrame = (p: IconProps) => <Base {...p}><rect x="3" y="3" width="18" height="18" /><rect x="5.5" y="5.5" width="13" height="13" /></Base>;
export const IconZoomIn = (p: IconProps) => <Base {...p}><circle cx="11" cy="11" r="7" /><path d="m21 21-4.3-4.3M11 8v6M8 11h6" /></Base>;
export const IconZoomOut = (p: IconProps) => <Base {...p}><circle cx="11" cy="11" r="7" /><path d="m21 21-4.3-4.3M8 11h6" /></Base>;
export const IconFitPage = (p: IconProps) => <Base {...p}><path d="M8 3H5a2 2 0 0 0-2 2v3M16 3h3a2 2 0 0 1 2 2v3M8 21H5a2 2 0 0 1-2-2v-3M16 21h3a2 2 0 0 0 2-2v-3" /><rect x="8" y="7" width="8" height="10" /></Base>;
export const IconFitWidth = (p: IconProps) => <Base {...p}><path d="M3 12h18M7 8l-4 4 4 4M17 8l4 4-4 4" /></Base>;
export const IconPan = (p: IconProps) => <Base {...p}><path d="M8 13V5a2 2 0 0 1 4 0v7M12 12V4a2 2 0 0 1 4 0v8M16 12V6a2 2 0 0 1 4 0v9c0 4-3 7-7 7h-1c-2.5 0-4-1-5.5-3.5L3 13.5A1.8 1.8 0 0 1 6 12l2 2" /></Base>;
export const IconSelect = (p: IconProps) => <Base {...p}><path d="m4 3 7.5 17 2.5-7.5L21.5 10z" /></Base>;
export const IconLock = (p: IconProps) => <Base {...p}><rect x="5" y="11" width="14" height="10" rx="2" /><path d="M8 11V7a4 4 0 0 1 8 0v4" /></Base>;
export const IconUnlock = (p: IconProps) => <Base {...p}><rect x="5" y="11" width="14" height="10" rx="2" /><path d="M8 11V7a4 4 0 0 1 7.5-2" /></Base>;
export const IconEye = (p: IconProps) => <Base {...p}><path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7-10-7-10-7z" /><circle cx="12" cy="12" r="3" /></Base>;
export const IconEyeOff = (p: IconProps) => <Base {...p}><path d="m3 3 18 18M10.6 10.6a2 2 0 0 0 2.8 2.8M9.9 5.2A10 10 0 0 1 12 5c6.5 0 10 7 10 7a17 17 0 0 1-3.2 4.1M6.6 6.6A16 16 0 0 0 2 12s3.5 7 10 7a9.8 9.8 0 0 0 4.3-1" /></Base>;
export const IconLayers = (p: IconProps) => <Base {...p}><path d="m12 2 9 5-9 5-9-5zM3 12l9 5 9-5M3 17l9 5 9-5" /></Base>;
export const IconPages = (p: IconProps) => <Base {...p}><rect x="7" y="3" width="13" height="16" rx="2" /><path d="M4 7v12a2 2 0 0 0 2 2h10" /></Base>;
export const IconFields = (p: IconProps) => <Base {...p}><path d="M4 6h16M4 12h10M4 18h13" /><circle cx="19" cy="12" r="1" /></Base>;
export const IconAssets = (p: IconProps) => <Base {...p}><circle cx="12" cy="12" r="9" /><path d="M12 3v18M3 12h18M5.6 5.6l12.8 12.8M18.4 5.6 5.6 18.4" /></Base>;
export const IconSettings = (p: IconProps) => <Base {...p}><circle cx="12" cy="12" r="3" /><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.6 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.6-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z" /></Base>;
export const IconPrint = (p: IconProps) => <Base {...p}><path d="M6 9V2h12v7M6 18H4a2 2 0 0 1-2-2v-5a2 2 0 0 1 2-2h16a2 2 0 0 1 2 2v5a2 2 0 0 1-2 2h-2" /><rect x="6" y="14" width="12" height="8" /></Base>;
export const IconExport = (p: IconProps) => <Base {...p}><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4M7 10l5 5 5-5M12 15V3" /></Base>;
export const IconUpload = (p: IconProps) => <Base {...p}><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4M17 8l-5-5-5 5M12 3v12" /></Base>;
export const IconBold = (p: IconProps) => <Base {...p}><path d="M7 4h7a4 4 0 0 1 0 8H7zM7 12h8a4 4 0 0 1 0 8H7z" /></Base>;
export const IconItalic = (p: IconProps) => <Base {...p}><path d="M19 4h-9M14 20H5M15 4 9 20" /></Base>;
export const IconUnderline = (p: IconProps) => <Base {...p}><path d="M6 4v6a6 6 0 0 0 12 0V4M4 20h16" /></Base>;
export const IconStrike = (p: IconProps) => <Base {...p}><path d="M16 4H9a3 3 0 0 0-2.8 4M14 12a4 4 0 0 1 0 8H6M4 12h16" /></Base>;
export const IconAlignRight = (p: IconProps) => <Base {...p}><path d="M21 6H7M21 12H3M21 18H9" /></Base>;
export const IconAlignCenter = (p: IconProps) => <Base {...p}><path d="M18 6H6M21 12H3M18 18H6" /></Base>;
export const IconAlignLeft = (p: IconProps) => <Base {...p}><path d="M17 6H3M21 12H3M15 18H3" /></Base>;
export const IconAlignJustify = (p: IconProps) => <Base {...p}><path d="M21 6H3M21 12H3M21 18H3" /></Base>;
export const IconCheck = (p: IconProps) => <Base {...p}><path d="m5 12 4 4L19 6" /></Base>;
export const IconWarning = (p: IconProps) => <Base {...p}><path d="M10.3 3.9 1.8 18a2 2 0 0 0 1.7 3h17a2 2 0 0 0 1.7-3L13.7 3.9a2 2 0 0 0-3.4 0zM12 9v4M12 17h.01" /></Base>;
export const IconClose = (p: IconProps) => <Base {...p}><path d="M18 6 6 18M6 6l12 12" /></Base>;
export const IconPlus = (p: IconProps) => <Base {...p}><path d="M12 5v14M5 12h14" /></Base>;
export const IconMinus = (p: IconProps) => <Base {...p}><path d="M5 12h14" /></Base>;
export const IconSearch = (p: IconProps) => <Base {...p}><circle cx="11" cy="11" r="7" /><path d="m21 21-4.3-4.3" /></Base>;
export const IconGrid = (p: IconProps) => <Base {...p}><path d="M3 9h18M3 15h18M9 3v18M15 3v18" /></Base>;
export const IconGroup = (p: IconProps) => <Base {...p}><rect x="3" y="3" width="18" height="18" strokeDasharray="3 2" rx="2" /><rect x="6" y="7" width="5" height="4" /><rect x="13" y="13" width="5" height="4" /></Base>;
export const IconUngroup = (p: IconProps) => <Base {...p}><rect x="3" y="4" width="7" height="6" /><rect x="14" y="14" width="7" height="6" /></Base>;
export const IconFront = (p: IconProps) => <Base {...p}><rect x="8" y="8" width="12" height="12" rx="1" /><path d="M4 16V4h12" /></Base>;
export const IconBack = (p: IconProps) => <Base {...p}><rect x="4" y="4" width="12" height="12" rx="1" /><path d="M8 20h12V8" /></Base>;
export const IconHistory = (p: IconProps) => <Base {...p}><path d="M3 12a9 9 0 1 0 3-6.7L3 8" /><path d="M3 3v5h5M12 7v5l3 2" /></Base>;
export const IconStar = ({ filled, ...rest }: IconProps & { filled?: boolean }) => <Base {...rest} fill={filled ? 'currentColor' : 'none'}><path d="m12 2 3.1 6.3 6.9 1-5 4.9 1.2 6.8L12 17.8 5.8 21l1.2-6.8-5-4.9 6.9-1z" /></Base>;
export const IconEdit = (p: IconProps) => <Base {...p}><path d="M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z" /></Base>;
export const IconHome = (p: IconProps) => <Base {...p}><path d="m3 10 9-7 9 7v10a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM9 22V12h6v10" /></Base>;
export const IconCompare = (p: IconProps) => <Base {...p}><rect x="3" y="4" width="18" height="16" rx="2" /><path d="M12 4v16" /></Base>;
export const IconListBullet = (p: IconProps) => <Base {...p}><circle cx="5" cy="6" r="1" fill="currentColor" /><circle cx="5" cy="12" r="1" fill="currentColor" /><circle cx="5" cy="18" r="1" fill="currentColor" /><path d="M9 6h11M9 12h11M9 18h11" /></Base>;
export const IconListNumber = (p: IconProps) => <Base {...p}><path d="M10 6h11M10 12h11M10 18h11M4 4v4M3.5 10h3L4 14h2.5M3.5 17h2.5v4H3.5" /></Base>;
export const IconCrop = (p: IconProps) => <Base {...p}><path d="M6 2v14a2 2 0 0 0 2 2h14M2 6h14a2 2 0 0 1 2 2v14" /></Base>;
export const IconChevronDown = (p: IconProps) => <Base {...p}><path d="m6 9 6 6 6-6" /></Base>;
export const IconPanelLeft = (p: IconProps) => <Base {...p}><rect x="3" y="4" width="18" height="16" rx="2" /><path d="M15 4v16" /><path d="M6.5 9h5M6.5 13h5" /></Base>;
export const IconPanelRight = (p: IconProps) => <Base {...p}><rect x="3" y="4" width="18" height="16" rx="2" /><path d="M9 4v16" /><path d="M12.5 9h5M12.5 13h5" /></Base>;
