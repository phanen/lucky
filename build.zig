const std = @import("std");

pub fn build(b: *std.Build) !void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const lucky = b.addExecutable(.{
        .name = "lucky",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });

    const ziglua = b.dependency("ziglua", .{
        .target = target,
        .optimize = optimize,
        .lang = .luajit,
    });
    lucky.root_module.addImport("ziglua", ziglua.module("zlua"));

    lucky.linkSystemLibrary("xcb");
    lucky.linkSystemLibrary("xcb-keysyms");

    b.installArtifact(lucky);

    const run_cmd = b.addRunArtifact(lucky);
    run_cmd.step.dependOn(b.getInstallStep());
    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    const run_step = b.step("run", "Run the app");
    run_step.dependOn(&run_cmd.step);
}

