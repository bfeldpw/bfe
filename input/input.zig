const std = @import("std");
const bfe = @import("../bfe.zig");
const c = bfe.c;
const cfg = bfe.cfg;

//-----------------------------------------------------------------------------//
//   Error Sets / Enums
//-----------------------------------------------------------------------------//

const Key = enum(c_int){
    key_left = c.GLFW_KEY_LEFT,
    key_right = c.GLFW_KEY_RIGHT,
    key_up = c.GLFW_KEY_UP,
    key_down = c.GLFW_KEY_DOWN,
    key_page_up = c.GLFW_KEY_PAGE_UP,
    key_page_down = c.GLFW_KEY_PAGE_DOWN,
    key_space = c.GLFW_KEY_SPACE,
    key_a = c.GLFW_KEY_A,
    key_b = c.GLFW_KEY_B,
    key_c = c.GLFW_KEY_C,
    key_d = c.GLFW_KEY_D,
    key_e = c.GLFW_KEY_E,
    key_f = c.GLFW_KEY_F,
    key_g = c.GLFW_KEY_G,
    key_h = c.GLFW_KEY_H,
    key_i = c.GLFW_KEY_I,
    key_j = c.GLFW_KEY_J,
    key_k = c.GLFW_KEY_K,
    key_l = c.GLFW_KEY_L,
    key_m = c.GLFW_KEY_M,
    key_n = c.GLFW_KEY_N,
    key_o = c.GLFW_KEY_O,
    key_p = c.GLFW_KEY_P,
    key_q = c.GLFW_KEY_Q,
    key_r = c.GLFW_KEY_R,
    key_s = c.GLFW_KEY_S,
    key_t = c.GLFW_KEY_T,
    key_u = c.GLFW_KEY_U,
    key_v = c.GLFW_KEY_V,
    key_w = c.GLFW_KEY_W,
    key_x = c.GLFW_KEY_X,
    key_y = c.GLFW_KEY_Y,
    key_z = c.GLFW_KEY_Z,

    key_ctrl_left = c.GLFW_KEY_LEFT_CONTROL,
    key_shift_left = c.GLFW_KEY_LEFT_SHIFT,

    key_pause = c.GLFW_KEY_PAUSE
};

//-----------------------------------------------------------------------------//
//   Init / DeInit
//-----------------------------------------------------------------------------//

pub fn init(win: ?*c.GLFWwindow) !void {
    window = win;

    _ = c.glfwSetCursorPosCallback(window, processMouseMoveEvent);
    _ = glfwCheckError();
    _ = c.glfwSetKeyCallback(window, processKeyPressEvent);
    _ = glfwCheckError();
    _ = c.glfwSetScrollCallback(window, processScrollEvent);
    _ = glfwCheckError();
    _ = c.glfwSetJoystickCallback(processJoysickEvent);
    _ = glfwCheckError();
    _ = c.glfwSetInputMode(window, c.GLFW_CURSOR, c.GLFW_CURSOR_DISABLED);
    _ = glfwCheckError();
    _ = c.glfwSetCursorPos(window, 0.0, 0.0);

    var jid: c_int = 0;
    while (jid < 16) : (jid += 1) {
        const joystick_detected = c.glfwJoystickPresent(jid);
        if (joystick_detected == c.GLFW_TRUE) {
            onJoystickConnect((jid));
        }
    }
}

pub fn deinit() void {
    callbacks.deinit(allocator);
    // axes_by_joystick_id.deinit();
    // n_axes_by_joystick_id.deinit();
    joysticks.deinit();

    const leaked = gpa.deinit();
    if (leaked == .leak) log_input.err("Memory leaked in GeneralPurposeAllocator", .{});
}

//-----------------------------------------------------------------------------//
//   Processing
//-----------------------------------------------------------------------------//

pub fn addPlugin(cb: *const fn () void ) !void {
    try callbacks.append(allocator, cb);
}

pub fn closeWindow() void {
    c.glfwSetWindowShouldClose(window, c.GLFW_TRUE);
}

pub fn process() void {
    var glfw_error: bool = false;

    c.glfwPollEvents();
    glfw_error = glfwCheckError();

    // The array is stored, but the glfw call is needed
    // for updating
    var n_axes: c_int = 0;
    var iter = joysticks.iterator();
    while (iter.next()) |entry| {
        _ = c.glfwGetJoystickAxes(entry.key_ptr.*, &n_axes);
    }

    var i: u32 = 0;
    while (i < callbacks.items.len) : (i += 1) {
        callbacks.items[i]();
    }

    last_key = -1;
    last_action = -1;
}

//-----------------------------------------------------------------------------//
//   Getter/Setter
//-----------------------------------------------------------------------------//

pub inline fn getKeyState(k: Key) bool {
    return c.glfwGetKey(window, @intFromEnum(k)) == c.GLFW_PRESS;
}

pub inline fn getKeyPressEvent(k: Key) bool {
    return (last_key == @intFromEnum(k) and last_action == c.GLFW_PRESS);
}

