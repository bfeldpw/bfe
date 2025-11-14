const std = @import("std");

pub fn Buffer(comptime T: type, comptime buffer_size: usize) type {
    return struct {
        buf: [buffer_size]T,
        i: usize,
        count_buf: usize,

        const Self = @This();

        pub fn init() Self {
            return .{
                .buf = undefined,
                .i = 0,
                .count_buf = 0,
            };
        }

        pub fn add(self: *Self, value: T) void {
            self.buf[self.i] = value;
            self.i += 1;
            if (self.i >= buffer_size) self.i = 0;
            if (self.count_buf < buffer_size) self.count_buf += 1;
        }

        /// Return the average over all buffer entries
        pub fn getAvg(self: Self) f64 {
            var sum: T = 0;
            if (self.count_buf > 0) {
                for (self.buf[0..self.count_buf]) |entry| {
                    sum += entry;
                }
                return sum / @as(f64, @floatFromInt(self.count_buf));
            } else {
                return 0.0;
            }
        }
    };
}

//-----------------------------------------------------------------------------//
//   Internal
//-----------------------------------------------------------------------------//

const log_buf = std.log.scoped(.buf);

//-----------------------------------------------------------------------------//
//   Tests
//-----------------------------------------------------------------------------//

test "buffer" {
    var s = Buffer(f32, 3).init();
    try std.testing.expect(s.buf.len == 3);
    try std.testing.expect(s.i == 0);
    try std.testing.expect(s.count_buf == 0);
    try std.testing.expect(s.getAvg() == 0);
    s.add(1);
    try std.testing.expect(s.i == 1);
    try std.testing.expect(s.count_buf == 1);
    try std.testing.expect(s.buf[0] == 1);
    try std.testing.expect(s.getAvg() == 1);
    s.add(3);
    try std.testing.expect(s.i == 2);
    try std.testing.expect(s.count_buf == 2);
    try std.testing.expect(s.buf[0] == 1);
    try std.testing.expect(s.buf[1] == 3);
    try std.testing.expect(s.getAvg() == 2);
    s.add(5);
    try std.testing.expect(s.i == 0);
    try std.testing.expect(s.count_buf == 3);
    try std.testing.expect(s.buf[0] == 1);
    try std.testing.expect(s.buf[1] == 3);
    try std.testing.expect(s.buf[2] == 5);
    try std.testing.expect(s.getAvg() == 3);
    s.add(7);
    try std.testing.expect(s.i == 1);
    try std.testing.expect(s.count_buf == 3);
    try std.testing.expect(s.buf[0] == 7);
    try std.testing.expect(s.buf[1] == 3);
    try std.testing.expect(s.buf[2] == 5);
    try std.testing.expect(s.getAvg() == 5);
}
