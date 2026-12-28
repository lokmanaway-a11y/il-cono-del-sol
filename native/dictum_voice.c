#define _POSIX_C_SOURCE 200809L

#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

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
#define MAX_PCM (RATE * 2 * 4)
#define MAX_DATAGRAM_AUDIO 1280
#define MIN_CONFIDENCE 0.60
#define IDLE_MS 10000

static const char GRAMMAR[] =
    "[\"effacement\",\"paralysie\",\"r\xc3\xa9" "pulsion\",\"permutation\",\"retour\","
    "\"gravit\xc3\xa9\",\"inversion\",\"ancrage\",\"silence\",\"ricochet\",\"duplication\","
    "\"compression\",\"rupture spatiale\",\"singularit\xc3\xa9\",\"boucle temporelle\",\"[unk]\"]";

static const char *const WORDS[] = {
    "effacement", "paralysie", "repulsion", "permutation", "retour", "gravite",
    "inversion", "ancrage", "silence", "ricochet", "duplication", "compression",
    "rupture spatiale", "singularite", "boucle temporelle",
};

typedef struct VoskModel VoskModel;
typedef struct VoskRecognizer VoskRecognizer;

#define VOSK_API(X) \
    X(void, vosk_set_log_level, (int)) \
    X(VoskModel *, vosk_model_new, (const char *)) \
    X(void, vosk_model_free, (VoskModel *)) \
    X(VoskRecognizer *, vosk_recognizer_new_grm, (VoskModel *, float, const char *)) \
    X(void, vosk_recognizer_set_words, (VoskRecognizer *, int)) \
    X(void, vosk_recognizer_reset, (VoskRecognizer *)) \
    X(int, vosk_recognizer_accept_waveform, (VoskRecognizer *, const char *, int)) \
    X(const char *, vosk_recognizer_result, (VoskRecognizer *)) \
    X(const char *, vosk_recognizer_final_result, (VoskRecognizer *)) \
    X(void, vosk_recognizer_free, (VoskRecognizer *))

#define DECLARE_API(type, name, args) static type (*name) args;
VOSK_API(DECLARE_API)
#undef DECLARE_API

