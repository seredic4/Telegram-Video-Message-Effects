load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")

swift_library(
    name = "RoundVideoMaskStore",
    module_name = "RoundVideoMaskStore",
    srcs = glob([
        "Sources/**/*.swift",
    ]),
    copts = [
        "-warnings-as-errors",
    ],
    deps = [
        "//submodules/Camera/CameraNeo",
    ],
    visibility = [
        "//visibility:public",
    ],
)
