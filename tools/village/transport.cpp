// Offline ambient visibility and one diffuse bounce, in village metres.
// Reads the exact packed triangle buffers written by bake.py. No runtime BVH.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <string>
#include <vector>

struct Vec {
    float x, y, z;
    float axis(int i) const { return i == 0 ? x : i == 1 ? y : z; }
    Vec operator+(Vec b) const { return {x + b.x, y + b.y, z + b.z}; }
    Vec operator-(Vec b) const { return {x - b.x, y - b.y, z - b.z}; }
    Vec operator*(float s) const { return {x * s, y * s, z * s}; }
    float dot(Vec b) const { return x * b.x + y * b.y + z * b.z; }
    Vec cross(Vec b) const { return {y * b.z - z * b.y, z * b.x - x * b.z, x * b.y - y * b.x}; }
    Vec unit() const { return *this * (1.f / std::max(.00001f, std::sqrt(dot(*this)))); }
};
struct Paint {
    Vec rgb;
    float tag;
};
struct Face {
    unsigned a, b, c;
};
static_assert(sizeof(Vec) == 12 && sizeof(Paint) == 16 && sizeof(Face) == 12);
struct Triangle {
    Vec p, u, v, center, color;
};
struct Box {
    Vec lo{1e6, 1e6, 1e6}, hi{-1e6, -1e6, -1e6};
    int first = 0, end = 0, left = -1, right = -1;
    void add(Vec p) {
        lo = {std::min(lo.x, p.x), std::min(lo.y, p.y), std::min(lo.z, p.z)};
        hi = {std::max(hi.x, p.x), std::max(hi.y, p.y), std::max(hi.z, p.z)};
    }
    bool visible(Vec p, Vec inv, float limit) const {
        float near = 0, far = limit;
        for (int i = 0; i < 3; i++) {
            float a = (lo.axis(i) - p.axis(i)) * inv.axis(i);
            float b = (hi.axis(i) - p.axis(i)) * inv.axis(i);
            near = std::max(near, std::min(a, b));
            far = std::min(far, std::max(a, b));
        }
        return near <= far;
    }
};

struct Scene {
    std::vector<Triangle> triangles;
    std::vector<Box> nodes;
    // Rasterize the same geometry orthographically into the alpha channel of
    // the light atlas. One alpha unit stores 1/16 m. Value 1 marks empty space
    // so texture import never dilates the unrelated RGB values into a street.
    void roof_heights() const {
        constexpr int side = 1024;
        std::vector<uint8_t> texels(side * side, 1);
        for (const Triangle &t : triangles) {
            const auto a = t.p, b = t.p + t.u, c = t.p + t.v;
            float det = t.u.x * t.v.z - t.u.z * t.v.x;
            if (std::abs(det) < .001f || std::max({a.y, b.y, c.y}) < .39f)
                continue;
            int x0 = std::max(0, int(std::min({a.x, b.x, c.x}) * 4 + 512));
            int y0 = std::max(0, int(std::min({a.z, b.z, c.z}) * 4 + 512));
            int x1 = std::min(1023, int(std::max({a.x, b.x, c.x}) * 4 + 512));
            int y1 = std::min(1023, int(std::max({a.z, b.z, c.z}) * 4 + 512));
            for (int y = y0; y <= y1; y++)
                for (int x = x0; x <= x1; x++) {
                    float dx = (x - 511.5f) * .25f - a.x, dz = (y - 511.5f) * .25f - a.z;
                    float u = (dx * t.v.z - dz * t.v.x) / det, v = (dz * t.u.x - dx * t.u.z) / det;
                    if (u < 0 || v < 0 || u + v > 1)
                        continue;
                    float h = a.y + t.u.y * u + t.v.y * v;
                    uint8_t &val = texels[side * y + x];
                    val = uint8_t(std::clamp(int(std::round(h * 16)), int(val), 255));
                }
        }
        std::ofstream out("heights.bin", std::ios::binary);
        out.exceptions(std::ios::badbit | std::ios::failbit);
        out.write(reinterpret_cast<char *>(texels.data()), texels.size());
    }

    int build(int begin, int end) {
        int index = nodes.size();
        nodes.emplace_back();
        Box node, centers;
        for (int i = begin; i < end; i++) {
            const auto &t = triangles[i];
            node.add(t.p);
            node.add(t.p + t.u);
            node.add(t.p + t.v);
            centers.add(t.center);
        }
        if (end - begin <= 7) {
            node.first = begin;
            node.end = end;
        } else {
            Vec span = centers.hi - centers.lo;
            int axis = span.x >= span.y ? 0 : 1;
            if (span.z > span.axis(axis))
                axis = 2;
            int mid = (begin + end) / 2;
            auto cmp = [axis](const Triangle &a, const Triangle &b) {
                return a.center.axis(axis) < b.center.axis(axis);
            };
            std::nth_element(triangles.begin() + begin, triangles.begin() + mid, triangles.begin() + end,
                             cmp);
            node.left = build(begin, mid);
            node.right = build(mid, end);
        }
        nodes[index] = node;
        return index;
    }
    void hit(int index, Vec p, Vec dir, Vec inv, float &distance, Vec &color) const {
        const auto &node = nodes[index];
        if (!node.visible(p, inv, distance))
            return;
        if (node.left >= 0) {
            hit(node.left, p, dir, inv, distance, color);
            hit(node.right, p, dir, inv, distance, color);
            return;
        }
        for (int i = node.first; i < node.end; i++) {
            const Triangle &t = triangles[i];
            Vec q = dir.cross(t.v);
            float det = t.u.dot(q);
            if (std::abs(det) < 1.e-8f)
                continue;
            Vec w = p - t.p;
            float a = w.dot(q) / det;
            if (a < 0 || a > 1)
                continue;
            Vec r = w.cross(t.u);
            float b = dir.dot(r) / det;
            if (b < 0 || a + b > 1)
                continue;
            float d = t.v.dot(r) / det;
            if (d > .009f && d < distance) {
                distance = d;
                color = t.color;
            }
        }
    }
};

