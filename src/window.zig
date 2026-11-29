const std = @import("std");
const fenster = @import("fenster");
const display = @import("display.zig");

pub var window: fenster.Fenster = .{
    .title = "Zig8",
    .width = display.WIDTH,
    .height = display.HEIGHT,
    .buf = &display.buffer,
    .keys = @splat(0),
    .mod = 0,
    .x = 0,
    .y = 0,
    .mouse = 0,
};
