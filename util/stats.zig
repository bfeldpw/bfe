const std = @import("std");

pub fn PerFrameTimerBuffered(comptime buffer_size: usize) type {
    return struct {
        buf: [buffer_size]u64,
        i: usize,
        count_all: u64,
        count_buf: usize,
        sum_all: u128,
        percentage_buf: [buffer_size]f32,
        percentage_all: f32,
        timer: std.time.Timer,// = std.time.Timer.start(),
        timer_frame: std.time.Timer,// = std.time.Timer.start(),

        const Self = @This();

        pub fn init(self: *Self) !void {
            self.buf = undefined;
            self.i = 0;
            self.count_all = 0;
            self.count_buf = 0;
            self.sum_all = 0;
            self.percentage_buf = undefined;
            self.percentage_all = 0;
            self.timer = try std.time.Timer.start();
            self.timer_frame = try std.time.Timer.start();
        }

        /// Return the average time over all buffer entries in milliseconds
        pub fn getAvgBufMs(self: Self) f64 {
            var sum: u128 = 0;
            if (self.count_buf > 0) {
                for (self.buf[0..self.count_buf]) |entry| {
                    sum += entry;
                }
                return (@as(f64, @floatFromInt(sum)) / @as(f64, @floatFromInt(self.count_buf)) * 1.0e-6);
            } else {
                return 0.0;
            }
        }

        /// Return the average percentage of frame time budget over all buffer
        /// entries for dynamic frame rates
        pub fn getAvgBufPercentage(self: Self) f32 {
            var sum: f64 = 0.0;
            if (self.count_buf > 0) {
                for (self.percentage_buf[0..self.count_buf]) |entry| {
                    sum += entry;
                }
                return @floatCast(100.0 * sum / @as(f64, @floatFromInt(self.count_buf)));
            } else {
                return 0.0;
            }
        }

        /// Return the average time since initialisation in milliseconds
        pub fn getAvgAllMs(self: Self) f64 {
            return (@as(f64, @floatFromInt(self.sum_all)) / @as(f64, @floatFromInt(self.count_all)) * 1.0e-6);
        }

        /// Return the average percentage of frame time budget since
        /// initialisation for dynamic frame rates
        pub fn getAvgAllPercentage(self: Self) f32 {
            return @floatCast(100.0 * self.percentage_all / @as(f64, @floatFromInt(self.count_all)));
        }

        /// (Re-)start the timer, typically done in each frame of measurement
        pub fn start(self: *Self) void {
            self.timer.reset();
        }

        /// Stop the timer, typically done in each frame of measurement
        /// Try to calculate percentage of frame time used. This is especially
        /// useful for dynamic framerates
        pub fn stop(self: *Self) void {
            const t_f = self.timer_frame.read();
            self.timer_frame.reset();

            const t = self.timer.read();
            self.buf[self.i] = t;
            self.i += 1;
            if (self.i >= buffer_size) self.i = 0;
            if (self.count_buf < buffer_size) self.count_buf += 1;
            self.count_all += 1;
            self.sum_all += t;

            const p = @as(f32, @floatFromInt(t)) / @as(f32, @floatFromInt(t_f));
            self.percentage_buf[self.i] = p;
            self.percentage_all += p;
        }
    };
}

pub fn PerFrameStats(comptime T: type) type {
    return struct {
        frame_count: u64,
        value: T,
        value_p: T,
        max: T,
        min: T,
        sum: T,

        const Self = @This();


        pub fn init() !Self {
            if (@typeInfo(T) == .float) {
                return .{
                    .value = 0,
                    .value_p = 0,
                    .frame_count = 0,
                    .max = 0,
                    .min = std.math.floatMax(T),
                    .sum = 0,
                };
            } else if (@typeInfo(T) == .int) {
                return .{
                    .value = 0,
                    .value_p = 0,
                    .frame_count = 0,
                    .max = 0,
                    .min = std.math.maxInt(T),
                    .sum = 0,
                };
            } else @compileError("Type not implemented");
        }

        pub inline fn getValue(self: *Self) u64 {
            return self.value_p;
        }

        pub fn getAvg(self: *Self) T {
            if (self.frame_count > 0) {
                if (@typeInfo(T) == .float) {
                    return self.sum / @as(T, @floatFromInt(self.frame_count));
                } else if (@typeInfo(T) == .int) {
                    return @divTrunc(self.sum, @as(T, @intCast(self.frame_count)));
                } // else @compileError - already covered by init
            } else {
                return 0;
            }
        }

        pub fn getMin(self: *Self) T {
            return self.min;
        }

        pub fn getMax(self: *Self) T {
            return self.max;
        }

        pub fn finishFrame(self: *Self) void {
            self.sum += self.value;
            self.max = @max(self.value, self.max);
            if (self.value > 0) self.min = @min(self.value, self.min);
            self.frame_count += 1;
            self.value_p = self.value;
            self.value = 0;
        }

        pub fn add(self: *Self, v: T) void {
            self.value += v;
        }

        pub fn inc(self: *Self) void {
            self.value += 1;
        }

        pub fn reset(self: *Self) void {
            self.frame_count = 0;
            self.value = 0;
            self.max = 0;
            self.sum = 0;
            if (@typeInfo(T) == .float) {
                self.min = std.math.floatMax(T);
            } else if (@typeInfo(T) == .int) {
                self.min = std.math.maxInt(T);
            } // else @compileError - already covered by init
        }
    };
}

