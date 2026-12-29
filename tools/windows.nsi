Unicode true
Name "Il Cono del Sol 0.3.6"
OutFile "../../Il-Cono-del-Sol-036.exe"
RequestExecutionLevel user
SetCompressor /SOLID lzma
SetCompressorDictSize 32
CRCCheck force
AutoCloseWindow true
ShowInstDetails nevershow
Page instfiles
LoadLanguageFile "${NSISDIR}/Contrib/Language files/French.nlf"
Section
  StrCpy $INSTDIR "$EXEDIR\Kasumi-0.3.6"
  IfFileExists "$INSTDIR\complet.txt" 0 unpack
  IfFileExists "$INSTDIR\Il Cono del Sol.exe" 0 unpack
  IfFileExists "$INSTDIR\Il Cono del Sol.pck" launch unpack
  unpack:
  SetOutPath "$INSTDIR"
  File /r "../../builds/v036/windows/*"
  FileOpen $0 "$INSTDIR\complet.txt" w
  FileWrite $0 "0.3.6"
  FileClose $0
  launch:
  SetOutPath "$INSTDIR"
  IfSilent done
  Exec '"$INSTDIR\Il Cono del Sol.exe"'
  done:
SectionEnd
