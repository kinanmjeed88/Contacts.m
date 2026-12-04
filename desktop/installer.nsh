; Windows makensis.exe parses `/D` command-line defines using the legacy ANSI code page,
; which corrupts Arabic text passed via electron-builder CLI defines into "?????" and can break quoting.
; Script bodies, however, are fed over stdin with `-INPUTCHARSET UTF8`.
; Therefore user-facing Arabic strings are (re)defined here inside `customHeader` — which NSIS expands
; before any installer/uninstaller Section or `setLinkVars` macro instantiation — while package.json
; `description` and internal file/product identifiers remain pure ASCII.

!macro customHeader
  !ifdef SHORTCUT_NAME
    !undef SHORTCUT_NAME
  !endif
  !define SHORTCUT_NAME "رَسمي"

  !ifdef APP_DESCRIPTION
    !undef APP_DESCRIPTION
  !endif
  !define APP_DESCRIPTION "رَسمي — محرّر الكتب الرسمية العراقية بدقة المليمتر"

  !ifdef UNINSTALL_DISPLAY_NAME
    !undef UNINSTALL_DISPLAY_NAME
  !endif
  !define UNINSTALL_DISPLAY_NAME "رَسمي ${VERSION}"
!macroend
