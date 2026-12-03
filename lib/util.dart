/// Kẹp số nguyên trong [lo, hi] (tránh kiểu trả về `num` của clamp).
int clampInt(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);
