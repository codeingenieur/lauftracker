"""NOTFALL-WERKZEUG: Erzeugt LaufTracker.xcodeproj/project.pbxproj (objectVersion 56) samt geteiltem Schema neu.

Im Normalfall ist Xcode die Quelle der Wahrheit für die Projektdatei – neue Dateien in Xcode hinzufügen.
Dieses Skript nur benutzen, wenn die Projektdatei kaputt ist. Es nimmt alle .swift-Dateien aus LaufTracker/,
Shared/ und ShareExtension/ auf. Aufruf: python3 tools/gen_pbxproj.py [TEAM_ID]
"""
import itertools, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
counter = itertools.count(1)
def nid():
    return "4C1C%020X" % next(counter)

app_files = sorted(f for f in os.listdir(f"{ROOT}/LaufTracker") if f.endswith(".swift"))
shared_files = ["SharedStore.swift"]
ext_files = ["ShareViewController.swift"]

o = {}  # id -> text
fr = {}  # (group, name) -> id
def fileref(group, name, ftype):
    i = nid(); fr[(group, name)] = i
    o[i] = f'{i} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = {ftype}; path = {name}; sourceTree = "<group>"; }};'
    return i

APP_PROD, EXT_PROD = nid(), nid()
o[APP_PROD] = f'{APP_PROD} /* LaufTracker.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = LaufTracker.app; sourceTree = BUILT_PRODUCTS_DIR; }};'
o[EXT_PROD] = f'{EXT_PROD} /* ShareExtension.appex */ = {{isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = ShareExtension.appex; sourceTree = BUILT_PRODUCTS_DIR; }};'

for f in app_files: fileref("LaufTracker", f, "sourcecode.swift")
for f in shared_files: fileref("Shared", f, "sourcecode.swift")
for f in ext_files: fileref("ShareExtension", f, "sourcecode.swift")
fileref("ShareExtension", "Info.plist", "text.plist.xml")
fileref("ShareExtension", "ShareExtension.entitlements", "text.plist.entitlements")
fileref("Config", "Info.plist", "text.plist.xml")
fileref("Config", "LaufTracker.entitlements", "text.plist.entitlements")
fileref("LaufTracker", "Assets.xcassets", "folder.assetcatalog")

buildfiles = {}
def bf(ref, name, phase, settings=""):
    i = nid()
    buildfiles[i] = f'{i} /* {name} in {phase} */ = {{isa = PBXBuildFile; fileRef = {ref} /* {name} */; {settings}}};'
    return i

app_src = [bf(fr[("LaufTracker", f)], f, "Sources") for f in app_files] + \
          [bf(fr[("Shared", f)], f, "Sources") for f in shared_files]
ext_src = [bf(fr[("ShareExtension", f)], f, "Sources") for f in ext_files] + \
          [bf(fr[("Shared", f)], f, "Sources") for f in shared_files]
app_res = [bf(fr[("LaufTracker", "Assets.xcassets")], "Assets.xcassets", "Resources")]
embed = bf(EXT_PROD, "ShareExtension.appex", "Embed Foundation Extensions",
           "settings = {ATTRIBUTES = (RemoveHeadersOnCopy, ); }; ")

(MAIN, G_APP, G_SHARED, G_EXT, G_CFG, G_PROD, APP_T, EXT_T, PROJ,
 APP_SRC, APP_FW, APP_RES, APP_EMBED, EXT_SRC, EXT_FW, EXT_RES,
 PROXY, DEP, PL, APP_TL, EXT_TL, PD, PR, AD, AR, ED, ER) = [nid() for _ in range(27)]

def lst(ids, names=None):
    return "".join(f"\t\t\t\t{i},\n" for i in ids)

def group(gid, name, children, path=True):
    p = f"\t\t\tpath = {name};\n" if path else f"\t\t\tname = {name};\n"
    return f'''\t\t{gid} /* {name} */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{lst(children)}\t\t\t);
{p}\t\t\tsourceTree = "<group>";
\t\t}};
'''

def phase(pid, isa, name, files, extra=""):
    return f'''\t\t{pid} /* {name} */ = {{
\t\t\tisa = {isa};
\t\t\tbuildActionMask = 2147483647;
{extra}\t\t\tfiles = (
{lst(files)}\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
'''

