Unicode true
ManifestDPIAware true

!ifndef APP_VERSION
  !define APP_VERSION "1.2.1"
!endif
!ifndef APP_BUILD
  !define APP_BUILD "5"
!endif

!define APP_NAME "Warung Babeh"
!define APP_EXE "restopos_mobile.exe"
!define APP_SOURCE "${__FILEDIR__}\..\..\build\windows\x64\runner\Release"
!define APP_OUTPUT "${__FILEDIR__}\..\..\..\..\dist\WarungBabeh-Setup-x64-${APP_VERSION}.exe"

Name "${APP_NAME}"
Icon "${__FILEDIR__}\..\runner\resources\app_icon.ico"
UninstallIcon "${__FILEDIR__}\..\runner\resources\app_icon.ico"
OutFile "${APP_OUTPUT}"
InstallDir "$LOCALAPPDATA\Programs\Warung Babeh"
InstallDirRegKey HKCU "Software\WarungBabeh\Desktop" "InstallDir"
RequestExecutionLevel user
SetCompressor /SOLID lzma
ShowInstDetails show
ShowUninstDetails show

VIProductVersion "1.2.1.${APP_BUILD}"
VIAddVersionKey "ProductName" "${APP_NAME}"
VIAddVersionKey "ProductVersion" "${APP_VERSION}"
VIAddVersionKey "FileVersion" "${APP_VERSION}.${APP_BUILD}"
VIAddVersionKey "FileDescription" "${APP_NAME} Windows installer"
VIAddVersionKey "CompanyName" "Warung Babeh"
VIAddVersionKey "LegalCopyright" "Copyright (C) 2026 Warung Babeh"

Page directory
Page instfiles
UninstPage uninstConfirm
UninstPage instfiles

Section "${APP_NAME}" SecMain
  ExecWait '"$SYSDIR\taskkill.exe" /F /IM ${APP_EXE}'
  SetOutPath "$INSTDIR"
  File /r "${APP_SOURCE}\*.*"
  CreateDirectory "$SMPROGRAMS\${APP_NAME}"
  CreateShortcut "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk" "$INSTDIR\${APP_EXE}"
  CreateShortcut "$DESKTOP\${APP_NAME}.lnk" "$INSTDIR\${APP_EXE}"
  WriteRegStr HKCU "Software\WarungBabeh\Desktop" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\WarungBabehDesktop" "DisplayName" "${APP_NAME}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\WarungBabehDesktop" "DisplayVersion" "${APP_VERSION}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\WarungBabehDesktop" "Publisher" "Warung Babeh"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\WarungBabehDesktop" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteUninstaller "$INSTDIR\Uninstall.exe"
SectionEnd

Section "Uninstall"
  Delete "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk"
  RMDir "$SMPROGRAMS\${APP_NAME}"
  Delete "$DESKTOP\${APP_NAME}.lnk"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\WarungBabehDesktop"
  DeleteRegKey HKCU "Software\WarungBabeh\Desktop"
  RMDir /r "$INSTDIR"
SectionEnd
