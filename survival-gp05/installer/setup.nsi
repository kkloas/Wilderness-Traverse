Unicode true
RequestExecutionLevel user
ManifestDPIAware true
SetCompressor /SOLID lzma
SetCompressorDictSize 32
AllowSkipFiles off
!include "MUI2.nsh"
!include "x64.nsh"

!define TITLE "荒野穿越 - 秦岭六章"
!define GAME "Wilderness-Traverse-GP05.exe"
!define DEST "$LOCALAPPDATA\Programs\Wilderness Traverse GP05"
!define KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\WildernessTraverseGP05"
Name "${TITLE}"
OutFile "${OUTPUT}"
InstallDir "${DEST}"
VIProductVersion "${PRODUCT_VERSION}"
VIAddVersionKey "ProductName" "${TITLE}"
VIAddVersionKey "FileDescription" "荒野穿越 Windows x64 安装程序"
VIAddVersionKey "FileVersion" "${PRODUCT_VERSION}"
VIAddVersionKey "LegalCopyright" "素材署名与许可见 CREDITS.txt"

!define MUI_ICON "${NSISDIR}\Contrib\Graphics\Icons\orange-install.ico"
!define MUI_UNICON "${NSISDIR}\Contrib\Graphics\Icons\orange-uninstall.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "${NSISDIR}\Contrib\Graphics\Wizard\orange.bmp"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "${NSISDIR}\Contrib\Graphics\Wizard\orange-uninstall.bmp"
!define MUI_WELCOMEPAGE_TITLE "安装荒野穿越"
!define MUI_WELCOMEPAGE_TEXT "秦岭六章试玩版  /  Windows 64 位$\r$\n$\r$\n游戏将安装到当前用户目录, 并在桌面和开始菜单创建快捷方式. 安装后可离线游玩.$\r$\n$\r$\n安装位置$\r$\n$INSTDIR$\r$\n$\r$\n请先退出正在运行的游戏."
!define MUI_PAGE_CUSTOMFUNCTION_SHOW ShowInstallButton
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_TITLE "荒野穿越已安装"
!define MUI_FINISHPAGE_TEXT "从桌面或开始菜单打开游戏. 操作说明和素材署名保存在安装目录中."
!define MUI_FINISHPAGE_RUN "$INSTDIR\${GAME}"
!define MUI_FINISHPAGE_RUN_TEXT "启动荒野穿越"
!insertmacro MUI_PAGE_FINISH
!define MUI_UNCONFIRMPAGE_TEXT_TOP "卸载将移除游戏程序和安装时创建的快捷方式. 个人存档和设置会保留."
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_UNPAGE_FINISH
!insertmacro MUI_LANGUAGE "SimpChinese"

Function ShowInstallButton
  GetDlgItem $0 $HWNDPARENT 1
  SendMessage $0 ${WM_SETTEXT} 0 "STR:安装(&I)"
FunctionEnd

Function .onInit
  ${Unless} ${RunningX64}
    MessageBox MB_ICONSTOP "请使用 64 位 Windows." /SD IDOK
    Abort
  ${EndUnless}
  SetShellVarContext current
  SetRegView 64
  StrCpy $INSTDIR "${DEST}"
  ReadRegStr $0 HKCU "${KEY}" "InstallLocation"
  ${If} $0 != "$INSTDIR"
    ${If} $0 != ""
    ${OrIf} ${FileExists} "$INSTDIR\*.*"
      MessageBox MB_ICONSTOP "检测到同名安装目录或其他版本. 为保护已有文件, 安装已停止." /SD IDOK
      Abort
    ${EndIf}
  ${EndIf}
FunctionEnd

; Leave existing links alone, including shortcuts replaced by the user.
!macro AddLink Folder Stamp
  ${Unless} ${FileExists} "${Folder}\${TITLE}.lnk"
    CreateShortcut "${Folder}\${TITLE}.lnk" "$INSTDIR\${GAME}"
    GetFileTime "${Folder}\${TITLE}.lnk" $0 $1
    WriteRegStr HKCU "${KEY}" "${Stamp}" "$0.$1"
  ${EndUnless}
!macroend
!macro RemoveLink Folder Stamp
  ReadRegStr $2 HKCU "${KEY}" "${Stamp}"
  GetFileTime "${Folder}\${TITLE}.lnk" $0 $1
  ${If} $2 == "$0.$1"
    Delete "${Folder}\${TITLE}.lnk"
  ${EndIf}
!macroend

Section "荒野穿越"
  SetOutPath "$INSTDIR"
  File "${PAYLOAD}\${GAME}"
  File "${PAYLOAD}\PLAY.txt"
  File "${PAYLOAD}\CREDITS.txt"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  WriteRegStr HKCU "${KEY}" "DisplayName" "${TITLE}"
  WriteRegStr HKCU "${KEY}" "DisplayVersion" "${PRODUCT_VERSION}"
  WriteRegStr HKCU "${KEY}" "DisplayIcon" "$INSTDIR\${GAME}"
  WriteRegStr HKCU "${KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${KEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKCU "${KEY}" "QuietUninstallString" '"$INSTDIR\Uninstall.exe" /S'
  WriteRegDWORD HKCU "${KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${KEY}" "NoRepair" 1
  SectionGetSize 0 $0
  WriteRegDWORD HKCU "${KEY}" "EstimatedSize" $0
  !insertmacro AddLink "$DESKTOP" "DesktopStamp6"
  !insertmacro AddLink "$SMPROGRAMS" "StartStamp6"
SectionEnd

Function un.onInit
  SetShellVarContext current
  SetRegView 64
  ReadRegStr $0 HKCU "${KEY}" "InstallLocation"
  ${If} $INSTDIR != "${DEST}"
  ${OrIf} $0 != "$INSTDIR"
    Abort
  ${EndIf}
FunctionEnd

Section "Uninstall"
  ClearErrors
  Delete "$INSTDIR\${GAME}"
  ${If} ${Errors}
    MessageBox MB_ICONSTOP "无法移除游戏. 请退出游戏后重新卸载." /SD IDOK
    Abort
  ${EndIf}
  !insertmacro RemoveLink "$DESKTOP" "DesktopStamp6"
  !insertmacro RemoveLink "$SMPROGRAMS" "StartStamp6"
  ; The previous installer owns only links with its original timestamps.
  !undef TITLE
  !define TITLE "荒野穿越 - 秦岭五章"
  !insertmacro RemoveLink "$DESKTOP" "DesktopStamp"
  !insertmacro RemoveLink "$SMPROGRAMS" "StartStamp"
  Delete "$INSTDIR\PLAY.txt"
  Delete "$INSTDIR\CREDITS.txt"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "${KEY}"
SectionEnd
