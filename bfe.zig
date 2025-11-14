pub const build = @import("build_helper.zig");
pub const c = @import("c.zig").c;
pub const cfg = @import("config.zig");
pub const gfx = @import("gfx/gfx.zig");
pub const input = @import("input/input.zig");
pub const util = @import("util/util.zig");


test "bfe test" {
    _ = gfx.core;
    _ = gfx.base;
    _ = gfx.cam;
    _ = gfx.fnt;
    _ = util.value_buffer;
    _ = util.stats;
    _ = util.id_type;
}
