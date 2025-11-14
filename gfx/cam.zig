const std = @import("std");
const bfe = @import("../bfe.zig");
const cfg = bfe.cfg;
const gfx_core = bfe.gfx.core;

//-----------------------------------------------------------------------------//
//   Init / DeInit
//-----------------------------------------------------------------------------//

pub const Param = struct {
    x: f32 = 0.0,
    y: f32 = 0.0,
    x_hook: f32 = 0.0,
    y_hook: f32 = 0.0,
    w: f32 = 1.0,
    z: f32 = 1.0,
    z_min: f32 = 0.01,
    z_max: f32 = 10.0,
    z_hook: f32 = 0.0,
    x_lim: [2]f32 = .{-1.0, 1.0},
    y_lim: [2]f32 = .{-1.0, 1.0}
};

pub fn init(p: Param) !void {
    // Do not involve the limit() function. Since the window is most probably
    // not the correct size when initialising (maybe smaller), the camera
    // position will not be what the user expect, if limited too early
    prm = p;
    scene_w = p.w;
    try gfx_core.addWindowResizeCallback(handleWindowResize);
    processEventCallbacks();
}

pub fn deinit() void {
    callbacks.deinit(allocator);
    cam_event_callbacks.deinit(allocator);

    const leaked = gpa.deinit();
    if (leaked == .leak) log_cam.err("Memory leaked in GeneralPurposeAllocator", .{});
}

//-----------------------------------------------------------------------------//
//   Getter / Setter
//-----------------------------------------------------------------------------//

pub inline fn getParam() Param {
    return prm;
}

/// Get global position
pub inline fn getPos() [2]f32 {
    return .{prm.x + prm.x_hook + lim_cor_x, prm.y + prm.y_hook + lim_cor_y};
}

/// Get position relative to hook (local coordinate system)
pub inline fn getPosRel() [2]f32 {
    return .{prm.x, prm.y};
}

/// Get hook position (origin of local coordinate system, see getPosRel)
pub inline fn getPosHook() [2]f32 {
    return .{prm.x_hook, prm.y_hook};
}

/// Get position of limiter correction (shift due to reaching camera limits)
pub inline fn getPosLimCor() [2]f32 {
    return .{lim_cor_x, lim_cor_y};
}

pub fn getRes() f32 {
    return scene_w / @as(f32, @floatFromInt(gfx_core.getWindowWidth()));
}

pub fn getResPxm() f32 {
    return @as(f32, @floatFromInt(gfx_core.getWindowWidth())) / scene_w;
}

pub inline fn getVelAbs() f32 {
    return vel_abs;
}

pub inline fn getZoom() f32 {
    return prm.z;
}

pub inline fn getZoomHook() f32 {
    return prm.z_hook;
}

pub inline fn getZoomBase() f32 {
    return prm.w;
}

pub inline fn updateHook(x: f32, y: f32, v_x: f32, v_y: f32) void {
    prm.x_hook = x;
    prm.y_hook = y;
    vel_hook[0] = v_x;
    vel_hook[1] = v_y;
    vel_abs = @sqrt(v_x * v_x + v_y * v_y);
    limit();
}

//-----------------------------------------------------------------------------//
//   Processing
//-----------------------------------------------------------------------------//

pub fn addCameraEventCallback(cb: *const fn (scene_w: f32, pos: [4]f32) void ) !void {
    try cam_event_callbacks.append(allocator, cb);
    cam_event_callbacks.getLast()(scene_w, .{prm.x, prm.y, prm.x_hook, prm.y_hook});
}

pub fn addPlugin(cb: *const fn () void ) !void {
    try callbacks.append(cb);
}

/// Move camera with given velocity in m/s
pub fn moveVelAbs(x: f32, y: f32) void {
    prm.x += x / gfx_core.getFPS();
    prm.y += y / gfx_core.getFPS();
    limit();
}

/// Move camera with velocity relative to screen width,
/// e.g. 0.5 = 50% of screen width per second
pub fn moveVelRel(x: f32, y: f32) void {
    prm.x += x * scene_w / gfx_core.getFPS();
    prm.y += y * scene_w / gfx_core.getFPS();
    limit();
}

pub fn moveBy(x: f32, y: f32) void {
    prm.x += x;
    prm.y += y;
    limit();
}

/// Move camera to given position
pub fn moveTo(x: f32, y: f32) void {
    prm.x = x;
    prm.y = y;
    limit();
}

pub fn reset() void {
    resetPosition();
    resetZoom();
}

pub fn resetPosition() void {
    prm.x = 0;
    prm.y = 0;
}

pub fn resetZoom() void {
    zoomTo(1.0);
}

