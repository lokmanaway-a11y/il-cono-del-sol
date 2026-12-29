#define _POSIX_C_SOURCE 200809L

#include <errno.h>
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "c-api.h"

#ifdef _WIN32
#include <winsock2.h>
#include <windows.h>
#include <wchar.h>
typedef SOCKET Socket;
typedef HMODULE Library;
#define INVALID_CHANNEL INVALID_SOCKET
#define CLOSE_CHANNEL closesocket
#define LOAD_SYMBOL GetProcAddress
#else
#include <arpa/inet.h>
#include <dlfcn.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>
typedef int Socket;
typedef void *Library;
#define INVALID_CHANNEL (-1)
#define CLOSE_CHANNEL close
#define LOAD_SYMBOL dlsym
#endif

#define RATE 16000
#define MAX_SAMPLES (RATE * 4)
#define TAIL_SAMPLES (RATE * 16 / 10)
#define MAX_DATAGRAM_AUDIO 1280
#define RECEIVE_BUFFER (512 * 1024)
#define IDLE_MS 30000

#define SHERPA_API(X) \
    X(SherpaOnnxGetVersionStr) \
    X(SherpaOnnxCreateOnlineRecognizer) \
    X(SherpaOnnxDestroyOnlineRecognizer) \
    X(SherpaOnnxCreateOnlineStream) \
    X(SherpaOnnxDestroyOnlineStream) \
    X(SherpaOnnxOnlineStreamAcceptWaveform) \
    X(SherpaOnnxOnlineStreamInputFinished) \
    X(SherpaOnnxIsOnlineStreamReady) \
    X(SherpaOnnxDecodeOnlineStream) \
    X(SherpaOnnxGetOnlineStreamResult) \
    X(SherpaOnnxDestroyOnlineRecognizerResult)

#define DECLARE_API(name) static __typeof__(&name) fn_##name;
SHERPA_API(DECLARE_API)
#undef DECLARE_API

static Library open_library(void) {
#ifdef _WIN32
    wchar_t path[32768];
    DWORD size = GetModuleFileNameW(NULL, path, sizeof(path) / sizeof(*path));
    if (!size || size >= sizeof(path) / sizeof(*path)) return NULL;
    wchar_t *slash = wcsrchr(path, L'\\');
    const wchar_t name[] = L"sherpa-onnx-c-api.dll";
    if (!slash || (size_t)(slash - path) + 1 + sizeof(name) / sizeof(*name) > sizeof(path) / sizeof(*path)) return NULL;
    memcpy(slash + 1, name, sizeof(name));
    return LoadLibraryExW(path, NULL, LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32);
#else
    char path[4096];
    ssize_t size = readlink("/proc/self/exe", path, sizeof(path) - 1);
    if (size <= 0 || size >= (ssize_t)sizeof(path) - 1) return NULL;
    path[size] = '\0';
    const char name[] = "libsherpa-onnx-c-api.so";
    char *slash = strrchr(path, '/');
    if (!slash || (size_t)(slash - path) + 1 + sizeof(name) > sizeof(path)) return NULL;
    memcpy(slash + 1, name, sizeof(name));
    return dlopen(path, RTLD_NOW | RTLD_LOCAL);
#endif
}

static void close_library(Library library) {
#ifdef _WIN32
    FreeLibrary(library);
#else
    dlclose(library);
#endif
}

