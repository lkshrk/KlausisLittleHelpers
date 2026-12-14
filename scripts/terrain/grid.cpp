#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <queue>
#include <thread>
#include <vector>

typedef int32_t i32;

static std::vector<i32> readInts(const char *path, size_t count) {
    std::vector<i32> v(count);
    FILE *f = fopen(path, "rb");
    if (!f || fread(v.data(), sizeof(i32), count, f) != count) { fprintf(stderr, "read %s failed\n", path); exit(1); }
    fclose(f);
    return v;
}

static int label(int nr, int nc, const char *keyPath, const char *outPath) {
    size_t n = (size_t)nr * nc;
    std::vector<i32> key = readInts(keyPath, n), lab(n, 0);
    std::vector<size_t> stack;
    i32 next = 0;
    for (size_t s = 0; s < n; s++) {
        if (!key[s] || lab[s]) continue;
        lab[s] = ++next;
        stack.push_back(s);
        while (!stack.empty()) {
            size_t p = stack.back();
            stack.pop_back();
            int r = p / nc, c = p % nc;
            size_t nb[4] = {p - nc, p + nc, p - 1, p + 1};
            bool ok[4] = {r > 0, r < nr - 1, c > 0, c < nc - 1};
            for (int k = 0; k < 4; k++)
                if (ok[k] && key[nb[k]] == key[p] && !lab[nb[k]]) { lab[nb[k]] = next; stack.push_back(nb[k]); }
        }
    }
    FILE *f = fopen(outPath, "wb");
    if (!f || fwrite(lab.data(), sizeof(i32), n, f) != n || fclose(f) != 0) { fprintf(stderr, "write failed\n"); return 1; }
    printf("%d\n", next);
    return 0;
}

struct Box { int r0, c0, r1, c1; };
struct Seed { i32 region, r, c; };

static const float SWIM = 1.48f;

static std::vector<float> flood(int nc, const std::vector<i32> &lab, const std::vector<i32> &swim, const Box &b,
                                const std::vector<Seed> &seeds, const std::vector<int> &group, int from, bool all) {
    int h = b.r1 - b.r0 + 1, w = b.c1 - b.c0 + 1;
    i32 region = seeds[from].region;
    std::vector<float> dist((size_t)h * w, INFINITY);
    std::vector<int> want((size_t)h * w, 0);
    int left = 0;
    for (size_t k = 0; k < group.size(); k++) {
        const Seed &s = seeds[group[k]];
        size_t idx = (size_t)(s.r - b.r0) * w + (s.c - b.c0);
        if (!want[idx]) left++;
        want[idx] = 1;
    }
    typedef std::pair<float, size_t> Item;
    std::priority_queue<Item, std::vector<Item>, std::greater<Item>> q;
    size_t start = (size_t)(seeds[from].r - b.r0) * w + (seeds[from].c - b.c0);
    dist[start] = 0;
    q.push(Item(0, start));
    const float diag = std::sqrt(2.0f);
    auto pace = [&](int r, int c) { return swim[(size_t)(r + b.r0) * nc + (c + b.c0)] ? SWIM : 1.0f; };
    auto inside = [&](int r, int c) {
        return r >= 0 && r < h && c >= 0 && c < w && lab[(size_t)(r + b.r0) * nc + (c + b.c0)] == region;
    };
    while (!q.empty() && (all || left > 0)) {
        Item it = q.top();
        q.pop();
        if (it.first > dist[it.second]) continue;
        if (want[it.second]) { want[it.second] = 0; left--; }
        int r = it.second / w, c = it.second % w;
        for (int dr = -1; dr <= 1; dr++)
            for (int dc = -1; dc <= 1; dc++) {
                if (!dr && !dc) continue;
                int rr = r + dr, cc = c + dc;
                if (!inside(rr, cc)) continue;
                if (dr && dc && !(inside(r + dr, c) && inside(r, c + dc))) continue;
                float nd = it.first + (dr && dc ? diag : 1.0f) * (pace(r, c) + pace(rr, cc)) / 2;
                size_t ni = (size_t)rr * w + cc;
                if (nd < dist[ni]) { dist[ni] = nd; q.push(Item(nd, ni)); }
            }
    }
    return dist;
}

static void search(int nc, const std::vector<i32> &lab, const std::vector<i32> &swim, const Box &b, const std::vector<Seed> &seeds,
                   const std::vector<int> &group, int from, std::vector<float> &out) {
    std::vector<float> dist = flood(nc, lab, swim, b, seeds, group, from, false);
    int w = b.c1 - b.c0 + 1;
    for (size_t k = 0; k < group.size(); k++) {
        const Seed &s = seeds[group[k]];
        out[k] = dist[(size_t)(s.r - b.r0) * w + (s.c - b.c0)];
    }
}

