#!/usr/bin/env python3
"""EMERGENCY TOOL: regenerate LaufTracker.xcodeproj from scratch.

Normally Xcode is the source of truth for the project file; add new files
in Xcode. Only use this script if project.pbxproj is broken. It writes
project.pbxproj (objectVersion 56) and the shared scheme, picking up every
.swift file in LaufTracker/ plus the shared and share-extension sources.

Usage:
    python3 tools/gen_pbxproj.py [TEAM_ID]
"""
import itertools
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

APP_FILES = sorted(
    f for f in os.listdir(os.path.join(ROOT, "LaufTracker"))
    if f.endswith(".swift")
)
SHARED_FILES = ["SharedStore.swift", "TextRecognizer.swift"]
EXT_FILES = ["ShareViewController.swift"]
# Shared by the iPhone app and the watch app only (not the share extension).
WATCH_SHARED_FILES = ["WatchLink.swift"]
WATCH_FILES = sorted(
    f for f in os.listdir(os.path.join(ROOT, "LaufTrackerWatch"))
    if f.endswith(".swift")
)

_counter = itertools.count(1)


def new_id():
    """Return the next unique 24-character object id."""
    return "4C1C%020X" % next(_counter)


# --- File references ---------------------------------------------------------

file_refs = {}  # object id -> pbxproj line
ref_ids = {}    # (group, file name) -> object id


def file_ref(group, name, file_type):
    """Register a file reference inside ``group`` and return its id."""
    obj = new_id()
    ref_ids[(group, name)] = obj
    file_refs[obj] = (
        f'{obj} /* {name} */ = {{isa = PBXFileReference; '
        f'lastKnownFileType = {file_type}; path = {name}; '
        f'sourceTree = "<group>"; }};'
    )
    return obj


APP_PROD, EXT_PROD = new_id(), new_id()
file_refs[APP_PROD] = (
    f'{APP_PROD} /* LaufTracker.app */ = {{isa = PBXFileReference; '
    f'explicitFileType = wrapper.application; includeInIndex = 0; '
    f'path = LaufTracker.app; sourceTree = BUILT_PRODUCTS_DIR; }};'
)
file_refs[EXT_PROD] = (
    f'{EXT_PROD} /* ShareExtension.appex */ = {{isa = PBXFileReference; '
    f'explicitFileType = "wrapper.app-extension"; includeInIndex = 0; '
    f'path = ShareExtension.appex; sourceTree = BUILT_PRODUCTS_DIR; }};'
)
WATCH_PROD = new_id()
file_refs[WATCH_PROD] = (
    f'{WATCH_PROD} /* LaufTrackerWatch.app */ = {{isa = PBXFileReference; '
    f'explicitFileType = wrapper.application; includeInIndex = 0; '
    f'path = LaufTrackerWatch.app; sourceTree = BUILT_PRODUCTS_DIR; }};'
)

for name in APP_FILES:
    file_ref("LaufTracker", name, "sourcecode.swift")
for name in SHARED_FILES:
    file_ref("Shared", name, "sourcecode.swift")
for name in EXT_FILES:
    file_ref("ShareExtension", name, "sourcecode.swift")
file_ref("ShareExtension", "Info.plist", "text.plist.xml")
file_ref("ShareExtension", "ShareExtension.entitlements",
         "text.plist.entitlements")
file_ref("Config", "Info.plist", "text.plist.xml")
file_ref("Config", "LaufTracker.entitlements", "text.plist.entitlements")
file_ref("LaufTracker", "Assets.xcassets", "folder.assetcatalog")
for name in WATCH_SHARED_FILES:
    file_ref("Shared", name, "sourcecode.swift")
for name in WATCH_FILES:
    file_ref("LaufTrackerWatch", name, "sourcecode.swift")
file_ref("LaufTrackerWatch", "Assets.xcassets", "folder.assetcatalog")
file_ref("LaufTrackerWatch", "Info.plist", "text.plist.xml")
file_ref("LaufTrackerWatch", "LaufTrackerWatch.entitlements",
         "text.plist.entitlements")

# --- Build files -------------------------------------------------------------

build_files = {}  # object id -> pbxproj line