pub const PerFrameCounter = struct {

    frame_count: u64,
    count: u64,
    count_p: u64,
    max: u64,
    min: u64,
    name: []const u8,
    sum: u64,

    pub fn init(n: []const u8) PerFrameCounter {
        return PerFrameCounter {
            .count = 0,
            .count_p = 0,
            .frame_count = 0,
            .max = 0,
            .min = 18_446_744_073_709_551_615,
            .name = n,
            .sum = 0,
        };
    }

    pub inline fn getCount(self: *PerFrameCounter) u64 {
        return self.count_p;
    }

    pub fn finishFrame(self: *PerFrameCounter) void {
        self.sum += self.count;
        self.max = @max(self.count, self.max);
        self.min = @min(self.count, self.min);
        self.frame_count += 1;
        self.count_p = self.count;
        self.count = 0;
    }

    pub fn add(self: *PerFrameCounter, n: u64) void {
        self.count += n;
    }

    pub fn inc(self: *PerFrameCounter) void {
        self.count += 1;
    }

    pub fn reset(self: *PerFrameCounter) void {
        self.frame_count = 0;
        self.count = 0;
        self.max = 0;
        self.min = 18_446_744_073_709_551_615;
        self.sum = 0;
    }

    pub fn printStats(self: *PerFrameCounter) void {
        var min = self.min;
        if (self.min == 18_446_744_073_709_551_615) min = 0;

        var avg: u64 = 0;
        if (self.frame_count > 0) avg = self.sum/self.frame_count;
        log_stats.info("{s} (frames={}): min={}, max={}, avg={}",
                       .{self.name,
                         self.frame_count,
                         min,
                         self.max,
                         avg});
    }
};

//-----------------------------------------------------------------------------//
//   Internal
//-----------------------------------------------------------------------------//

const log_stats = std.log.scoped(.stats);

//-----------------------------------------------------------------------------//
//   Tests
//-----------------------------------------------------------------------------//

test "stats: per frame timer" {
    var s: PerFrameTimerBuffered(3) = undefined;
    try s.init();
    try std.testing.expect(s.buf.len == 3);
    try std.testing.expect(s.i == 0);
    try std.testing.expect(s.count_all == 0);
    try std.testing.expect(s.count_buf == 0);
    try std.testing.expect(s.sum_all == 0);
    s.start();
    std.Thread.sleep(42);
    s.stop();
    try std.testing.expect(s.i == 1);
    try std.testing.expect(s.count_all == 1);
    try std.testing.expect(s.count_buf == 1);
    try std.testing.expect(s.sum_all > 0);
    s.start();
    std.Thread.sleep(42);
    s.stop();
    s.start();
    std.Thread.sleep(42);
    s.stop();
    try std.testing.expect(s.i == 0);
    try std.testing.expect(s.count_all == 3);
    try std.testing.expect(s.count_buf == 3);
    s.start();
    std.Thread.sleep(42);
    s.stop();
    try std.testing.expect(s.i == 1);
    try std.testing.expect(s.count_all == 4);
    try std.testing.expect(s.count_buf == 3);
}

test "stats: per frame counter" {
    var s = PerFrameCounter.init("per-frame-counter");
    try std.testing.expectEqualStrings(s.name, "per-frame-counter");
    try std.testing.expect(s.count == 0);
    try std.testing.expect(s.frame_count == 0);
    try std.testing.expect(s.max == 0);
    try std.testing.expect(s.min == 18_446_744_073_709_551_615);
    try std.testing.expect(s.sum == 0);
    s.inc();
    try std.testing.expect(s.count == 1);
    s.inc();
    try std.testing.expect(s.count == 2);
    s.finishFrame();
    try std.testing.expect(s.count == 0);
    try std.testing.expect(s.frame_count == 1);
    try std.testing.expect(s.min == 2);
    try std.testing.expect(s.max == 2);
    try std.testing.expect(s.sum == 2);
    s.inc();
    try std.testing.expect(s.count == 1);
    s.inc();
    try std.testing.expect(s.count == 2);
    s.inc();
    try std.testing.expect(s.count == 3);
    s.inc();
    try std.testing.expect(s.count == 4);
    s.finishFrame();
    try std.testing.expect(s.count == 0);
    try std.testing.expect(s.frame_count == 2);
    try std.testing.expect(s.min == 2);
    try std.testing.expect(s.max == 4);
    try std.testing.expect(s.sum == 6);
    s.printStats();
    s.reset();
    try std.testing.expect(s.count == 0);
    try std.testing.expect(s.frame_count == 0);
    try std.testing.expect(s.max == 0);
    try std.testing.expect(s.min == 18_446_744_073_709_551_615);
    try std.testing.expect(s.sum == 0);
}
