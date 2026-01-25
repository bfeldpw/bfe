const std = @import("std");
const step = std.Build.Step;

pub fn addToBuilt(c: *step.Compile, b: *std.Build) void {
    c.root_module.addCSourceFiles(.{
        .files = &[_][]const u8{"src/bfe/libs/stb_image.c", "src/bfe/libs/stb_truetype.c"},
        .flags = &[_][]const u8{"-std=c99", "-O3"}
    });   
    c.root_module.addIncludePath(b.path("src/bfe/libs"));
    c.root_module.linkSystemLibrary("c", .{});
    c.root_module.linkSystemLibrary("GL", .{});
    c.root_module.linkSystemLibrary("GLEW", .{});
    c.root_module.linkSystemLibrary("glfw", .{});
}

pub fn addToTest(c: *step.Compile, b: *std.Build) void {
    c.root_module.addIncludePath(b.path("src/bfe/libs"));
    c.root_module.linkSystemLibrary("c", .{});
    c.root_module.linkSystemLibrary("GL", .{});
    c.root_module.linkSystemLibrary("GLEW", .{});
    c.root_module.linkSystemLibrary("glfw", .{});
}