static std::vector<float> sample(int nc, const std::vector<i32> &lab, const Box &b, i32 region, const std::vector<float> &dist, int size) {
    int w = b.c1 - b.c0 + 1, r0 = b.r0 / size, c0 = b.c0 / size, bh = b.r1 / size - r0 + 1, bw = b.c1 / size - c0 + 1;
    std::vector<double> sum((size_t)bh * bw, 0);
    std::vector<int> count((size_t)bh * bw, 0);
    for (int r = b.r0; r <= b.r1; r++)
        for (int c = b.c0; c <= b.c1; c++) {
            float d = dist[(size_t)(r - b.r0) * w + (c - b.c0)];
            if (lab[(size_t)r * nc + c] != region || !std::isfinite(d)) continue;
            size_t k = (size_t)(r / size - r0) * bw + (c / size - c0);
            sum[k] += d;
            count[k]++;
        }
    std::vector<float> out((size_t)bh * bw + 4);
    out[0] = r0; out[1] = c0; out[2] = bh; out[3] = bw;
    for (size_t k = 0; k < sum.size(); k++) out[k + 4] = count[k] ? (float)(sum[k] / count[k]) : -1.0f;
    return out;
}

static int distances(int nr, int nc, const char *labPath, const char *swimPath, const char *seedPath, int seedCount,
                     const char *outPath, int size) {
    std::vector<i32> lab = readInts(labPath, (size_t)nr * nc), swim = readInts(swimPath, (size_t)nr * nc);
    std::vector<i32> raw = readInts(seedPath, (size_t)seedCount * 3);
    std::vector<Seed> seeds(seedCount);
    std::map<i32, std::vector<int>> groups;
    for (int i = 0; i < seedCount; i++) {
        seeds[i] = Seed{raw[i * 3], raw[i * 3 + 1], raw[i * 3 + 2]};
        if (lab[(size_t)seeds[i].r * nc + seeds[i].c] != seeds[i].region) { fprintf(stderr, "seed %d not in its region\n", i); return 1; }
        groups[seeds[i].region].push_back(i);
    }
    std::map<i32, Box> boxes;
    for (auto &g : groups) boxes[g.first] = Box{nr, nc, -1, -1};
    for (int r = 0; r < nr; r++)
        for (int c = 0; c < nc; c++) {
            auto it = boxes.find(lab[(size_t)r * nc + c]);
            if (it == boxes.end()) continue;
            Box &b = it->second;
            b.r0 = std::min(b.r0, r); b.c0 = std::min(b.c0, c);
            b.r1 = std::max(b.r1, r); b.c1 = std::max(b.c1, c);
        }
    std::vector<int> groupOf(seedCount);
    std::vector<std::vector<float>> rows(seedCount);
    for (auto &g : groups)
        for (int i : g.second) groupOf[i] = g.first;
    std::atomic<int> next(0);
    auto work = [&]() {
        for (int i; (i = next++) < seedCount;) {
            const std::vector<int> &group = groups.at(groupOf[i]);
            rows[i].assign(group.size(), INFINITY);
            const Box &box = boxes.at(groupOf[i]);
            if (size) rows[i] = sample(nc, lab, box, seeds[i].region, flood(nc, lab, swim, box, seeds, group, i, true), size);
            else if (group.size() > 1) search(nc, lab, swim, box, seeds, group, i, rows[i]);
        }
    };
    unsigned threads = std::max(1u, std::thread::hardware_concurrency());
    std::vector<std::thread> pool;
    for (unsigned t = 0; t < threads; t++) pool.emplace_back(work);
    for (auto &t : pool) t.join();
    FILE *f = fopen(outPath, size ? "wb" : "w");
    if (!f) return 1;
    if (size) {
        for (auto &row : rows)
            if (fwrite(row.data(), sizeof(float), row.size(), f) != row.size()) return 1;
        return fclose(f) == 0 ? 0 : 1;
    }
    for (auto &g : groups)
        for (size_t a = 0; a < g.second.size(); a++)
            for (size_t b = a + 1; b < g.second.size(); b++)
                fprintf(f, "%d %d %.3f\n", g.second[a], g.second[b], rows[g.second[a]][b]);
    return fclose(f) == 0 ? 0 : 1;
}

int main(int argc, char **argv) {
    if (argc == 6 && !strcmp(argv[1], "label")) return label(atoi(argv[2]), atoi(argv[3]), argv[4], argv[5]);
    if (argc == 9 && !strcmp(argv[1], "dist"))
        return distances(atoi(argv[2]), atoi(argv[3]), argv[4], argv[5], argv[6], atoi(argv[7]), argv[8], 0);
    if (argc == 10 && !strcmp(argv[1], "field"))
        return distances(atoi(argv[2]), atoi(argv[3]), argv[4], argv[5], argv[6], atoi(argv[7]), argv[8], atoi(argv[9]));
    fprintf(stderr, "usage: grid label <rows> <cols> <key.i32> <out.i32>\n"
                    "       grid dist <rows> <cols> <labels.i32> <swim.i32> <seeds.i32> <count> <out.txt>\n"
                    "       grid field <rows> <cols> <labels.i32> <swim.i32> <seeds.i32> <count> <out.f32> <block>\n");
    return 2;
}