def build_file(ref, name, phase_name, settings=""):
    """Register a build file (a file reference inside a build phase)."""
    obj = new_id()
    build_files[obj] = (
        f'{obj} /* {name} in {phase_name} */ = {{isa = PBXBuildFile; '
        f'fileRef = {ref} /* {name} */; {settings}}};'
    )
    return obj


app_sources = (
    [build_file(ref_ids[("LaufTracker", f)], f, "Sources") for f in APP_FILES]
    + [build_file(ref_ids[("Shared", f)], f, "Sources") for f in SHARED_FILES]
    + [build_file(ref_ids[("Shared", f)], f, "Sources")
       for f in WATCH_SHARED_FILES]
)
ext_sources = (
    [build_file(ref_ids[("ShareExtension", f)], f, "Sources")
     for f in EXT_FILES]
    + [build_file(ref_ids[("Shared", f)], f, "Sources") for f in SHARED_FILES]
)
app_resources = [
    build_file(ref_ids[("LaufTracker", "Assets.xcassets")], "Assets.xcassets",
               "Resources"),
]
embed = build_file(EXT_PROD, "ShareExtension.appex",
                   "Embed Foundation Extensions",
                   "settings = {ATTRIBUTES = (RemoveHeadersOnCopy, ); }; ")
watch_sources = (
    [build_file(ref_ids[("LaufTrackerWatch", f)], f, "Sources")
     for f in WATCH_FILES]
    + [build_file(ref_ids[("Shared", f)], f, "Sources")
       for f in WATCH_SHARED_FILES]
)
watch_resources = [
    build_file(ref_ids[("LaufTrackerWatch", "Assets.xcassets")],
               "Assets.xcassets", "Resources"),
]
watch_embed = build_file(
    WATCH_PROD, "LaufTrackerWatch.app", "Embed Watch Content",
    "settings = {ATTRIBUTES = (RemoveHeadersOnCopy, ); }; ")
(G_WATCH, WATCH_T, WATCH_SRC, WATCH_FW, WATCH_RES, APP_WATCH_EMBED,
 WATCH_PROXY, WATCH_DEP, WATCH_LIST, WATCH_DEBUG, WATCH_RELEASE,
 ) = [new_id() for _ in range(11)]

(MAIN, G_APP, G_SHARED, G_EXT, G_CFG, G_PROD, APP_T, EXT_T, PROJ,
 APP_SRC, APP_FW, APP_RES, APP_EMBED, EXT_SRC, EXT_FW, EXT_RES,
 PROXY, DEP, PROJ_LIST, APP_LIST, EXT_LIST,
 PROJ_DEBUG, PROJ_RELEASE, APP_DEBUG, APP_RELEASE, EXT_DEBUG, EXT_RELEASE,
 ) = [new_id() for _ in range(27)]


# --- Object templates --------------------------------------------------------

def id_list(ids):
    """Format ids as the body of a pbxproj list."""
    return "".join(f"\t\t\t\t{i},\n" for i in ids)


def group(gid, name, children, path=True):
    """Return a PBXGroup; ``path=False`` makes it a virtual (named) group."""
    location = (f"\t\t\tpath = {name};\n" if path
                else f"\t\t\tname = {name};\n")
    return f'''\t\t{gid} /* {name} */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{id_list(children)}\t\t\t);
{location}\t\t\tsourceTree = "<group>";
\t\t}};
'''


def phase(pid, isa, name, files, extra=""):
    """Return a build phase of type ``isa`` containing ``files``."""
    return f'''\t\t{pid} /* {name} */ = {{
\t\t\tisa = {isa};
\t\t\tbuildActionMask = 2147483647;
{extra}\t\t\tfiles = (
{id_list(files)}\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
'''


def target(tid, name, config_list, phases, deps, product, product_type):
    """Return a PBXNativeTarget."""
    return f'''\t\t{tid} /* {name} */ = {{
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = {config_list};
\t\t\tbuildPhases = (
{id_list(phases)}\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
{id_list(deps)}\t\t\t);
\t\t\tname = {name};
\t\t\tproductName = {name};
\t\t\tproductReference = {product};
\t\t\tproductType = "{product_type}";
\t\t}};
'''


