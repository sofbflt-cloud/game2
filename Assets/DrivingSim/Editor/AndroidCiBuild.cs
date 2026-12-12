#if UNITY_EDITOR
using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEngine;

namespace DrivingSim.Editor
{
    public static class AndroidCiBuild
    {
        public static void Build()
        {
            DemoContentBuilder.CreateDemoContent();
            AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);

            // Apply the included PBR city, street and station assets to the generated demo.
            RealisticArtInstaller.ApplyRealisticArt();
            AssetDatabase.SaveAssets();
            AssetDatabase.Refresh();

            const string demoScene = "Assets/DrivingSim/Scenes/Demo.unity";
            const string garageScene = "Assets/DrivingSim/Scenes/Garage.unity";
            if (!File.Exists(demoScene) || !File.Exists(garageScene))
                throw new FileNotFoundException("Generated Demo/Garage scenes are missing.");

            EditorBuildSettings.scenes = new[]
            {
                new EditorBuildSettingsScene(demoScene, true),
                new EditorBuildSettingsScene(garageScene, true)
            };

            if (!EditorUserBuildSettings.SwitchActiveBuildTarget(BuildTargetGroup.Android, BuildTarget.Android))
                throw new InvalidOperationException("Could not switch Unity to the Android build target.");

            PlayerSettings.SetScriptingBackend(NamedBuildTarget.Android, ScriptingImplementation.IL2CPP);
            PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64;
            PlayerSettings.defaultInterfaceOrientation = UIOrientation.LandscapeLeft;
            PlayerSettings.applicationIdentifier = "com.sofbflt.drivingsim";
            PlayerSettings.productName = "3D Driving Simulator";
            EditorUserBuildSettings.buildAppBundle = false;

            const string outputPath = "build/Android/3D-Driving.apk";
            Directory.CreateDirectory(Path.GetDirectoryName(outputPath));
            BuildReport report = BuildPipeline.BuildPlayer(
                EditorBuildSettings.scenes.Where(s => s.enabled).Select(s => s.path).ToArray(),
                outputPath,
                BuildTarget.Android,
                BuildOptions.None
            );

            if (report.summary.result != BuildResult.Succeeded)
                throw new InvalidOperationException(
                    $"Android APK build failed: {report.summary.result}; errors: {report.summary.totalErrors}."
                );

            Debug.Log($"DRIVING_SIM_ANDROID_APK_READY: {Path.GetFullPath(outputPath)} ({report.summary.totalSize} bytes)");
        }
    }
}
#endif