/// Update the camera based on hook
pub fn update() void {
    var i: u32 = 0;
    while (i < callbacks.items.len) : (i += 1) {
        callbacks.items[i]();
    }

    processEventCallbacks();
}

pub fn zoomTo(f: f32) void {
    prm.z = f;
    scene_w = prm.w * (prm.z + prm.z_hook);
    limit();
}

pub fn zoomToHook(f_hook: f32) void {
    prm.z_hook = f_hook;
    scene_w = prm.w * (prm.z + prm.z_hook);
    limit();
}

pub fn zoomToWidth(w: f32) void {
    prm.z = w / prm.w;
    scene_w = prm.w * (prm.z + prm.z_hook);
    limit();
}

pub fn zoomBy(f: f32) void {
    prm.z += f * (@abs(prm.z + 1.0) + @abs(prm.z_hook));
    scene_w = prm.w * (prm.z + prm.z_hook);
    limit();
}

pub fn zoomByHook(f: f32) void {
    prm.z_hook *= f;
    scene_w = prm.w * (prm.z + prm.z_hook);
    limit();
}

//-----------------------------------------------------------------------------//
//   Internal
//-----------------------------------------------------------------------------//

const log_cam = std.log.scoped(.cam);

var gpa = if (cfg.debug_allocator == true) std.heap.GeneralPurposeAllocator(.{ .verbose_log = true }){} else std.heap.GeneralPurposeAllocator(.{}){};
const allocator = gpa.allocator();

var callbacks = std.ArrayList(*const fn () void){};
var cam_event_callbacks = std.ArrayList(*const fn (scene_w: f32,
                                                   pos: [4]f32
                                                   ) void){};

/// Scene width in meter
var scene_w: f32 = 1; // m

/// Camera parameters
var prm: Param = .{};
var vel_hook: [2]f32 = .{0.0, 0.0};
var vel_abs: f32 = 0.0;
var lim_cor_x: f32 = 0.0;
var lim_cor_y: f32 = 0.0;

fn limit() void {
    scene_w = @max(scene_w, prm.w * prm.z_min);
    scene_w = @min(scene_w, prm.w * prm.z_max);

    const scene_h = scene_w / gfx_core.getAspect();
    lim_cor_x = @min(prm.x_lim[1] - scene_w * 0.5, @max(scene_w * 0.5 + prm.x_lim[0], prm.x + prm.x_hook)) - prm.x_hook - prm.x;
    lim_cor_y = @min(prm.y_lim[1] - scene_h * 0.5, @max(scene_h * 0.5 + prm.y_lim[0], prm.y + prm.y_hook)) - prm.y_hook - prm.y;
}

fn handleWindowResize(w: u32, h: u32) void {
    log_cam.debug("Window resize event triggered: {}x{}", .{w, h});
    processEventCallbacks();
}

fn processEventCallbacks() void {
    var i: u32 = 0;
    while (i < cam_event_callbacks.items.len) : (i += 1) {
        cam_event_callbacks.items[i](scene_w, .{prm.x, prm.y, prm.x_hook + lim_cor_x, prm.y_hook + lim_cor_y});
    }
}

//-----------------------------------------------------------------------------//
//   Tests
//-----------------------------------------------------------------------------//

test "init" {
    const p: Param = .{
        .x = -10.0,
        .y = 5.0,
        .x_hook = 7.0,
        .y_hook = 3.0,
        .w = 30,
        .z = 1,
        .z_min = 0.1,
        .z_max = 2,
        .z_hook = 0,
        .x_lim = .{-40, 40},
        .y_lim = .{-50, 50}
    };
    try init(p);
    // Nothing should change, since there is no limitation
    try std.testing.expect(prm.x == -10.0);
    try std.testing.expect(prm.y == 5.0);
    try std.testing.expect(prm.x_hook == 7.0);
    try std.testing.expect(prm.y_hook == 3.0);
    try std.testing.expect(prm.w == 30.0);
    try std.testing.expect(prm.z == 1);
    try std.testing.expect(prm.z_min == 0.1);
    try std.testing.expect(prm.z_max == 2);
    try std.testing.expect(prm.z_hook == 0);
    try std.testing.expect(prm.x_lim[0] == -40);
    try std.testing.expect(prm.x_lim[1] == 40);
    try std.testing.expect(prm.y_lim[0] == -50);
    try std.testing.expect(prm.y_lim[1] == 50);
    try std.testing.expect(scene_w == prm.w);
}