def config(cid, name, settings):
    """Return an XCBuildConfiguration with the given (key, value) settings."""
    body = "".join(f"\t\t\t\t{k} = {v};\n" for k, v in settings)
    return f'''\t\t{cid} /* {name} */ = {{
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {{
{body}\t\t\t}};
\t\t\tname = {name};
\t\t}};
'''


def plist_list(*items):
    """Format a multi-line list value as used in build settings."""
    lines = "".join(f'\t\t\t\t\t"{item}",\n' for item in items)
    return f"(\n{lines}\t\t\t\t)"


# --- Build settings ----------------------------------------------------------

PROJ_COMMON = [
    ("ALWAYS_SEARCH_USER_PATHS", "NO"),
    ("CLANG_ENABLE_MODULES", "YES"),
    ("CLANG_ENABLE_OBJC_ARC", "YES"),
    ("COPY_PHASE_STRIP", "NO"),
    ("ENABLE_STRICT_OBJC_MSGSEND", "YES"),
    ("GCC_C_LANGUAGE_STANDARD", "gnu17"),
    ("GCC_NO_COMMON_BLOCKS", "YES"),
    ("IPHONEOS_DEPLOYMENT_TARGET", "17.0"),
    ("SDKROOT", "iphoneos"),
]
PROJ_DEBUG_SETTINGS = PROJ_COMMON + [
    ("DEBUG_INFORMATION_FORMAT", "dwarf"),
    ("ENABLE_TESTABILITY", "YES"),
    ("GCC_DYNAMIC_NO_PIC", "NO"),
    ("GCC_OPTIMIZATION_LEVEL", "0"),
    ("GCC_PREPROCESSOR_DEFINITIONS", plist_list("DEBUG=1", "$(inherited)")),
    ("ONLY_ACTIVE_ARCH", "YES"),
    ("SWIFT_ACTIVE_COMPILATION_CONDITIONS", '"DEBUG $(inherited)"'),
    ("SWIFT_OPTIMIZATION_LEVEL", '"-Onone"'),
]
PROJ_RELEASE_SETTINGS = PROJ_COMMON + [
    ("DEBUG_INFORMATION_FORMAT", '"dwarf-with-dsym"'),
    ("ENABLE_NS_ASSERTIONS", "NO"),
    ("SWIFT_COMPILATION_MODE", "wholemodule"),
    ("VALIDATE_PRODUCT", "YES"),
]
TARGET_COMMON = [
    ("CODE_SIGN_STYLE", "Automatic"),
    ("CURRENT_PROJECT_VERSION", "1"),
    ("GENERATE_INFOPLIST_FILE", "YES"),
    ("INFOPLIST_KEY_CFBundleDisplayName", "LaufTracker"),
    ("MARKETING_VERSION", "1.0"),
    ("PRODUCT_NAME", '"$(TARGET_NAME)"'),
    ("SWIFT_EMIT_LOC_STRINGS", "YES"),
    ("SWIFT_VERSION", "5.0"),
    ("TARGETED_DEVICE_FAMILY", "1"),
]
# Usage descriptions are shown to the user by iOS, so they stay German.
APP_SETTINGS = TARGET_COMMON + [
    ("ASSETCATALOG_COMPILER_APPICON_NAME", "AppIcon"),
    ("CODE_SIGN_ENTITLEMENTS", "Config/LaufTracker.entitlements"),
    ("ENABLE_PREVIEWS", "YES"),
    ("INFOPLIST_FILE", "Config/Info.plist"),
    ("INFOPLIST_KEY_NSLocationWhenInUseUsageDescription",
     '"Zeichnet deine Laufstrecke auf."'),
    ("INFOPLIST_KEY_NSHealthShareUsageDescription",
     '"Liest deine Apple-Watch-Trainings, Puls und Cardiofitness, '
     'um Belastung und Fitness anzuzeigen."'),
    ("INFOPLIST_KEY_NSHealthUpdateUsageDescription",
     '"Speichert deine in LaufTracker aufgezeichneten Läufe mit Strecke '
     'in Apple Health."'),
    ("INFOPLIST_KEY_NSLocationAlwaysAndWhenInUseUsageDescription",
     '"Zeichnet deine Laufstrecke auch bei gesperrtem Display auf."'),
    ("INFOPLIST_KEY_UIApplicationSceneManifest_Generation", "YES"),
    ("INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents", "YES"),
    ("INFOPLIST_KEY_UILaunchScreen_Generation", "YES"),
    ("INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone",
     "UIInterfaceOrientationPortrait"),
    ("LD_RUNPATH_SEARCH_PATHS",
     plist_list("$(inherited)", "@executable_path/Frameworks")),
    ("PRODUCT_BUNDLE_IDENTIFIER", "de.tobias.lauftracker"),
]
EXT_SETTINGS = TARGET_COMMON + [
    ("CODE_SIGN_ENTITLEMENTS", "ShareExtension/ShareExtension.entitlements"),
    ("INFOPLIST_FILE", "ShareExtension/Info.plist"),
    ("LD_RUNPATH_SEARCH_PATHS",
     plist_list("$(inherited)", "@executable_path/Frameworks",
                "@executable_path/../../Frameworks")),
    ("PRODUCT_BUNDLE_IDENTIFIER", "de.tobias.lauftracker.share"),
    ("SKIP_INSTALL", "YES"),
]
WATCH_SETTINGS = [
    ("ASSETCATALOG_COMPILER_APPICON_NAME", "AppIcon"),
    ("CODE_SIGN_ENTITLEMENTS",
     "LaufTrackerWatch/LaufTrackerWatch.entitlements"),
    ("CODE_SIGN_STYLE", "Automatic"),
    ("CURRENT_PROJECT_VERSION", "1"),
    ("GENERATE_INFOPLIST_FILE", "YES"),
    ("INFOPLIST_FILE", "LaufTrackerWatch/Info.plist"),
    ("INFOPLIST_KEY_CFBundleDisplayName", "LaufTracker"),
    ("INFOPLIST_KEY_NSHealthShareUsageDescription",
     '"Liest Puls, Distanz und Energie während deines Laufs."'),
    ("INFOPLIST_KEY_NSHealthUpdateUsageDescription",
     '"Speichert Läufe von der Uhr mit Strecke in Apple Health."'),
    ("INFOPLIST_KEY_NSLocationWhenInUseUsageDescription",
     '"Zeichnet deine Laufstrecke auf."'),
    ("INFOPLIST_KEY_UISupportedInterfaceOrientations",
     '"UIInterfaceOrientationPortrait '
     'UIInterfaceOrientationPortraitUpsideDown"'),
    ("INFOPLIST_KEY_WKCompanionAppBundleIdentifier", "de.tobias.lauftracker"),
    ("INFOPLIST_KEY_WKRunsIndependentlyOfCompanionApp", "NO"),
    ("LD_RUNPATH_SEARCH_PATHS",
     plist_list("$(inherited)", "@executable_path/Frameworks")),
    ("MARKETING_VERSION", "1.0"),
    ("PRODUCT_BUNDLE_IDENTIFIER", "de.tobias.lauftracker.watchkitapp"),
    ("PRODUCT_NAME", '"$(TARGET_NAME)"'),
    ("SDKROOT", "watchos"),
    ("SKIP_INSTALL", "YES"),
    ("SWIFT_EMIT_LOC_STRINGS", "YES"),
    ("SWIFT_VERSION", "5.0"),
    ("TARGETED_DEVICE_FAMILY", "4"),
    ("WATCHOS_DEPLOYMENT_TARGET", "10.0"),
]


