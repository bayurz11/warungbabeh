Unicode true
ManifestDPIAware true

!ifndef APP_VERSION
  !error "Define APP_VERSION when compiling the installer."
!endif
!ifndef FILE_VERSION
  !error "Define FILE_VERSION when compiling the installer."
!endif
!ifndef OUTPUT_FILE
  !error "Define OUTPUT_FILE when compiling the installer."
!endif

Name "Warung Babeh"
Icon "${__FILEDIR__}\runner\resources\app_icon.ico"
UninstallIcon "${__FILEDIR__}\runner\resources\app_icon.ico"
OutFile "${OUTPUT_FILE}"
InstallDir "$LOCALAPPDATA\Programs\Warung Babeh"
InstallDirRegKey HKCU "Software\WarungBabeh\Desktop" "InstallDir"
RequestExecutionLevel user
SetCompressor /SOLID lzma
ShowInstDetails show
ShowUninstDetails show
VIProductVersion "${FILE_VERSION}"
VIAddVersionKey "ProductName" "Warung Babeh"
VIAddVersionKey "ProductVersion" "${APP_VERSION}"
VIAddVersionKey "FileDescription" "Warung Babeh Windows installer"
VIAddVersionKey "CompanyName" "Warung Babeh"

Page directory
Page instfiles
UninstPage uninstConfirm
UninstPage instfiles

Section "Warung Babeh"
  ExecWait '"$SYSDIR\taskkill.exe" /F /IM restopos_mobile.exe'
  SetOutPath "$INSTDIR"
  File /r "${__FILEDIR__}\..\build\windows\x64\runner\Release\*.*"
  CreateDirectory "$SMPROGRAMS\Warung Babeh"
  CreateShortcut "$SMPROGRAMS\Warung Babeh\Warung Babeh.lnk" "$INSTDIR\restopos_mobile.exe"
  CreateShortcut "$DESKTOP\Warung Babeh.lnk" "$INSTDIR\restopos_mobile.exe"
  WriteRegStr HKCU "Software\WarungBabeh\Desktop" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\WarungBabehDesktop" "DisplayName" "Warung Babeh"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\WarungBabehDesktop" "DisplayVersion" "${APP_VERSION}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\WarungBabehDesktop" "Publisher" "Warung Babeh"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\WarungBabehDesktop" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteUninstaller "$INSTDIR\Uninstall.exe"
SectionEnd

Section "Uninstall"
  Delete "$SMPROGRAMS\Warung Babeh\Warung Babeh.lnk"
  RMDir "$SMPROGRAMS\Warung Babeh"
  Delete "$DESKTOP\Warung Babeh.lnk"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\WarungBabehDesktop"
  DeleteRegKey HKCU "Software\WarungBabeh\Desktop"
  RMDir /r "$INSTDIR"
SectionEnd