test "move_to" {
    moveTo(0, 0);
    // Move without limitation
    try std.testing.expect(prm.x == 0.0);
    try std.testing.expect(prm.y == 0.0);
    try std.testing.expect(prm.x_hook == 7.0);
    try std.testing.expect(prm.y_hook == 3.0);
    try std.testing.expect(prm.w == 30.0);
    try std.testing.expect(prm.z == 1);
    try std.testing.expect(prm.z_min == 0.1);
    try std.testing.expect(prm.z_max == 2);
    try std.testing.expect(prm.z_hook == 0);
    try std.testing.expect(prm.x_lim[0] == -40);
    try std.testing.expect(prm.x_lim[1] == 40);
    try std.testing.expect(prm.y_lim[0] == -50);
    try std.testing.expect(prm.y_lim[1] == 50);
    try std.testing.expect(scene_w == prm.w);
}

// test "limits_position" {
//     moveTo(20, -50);
//     // Limits in position
//     // x: 20 + 7 + 30/2 = 2 above limit, hence 20 - 2 = 18
//     // y: -50 + 3 - 22,5/2 = 8.25 above limit, hence -50 + 8.25 = -41.75
//     // With the default window size, height is 22,5
//     try std.testing.expect(prm.x == 18.0);
//     try std.testing.expect(prm.y == -41.75);
//     try std.testing.expect(prm.x_hook == 7.0);
//     try std.testing.expect(prm.y_hook == 3.0);
//     try std.testing.expect(prm.w == 30.0);
//     try std.testing.expect(prm.z == 1);
//     try std.testing.expect(prm.z_min == 0.1);
//     try std.testing.expect(prm.z_max == 2);
//     try std.testing.expect(prm.z_hook == 0);
//     try std.testing.expect(prm.x_lim[0] == -40);
//     try std.testing.expect(prm.x_lim[1] == 40);
//     try std.testing.expect(prm.y_lim[0] == -50);
//     try std.testing.expect(prm.y_lim[1] == 50);
//     try std.testing.expect(scene_w == prm.w);
// }

test "reset_position" {
    resetPosition();
    // New position
    try std.testing.expect(prm.x == 0.0);
    try std.testing.expect(prm.y == 0.0);
    // Nothing else should change
    try std.testing.expect(prm.x_hook == 7.0);
    try std.testing.expect(prm.y_hook == 3.0);
    try std.testing.expect(prm.w == 30.0);
    try std.testing.expect(prm.z == 1);
    try std.testing.expect(prm.z_min == 0.1);
    try std.testing.expect(prm.z_max == 2);
    try std.testing.expect(prm.z_hook == 0);
    try std.testing.expect(prm.x_lim[0] == -40);
    try std.testing.expect(prm.x_lim[1] == 40);
    try std.testing.expect(prm.y_lim[0] == -50);
    try std.testing.expect(prm.y_lim[1] == 50);
    try std.testing.expect(scene_w == prm.w);
}

test "zoom_to" {
    zoomTo(0.5);
    try std.testing.expect(scene_w == prm.w * 0.5);
    // Nothing else should change
    try std.testing.expect(prm.x == 0.0);
    try std.testing.expect(prm.y == 0.0);
    try std.testing.expect(prm.x_hook == 7.0);
    try std.testing.expect(prm.y_hook == 3.0);
    try std.testing.expect(prm.z == 0.5);
    try std.testing.expect(prm.w == 30.0);
    try std.testing.expect(prm.z_min == 0.1);
    try std.testing.expect(prm.z_max == 2);
    try std.testing.expect(prm.z_hook == 0);
    try std.testing.expect(prm.x_lim[0] == -40);
    try std.testing.expect(prm.x_lim[1] == 40);
    try std.testing.expect(prm.y_lim[0] == -50);
    try std.testing.expect(prm.y_lim[1] == 50);
}

test "zoom_by" {
    zoomBy(0.5);
    try std.testing.expect(scene_w == prm.w * 1.25);
    // Nothing else should change
    try std.testing.expect(prm.x == 0.0);
    try std.testing.expect(prm.y == 0.0);
    try std.testing.expect(prm.x_hook == 7.0);
    try std.testing.expect(prm.y_hook == 3.0);
    try std.testing.expect(prm.w == 30.0);
    try std.testing.expect(prm.z == 0.5 + 0.75);
    try std.testing.expect(prm.z_min == 0.1);
    try std.testing.expect(prm.z_max == 2);
    try std.testing.expect(prm.z_hook == 0);
    try std.testing.expect(prm.x_lim[0] == -40);
    try std.testing.expect(prm.x_lim[1] == 40);
    try std.testing.expect(prm.y_lim[0] == -50);
    try std.testing.expect(prm.y_lim[1] == 50);
}
