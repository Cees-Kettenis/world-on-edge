// Godot owns all objects. Worker tasks only read the frozen start-of-tick
// snapshot and write disjoint rows. The match still commits shots in ID order.
#include <godot_cpp/classes/a_star_grid2d.hpp>
#include <godot_cpp/classes/worker_thread_pool.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <algorithm>
#include <cmath>
#include <vector>

using namespace godot;

namespace {
struct Unit {
    Vector2 position, half_size;
    double range;
    int team, side, flags, cell;
};

enum Flags { Wall = 1, Airborne = 2, Flying = 4, AirOnly = 8, GroundOnly = 16, Reloading = 32 };

struct Snapshot {
    std::vector<Unit> units;
    std::vector<std::vector<int>> cells;
    const uint8_t *visible[8] = {};
    int stride, side_stride;
    int32_t *targets;

    static void search(void *data, uint32_t partition) {
        const auto &frame = *static_cast<const Snapshot *>(data);
        const int end = std::min<int>(frame.units.size(), (partition + 1) * 64);
        for (int i = partition * 64; i < end; ++i) {
            const Unit &u = frame.units[i];
            if (u.range <= 0 || u.side < 0) continue;
            int x = int(std::floor(u.position.x / 24)) + 1;
            int y = int(std::floor(u.position.y / 24)) + 1;
            int chosen = -1;
            double best = u.range;
            for (int row : frame.cells[x + y * frame.stride + u.side * frame.side_stride]) {
                const Unit &t = frame.units[row];
                if (u.team == t.team) continue;
                // Aircraft can move while orders are collected. Recheck those
                // cells against live entities, including ties with ground units.
                if (t.flags & Flying) { chosen = -2; break; }
                if (t.cell < 0 || !frame.visible[u.side][t.cell]) continue;
                if ((u.flags & AirOnly) && !(t.flags & Airborne)) continue;
                if ((u.flags & GroundOnly) && (t.flags & Airborne)) continue;
                if ((t.flags & Wall) && chosen >= 0) continue;
                const auto squared = t.position.distance_squared_to(u.position);
                if (squared > 100.f) continue;
                // Most candidates are mobile. Avoid the bounds clamp, but use
                // the same rounded distance for comparisons and exact ties.
                double distance;
                if (t.half_size == Vector2()) {
                    if (squared > best * best + .0001) continue;
                    distance = std::sqrt(squared);
                } else {
                    const Vector2 nearest = u.position.clamp(t.position - t.half_size, t.position + t.half_size);
                    distance = u.position.distance_to(nearest);
                }
                if (distance <= best) {
                    chosen = row;
                    // A reloading squad only needs to know whether to stop.
                    if (u.flags & Reloading) break;
                    if (!(t.flags & Wall)) best = distance;
                }
            }
            frame.targets[i] = chosen;
        }
    }
};

class FrontCombat : public RefCounted {
    GDCLASS(FrontCombat, RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("acquire", "bounds", "ranges", "tags", "teams", "vision", "size", "parallel"), &FrontCombat::acquire);
        ClassDB::bind_method(D_METHOD("separate", "positions", "grid", "size"), &FrontCombat::separate);
        ClassDB::bind_method(D_METHOD("visibility", "discs", "explored", "size"), &FrontCombat::visibility);
    }
public:
    PackedInt32Array acquire(const PackedVector4Array &bounds, const PackedFloat64Array &ranges,
            const PackedInt32Array &tags, const PackedInt32Array &teams, const Array &vision, int size, bool parallel) {
        const int count = bounds.size();
        if (size <= 0 || size > 4096 || vision.size() > 8 || vision.size() != teams.size()
                || count != ranges.size() || tags.size() != count || !count) return {};
        PackedInt32Array result;
        result.resize(count);
        result.fill(-1);
        Snapshot frame;
        frame.stride = (size + 23) / 24 + 2;
        // In a duel each row can be targeted by just one opponent. Partition
        // once at insertion, retaining the original order in each list.
        const int cells = frame.stride * frame.stride;
        frame.side_stride = teams.size() == 2 ? cells : 0;
        frame.cells.resize(cells + frame.side_stride);
        frame.targets = result.ptrw();
        frame.units.reserve(count);
        PackedByteArray masks[8];
        for (int s = 0; s < vision.size(); ++s) {
            masks[s] = vision[s];
            if (masks[s].size() != size * size) return {};
            frame.visible[s] = masks[s].ptr();
        }
        const auto *flags = tags.ptr();
        const auto *body = bounds.ptr();
        const auto *reach = ranges.ptr();
        const auto *team = teams.ptr();
        const int side_count = teams.size();
        for (int i = 0; i < count; ++i) {
            const int side = flags[i] < 0 ? -1 : flags[i] & 7;
            if (side < 0) { frame.units.push_back({{}, {}, 0, -1, -1, 0, -1}); continue; }
            if (side >= side_count) return {};
            const Vector4 &b = body[i];
            if (!b.is_finite() || b.x < -1 || b.x > size || b.y < -1 || b.y > size) return {};
            const int cx = int(std::round(b.x)), cy = int(std::round(b.y));
            const int cell = cx >= 0 && cy >= 0 && cx < size && cy < size ? cy * size + cx : -1;
            frame.units.push_back({{b.x, b.y}, {b.z, b.w}, reach[i], team[side], side, flags[i] >> 3, cell});
            const int bin = int((b.x + 12) / 24) + int((b.y + 12) / 24) * frame.stride
                    + (1 - side) * frame.side_stride;
            for (int offset : {0, 1, frame.stride, frame.stride + 1})
                frame.cells[bin + offset].push_back(i);
        }
        const int partitions = (count + 63) / 64;
        if (parallel && count >= 384) {
            auto *pool = WorkerThreadPool::get_singleton();
            auto job = pool->add_native_group_task(Snapshot::search, &frame, partitions, 4, true);
            pool->wait_for_group_task_completion(job);
        } else {
            for (int i = 0; i < partitions; ++i) Snapshot::search(&frame, i);
        }
        return result;
    }