def target(tid, name, tl, phases, deps, prod, ptype):
    return f'''\t\t{tid} /* {name} */ = {{
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = {tl};
\t\t\tbuildPhases = (
{lst(phases)}\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
{lst(deps)}\t\t\t);
\t\t\tname = {name};
\t\t\tproductName = {name};
\t\t\tproductReference = {prod};
\t\t\tproductType = "{ptype}";
\t\t}};
'''

def cfg(cid, name, settings):
    body = "".join(f"\t\t\t\t{k} = {v};\n" for k, v in settings)
    return f'''\t\t{cid} /* {name} */ = {{
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {{
{body}\t\t\t}};
\t\t\tname = {name};
\t\t}};
'''

proj_common = [("ALWAYS_SEARCH_USER_PATHS", "NO"), ("CLANG_ENABLE_MODULES", "YES"), ("CLANG_ENABLE_OBJC_ARC", "YES"),
               ("COPY_PHASE_STRIP", "NO"), ("ENABLE_STRICT_OBJC_MSGSEND", "YES"), ("GCC_C_LANGUAGE_STANDARD", "gnu17"),
               ("GCC_NO_COMMON_BLOCKS", "YES"), ("IPHONEOS_DEPLOYMENT_TARGET", "17.0"), ("SDKROOT", "iphoneos")]
proj_debug = proj_common + [("DEBUG_INFORMATION_FORMAT", "dwarf"), ("ENABLE_TESTABILITY", "YES"), ("GCC_DYNAMIC_NO_PIC", "NO"),
              ("GCC_OPTIMIZATION_LEVEL", "0"), ("GCC_PREPROCESSOR_DEFINITIONS", '(\n\t\t\t\t\t"DEBUG=1",\n\t\t\t\t\t"$(inherited)",\n\t\t\t\t)'),
              ("ONLY_ACTIVE_ARCH", "YES"), ("SWIFT_ACTIVE_COMPILATION_CONDITIONS", '"DEBUG $(inherited)"'),
              ("SWIFT_OPTIMIZATION_LEVEL", '"-Onone"')]
proj_release = proj_common + [("DEBUG_INFORMATION_FORMAT", '"dwarf-with-dsym"'), ("ENABLE_NS_ASSERTIONS", "NO"),
                ("SWIFT_COMPILATION_MODE", "wholemodule"), ("VALIDATE_PRODUCT", "YES")]
common_target = [("CODE_SIGN_STYLE", "Automatic"), ("CURRENT_PROJECT_VERSION", "1"), ("GENERATE_INFOPLIST_FILE", "YES"),
                 ("INFOPLIST_KEY_CFBundleDisplayName", "LaufTracker"), ("MARKETING_VERSION", "1.0"),
                 ("PRODUCT_NAME", '"$(TARGET_NAME)"'), ("SWIFT_EMIT_LOC_STRINGS", "YES"), ("SWIFT_VERSION", "5.0"),
                 ("TARGETED_DEVICE_FAMILY", "1")]
app_target = common_target + [
    ("ASSETCATALOG_COMPILER_APPICON_NAME", "AppIcon"), ("CODE_SIGN_ENTITLEMENTS", "Config/LaufTracker.entitlements"), ("ENABLE_PREVIEWS", "YES"),
    ("INFOPLIST_FILE", "Config/Info.plist"),
    ("INFOPLIST_KEY_NSLocationWhenInUseUsageDescription", '"Zeichnet deine Laufstrecke auf."'),
    ("INFOPLIST_KEY_NSHealthShareUsageDescription", '"Liest deine Apple-Watch-Trainings, Puls und Cardiofitness, um Belastung und Fitness anzuzeigen."'),
    ("INFOPLIST_KEY_NSLocationAlwaysAndWhenInUseUsageDescription", '"Zeichnet deine Laufstrecke auch bei gesperrtem Display auf."'),
    ("INFOPLIST_KEY_UIApplicationSceneManifest_Generation", "YES"),
    ("INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents", "YES"),
    ("INFOPLIST_KEY_UILaunchScreen_Generation", "YES"),
    ("INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone", "UIInterfaceOrientationPortrait"),
    ("LD_RUNPATH_SEARCH_PATHS", '(\n\t\t\t\t\t"$(inherited)",\n\t\t\t\t\t"@executable_path/Frameworks",\n\t\t\t\t)'),
    ("PRODUCT_BUNDLE_IDENTIFIER", "de.tobias.lauftracker")]
