//! Compatibility helpers for Zig 0.17's type info changes.

const std = @import("std");

/// `std.meta.fields()` was removed in 0.17. This recreates the field descriptor
/// that `Command.from()`, `Option.from()`, and `Value.from()` expect.
pub fn Field(
    comptime field_name: [:0]const u8,
    comptime FieldT: type,
    comptime default_ptr: ?*const anyopaque,
) type {
    return struct {
        name: [:0]const u8 = field_name,
        type: type = FieldT,
        default_value_ptr: ?*const anyopaque = default_ptr,

        pub inline fn defaultValue(self: @This()) ?FieldT {
            if (self.default_value_ptr) |ptr| {
                const typed: *const FieldT = @ptrCast(@alignCast(ptr));
                return typed.*;
            }
            return null;
        }
    };
}

pub const FieldDesc = struct {
    name: [:0]const u8,
    type: type,
    default_ptr: ?*const anyopaque,
};

pub fn FieldDescs(comptime T: type) type {
    const info = @typeInfo(T);
    const count = switch (info) {
        .@"struct" => |s| s.field_names.len,
        .@"union" => |u| u.field_names.len,
        else => @compileError("Expected a struct or union type."),
    };
    var field_types: [count]type = undefined;
    for (&field_types) |*ft| ft.* = FieldDesc;
    return @Tuple(&field_types);
}

/// Build field descriptors for a struct or union type.
pub fn fields(comptime T: type) FieldDescs(T) {
    const info = @typeInfo(T);
    var result: FieldDescs(T) = undefined;
    switch (info) {
        .@"struct" => |s| inline for (&result, s.field_names, s.field_types, s.field_attrs) |*desc, name, ty, attrs| {
            desc.* = .{ .name = name, .type = ty, .default_ptr = attrs.default_value_ptr };
        },
        .@"union" => |u| inline for (&result, u.field_names, u.field_types) |*desc, name, ty| {
            desc.* = .{ .name = name, .type = ty, .default_ptr = null };
        },
        else => unreachable,
    }
    return result;
}