    // Integer discs match Sight.mark, including the last pixel on each row.
    // Draw directly into both team masks without a masked image blit per unit.
    Array visibility(const PackedVector3Array &discs, PackedByteArray explored, int size) {
        if (size < 1 || size > 4096 || explored.size() != size * size) return {};
        PackedByteArray live;
        live.resize(size * size);
        live.fill(0);
        auto *now = live.ptrw();
        auto *known = explored.ptrw();
        const auto *sources = discs.ptr();
        const int count = discs.size();
        for (int i = 0; i < count; ++i) {
            const Vector3 &src = sources[i];
            if (!src.is_finite() || src.z < 0 || src.z > 4096) return {};
            if (src.x < -src.z || src.y < -src.z || src.x >= size + src.z || src.y >= size + src.z) continue;
            const int x = int(src.x), y = int(src.y), r = int(src.z);
            for (int row = std::max(0, y - r); row <= std::min(size - 1, y + r); ++row) {
                const int dy = row - y;
                const int dx = int(std::sqrt(r * r - dy * dy));
                const int left = std::max(0, x - dx), right = std::min(size, x + dx + 1);
                if (left >= right) continue;
                const int start = row * size + left;
                std::fill_n(now + start, right - left, 1);
                std::fill_n(known + start, right - left, 1);
            }
        }
        return Array::make(live, explored);
    }

    // Pushes are sequential on the match thread. Query just the displaced
    // cells, even when a building or bridge changed the navigation grid.
    PackedVector2Array separate(PackedVector2Array positions, const Ref<AStarGrid2D> &grid, int size) {
        if (size < 1 || size > 4096 || grid.is_null() || grid->get_region() != Rect2i(0, 0, size, size)) return positions;
        std::vector<int> traffic(size * size, -1);
        auto cell = [size](Vector2 p) {
            if (!p.is_finite() || p.x < -1 || p.y < -1 || p.x > size || p.y > size) return -1;
            int x = int(std::round(p.x)), y = int(std::round(p.y));
            return (x < 0 || y < 0 || x >= size || y >= size) ? -1 : y * size + x;
        };
        auto *p = positions.ptrw();
        const int count = positions.size();
        for (int i = 0; i < count; ++i) {
            int k = cell(p[i]);
            if (k < 0) continue;
            const int j = traffic[k];
            if (j >= 0 && p[i].distance_to(p[j]) < .58) {
                Vector2 offset = p[i] - p[j];
                Vector2 push = (offset.length() > .01 ? offset.normalized() : Vector2(1, 0)) * .065f;
                int a = cell(p[i] + push), b = cell(p[j] - push);
                if (a >= 0 && !grid->is_point_solid({a % size, a / size})) { p[i] += push; k = a; }
                if (b >= 0 && !grid->is_point_solid({b % size, b / size})) p[j] -= push;
            }
            traffic[k] = i;
        }
        return positions;
    }
};

void init(ModuleInitializationLevel level) {
    if (level == MODULE_INITIALIZATION_LEVEL_SCENE) ClassDB::register_class<FrontCombat>();
}
void finish(ModuleInitializationLevel) {}
}

extern "C" GDExtensionBool GDE_EXPORT front_init(GDExtensionInterfaceGetProcAddress proc,
        GDExtensionClassLibraryPtr library, GDExtensionInitialization *init_data) {
    GDExtensionBinding::InitObject binding(proc, library, init_data);
    binding.register_initializer(init);
    binding.register_terminator(finish);
    binding.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return binding.init();
}