static int bind_api(Library library) {
#define LOAD_API(name) \
    do { \
        union { __typeof__(&name) function; __typeof__(LOAD_SYMBOL(library, #name)) address; } symbol; \
        symbol.address = LOAD_SYMBOL(library, #name); \
        fn_##name = symbol.function; \
        if (!fn_##name) return 0; \
    } while (0);
    SHERPA_API(LOAD_API)
#undef LOAD_API
    return strcmp(fn_SherpaOnnxGetVersionStr(), "2.0.4") == 0;
}

static uint64_t monotonic_ms(void) {
#ifdef _WIN32
    return GetTickCount64();
#else
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    return (uint64_t)now.tv_sec * 1000 + (uint64_t)now.tv_nsec / 1000000;
#endif
}

static Socket connect_owner(unsigned short port) {
    Socket channel = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
    if (channel == INVALID_CHANNEL) return channel;
    struct sockaddr_in local = {0};
    local.sin_family = AF_INET;
    local.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
#ifdef _WIN32
    DWORD timeout = 1000;
#else
    struct timeval timeout = {1, 0};
#endif
    int buffer = RECEIVE_BUFFER;
    struct sockaddr_in owner = local;
    owner.sin_port = htons(port);
    if (setsockopt(channel, SOL_SOCKET, SO_RCVTIMEO, (const char *)&timeout, sizeof(timeout)) != 0
        || setsockopt(channel, SOL_SOCKET, SO_RCVBUF, (const char *)&buffer, sizeof(buffer)) != 0
        || bind(channel, (const struct sockaddr *)&local, sizeof(local)) != 0
        || connect(channel, (const struct sockaddr *)&owner, sizeof(owner)) != 0) {
        CLOSE_CHANNEL(channel);
        return INVALID_CHANNEL;
    }
    return channel;
}

static int temporary_receive_error(void) {
#ifdef _WIN32
    int error = WSAGetLastError();
    return error == WSAETIMEDOUT || error == WSAEINTR || error == WSAEMSGSIZE;
#else
    return errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR;
#endif
}

static void reply(Socket channel, const char *kind) {
    char message[64];
    int size = snprintf(message, sizeof(message), "{\"kind\":\"%s\",\"protocol\":2}", kind);
    if (size > 0 && (size_t)size < sizeof(message)) send(channel, message, size, 0);
}

static void reply_transcript(Socket channel, uint32_t serial, const char *text) {
    char header[96];
    int length = snprintf(header, sizeof(header),
        "{\"kind\":\"transcript\",\"protocol\":2,\"utterance\":%" PRIu32 ",\"text\":\"", serial);
    size_t size = (size_t)length + strlen(text) * 6 + 2;
    char *message = malloc(size);
    if (!message) return;

    memcpy(message, header, (size_t)length);
    char *write = message + length;
    for (const unsigned char *read = (const unsigned char *)text; *read; ++read) {
        unsigned char byte = *read;
        if (byte == '\\' || byte == '"') {
            *write++ = '\\';
            *write++ = (char)byte;
        } else if (byte < 0x20) {
            static const char hex[] = "0123456789abcdef";
            memcpy(write, "\\u00", 4);
            write[4] = hex[byte >> 4];
            write[5] = hex[byte & 15];
            write += 6;
        } else {
            *write++ = (char)byte;
        }
    }
    *write++ = '"';
    *write++ = '}';
    send(channel, message, (int)(write - message), 0);
    free(message);
}

static const SherpaOnnxOnlineRecognizer *load_recognizer(void) {
    const char *const files[] = {"encoder.onnx", "decoder.onnx", "joiner.onnx", "tokens.txt"};
    for (size_t i = 0; i < sizeof(files) / sizeof(*files); ++i) {
        FILE *file = fopen(files[i], "rb");
        if (!file) return NULL;
        fclose(file);
    }

    SherpaOnnxOnlineRecognizerConfig config = {0};
    config.feat_config.sample_rate = RATE;
    config.feat_config.feature_dim = 80;
    config.model_config.transducer.encoder = files[0];
    config.model_config.transducer.decoder = files[1];
    config.model_config.transducer.joiner = files[2];
    config.model_config.tokens = files[3];
    config.model_config.provider = "cpu";
    config.model_config.num_threads = 1;
    config.decoding_method = "greedy_search";
    return fn_SherpaOnnxCreateOnlineRecognizer(&config);
}

static void transcribe(Socket channel, const SherpaOnnxOnlineRecognizer *recognizer,
                       uint32_t serial, float *samples, int count) {
    const SherpaOnnxOnlineStream *stream = fn_SherpaOnnxCreateOnlineStream(recognizer);
    if (!stream) {
        reply_transcript(channel, serial, "");
        return;
    }

    float peak = 0.0f;
    for (int i = 0; i < count; ++i) {
        float magnitude = samples[i] < 0.0f ? -samples[i] : samples[i];
        if (magnitude > peak) peak = magnitude;
    }
    if (peak > 0.0f && peak < 0.10f) {
        float gain = 0.10f / peak;
        if (gain > 3.0f) gain = 3.0f;
        for (int i = 0; i < count; ++i) samples[i] *= gain;
    }

    /* The streaming encoder needs trailing frames to decode the last words. */
    memset(samples + count, 0, TAIL_SAMPLES * sizeof(*samples));
    fn_SherpaOnnxOnlineStreamAcceptWaveform(stream, RATE, samples, count + TAIL_SAMPLES);
    fn_SherpaOnnxOnlineStreamInputFinished(stream);
    while (fn_SherpaOnnxIsOnlineStreamReady(recognizer, stream)) {
        fn_SherpaOnnxDecodeOnlineStream(recognizer, stream);
    }
    const SherpaOnnxOnlineRecognizerResult *result = fn_SherpaOnnxGetOnlineStreamResult(recognizer, stream);
    reply_transcript(channel, serial, result && result->text ? result->text : "");
    if (result) fn_SherpaOnnxDestroyOnlineRecognizerResult(result);
    fn_SherpaOnnxDestroyOnlineStream(stream);
}

static void serve(Socket channel, const SherpaOnnxOnlineRecognizer *recognizer) {
    unsigned char request[2048];
    float samples[MAX_SAMPLES + TAIL_SAMPLES];
    int64_t utterance = -1;
    int count = 0;
    uint64_t last_packet = monotonic_ms();
    int acknowledged = 0;
    while (monotonic_ms() - last_packet < IDLE_MS) {
        int size = (int)recv(channel, (char *)request, sizeof(request), 0);
        if (size < 0) {
            if (temporary_receive_error()) {
                if (!acknowledged) reply(channel, "ready");
                continue;
            }
            return;
        }
        if (size == 1 && request[0] == 'X') return;
        if (size == 1 && request[0] == 'P') {
            last_packet = monotonic_ms();
            acknowledged = 1;
            reply(channel, "pong");
            continue;
        }
        if (size < 5) continue;
        uint32_t serial = (uint32_t)request[1] | (uint32_t)request[2] << 8
            | (uint32_t)request[3] << 16 | (uint32_t)request[4] << 24;
        int audio = size - 5;
        if (request[0] == 'A' && audio > 0 && audio <= MAX_DATAGRAM_AUDIO && audio % 2 == 0) {
            acknowledged = 1;
            last_packet = monotonic_ms();
            if (serial != utterance) {
                utterance = serial;
                count = 0;
            }
            if (count + audio / 2 > MAX_SAMPLES) {
                count = MAX_SAMPLES + 1;
                continue;
            }
            for (int i = 5; i < size; i += 2) {
                int sample = request[i] | request[i + 1] << 8;
                if (sample >= 32768) sample -= 65536;
                samples[count++] = sample / 32768.0f;
            }
        } else if (request[0] == 'E' && !audio && serial == utterance) {
            if (count <= MAX_SAMPLES) transcribe(channel, recognizer, serial, samples, count);
            else reply_transcript(channel, serial, "");
            utterance = -1;
            count = 0;
            last_packet = monotonic_ms();
        }
    }
}

static int run(int model_directory, unsigned short owner_port) {
    Socket channel = connect_owner(owner_port);
    if (channel == INVALID_CHANNEL) return 1;
    Library library = open_library();
    const SherpaOnnxOnlineRecognizer *recognizer = NULL;
    if (library && model_directory && bind_api(library)) recognizer = load_recognizer();
    int status = 1;
    if (recognizer) {
        reply(channel, "ready");
        serve(channel, recognizer);
        fn_SherpaOnnxDestroyOnlineRecognizer(recognizer);
        status = 0;
    } else {
        fputs("Sol Voice : impossible de charger Sherpa-ONNX ou le modele Kroko.\n", stderr);
        reply(channel, "error");
    }
    if (library) close_library(library);
    CLOSE_CHANNEL(channel);
    return status;
}

#ifdef _WIN32
int wmain(int argc, wchar_t **argv) {
    const wchar_t *model = NULL;
    long port = 0;
    for (int index = 1; index + 1 < argc; index += 2) {
        if (wcscmp(argv[index], L"--model") == 0) model = argv[index + 1];
        else if (wcscmp(argv[index], L"--owner-port") == 0) {
            wchar_t *end;
            port = wcstol(argv[index + 1], &end, 10);
            if (*end) port = 0;
        }
    }
    if (argc != 5 || !model || port < 1 || port > 65535) return 2;
    WSADATA sockets;
    if (WSAStartup(MAKEWORD(2, 2), &sockets) != 0) return 1;
    /* Use the wide Win32 API for model directories containing non-ASCII names. */
    int status = run(SetCurrentDirectoryW(model) != 0, (unsigned short)port);
    WSACleanup();
    return status;
}
#else
int main(int argc, char **argv) {
    const char *model = NULL;
    long port = 0;
    for (int index = 1; index + 1 < argc; index += 2) {
        if (strcmp(argv[index], "--model") == 0) model = argv[index + 1];
        else if (strcmp(argv[index], "--owner-port") == 0) {
            char *end;
            port = strtol(argv[index + 1], &end, 10);
            if (*end) port = 0;
        }
    }
    if (argc != 5 || !model || port < 1 || port > 65535) return 2;
    return run(chdir(model) == 0, (unsigned short)port);
}
#endif