ext_target = common_target + [
    ("CODE_SIGN_ENTITLEMENTS", "ShareExtension/ShareExtension.entitlements"),
    ("INFOPLIST_FILE", "ShareExtension/Info.plist"),
    ("LD_RUNPATH_SEARCH_PATHS", '(\n\t\t\t\t\t"$(inherited)",\n\t\t\t\t\t"@executable_path/Frameworks",\n\t\t\t\t\t"@executable_path/../../Frameworks",\n\t\t\t\t)'),
    ("PRODUCT_BUNDLE_IDENTIFIER", "de.tobias.lauftracker.share"), ("SKIP_INSTALL", "YES")]

team = sys.argv[1] if len(sys.argv) > 1 else ""
if team:
    app_target.append(("DEVELOPMENT_TEAM", team)); ext_target.append(("DEVELOPMENT_TEAM", team))
app_target.sort(); ext_target.sort()

out = ["// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {\n\t};\n\tobjectVersion = 56;\n\tobjects = {\n\n"]
out.append("/* Begin PBXBuildFile section */\n")
out += [f"\t\t{t}\n" for t in buildfiles.values()]
out.append("/* End PBXBuildFile section */\n\n/* Begin PBXContainerItemProxy section */\n")
out.append(f'''\t\t{PROXY} /* PBXContainerItemProxy */ = {{
\t\t\tisa = PBXContainerItemProxy;
\t\t\tcontainerPortal = {PROJ} /* Project object */;
\t\t\tproxyType = 1;
\t\t\tremoteGlobalIDString = {EXT_T};
\t\t\tremoteInfo = ShareExtension;
\t\t}};
''')
out.append("/* End PBXContainerItemProxy section */\n\n/* Begin PBXCopyFilesBuildPhase section */\n")
out.append(phase(APP_EMBED, "PBXCopyFilesBuildPhase", "Embed Foundation Extensions", [embed],
                 '\t\t\tdstPath = "";\n\t\t\tdstSubfolderSpec = 13;\n\t\t\tname = "Embed Foundation Extensions";\n'))