struct Mesh {
    std::string name;
    std::vector<Vec> positions, normals;
    std::vector<Paint> paint;
    void load(const std::string &file, Scene &scene) {
        name = file;
        std::ifstream in(file, std::ios::binary);
        in.exceptions(std::ios::badbit | std::ios::failbit);
        uint32_t n;
        in.read(reinterpret_cast<char *>(&n), 4);
        positions.resize(n);
        normals.resize(n);
        paint.resize(n);
        in.read(reinterpret_cast<char *>(positions.data()), 12 * n);
        in.read(reinterpret_cast<char *>(normals.data()), 12 * n);
        in.read(reinterpret_cast<char *>(paint.data()), 16 * n);
        auto off = in.tellg();
        in.seekg(0, std::ios::end);
        std::vector<Face> faces((in.tellg() - off) / 12);
        in.seekg(off);
        in.read(reinterpret_cast<char *>(faces.data()), faces.size() * 12);
        for (auto f : faces) {
            Vec p = positions.at(f.a), u = positions.at(f.b) - p, v = positions.at(f.c) - p;
            Vec cross = u.cross(v);
            int tag = int(paint[f.a].tag);
            // Exclude water, tiny lettering and thin trim from the occluder set.
            if (cross.dot(cross) < .000036f || tag == 8 || tag == 21 || tag == 10)
                continue;
            scene.triangles.push_back({p, u, v, p + (u + v) * (1.f / 3), paint[f.a].rgb});
        }
    }
    void relight(const Scene &scene, const std::vector<Vec> &rays) {
#pragma omp parallel for schedule(dynamic, 512)
        for (int i = 0; i < int(positions.size()); i++) {
            int tag = int(paint[i].tag);
            if (tag == 7 || tag == 8 || tag == 10 || tag == 21 || tag == 22 || tag == 23)
                continue;
            Vec n = normals[i].unit(), p = positions[i] + n * .039f;
            float weight = 0, occluded = 0;
            Vec returnLight{};
            for (auto direction : rays) {
                float cosine = direction.dot(n);
                if (cosine <= 0)
                    continue;
                float w = cosine * (.66f + .34f * direction.y);
                float dist = 7.f;
                Vec color{};
                scene.hit(0, p, direction, {1 / direction.x, 1 / direction.y, 1 / direction.z}, dist,
                          color);
                weight += w;
                float visibility = w * (1.f - dist / 7.f) / (1.f + .44f * dist);
                returnLight = returnLight + color * visibility;
                occluded += visibility;
            }
            // The night lamps are added separately in canal.gdshader. Quantize
            // the albedo multiplier to keep vertex compression effective.
            float ao = occluded / weight;
            Vec factor = Vec{1.025f, 1.025f, 1.025f} * (1 - .58f * ao) + returnLight * (.29f / weight);
            auto mix = [](float c, float gain) {
                return std::clamp(c * std::round(42 * gain) / 42, 0.f, 1.f);
            };
            auto &rgb = paint[i].rgb;
            rgb = {mix(rgb.x, factor.x), mix(rgb.y, factor.y), mix(rgb.z, factor.z)};
        }
        std::fstream out(name, std::ios::binary | std::ios::in | std::ios::out);
        out.exceptions(std::ios::badbit | std::ios::failbit);
        out.seekp(4 + 24 * positions.size());
        out.write(reinterpret_cast<const char *>(paint.data()), paint.size() * 16);
    }
};

int main(int argc, char **argv) {
    if (argc < 2)
        return 1;
    Scene scene;
    std::vector<Mesh> meshes(argc - 1);
    for (int i = 1; i < argc; i++)
        meshes[i - 1].load(argv[i], scene);
    scene.roof_heights();
    scene.build(0, int(scene.triangles.size()));
    std::vector<Vec> rays;
    // Shared spherical Fibonacci sequence prevents noise across adjoining tiles.
    for (int i = 0; i < 32; i++) {
        float y = (i + .5f) / 16 - 1, r = std::sqrt(1 - y * y), a = 2.39996323f * i + .314f;
        rays.push_back({std::cos(a) * r, y, std::sin(a) * r});
    }
    for (auto &mesh : meshes)
        mesh.relight(scene, rays);
    std::cout << "Diffuse bake: " << meshes.size() << " meshes, " << scene.triangles.size()
              << " occluders\n";
}
