// Capture Windows indépendante de la fréquence du périphérique de sortie Godot.
// Les paquets PCM mono restent sur l'interface locale du processus parent.
#include <winsock2.h>
#include <windows.h>
#include <mmsystem.h>
#include <wchar.h>
#include <stdlib.h>

int wmain(int argc, wchar_t **argv) {
    if (argc != 4) return 2;
    HANDLE parent = OpenProcess(SYNCHRONIZE, FALSE, _wtoi(argv[1]));
    if (!parent) return 3;
    UINT device = WAVE_MAPPER;
    if (wcscmp(argv[3],L"Default")) {
        for (UINT i=0; i<waveInGetNumDevs(); ++i) {
            WAVEINCAPSW caps;
            if (waveInGetDevCapsW(i,&caps,sizeof(caps))) continue;
            // WinMM tronque les noms longs à 31 caractères.
            if (!_wcsicmp(caps.szPname,argv[3]) ||
                (wcslen(caps.szPname)==31 && !_wcsnicmp(caps.szPname,argv[3],31))) {
                if (device!=WAVE_MAPPER) return 4;
                device=i;
            }
        }
        if (device==WAVE_MAPPER) return 4;
    }
    WSADATA wsa;
    if (WSAStartup(MAKEWORD(2,2),&wsa)) return 5;
    SOCKET s=socket(AF_INET,SOCK_DGRAM,IPPROTO_UDP);
    struct sockaddr_in addr={0};
    addr.sin_family=AF_INET;
    addr.sin_addr.s_addr=htonl(INADDR_LOOPBACK);
    addr.sin_port=htons(_wtoi(argv[2]));
    if (connect(s,(struct sockaddr*)&addr,sizeof(addr))) return 6;
    HANDLE event=CreateEventW(NULL,FALSE,FALSE,NULL);
    HANDLE handles[]={parent,event};
    WAVEFORMATEX fmt={WAVE_FORMAT_PCM,1,16000,32000,2,16,0};
    HWAVEIN mic;
    if (waveInOpen(&mic,device,&fmt,(DWORD_PTR)event,0,CALLBACK_EVENT)) return 7;
    WAVEHDR buffers[12]={0};
    char pcm[12][1280];
    for(int i=0;i<12;i++){
        buffers[i].lpData=pcm[i];
        buffers[i].dwBufferLength=sizeof(pcm[i]);
        if(waveInPrepareHeader(mic,&buffers[i],sizeof(WAVEHDR)) ||
           waveInAddBuffer(mic,&buffers[i],sizeof(WAVEHDR))) return 8;
    }
    if(waveInStart(mic)) return 9;
    int index=0;
    while(WaitForMultipleObjects(2,handles,FALSE,5000)==WAIT_OBJECT_0+1){
        while(buffers[index].dwFlags & WHDR_DONE){
            WAVEHDR *b=&buffers[index];
            if(b->dwBytesRecorded==1280 && send(s,b->lpData,1280,0)!=1280) return 10;
            if(waveInAddBuffer(mic,b,sizeof(*b))) return 11;
            index=(index+1)%12;
        }
    }
    waveInReset(mic);
    for(int i=0;i<12;i++) waveInUnprepareHeader(mic,&buffers[i],sizeof(WAVEHDR));
    waveInClose(mic);
    return 0;
}
