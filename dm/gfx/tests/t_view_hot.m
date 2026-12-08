// kid-with-sword-remake L10.3: a texture ID's view of a texture taken from its storage stays on tex_fast while a page elsewhere is write-pending (the old test, view_dirty ==
// nvn_dirty_now(), failed at every look while any page anywhere was: Ocarina of Time always holds some), is looked at again after a write to its own pages, and is looked at each
// use while a page of its own is write-pending or hot (T-141: written with no fault).
// Expected values come from the rule: tex_by_id_ref (g_stat_tex_slow) runs only when the view may be stale.
#include "../nvn/nvn_mtl.m"
void *front_metal_layer(void) { return NULL; }
module_t *module_of(const void *p) { (void)p; return NULL; }
module_t *g_mod; int g_nmod;
void svc_thread_dump(void) {}
uint64_t now_ns(void) { return bp_now(); }
void crash_install(void);   // host crash.c: the fault handler that takes the dirty tracker's write faults
static int checks, failed;
#define CHECK(label, c) do { checks++; if (!(c)) { failed++; fprintf(stderr, "FAIL: %s\n", label); } } while (0)
static id<MTLTexture> look(void) { os_unfair_lock_lock(&g_rmu); id<MTLTexture> t = (__bridge id<MTLTexture>)tex_fast(1); os_unfair_lock_unlock(&g_rmu); return t; }
static void finish(void) { CHECK("submission completes", mtl_wait(mtl_sub_commit(), 5000000000ull)); }
static void fill(tex_t *t, void *mem, uint8_t v) {
    uint8_t linear[4 * 4 * 4 * 4]; for (int i = 0; i < 64; i++) { uint8_t *p = linear + i * 4; p[0] = v; p[1] = v + 1; p[2] = v + 2; p[3] = 255; }
    CHECK("fixture swizzle succeeds", !nvn_swizzle(&t->d, 0, 0, linear, 16, mem));
}
int main(void) { @autoreleasepool {
    crash_install(); mtl_init();
    size_t pg = (size_t)getpagesize(), size = 4 * pg;
    void *mem = NULL; if (posix_memalign(&mem, pg, size)) abort(); memset(mem, 0, size);
    pool_t pool = {.magic = MAGIC('P', 'O', 'O', 'L'), .mem = mem, .size = size, .flags = NVN_MEMORY_POOL_FLAGS_CPU_CACHED | NVN_MEMORY_POOL_FLAGS_GPU_CACHED};
    mtl_pool_add(mem, size); nvn_dirty_add_range(mem, size);   // as hle_nvn.c registers a CPU-visible pool
    tex_t t = {.magic = MAGIC('T', 'E', 'X', 0), .serial = 9770, .pool = &pool, .mem = mem};   // an uncompressed 3D texture with no IMAGE flag: taken from its storage (packaged)
    t.d = (nvn_texdesc){.target = NVN_TEXTURE_TARGET_3D, .format = NVN_FORMAT_RGBA8, .width = 4, .height = 4, .depth = 4, .levels = 1, .samples = 1};
    nvn_tex_layout(&t.d, &t.L);
    fill(&t, mem, 10);
    CHECK("the fixture is taken from its storage", tex_cpu_content(&t));
    mtl_tex_init(&t);
    mtl_sub_begin(); CHECK("the texture uploads from its storage", tex_mtl(&t) != nil); finish();   // first use: made CPU-written (tex_cpu_written)
    mtl_reg_tex(1, &t, NULL);
    mtl_sub_begin();
    id<MTLTexture> v0 = look();
    CHECK("the texture ID resolves", v0 != nil);
    CHECK("its view is packaged, with its pages' span, none of them write-pending", g_treg[1].view_pkg && g_treg[1].view_span && !g_treg[1].view_hot);
    uint64_t s0 = g_stat_tex_slow; look(); look();
    CHECK("nothing written: tex_fast keeps the view", g_stat_tex_slow == s0);

    // A page of another pool left writable for a game write (write-pending): its writes do not fault, and nvn_dirty_now moves at each look
    volatile uint8_t *other = mmap(NULL, 2 * pg, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0);
    CHECK("mapped another tracked page", other != MAP_FAILED);
    nvn_dirty_add_range((const void *)other, 2 * pg); nvn_dirty_protect((const void *)other, pg); other[0] = 1; nvn_dirty_protect((const void *)other, pg);
    { uint64_t a = nvn_dirty_now(), b = nvn_dirty_now(); CHECK("a page elsewhere is write-pending (the clock moves at each look)", b > a); }
    look();   // the fault moved the write generation: looked at once
    uint64_t s1 = g_stat_tex_slow; id<MTLTexture> v1 = look(); look(); look();
    CHECK("a page write-pending elsewhere: tex_fast keeps the view (L10.3)", g_stat_tex_slow == s1);
    CHECK("the same view", v1 == v0);
    other[1] = 2; uint64_t s2 = g_stat_tex_slow; look();
    CHECK("another write to that page (no fault) does not send it down the slow path", g_stat_tex_slow == s2);
    // L10.4: a write by the replay thread elsewhere (a GPU copy into another pool) moves the own-write count, not the stamp generation: the view stays
    nvn_dirty_own_thread(); nvn_dirty_gpu_written((uintptr_t)other + pg, 64); uint64_t s2b = g_stat_tex_slow; look();
    CHECK("the replay thread's own write elsewhere does not send it down the slow path (L10.4)", g_stat_tex_slow == s2b);
    finish();

    // L10.5: a faulting write in another pool stamps a page there, not in the texture's pool: the view stays (it kept its own range's generation, nvn_dirty_span_gen)
    {   volatile uint8_t *o2 = mmap(NULL, 2 * pg, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0);
        CHECK("mapped a third tracked pool", o2 != MAP_FAILED);
        nvn_dirty_add_range((const void *)o2, 2 * pg); look();   // a new pool moves no other range's generation
        nvn_dirty_protect((const void *)o2, pg); uint64_t w0 = nvn_dirty_stamp_gen(); o2[0] = 3;
        CHECK("the write in the other pool faulted (the global stamp generation moved)", nvn_dirty_stamp_gen() > w0);
        uint64_t s5 = g_stat_tex_slow; look();
        CHECK("a stamp in another pool does not send the view down the slow path (L10.5)", g_stat_tex_slow == s5);
        nvn_dirty_remove_range((const void *)o2); munmap((void *)o2, 2 * pg); }

    // A write to the texture's own storage: looked at again and uploaded again
    mtl_sub_begin();
    dm_guest_write_prepare(mem, t.L.size); fill(&t, mem, 50);
    uint64_t s3 = g_stat_tex_slow; id<MTLTexture> v2 = look();
    CHECK("a write to its own pages sends the next lookup down the slow path", g_stat_tex_slow == s3 + 1 && v2 != nil);
    finish();
    {   // what the GPU reads is the new content
        id<MTLBuffer> out = [g_dev newBufferWithLength:4 options:MTLResourceStorageModeShared];
        id<MTLCommandQueue> q = [g_dev newCommandQueue]; id<MTLCommandBuffer> cb = [q commandBuffer]; id<MTLBlitCommandEncoder> be = [cb blitCommandEncoder];
        [be copyFromTexture:v2 sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0, 0, 0) sourceSize:MTLSizeMake(1, 1, 1) toBuffer:out destinationOffset:0 destinationBytesPerRow:4 destinationBytesPerImage:4];
        [be endEncoding]; [cb commit]; [cb waitUntilCompleted];
        const uint8_t *px = out.contents; CHECK("the view reads the rewritten texels", px[0] == 50 && px[1] == 51 && px[2] == 52);
    }

    // A page of its own write-pending (a game store faults, the re-upload protects it again in the same frame): looked at each use
    mtl_sub_begin();
    ((volatile uint8_t *)mem)[t.L.size + 8] = 7;   // a store beside the texture on its page (the OS lock beside a texture, in Ocarina of Time): faults
    look();   // looked at, its pages protected again: the faulted page stays write-pending
    CHECK("a page of its own write-pending: the view is marked hot", g_treg[1].view_hot);
    uint64_t s4 = g_stat_tex_slow; look(); look();
    CHECK("and each later lookup takes the slow path (T-141: written with no fault)", g_stat_tex_slow == s4 + 2);
    finish();

    nvn_dirty_remove_range((const void *)other); munmap((void *)other, 2 * pg);
    mtl_reg_tex(1, NULL, NULL); mtl_tex_release(&t); nvn_dirty_remove_range(mem); mtl_pool_del(mem); mtl_drain(); free(mem);
    printf("t_view_hot: %d checks, %d failed\n", checks, failed); return failed != 0;
} }
