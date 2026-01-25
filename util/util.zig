const std = @import("std");

pub const value_buffer = @import("value_buffer.zig");
pub const id_type = @import("id_type.zig");
pub const image_loader = @import("image_loader.zig");
pub const stats = @import("stats.zig");

pub fn getTimestampEpochNs() i64 {
    const now = std.time.Instant.now() catch |err| {
        std.log.err("{}", .{err});
        return 0;
    };
    const ts = now.timestamp.nsec;
    return ts;
}

pub fn seedPrngByTimestamp(r: *std.Random.DefaultPrng) void {
    r.seed(@as(u32, @intCast(getTimestampEpochNs())));
}

//-----------------------------------------------------------------------------//
//   Internal
//-----------------------------------------------------------------------------//