pub inline fn getCursorPos(x: *f64, y: *f64) void {
    c.glfwGetCursorPos(window, @ptrCast(x), @ptrCast(y));
}

pub inline fn isMouseButtonLeftPressed() bool {
    return c.glfwGetMouseButton(window, c.GLFW_MOUSE_BUTTON_LEFT) == c.GLFW_PRESS;
}

pub inline fn getMouseState() MouseState {
    return mouse_state;
}

pub fn getAxisState(jid: i32, aid: i32) f32 {
    if (joysticks.contains(jid)) {
        const joys = joysticks.get(jid).?;
        if (joys.axes.len > aid) {
            return joys.axes[@intCast(aid)];
        }
        else {
            log_input.err("Cannot retrieve axis state {} of joystick {}, unknown axis.", .{aid, jid});
            return 0.0;
        }
    } else {
        log_input.err("Cannot retrieve axis state {} of joystick {}, unknown joystick.", .{aid, jid});
        return 0.0;
    }
}

pub fn getButtonState(jid: i32, bid: i32) bool {
    if (joysticks.contains(jid)) {
        const joys = joysticks.get(jid).?;
        if (joys.buttons.len > bid) {
            return joys.buttons[@intCast(bid)] != 0; // "!= 0" convert u8 to bool
        }
        else {
            log_input.err("Cannot retrieve button state {} of joystick {}, unknown axis.", .{bid, jid});
            return false;
        }
    } else {
        log_input.err("Cannot retrieve button state {} of joystick {}, unknown joystick.", .{bid, jid});
        return false;
    }
}

pub inline fn getJoysticks() *const std.AutoArrayHashMap(i32, Joystick) {
    return &joysticks;
}

pub fn resetStates() void {
    mouse_state.wheel = 0.0;
}

pub inline fn setWindow(win: ?*c.GLFWwindow) void {
    window = win;
}

//-----------------------------------------------------------------------------//
//   Internal
//-----------------------------------------------------------------------------//

const log_input = std.log.scoped(.input);

var gpa = if (cfg.debug_allocator == true) std.heap.GeneralPurposeAllocator(.{ .verbose_log = true }){} else std.heap.GeneralPurposeAllocator(.{}){};
const allocator = gpa.allocator();

var window: ?*c.GLFWwindow = null;

const MouseState = struct {
    wheel: f32 = 0.0,
};
var mouse_state: MouseState = .{};

var last_key: c_int = -1;
var last_action: c_int = -1;

const Joystick = struct {
    axes: []const f32,
    buttons: []const u8
};

var joysticks: std.AutoArrayHashMap(i32, Joystick) = std.AutoArrayHashMap(i32, Joystick).init(allocator);
// var joysticks: std.AutoArrayHashMap(i32, []const f32) = std.AutoArrayHashMap(i32, []const f32).init(allocator);

var callbacks = std.ArrayList(*const fn () void){};

fn glfwCheckError() bool {
    const code = c.glfwGetError(null);
    if (code != c.GLFW_NO_ERROR) {
        log_input.err("GLFW error code {}", .{code});
        return false;
    }
    return true;
}

fn processKeyPressEvent(win: ?*c.GLFWwindow, key: c_int, scancode: c_int, action: c_int, mods: c_int) callconv(.c) void {
    _ = win;
    _ = scancode;
    _ = mods;
    last_key = key;
    last_action = action;
}

fn processMouseMoveEvent(win: ?*c.GLFWwindow, x: f64, y: f64) callconv(.c) void {
    _ = win;
    log_input.debug("Mouse move event, position: {d:.0}, {d:.0}", .{x, y});
}

fn processScrollEvent(win: ?*c.GLFWwindow, x: f64, y: f64) callconv(.c) void {
    _ = win;
    mouse_state.wheel = @floatCast(y);
    log_input.debug("Mouse scroll event, offset: {d:.0}, {d:.0}", .{x, y});
}

fn processJoysickEvent(jid: i32, event: i32) callconv(.c) void {
    if (event == c.GLFW_CONNECTED) {
        onJoystickConnect(jid);
    }
    else if (event == c.GLFW_DISCONNECTED) {
        log_input.info("Joystick {} disconnected", .{jid});

        if (!joysticks.swapRemove(jid)) {
            log_input.warn("Unable to unregister joystick {}", .{jid});
        } else {
            log_input.debug("Unregistered joystick {}", .{jid});
        }
    }
}

fn onJoystickConnect(jid: i32) void {
    const joystick_name = c.glfwGetJoystickName(jid);
    log_input.info("Joystick {} connected: {s}", .{jid, joystick_name});

    var n_axes: c_int = 0;
    var n_buttons: c_int = 0;
    const axes = c.glfwGetJoystickAxes(jid, &n_axes);
    const buttons = c.glfwGetJoystickButtons(jid, &n_buttons);

    joysticks.put(jid, .{ .axes = axes[0..@intCast(n_axes)], .buttons = buttons[0..@intCast(n_buttons)]}) catch |err| {
        log_input.warn("Unable to register joystick {}: {}", .{jid, err});
    };

    log_input.debug("{} axes found", .{n_axes});
}
