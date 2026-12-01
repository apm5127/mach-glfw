const std = @import("std");
const builtin = @import("builtin");

pub fn build(b: *std.Build) !void {
    const optimize = b.standardOptimizeOption(.{});
    const target = b.standardTargetOptions(.{});

    const glfw_dep = b.dependency("glfw_zig", .{
        .target = target,
        .optimize = optimize,
    });

    const glfw_lib = glfw_dep.artifact("glfw");

    // Translate the GLFW header (installed by glfw_zig together with the Vulkan
    // headers) into the `glfw_c` module that src/c.zig re-exports.
    const translate_c = b.addTranslateC(.{
        .root_source_file = b.path("src/c.h"),
        .target = target,
        .optimize = optimize,
    });
    translate_c.addIncludePath(glfw_lib.getEmittedIncludeTree());
    const c_module = translate_c.createModule();

    var module = b.addModule("mach-glfw", .{
        .target = target,
        .optimize = optimize,
        .root_source_file = b.path("src/root.zig"),
        .imports = &.{.{ .name = "glfw_c", .module = c_module }},
    });
    module.linkLibrary(glfw_lib);

    const test_step = b.step("test", "Run library tests");
    const main_tests = b.addTest(.{ .name = "glfw-tests", .root_module = b.createModule(.{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "glfw_c", .module = c_module }},
    }) });

    main_tests.root_module.linkLibrary(glfw_lib);

    b.installArtifact(main_tests);
    test_step.dependOn(&b.addRunArtifact(main_tests).step);

    if (target.result.os.tag.isDarwin()) {
        if (glfw_dep.builder.lazyDependency("xcode_frameworks", .{
            .target = target,
            .optimize = optimize,
        })) |dep| {
            translate_c.addSystemFrameworkPath(dep.path("Frameworks"));
            translate_c.addSystemIncludePath(dep.path("include"));

            module.addSystemFrameworkPath(dep.path("Frameworks"));
            module.addSystemIncludePath(dep.path("include"));
            module.addLibraryPath(dep.path("lib"));

            main_tests.root_module.addSystemFrameworkPath(dep.path("Frameworks"));
            main_tests.root_module.addSystemIncludePath(dep.path("include"));
            main_tests.root_module.addLibraryPath(dep.path("lib"));
        }
    }
}
