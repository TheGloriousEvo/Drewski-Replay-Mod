#include <windows.h>
#include <cstdio>
#include <cstdint>
#include <vector>
#include <io.h>
#include <fcntl.h>

// The converter invokes this tool for a block of at most 800,000 bytes. The
// viewing mod and missions contain no native libraries or executable tools.
int wmain(int argc, wchar_t** argv) {
    if (argc != 2) return 2;
    auto dll = LoadLibraryExW(argv[1], nullptr, LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32);
    if (!dll) return 3;
    auto alloc = reinterpret_cast<void* (*)(int)>(GetProcAddress(dll, "libdeflate_alloc_compressor"));
    auto bound = reinterpret_cast<size_t (*)(void*,size_t)>(GetProcAddress(dll, "libdeflate_zlib_compress_bound"));
    auto compress = reinterpret_cast<size_t (*)(void*,const void*,size_t,void*,size_t)>(GetProcAddress(dll, "libdeflate_zlib_compress"));
    auto release = reinterpret_cast<void (*)(void*)>(GetProcAddress(dll, "libdeflate_free_compressor"));
    if (!alloc || !bound || !compress || !release) return 4;
    _setmode(_fileno(stdin),_O_BINARY); _setmode(_fileno(stdout),_O_BINARY);
    void* ctx=alloc(12); if (!ctx) return 5;
    uint32_t n=0;
    while (fread(&n,1,4,stdin)==4) {
        if (n>800000) return 6;
        std::vector<unsigned char> data(n),out(bound(ctx,n));
        if (n && fread(data.data(),1,n,stdin)!=n) return 7;
        size_t size=compress(ctx,data.data(),n,out.data(),out.size());
        if (!size || size>UINT32_MAX) return 8;
        uint32_t z=static_cast<uint32_t>(size);
        if (fwrite(&z,1,4,stdout)!=4 || fwrite(out.data(),1,z,stdout)!=z) return 9;
        fflush(stdout);
    }
    release(ctx); FreeLibrary(dll); return ferror(stdin)?10:0;
}
