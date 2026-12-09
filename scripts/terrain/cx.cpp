#include <CascLib.h>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>

int main(int argc, char **argv) {
    if (argc < 4) {
        fprintf(stderr, "usage: cx <game folder>*<product> <outdir> <fileDataID>...\n");
        return 2;
    }
    HANDLE storage = NULL;
    if (!CascOpenStorage(argv[1], 0, &storage)) {
        fprintf(stderr, "open storage failed: %d\n", GetCascError());
        return 1;
    }
    int bad = 0;
    std::vector<char> buf;
    for (int i = 3; i < argc; i++) {
        char *end;
        unsigned long id = strtoul(argv[i], &end, 10);
        HANDLE file = NULL;
        if (*end != 0 || !CascOpenFile(storage, CASC_FILE_DATA_ID(id), 0, CASC_OPEN_BY_FILEID, &file)) {
            fprintf(stderr, "open %s failed: %d\n", argv[i], GetCascError());
            bad++;
            continue;
        }
        buf.clear();
        char tmp[65536];
        DWORD n = 0;
        while (CascReadFile(file, tmp, sizeof tmp, &n) && n > 0) buf.insert(buf.end(), tmp, tmp + n);
        CascCloseFile(file);
        std::string out = std::string(argv[2]) + "/" + argv[i] + ".bin";
        std::string part = out + ".part";
        FILE *f = fopen(part.c_str(), "wb");
        if (!f || fwrite(buf.data(), 1, buf.size(), f) != buf.size() || fclose(f) != 0 || rename(part.c_str(), out.c_str()) != 0) {
            fprintf(stderr, "write %s failed\n", out.c_str());
            bad++;
        }
    }
    CascCloseStorage(storage);
    return bad ? 1 : 0;
}
