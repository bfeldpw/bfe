const std = @import("std");

pub const ValueType = u64;

pub fn IdType() type {
    return struct {
        v: u64 = 0,

        const Self = @This();

        pub fn init(self: *Self) void {
            if (c_free > 0) {
                self.v = free[c_free - 1];
                c_free -= 1;
            } else {
                self.v = id_max;
                id_max += 1;
            }
        }

        pub fn create() Self {
            var tmp: ValueType = 0;
            if (c_free > 0) {
                tmp = free[c_free - 1];
                c_free -= 1;
            } else {
                tmp = id_max;
                id_max += 1;
            }
            return .{ .v = tmp };
        }

        pub inline fn value(self: Self) u64 {
            return self.v;
        }

        pub inline fn equals(self: Self, other_id: IdType()) bool {
            return (self.v == other_id.v) and self.v > 0;
        }

        pub fn invalidate(self: *Self) void {
            if (c_free < free_max) {
                free[c_free] = self.v;
                c_free += 1;
            }
            self.v = 0;
        }

        pub inline fn is_valid(self: Self) bool {
            return self.v > 0;
        }
    };
}

var id_max: u64 = 1;
const free_max = 1024 * 1024;
var free: [free_max]u64 = undefined;
var c_free: u32 = 0;

//-----------------------------------------------------------------------------//
//   Tests
//-----------------------------------------------------------------------------//

test "new" {
    const id: IdType() = .{};
    try std.testing.expect(id.v == 0);
}

test "invalid" {
    var id: IdType() = .{};
    try std.testing.expect(id.v == 0);
    try std.testing.expect(id.is_valid() == false);
}

test "init" {
    var id: IdType() = .{};
    id.init();
    try std.testing.expect(id.v == 1);
}

test "create" {
    const id: IdType() = IdType().create();
    try std.testing.expect(id.v == 2);
}

test "valid" {
    var id: IdType() = .{};
    id.init();
    try std.testing.expect(id.v == 3);
    try std.testing.expect(id.is_valid() == true);
}

test "copy" {
    var id: IdType() = .{};
    id.init();
    var id_copy: IdType() = id;
    try std.testing.expect(id.v == 4);
    try std.testing.expect(id_copy.v == 4);
    try std.testing.expect(id.is_valid() == true);
    try std.testing.expect(id_copy.is_valid() == true);
}

test "invalidate" {
    var id: IdType() = .{};
    id.init();
    try std.testing.expect(id.v == 5);
    try std.testing.expect(id.is_valid() == true);
    id.invalidate();
    try std.testing.expect(id.v == 0);
    try std.testing.expect(id.is_valid() == false);
}

test "value" {
    var id: IdType() = .{};
    id.init();
    try std.testing.expect(id.value() == 5);
}

test "equals" {
    var id: IdType() = .{};
    id.init();
    var id_copy: IdType() = id;
    try std.testing.expect(id.v == 6);
    try std.testing.expect(id_copy.v == 6);
    try std.testing.expect(id.is_valid() == true);
    try std.testing.expect(id_copy.is_valid() == true);
    try std.testing.expect(id.equals(id_copy) == true);
}