out.append("/* End PBXCopyFilesBuildPhase section */\n\n/* Begin PBXFileReference section */\n")
out += [f"\t\t{t}\n" for t in o.values()]
out.append("/* End PBXFileReference section */\n\n/* Begin PBXFrameworksBuildPhase section */\n")
out.append(phase(APP_FW, "PBXFrameworksBuildPhase", "Frameworks", []))
out.append(phase(EXT_FW, "PBXFrameworksBuildPhase", "Frameworks", []))
out.append("/* End PBXFrameworksBuildPhase section */\n\n/* Begin PBXGroup section */\n")
out.append(f'''\t\t{MAIN} = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{lst([G_APP, G_SHARED, G_EXT, G_CFG, G_PROD])}\t\t\t);
\t\t\tsourceTree = "<group>";
\t\t}};
''')
out.append(group(G_APP, "LaufTracker", [fr[("LaufTracker", "Assets.xcassets")]] + [fr[("LaufTracker", f)] for f in app_files]))
out.append(group(G_SHARED, "Shared", [fr[("Shared", f)] for f in shared_files]))
out.append(group(G_EXT, "ShareExtension", [fr[("ShareExtension", f)] for f in ext_files + ["Info.plist", "ShareExtension.entitlements"]]))
out.append(group(G_CFG, "Config", [fr[("Config", "Info.plist")], fr[("Config", "LaufTracker.entitlements")]]))
out.append(group(G_PROD, "Products", [APP_PROD, EXT_PROD], path=False))
out.append("/* End PBXGroup section */\n\n/* Begin PBXNativeTarget section */\n")
out.append(target(APP_T, "LaufTracker", APP_TL, [APP_SRC, APP_FW, APP_RES, APP_EMBED], [DEP], APP_PROD, "com.apple.product-type.application"))
out.append(target(EXT_T, "ShareExtension", EXT_TL, [EXT_SRC, EXT_FW, EXT_RES], [], EXT_PROD, "com.apple.product-type.app-extension"))
out.append("/* End PBXNativeTarget section */\n\n/* Begin PBXProject section */\n")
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
\t\t\t\t}};
\t\t\t}};
\t\t\tbuildConfigurationList = {PL};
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
\t\t\t);
\t\t}};
''')
out.append("/* End PBXProject section */\n\n/* Begin PBXResourcesBuildPhase section */\n")
out.append(phase(APP_RES, "PBXResourcesBuildPhase", "Resources", app_res))
out.append(phase(EXT_RES, "PBXResourcesBuildPhase", "Resources", []))
out.append("/* End PBXResourcesBuildPhase section */\n\n/* Begin PBXSourcesBuildPhase section */\n")
out.append(phase(APP_SRC, "PBXSourcesBuildPhase", "Sources", app_src))
out.append(phase(EXT_SRC, "PBXSourcesBuildPhase", "Sources", ext_src))
out.append("/* End PBXSourcesBuildPhase section */\n\n/* Begin PBXTargetDependency section */\n")
out.append(f'''\t\t{DEP} /* PBXTargetDependency */ = {{
\t\t\tisa = PBXTargetDependency;
\t\t\ttarget = {EXT_T} /* ShareExtension */;
\t\t\ttargetProxy = {PROXY} /* PBXContainerItemProxy */;
\t\t}};
''')
out.append("/* End PBXTargetDependency section */\n\n/* Begin XCBuildConfiguration section */\n")
out += [cfg(PD, "Debug", proj_debug), cfg(PR, "Release", proj_release),
        cfg(AD, "Debug", app_target), cfg(AR, "Release", app_target),
        cfg(ED, "Debug", ext_target), cfg(ER, "Release", ext_target)]
out.append("/* End XCBuildConfiguration section */\n\n/* Begin XCConfigurationList section */\n")
for lid, a, b, nm in [(PL, PD, PR, 'PBXProject "LaufTracker"'), (APP_TL, AD, AR, 'PBXNativeTarget "LaufTracker"'),
                      (EXT_TL, ED, ER, 'PBXNativeTarget "ShareExtension"')]:
    out.append(f'''\t\t{lid} /* Build configuration list for {nm} */ = {{
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
\t\t\t\t{a} /* Debug */,
\t\t\t\t{b} /* Release */,
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t}};
''')
out.append(f"/* End XCConfigurationList section */\n\t}};\n\trootObject = {PROJ} /* Project object */;\n}}\n")
open(f"{ROOT}/LaufTracker.xcodeproj/project.pbxproj", "w").write("".join(out))
print("app files:", app_files)

scheme_dir = f"{ROOT}/LaufTracker.xcodeproj/xcshareddata/xcschemes"
os.makedirs(scheme_dir, exist_ok=True)
ref = (f'<BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{APP_T}" '
       f'BuildableName = "LaufTracker.app" BlueprintName = "LaufTracker" '
       f'ReferencedContainer = "container:LaufTracker.xcodeproj"></BuildableReference>')
scheme = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion = "2720" version = "1.7">
   <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting = "YES" buildForRunning = "YES" buildForProfiling = "YES" buildForArchiving = "YES" buildForAnalyzing = "YES">
            {ref}
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv = "YES">
   </TestAction>
   <LaunchAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle = "0" useCustomWorkingDirectory = "NO" ignoresPersistentStateOnLaunch = "NO" debugDocumentVersioning = "YES" debugServiceExtension = "internal" allowLocationSimulation = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         {ref}
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction buildConfiguration = "Release" shouldUseLaunchSchemeArgsEnv = "YES" savedToolIdentifier = "" useCustomWorkingDirectory = "NO" debugDocumentVersioning = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         {ref}
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction buildConfiguration = "Release" revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""
open(f"{scheme_dir}/LaufTracker.xcscheme", "w").write(scheme)
print("scheme:", f"{scheme_dir}/LaufTracker.xcscheme")