static Library open_library(void) {
#ifdef _WIN32
    wchar_t path[32768];
    DWORD size = GetModuleFileNameW(NULL, path, sizeof(path) / sizeof(*path));
    if (!size || size >= sizeof(path) / sizeof(*path)) return NULL;
    wchar_t *slash = wcsrchr(path, L'\\');
    const wchar_t name[] = L"libvosk.dll";
    if (!slash || (size_t)(slash - path) + 1 + sizeof(name) / sizeof(*name) > sizeof(path) / sizeof(*path)) return NULL;
    memcpy(slash + 1, name, sizeof(name));
    return LoadLibraryExW(path, NULL, LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32);
#else
    char path[4096];
    ssize_t size = readlink("/proc/self/exe", path, sizeof(path) - 1);
    if (size <= 0 || size >= (ssize_t)sizeof(path) - 1) return NULL;
    path[size] = '\0';
    const char name[] = "libvosk.so";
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
#define LOAD_API(type, name, args) \
    do { \
        union { type (*function) args; __typeof__(LOAD_SYMBOL(library, #name)) address; } symbol; \
        symbol.address = LOAD_SYMBOL(library, #name); \
        name = symbol.function; \
        if (!name) return 0; \
    } while (0);
    VOSK_API(LOAD_API)
#undef LOAD_API
    return 1;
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
    struct sockaddr_in local;
    memset(&local, 0, sizeof(local));
    local.sin_family = AF_INET;
    local.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
#ifdef _WIN32
    DWORD timeout = 1000;
#else
    struct timeval timeout = {1, 0};
#endif
    struct sockaddr_in owner = local;
    owner.sin_port = htons(port);
    if (setsockopt(channel, SOL_SOCKET, SO_RCVTIMEO, (const char *)&timeout, sizeof(timeout)) != 0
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

static void reply(Socket channel, const char *kind, int64_t serial, int spell, double confidence) {
    char message[160];
    int size;
    if (spell >= 0) {
        size = snprintf(message, sizeof(message),
            "{\"kind\":\"%s\",\"protocol\":1,\"utterance\":%lld,\"spell\":%d,\"confidence\":%.9g}",
            kind, (long long)serial, spell, confidence);
    } else if (serial >= 0) {
        size = snprintf(message, sizeof(message), "{\"kind\":\"%s\",\"protocol\":1,\"utterance\":%lld}",
            kind, (long long)serial);
    } else {
        size = snprintf(message, sizeof(message), "{\"kind\":\"%s\",\"protocol\":1}", kind);
    }
    if (size > 0 && (size_t)size < sizeof(message)) send(channel, message, size, 0);
}

typedef struct {
    char text[192];
    size_t size;
    int invalid;
    int confidence_found;
    double confidence;
} Utterance;

static int hex_digit(unsigned char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return 10 + c - 'a';
    if (c >= 'A' && c <= 'F') return 10 + c - 'A';
    return -1;
}

static const char *skip_space(const char *text) {
    while (*text == ' ' || *text == '\t' || *text == '\n' || *text == '\r') text++;
    return text;
}

static unsigned int json_char(const char **cursor) {
    const unsigned char *text = (const unsigned char *)*cursor;
    unsigned int point = *text++;
    if (point == '\\') {
        if (*text == 'u') {
            text++;
            point = 0;
            for (int digit = 0; digit < 4; digit++) {
                int value = hex_digit(*text);
                if (value < 0) break;
                point = point * 16 + (unsigned int)value;
                text++;
            }
        } else if (*text) {
            point = *text++;
            if (point == 'n' || point == 'r' || point == 't' || point == 'f') point = ' ';
        }
    } else if (point >= 0xc2 && point <= 0xf4) {
        int tails = point < 0xe0 ? 1 : (point < 0xf0 ? 2 : 3);
        point &= (1u << (6 - tails)) - 1u;
        for (int tail = 0; tail < tails && (*text & 0xc0) == 0x80; tail++) {
            point = point * 64 + (*text++ & 0x3f);
        }
    }
    *cursor = (const char *)text;
    return point;
}

/* The decoder emits only grammar words and [unk]. Among grammar words,
   ASCII case folding, composed/decomposed acute e and whitespace cover NFKD. */
static void append_segment(Utterance *line, const char *json) {
    if (!json) return;
    const char *text = strstr(json, "\"text\"");
    if (text) {
        text = skip_space(text + 6);
        if (*text == ':') text = skip_space(text + 1);
        if (*text == '"') {
            int space = line->size > 0;
            for (text++; *text && *text != '"';) {
                unsigned int point = json_char(&text);
                if (point >= 0x300 && point <= 0x36f) continue;
                if (point == ' ' || (point >= '\t' && point <= '\r') || point == 0xa0) {
                    space = line->size > 0;
                    continue;
                }
                if (space && line->size < sizeof(line->text) - 1) line->text[line->size++] = ' ';
                space = 0;
                if (line->size >= sizeof(line->text) - 1) {
                    line->invalid = 1;
                    break;
                }
                if (point >= 'A' && point <= 'Z') point += 'a' - 'A';
                if (point == 0xe9 || point == 0xc9) point = 'e';
                line->text[line->size++] = point < 128 ? (char)point : '?';
                line->text[line->size] = '\0';
            }
        }
    }
    const char *search = json;
    while ((search = strstr(search, "\"conf\"")) != NULL) {
        search = skip_space(search + 6);
        if (*search != ':') continue;
        search = skip_space(search + 1);
        char *end;
        double value = strtod(search, &end);
        if (end == search) continue;
        search = end;
        if (!line->confidence_found || value < line->confidence) line->confidence = value;
        line->confidence_found = 1;
    }
}

static int identify(const Utterance *line) {
    if (line->invalid || !line->confidence_found || line->confidence < MIN_CONFIDENCE) return -1;
    for (size_t spell = 0; spell < sizeof(WORDS) / sizeof(*WORDS); spell++) {
        if (strcmp(WORDS[spell], line->text) == 0) return (int)spell;
    }
    return -1;
}

static void serve(Socket channel, VoskRecognizer *recognizer) {
    char request[2048];
    int16_t samples[MAX_DATAGRAM_AUDIO / 2];
    int64_t utterance = -1;
    int pcm_size = 0;
    Utterance line = {0};
    uint64_t last_packet = monotonic_ms();
    while (monotonic_ms() - last_packet < IDLE_MS) {
        int size = (int)recv(channel, request, sizeof(request), 0);
        if (size < 0) {
            if (temporary_receive_error()) continue;
            return;
        }
        if (size == 1 && request[0] == 'X') return;
        if (size == 1 && request[0] == 'P') {
            last_packet = monotonic_ms();
            reply(channel, "pong", -1, -1, 0.0);
            continue;
        }
        if (size < 5) continue;
        const unsigned char *bytes = (const unsigned char *)request;
        uint32_t serial = (uint32_t)bytes[1] | (uint32_t)bytes[2] << 8
            | (uint32_t)bytes[3] << 16 | (uint32_t)bytes[4] << 24;
        int audio = size - 5;
        if (request[0] == 'A' && audio > 0 && audio <= MAX_DATAGRAM_AUDIO && audio % 2 == 0) {
            last_packet = monotonic_ms();
            if (serial != utterance) {
                vosk_recognizer_reset(recognizer);
                memset(&line, 0, sizeof(line));
                utterance = serial;
                pcm_size = 0;
            }
            if (pcm_size <= MAX_PCM) pcm_size += audio;
            if (pcm_size <= MAX_PCM) {
                memcpy(samples, request + 5, (size_t)audio);
                int complete = vosk_recognizer_accept_waveform(recognizer, (const char *)samples, audio);
                if (complete < 0) return;
                if (complete > 0) append_segment(&line, vosk_recognizer_result(recognizer));
            }
        } else if (request[0] == 'E' && !audio && serial == utterance) {
            last_packet = monotonic_ms();
            int spell = -1;
            if (pcm_size > 0 && pcm_size <= MAX_PCM) {
                append_segment(&line, vosk_recognizer_final_result(recognizer));
                spell = identify(&line);
            }
            reply(channel, spell < 0 ? "rejected" : "command", serial, spell, line.confidence);
            utterance = -1;
            pcm_size = 0;
        }
    }
}

static int run(const char *model_path, unsigned short owner_port) {
    Socket channel = connect_owner(owner_port);
    if (channel == INVALID_CHANNEL) return 1;
    Library library = open_library();
    VoskModel *model = NULL;
    VoskRecognizer *recognizer = NULL;
    if (library && bind_api(library) && model_path) {
        vosk_set_log_level(-1);
        model = vosk_model_new(model_path);
        if (model) recognizer = vosk_recognizer_new_grm(model, RATE, GRAMMAR);
    }
    int status = 1;
    if (recognizer) {
        vosk_recognizer_set_words(recognizer, 1);
        reply(channel, "ready", -1, -1, 0.0);
        serve(channel, recognizer);
        vosk_recognizer_free(recognizer);
        status = 0;
    } else {
        fputs("DICTUM Vosk: impossible de charger la bibliotheque ou le modele.\n", stderr);
        reply(channel, "error", -1, -1, 0.0);
    }
    if (model) vosk_model_free(model);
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
    /* The model API takes narrow paths. Set the directory with Unicode Win32 first. */
    int status = run(SetCurrentDirectoryW(model) ? "." : NULL, (unsigned short)port);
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
    return run(model, (unsigned short)port);
}
#endif