def build_project(team):
    """Return the complete project.pbxproj text."""
    app = list(APP_SETTINGS)
    ext = list(EXT_SETTINGS)
    watch = list(WATCH_SETTINGS)
    if team:
        app.append(("DEVELOPMENT_TEAM", team))
        ext.append(("DEVELOPMENT_TEAM", team))
        watch.append(("DEVELOPMENT_TEAM", team))
    app.sort()
    ext.sort()
    watch.sort()

    out = ["// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {\n\t};\n"
           "\tobjectVersion = 56;\n\tobjects = {\n\n"]
    out.append("/* Begin PBXBuildFile section */\n")
    out += [f"\t\t{line}\n" for line in build_files.values()]
    out.append("/* End PBXBuildFile section */\n\n"
               "/* Begin PBXContainerItemProxy section */\n")
    out.append(f'''\t\t{PROXY} /* PBXContainerItemProxy */ = {{
\t\t\tisa = PBXContainerItemProxy;
\t\t\tcontainerPortal = {PROJ} /* Project object */;
\t\t\tproxyType = 1;
\t\t\tremoteGlobalIDString = {EXT_T};
\t\t\tremoteInfo = ShareExtension;
\t\t}};
\t\t{WATCH_PROXY} /* PBXContainerItemProxy */ = {{
\t\t\tisa = PBXContainerItemProxy;
\t\t\tcontainerPortal = {PROJ} /* Project object */;
\t\t\tproxyType = 1;
\t\t\tremoteGlobalIDString = {WATCH_T};
\t\t\tremoteInfo = LaufTrackerWatch;
\t\t}};
''')
    out.append("/* End PBXContainerItemProxy section */\n\n"
               "/* Begin PBXCopyFilesBuildPhase section */\n")
    out.append(phase(APP_EMBED, "PBXCopyFilesBuildPhase",
                     "Embed Foundation Extensions", [embed],
                     '\t\t\tdstPath = "";\n\t\t\tdstSubfolderSpec = 13;\n'
                     '\t\t\tname = "Embed Foundation Extensions";\n'))
    out.append(phase(APP_WATCH_EMBED, "PBXCopyFilesBuildPhase",
                     "Embed Watch Content", [watch_embed],
                     '\t\t\tdstPath = "$(CONTENTS_FOLDER_PATH)/Watch";\n'
                     '\t\t\tdstSubfolderSpec = 16;\n'
                     '\t\t\tname = "Embed Watch Content";\n'))
    out.append("/* End PBXCopyFilesBuildPhase section */\n\n"
               "/* Begin PBXFileReference section */\n")
    out += [f"\t\t{line}\n" for line in file_refs.values()]
    out.append("/* End PBXFileReference section */\n\n"
               "/* Begin PBXFrameworksBuildPhase section */\n")
    out.append(phase(APP_FW, "PBXFrameworksBuildPhase", "Frameworks", []))
    out.append(phase(EXT_FW, "PBXFrameworksBuildPhase", "Frameworks", []))
    out.append(phase(WATCH_FW, "PBXFrameworksBuildPhase", "Frameworks", []))
    out.append("/* End PBXFrameworksBuildPhase section */\n\n"
               "/* Begin PBXGroup section */\n")
    out.append(f'''\t\t{MAIN} = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{id_list([G_APP, G_SHARED, G_EXT, G_WATCH, G_CFG, G_PROD])}\t\t\t);
\t\t\tsourceTree = "<group>";
\t\t}};
''')
    out.append(group(G_APP, "LaufTracker",
                     [ref_ids[("LaufTracker", "Assets.xcassets")]]
                     + [ref_ids[("LaufTracker", f)] for f in APP_FILES]))
    out.append(group(G_SHARED, "Shared",
                     [ref_ids[("Shared", f)]
                      for f in SHARED_FILES + WATCH_SHARED_FILES]))
    out.append(group(G_EXT, "ShareExtension",
                     [ref_ids[("ShareExtension", f)] for f in
                      EXT_FILES + ["Info.plist",
                                   "ShareExtension.entitlements"]]))
    out.append(group(G_CFG, "Config",
                     [ref_ids[("Config", "Info.plist")],
                      ref_ids[("Config", "LaufTracker.entitlements")]]))
    out.append(group(G_WATCH, "LaufTrackerWatch",
                     [ref_ids[("LaufTrackerWatch", f)] for f in
                      ["Assets.xcassets"] + WATCH_FILES
                      + ["Info.plist", "LaufTrackerWatch.entitlements"]]))
    out.append(group(G_PROD, "Products", [APP_PROD, EXT_PROD, WATCH_PROD],
                     path=False))
    out.append("/* End PBXGroup section */\n\n"
               "/* Begin PBXNativeTarget section */\n")
    out.append(target(APP_T, "LaufTracker", APP_LIST,
                      [APP_SRC, APP_FW, APP_RES, APP_EMBED, APP_WATCH_EMBED],
                      [DEP, WATCH_DEP], APP_PROD,
                      "com.apple.product-type.application"))
    out.append(target(EXT_T, "ShareExtension", EXT_LIST,
                      [EXT_SRC, EXT_FW, EXT_RES], [], EXT_PROD,
                      "com.apple.product-type.app-extension"))
    out.append(target(WATCH_T, "LaufTrackerWatch", WATCH_LIST,
                      [WATCH_SRC, WATCH_FW, WATCH_RES], [], WATCH_PROD,
                      "com.apple.product-type.application"))
    out.append("/* End PBXNativeTarget section */\n\n"
               "/* Begin PBXProject section */\n")
    out.append(f'''\t\t{PROJ} /* Project object */ = {{
\t\t\tisa = PBXProject;
\t\t\tattributes = {{
\t\t\t\tBuildIndependentTargetsInParallel = 1;
\t\t\t\tLastSwiftUpdateCheck = 2720;
\t\t\t\tLastUpgradeCheck = 2720;
\t\t\t\tTargetAttributes = {{
\t\t\t\t\t{APP_T} = {{
\t\t\t\t\t\tCreatedOnToolsVersion = 15.3;
\t\t\t\t\t}};
\t\t\t\t\t{EXT_T} = {{
\t\t\t\t\t\tCreatedOnToolsVersion = 27.2;
\t\t\t\t\t}};
\t\t\t\t\t{WATCH_T} = {{
\t\t\t\t\t\tCreatedOnToolsVersion = 27.2;
\t\t\t\t\t}};
\t\t\t\t}};
\t\t\t}};
\t\t\tbuildConfigurationList = {PROJ_LIST};
\t\t\tcompatibilityVersion = "Xcode 14.0";
\t\t\tdevelopmentRegion = de;
\t\t\thasScannedForEncodings = 0;
\t\t\tknownRegions = (
\t\t\t\tde,
\t\t\t\ten,
\t\t\t\tBase,
\t\t\t);
\t\t\tmainGroup = {MAIN};
\t\t\tproductRefGroup = {G_PROD};
\t\t\tprojectDirPath = "";
\t\t\tprojectRoot = "";
\t\t\ttargets = (
\t\t\t\t{APP_T},
\t\t\t\t{EXT_T},
\t\t\t\t{WATCH_T},
\t\t\t);
\t\t}};
''')
    out.append("/* End PBXProject section */\n\n"
               "/* Begin PBXResourcesBuildPhase section */\n")
    out.append(phase(APP_RES, "PBXResourcesBuildPhase", "Resources",
                     app_resources))
    out.append(phase(EXT_RES, "PBXResourcesBuildPhase", "Resources", []))
    out.append(phase(WATCH_RES, "PBXResourcesBuildPhase", "Resources",
                     watch_resources))
    out.append("/* End PBXResourcesBuildPhase section */\n\n"
               "/* Begin PBXSourcesBuildPhase section */\n")
    out.append(phase(APP_SRC, "PBXSourcesBuildPhase", "Sources", app_sources))
    out.append(phase(EXT_SRC, "PBXSourcesBuildPhase", "Sources", ext_sources))
    out.append(phase(WATCH_SRC, "PBXSourcesBuildPhase", "Sources",
                     watch_sources))
    out.append("/* End PBXSourcesBuildPhase section */\n\n"
               "/* Begin PBXTargetDependency section */\n")
    out.append(f'''\t\t{DEP} /* PBXTargetDependency */ = {{
\t\t\tisa = PBXTargetDependency;
\t\t\ttarget = {EXT_T} /* ShareExtension */;
\t\t\ttargetProxy = {PROXY} /* PBXContainerItemProxy */;
\t\t}};
\t\t{WATCH_DEP} /* PBXTargetDependency */ = {{
\t\t\tisa = PBXTargetDependency;
\t\t\ttarget = {WATCH_T} /* LaufTrackerWatch */;
\t\t\ttargetProxy = {WATCH_PROXY} /* PBXContainerItemProxy */;
\t\t}};
''')
    out.append("/* End PBXTargetDependency section */\n\n"
               "/* Begin XCBuildConfiguration section */\n")
    out += [
        config(PROJ_DEBUG, "Debug", PROJ_DEBUG_SETTINGS),
        config(PROJ_RELEASE, "Release", PROJ_RELEASE_SETTINGS),
        config(APP_DEBUG, "Debug", app),
        config(APP_RELEASE, "Release", app),
        config(EXT_DEBUG, "Debug", ext),
        config(EXT_RELEASE, "Release", ext),
        config(WATCH_DEBUG, "Debug", watch),
        config(WATCH_RELEASE, "Release", watch),
    ]
    out.append("/* End XCBuildConfiguration section */\n\n"
               "/* Begin XCConfigurationList section */\n")
    config_lists = [
        (PROJ_LIST, PROJ_DEBUG, PROJ_RELEASE, 'PBXProject "LaufTracker"'),
        (APP_LIST, APP_DEBUG, APP_RELEASE, 'PBXNativeTarget "LaufTracker"'),
        (EXT_LIST, EXT_DEBUG, EXT_RELEASE,
         'PBXNativeTarget "ShareExtension"'),
        (WATCH_LIST, WATCH_DEBUG, WATCH_RELEASE,
         'PBXNativeTarget "LaufTrackerWatch"'),
    ]
    for list_id, debug, release, owner in config_lists:
        out.append(f'''\t\t{list_id} /* Build configuration list for {owner} */ = {{
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
\t\t\t\t{debug} /* Debug */,
\t\t\t\t{release} /* Release */,
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t}};
''')  # noqa: E501
    out.append(f"/* End XCConfigurationList section */\n\t}};\n"
               f"\trootObject = {PROJ} /* Project object */;\n}}\n")
    return "".join(out)


