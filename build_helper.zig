const std = @import("std");
const step = std.Build.Step;

pub fn addToBuilt(c: *step.Compile, b: *std.Build) void {
    c.addCSourceFile(.{
        .file = b.path("src/bfe/libs/stb_image.c"),
        .flags = &.{
            "-std=c99",
            "-O3"
        }
    });
    c.addCSourceFile(.{
        .file = b.path("src/bfe/libs/stb_truetype.c"),
        .flags = &.{
            "-std=c99",
            "-O3"
        }
    });
    c.addIncludePath(b.path("src/bfe/libs"));
    c.linkLibC();
    c.linkSystemLibrary("gl");
    c.linkSystemLibrary("glew");
    c.linkSystemLibrary("glfw");
}

pub fn addToTest(c: *step.Compile, b: *std.Build) void {
    c.addIncludePath(b.path("src/bfe/libs"));
    c.linkLibC();
    c.linkSystemLibrary("gl");
    c.linkSystemLibrary("glew");
    c.linkSystemLibrary("glfw");
}
