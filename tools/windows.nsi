Unicode true
Name "Il Cono del Sol 0.3.4"
OutFile "../../Il-Cono-del-Sol-034.exe"
RequestExecutionLevel user
InstallDir "$LOCALAPPDATA\Il Cono del Sol\0.3.4"
SetCompressor /SOLID lzma
SetCompressorDictSize 32
CRCCheck force
AutoCloseWindow true
ShowInstDetails nevershow
Page instfiles
LoadLanguageFile "${NSISDIR}/Contrib/Language files/French.nlf"
Section
  SetOutPath "$INSTDIR"
  File /r "../../builds/v034/windows/*"
  CreateShortcut "$DESKTOP\Il Cono del Sol.lnk" "$INSTDIR\Il Cono del Sol.exe"
  IfSilent done
  Exec '"$INSTDIR\Il Cono del Sol.exe"'
  done:
SectionEnd