def build_scheme():
    """Return the shared LaufTracker.xcscheme text."""
    ref = (f'<BuildableReference BuildableIdentifier = "primary" '
           f'BlueprintIdentifier = "{APP_T}" '
           f'BuildableName = "LaufTracker.app" BlueprintName = "LaufTracker" '
           f'ReferencedContainer = "container:LaufTracker.xcodeproj">'
           f'</BuildableReference>')
    lldb = ('selectedDebuggerIdentifier = '
            '"Xcode.DebuggerFoundation.Debugger.LLDB" '
            'selectedLauncherIdentifier = '
            '"Xcode.DebuggerFoundation.Launcher.LLDB"')
    build_for = ('buildForTesting = "YES" buildForRunning = "YES" '
                 'buildForProfiling = "YES" buildForArchiving = "YES" '
                 'buildForAnalyzing = "YES"')
    launch = ('launchStyle = "0" useCustomWorkingDirectory = "NO" '
              'ignoresPersistentStateOnLaunch = "NO" '
              'debugDocumentVersioning = "YES" '
              'debugServiceExtension = "internal" '
              'allowLocationSimulation = "YES"')
    profile = ('shouldUseLaunchSchemeArgsEnv = "YES" savedToolIdentifier = "" '
               'useCustomWorkingDirectory = "NO" '
               'debugDocumentVersioning = "YES"')
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion = "2720" version = "1.7">
   <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry {build_for}>
            {ref}
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration = "Debug" {lldb} shouldUseLaunchSchemeArgsEnv = "YES">
   </TestAction>
   <LaunchAction buildConfiguration = "Debug" {lldb} {launch}>
      <BuildableProductRunnable runnableDebuggingMode = "0">
         {ref}
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction buildConfiguration = "Release" {profile}>
      <BuildableProductRunnable runnableDebuggingMode = "0">
         {ref}
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction buildConfiguration = "Release" revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""  # noqa: E501


def main():
    """Write project.pbxproj and the shared scheme."""
    team = sys.argv[1] if len(sys.argv) > 1 else ""
    project_dir = os.path.join(ROOT, "LaufTracker.xcodeproj")
    with open(os.path.join(project_dir, "project.pbxproj"), "w") as f:
        f.write(build_project(team))
    print("app files:", APP_FILES)

    scheme_dir = os.path.join(project_dir, "xcshareddata", "xcschemes")
    os.makedirs(scheme_dir, exist_ok=True)
    scheme_path = os.path.join(scheme_dir, "LaufTracker.xcscheme")
    with open(scheme_path, "w") as f:
        f.write(build_scheme())
    print("scheme:", scheme_path)


if __name__ == "__main__":
    main()
