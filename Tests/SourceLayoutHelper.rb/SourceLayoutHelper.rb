# frozen_string_literal: true
# 测试专用源码寻址；业务脚本不依赖本模块，发布夹具仍保留旧平铺名字。
require 'fileutils'
require 'digest'
require 'json'
module JobsSourceLayout
  ROOT = File.expand_path('../..', __dir__)
  # 给替身程序写真实的缓存凭据，不调用系统编译器或启动面板。
  def self.stamp_panel(source, binary)
    digests = [source, binary].map { |file| Digest::SHA256.file(file).hexdigest }
    File.write(binary + '.sha256', digests.join(' ') + "\n")
  end

  # 发布包必须独立可用。快照检查和维护使用同一份目标清单，不把单包面板当成总面板。
  def self.each_panel_resource
    scripts = File.join(ROOT, 'Scripts')
    combined = '【MacOS】联合App管理.zsh'
    gui = '【MacOS】FinderManagerGUI.zsh/【MacOS】FinderManagerGUI.zsh'
    packages = Dir[File.join(ROOT, '【MacOS】*/Scripts', combined)]
    sources = {
      'Resources/PanelSource.txt' => File.join(ROOT, '管理面板/SelectFinderExtensionFeatures.swift'),
      'Resources/RootWorker.txt' => File.join(scripts, '【MacOS】ManageFinderExtensions.zsh/【MacOS】ManageFinderExtensions.zsh'),
      'Resources/GuiBootstrap.txt' => File.join(scripts, gui),
      combined => File.join(scripts, combined, combined)
    }
    paths = ([File.join(scripts, combined)] + packages).flat_map do |directory|
      sources.map { |name, source| [source, File.join(directory, name)] }
    end
    Dir[File.join(ROOT, '【MacOS】*/Scripts/ManagementPanel.swift')].each do |panel|
      paths << [File.join(scripts, gui), File.join(File.dirname(panel), gui)]
    end
    paths.flatten.uniq.each do |path|
      raise "管理资源路径异常 #{path}" unless File.file?(path) && File.realpath(path) == path
    end
    paths.each { |source, copy| yield source, copy unless source == copy }
  end

  # 测试从真实 Xcode 工程确定功能目录，避免把中文面板标题当成模块名。
  def self.package_directory(project)
    candidates = Dir.glob(File.join(ROOT, '【MacOS】*', project + '.xcodeproj'))
    raise "找不到唯一工程 #{project}" unless candidates.length == 1
    File.basename(File.dirname(candidates.first))
  end

  def self.package_identifier(folder)
    projects = Dir.glob(File.join(folder, 'Jobs*.xcodeproj'))
    raise "找不到唯一工程 #{folder}" unless projects.length == 1
    File.basename(projects.first, '.xcodeproj')
  end

  MAP = JSON.parse(%q!{"【MacOS】新建 Harmony 模拟器/Scripts/CreateHarmonySimulator.zsh": "【MacOS】新建 Harmony 模拟器/Scripts/【MacOS】CreateHarmonySimulator.zsh/【MacOS】CreateHarmonySimulator.zsh", "【MacOS】查看当前Flutter项目工程的SDK版本/Scripts/InspectFlutterSdkVersion.zsh": "【MacOS】查看当前Flutter项目工程的SDK版本/Scripts/【MacOS】InspectFlutterSdkVersion.zsh/【MacOS】InspectFlutterSdkVersion.zsh", "【MacOS】移除执行权限（chmod -x）/Scripts/RevokeRun.zsh": "【MacOS】移除执行权限（chmod -x）/Scripts/【MacOS】RevokeRun.zsh/【MacOS】RevokeRun.zsh", "【MacOS】新建 Android 模拟器/Scripts/CreateAndroidSimulator.zsh": "【MacOS】新建 Android 模拟器/Scripts/【MacOS】CreateAndroidSimulator.zsh/【MacOS】CreateAndroidSimulator.zsh", "JobsHiddenFilesToggler/Tests/run.zsh": "JobsHiddenFilesToggler/Tests/【MacOS】run.zsh/【MacOS】run.zsh", "【MacOS】桌面模拟器与文件显示工具/Scripts/ManageDesktopTools.zsh": "【MacOS】桌面模拟器与文件显示工具/Scripts/【MacOS】ManageDesktopTools.zsh/【MacOS】ManageDesktopTools.zsh", "JobsDesktopTools/Resource/CreateAndroidSimulator.zsh": "JobsDesktopTools/Resource/【MacOS】CreateAndroidSimulator.zsh/【MacOS】CreateAndroidSimulator.zsh", "JobsDesktopTools/Resource/RepairHarmonySimulator.zsh": "JobsDesktopTools/Resource/【MacOS】RepairHarmonySimulator.zsh/【MacOS】RepairHarmonySimulator.zsh", "JobsDesktopTools/Resource/CreateIOSSimulator.zsh": "JobsDesktopTools/Resource/【MacOS】CreateIOSSimulator.zsh/【MacOS】CreateIOSSimulator.zsh", "JobsDesktopTools/Resource/RepairAndroidSimulator.zsh": "JobsDesktopTools/Resource/【MacOS】RepairAndroidSimulator.zsh/【MacOS】RepairAndroidSimulator.zsh", "JobsDesktopTools/Resource/CreateHarmonySimulator.zsh": "JobsDesktopTools/Resource/【MacOS】CreateHarmonySimulator.zsh/【MacOS】CreateHarmonySimulator.zsh", "【MacOS】Flutter 项目体检/Scripts/InspectFlutterProject.zsh": "【MacOS】Flutter 项目体检/Scripts/【MacOS】InspectFlutterProject.zsh/【MacOS】InspectFlutterProject.zsh", "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】⏳提取项目中所有的pod相关文件.command": "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】⏳提取项目中所有的pod相关文件.command/【MacOS】⏳提取项目中所有的pod相关文件.command", "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】⬆️双击更新Cocoapods本地仓库.command": "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】⬆️双击更新Cocoapods本地仓库.command/【MacOS】⬆️双击更新Cocoapods本地仓库.command", "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】自检具体的某个本地pod是否能编译通过.command": "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】自检具体的某个本地pod是否能编译通过.command/【MacOS】自检具体的某个本地pod是否能编译通过.command", "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】⬆️Pod_Update.command": "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】⬆️Pod_Update.command/【MacOS】⬆️Pod_Update.command", "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】⚙️双击禁用沙盒保证Cocoapods构建流程.command": "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】⚙️双击禁用沙盒保证Cocoapods构建流程.command/【MacOS】⚙️双击禁用沙盒保证Cocoapods构建流程.command", "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】🔍查询Xcode工程依赖关系.command": "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】🔍查询Xcode工程依赖关系.command/【MacOS】🔍查询Xcode工程依赖关系.command", "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】⚙️双击安装JobsCodeSnippets.command": "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】⚙️双击安装JobsCodeSnippets.command/【MacOS】⚙️双击安装JobsCodeSnippets.command", "【MacOS】iOS 开发辅助工具/Scripts/Tools/DispatchIOSTools.zsh": "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】DispatchIOSTools.zsh/【MacOS】DispatchIOSTools.zsh", "【MacOS】iOS 开发辅助工具/Scripts/Tools/CleanBuildArtifacts.zsh": "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】CleanBuildArtifacts.zsh/【MacOS】CleanBuildArtifacts.zsh", "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】⚙️双击更换Cocoapods源[-]CDN[+]Github.command": "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】⚙️双击更换Cocoapods源[-]CDN[+]Github.command/【MacOS】⚙️双击更换Cocoapods源[-]CDN[+]Github.command", "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】⚙️双击安装Cocoapods.command": "【MacOS】iOS 开发辅助工具/Scripts/Tools/【MacOS】⚙️双击安装Cocoapods.command/【MacOS】⚙️双击安装Cocoapods.command", "【MacOS】从终端运行 Flutter 项目/Scripts/FlutterRunner.jxa": "【MacOS】从终端运行 Flutter 项目/Scripts/FlutterRunner.jxa/FlutterRunner.jxa", "【MacOS】从终端运行 Flutter 项目/Scripts/RunFlutterProject.zsh": "【MacOS】从终端运行 Flutter 项目/Scripts/【MacOS】RunFlutterProject.zsh/【MacOS】RunFlutterProject.zsh", "【MacOS】从终端运行 Flutter 项目/Scripts/【MacOS】Flutter运行前体检.zsh/Flutter运行前体检.jxa": "【MacOS】从终端运行 Flutter 项目/Scripts/【MacOS】Flutter运行前体检.zsh/Flutter运行前体检.jxa/Flutter运行前体检.jxa", "【MacOS】从终端运行 Flutter 项目/Scripts/SimulatorCreators/CreateAndroidSimulator.zsh/CreateAndroidSimulator.zsh": "【MacOS】从终端运行 Flutter 项目/Scripts/SimulatorCreators/【MacOS】CreateAndroidSimulator.zsh/【MacOS】CreateAndroidSimulator.zsh", "【MacOS】从终端运行 Flutter 项目/Scripts/SimulatorCreators/CreateIOSSimulator.zsh/CreateIOSSimulator.zsh": "【MacOS】从终端运行 Flutter 项目/Scripts/SimulatorCreators/【MacOS】CreateIOSSimulator.zsh/【MacOS】CreateIOSSimulator.zsh", "【MacOS】从终端运行 Flutter 项目/Scripts/SimulatorCreators/CreateHarmonySimulator.zsh/CreateHarmonySimulator.zsh": "【MacOS】从终端运行 Flutter 项目/Scripts/SimulatorCreators/【MacOS】CreateHarmonySimulator.zsh/【MacOS】CreateHarmonySimulator.zsh", "【MacOS】从终端运行 Flutter 项目/Scripts/SimulatorCreators/【MacOS】模拟器启动环境.zsh/模拟器实例.jxa": "【MacOS】从终端运行 Flutter 项目/Scripts/SimulatorCreators/【MacOS】模拟器启动环境.zsh/模拟器实例.jxa/模拟器实例.jxa", "【MacOS】从终端运行 Flutter 项目/Scripts/SimulatorCreators/【MacOS】模拟器启动环境.zsh/Resources/【MacOS】鸿蒙官方更新.zsh/鸿蒙官方更新.jxa": "【MacOS】从终端运行 Flutter 项目/Scripts/SimulatorCreators/【MacOS】模拟器启动环境.zsh/Resources/【MacOS】鸿蒙官方更新.zsh/鸿蒙官方更新.jxa/鸿蒙官方更新.jxa", "【MacOS】从终端运行 Flutter 项目/Scripts/【MacOS】Flutter运行前体检.zsh/【MacOS】Flutter运行环境准备.zsh/Resources/Android/AndroidSdkSupport.zsh/AndroidSdkSupport.zsh": "【MacOS】从终端运行 Flutter 项目/Scripts/【MacOS】Flutter运行前体检.zsh/【MacOS】Flutter运行环境准备.zsh/Resources/Android/【MacOS】AndroidSdkSupport.zsh/【MacOS】AndroidSdkSupport.zsh", "【MacOS】从终端运行 Flutter 项目/Scripts/【MacOS】Flutter运行前体检.zsh/【MacOS】Flutter运行环境准备.zsh/Resources/Android/SetupFlutterPlatform.zsh/SetupFlutterPlatform.zsh": "【MacOS】从终端运行 Flutter 项目/Scripts/【MacOS】Flutter运行前体检.zsh/【MacOS】Flutter运行环境准备.zsh/Resources/Android/【MacOS】SetupFlutterPlatform.zsh/【MacOS】SetupFlutterPlatform.zsh", "【MacOS】从终端运行 Flutter 项目/Scripts/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Flutter运行前体检.jxa": "【MacOS】从终端运行 Flutter 项目/Scripts/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Flutter运行前体检.jxa/Flutter运行前体检.jxa", "【MacOS】从终端运行 Flutter 项目/Scripts/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Tools/ManageHarmonyFlutterVersion.zsh": "【MacOS】从终端运行 Flutter 项目/Scripts/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Tools/【MacOS】ManageHarmonyFlutterVersion.zsh/【MacOS】ManageHarmonyFlutterVersion.zsh", "【MacOS】从终端运行 Flutter 项目/Scripts/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Tools/CleanBuildArtifacts.zsh": "【MacOS】从终端运行 Flutter 项目/Scripts/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Tools/【MacOS】CleanBuildArtifacts.zsh/【MacOS】CleanBuildArtifacts.zsh", "【MacOS】从终端运行 Flutter 项目/Scripts/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Tools/CreateHarmonySimulator.zsh": "【MacOS】从终端运行 Flutter 项目/Scripts/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Tools/【MacOS】CreateHarmonySimulator.zsh/【MacOS】CreateHarmonySimulator.zsh", "【MacOS】拉取 Git 到最新/Scripts/PullGitRepository.zsh": "【MacOS】拉取 Git 到最新/Scripts/【MacOS】PullGitRepository.zsh/【MacOS】PullGitRepository.zsh", "【MacOS】Git 提交回退/Scripts/RollbackGitRepository.zsh": "【MacOS】Git 提交回退/Scripts/【MacOS】RollbackGitRepository.zsh/【MacOS】RollbackGitRepository.zsh", "【MacOS】授予执行权限（chmod +x）/Scripts/AuthorizeRun.zsh": "【MacOS】授予执行权限（chmod +x）/Scripts/【MacOS】AuthorizeRun.zsh/【MacOS】AuthorizeRun.zsh", "【MacOS】Flutter 自动化生产代码/Scripts/GenerateFlutterCode.zsh": "【MacOS】Flutter 自动化生产代码/Scripts/【MacOS】GenerateFlutterCode.zsh/【MacOS】GenerateFlutterCode.zsh", "【MacOS】Harmony 模拟器检测与修复/Scripts/RepairHarmonySimulator.zsh": "【MacOS】Harmony 模拟器检测与修复/Scripts/【MacOS】RepairHarmonySimulator.zsh/【MacOS】RepairHarmonySimulator.zsh", "【MacOS】安装／切换Flutter SDK/Scripts/ManageFlutterVersion.zsh": "【MacOS】安装／切换Flutter SDK/Scripts/【MacOS】ManageFlutterVersion.zsh/【MacOS】ManageFlutterVersion.zsh", "【MacOS】Android 模拟器检测与修复/Scripts/RepairAndroidSimulator.zsh": "【MacOS】Android 模拟器检测与修复/Scripts/【MacOS】RepairAndroidSimulator.zsh/【MacOS】RepairAndroidSimulator.zsh", "JobsGitProxyConfigurator/Tests/run.zsh": "JobsGitProxyConfigurator/Tests/【MacOS】run.zsh/【MacOS】run.zsh", "【MacOS】配置 Git 动态代理/Scripts/ConfigureGitDynamicProxy.command": "【MacOS】配置 Git 动态代理/Scripts/【MacOS】ConfigureGitDynamicProxy.command/【MacOS】ConfigureGitDynamicProxy.command", "【MacOS】IPA 免编译重签/Scripts/ResignIPA.command": "【MacOS】IPA 免编译重签/Scripts/【MacOS】ResignIPA.command/【MacOS】ResignIPA.command", "【MacOS】Flutter打包/Scripts/PackageFlutter.zsh": "【MacOS】Flutter打包/Scripts/【MacOS】PackageFlutter.zsh/【MacOS】PackageFlutter.zsh", "【MacOS】新建 iOS 模拟器/Scripts/CreateIOSSimulator.zsh": "【MacOS】新建 iOS 模拟器/Scripts/【MacOS】CreateIOSSimulator.zsh/【MacOS】CreateIOSSimulator.zsh", "【MacOS】Flutter 工具/Scripts/BuildSetupWindow.zsh": "【MacOS】Flutter 工具/Scripts/【MacOS】BuildSetupWindow.zsh/【MacOS】BuildSetupWindow.zsh", "【MacOS】Flutter 工具/Scripts/Tools/SetupFlutterRun.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】SetupFlutterRun.zsh/【MacOS】SetupFlutterRun.zsh", "【MacOS】Flutter 工具/Scripts/Tools/RepairAndroidSdk.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】RepairAndroidSdk.zsh/【MacOS】RepairAndroidSdk.zsh", "【MacOS】Flutter 工具/Scripts/Tools/RepairPackageImports.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】RepairPackageImports.zsh/【MacOS】RepairPackageImports.zsh", "【MacOS】Flutter 工具/Scripts/Tools/RetireLegacyFlutterMenus.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】RetireLegacyFlutterMenus.zsh/【MacOS】RetireLegacyFlutterMenus.zsh", "【MacOS】Flutter 工具/Scripts/Tools/InspectFlutterSdkVersion.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】InspectFlutterSdkVersion.zsh/【MacOS】InspectFlutterSdkVersion.zsh", "【MacOS】Flutter 工具/Scripts/Tools/SetupCreateIOSSimulator.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】SetupCreateIOSSimulator.zsh/【MacOS】SetupCreateIOSSimulator.zsh", "【MacOS】Flutter 工具/Scripts/Tools/DispatchFlutterTools.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】DispatchFlutterTools.zsh/【MacOS】DispatchFlutterTools.zsh", "【MacOS】Flutter 工具/Scripts/Tools/WrapperDistributionCache.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】WrapperDistributionCache.zsh/【MacOS】WrapperDistributionCache.zsh", "【MacOS】Flutter 工具/Scripts/Tools/FlutterRunner.jxa": "【MacOS】Flutter 工具/Scripts/Tools/FlutterRunner.jxa/FlutterRunner.jxa", "【MacOS】Flutter 工具/Scripts/Tools/AndroidSdkSupport.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】AndroidSdkSupport.zsh/【MacOS】AndroidSdkSupport.zsh", "【MacOS】Flutter 工具/Scripts/Tools/ManageFlutterVersion.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】ManageFlutterVersion.zsh/【MacOS】ManageFlutterVersion.zsh", "【MacOS】Flutter 工具/Scripts/Tools/OpenSetupWindow.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】OpenSetupWindow.zsh/【MacOS】OpenSetupWindow.zsh", "【MacOS】Flutter 工具/Scripts/Tools/DownloadProjectGradle.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】DownloadProjectGradle.zsh/【MacOS】DownloadProjectGradle.zsh", "【MacOS】Flutter 工具/Scripts/Tools/PackageFlutter.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】PackageFlutter.zsh/【MacOS】PackageFlutter.zsh", "【MacOS】Flutter 工具/Scripts/Tools/ExtractFlutterDependencies.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】ExtractFlutterDependencies.zsh/【MacOS】ExtractFlutterDependencies.zsh", "【MacOS】Flutter 工具/Scripts/Tools/ProjectEnvironment.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】ProjectEnvironment.zsh/【MacOS】ProjectEnvironment.zsh", "【MacOS】Flutter 工具/Scripts/Tools/SetupFlutterRun.jxa": "【MacOS】Flutter 工具/Scripts/Tools/SetupFlutterRun.jxa/SetupFlutterRun.jxa", "【MacOS】Flutter 工具/Scripts/Tools/ImportFlutterDependencies.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】ImportFlutterDependencies.zsh/【MacOS】ImportFlutterDependencies.zsh", "【MacOS】Flutter 工具/Scripts/Tools/ManageHarmonyFlutterVersion.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】ManageHarmonyFlutterVersion.zsh/【MacOS】ManageHarmonyFlutterVersion.zsh", "【MacOS】Flutter 工具/Scripts/Tools/ProjectDependencies.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】ProjectDependencies.zsh/【MacOS】ProjectDependencies.zsh", "【MacOS】Flutter 工具/Scripts/Tools/SetupHomebrew.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】SetupHomebrew.zsh/【MacOS】SetupHomebrew.zsh", "【MacOS】Flutter 工具/Scripts/Tools/SetupFlutterProject.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】SetupFlutterProject.zsh/【MacOS】SetupFlutterProject.zsh", "【MacOS】Flutter 工具/Scripts/Tools/GenerateFlutterCode.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】GenerateFlutterCode.zsh/【MacOS】GenerateFlutterCode.zsh", "【MacOS】Flutter 工具/Scripts/Tools/RunFlutterProject.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】RunFlutterProject.zsh/【MacOS】RunFlutterProject.zsh", "【MacOS】Flutter 工具/Scripts/Tools/SetupFlutterPlatform.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】SetupFlutterPlatform.zsh/【MacOS】SetupFlutterPlatform.zsh", "【MacOS】Flutter 工具/Scripts/Tools/InspectFlutterProject.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】InspectFlutterProject.zsh/【MacOS】InspectFlutterProject.zsh", "【MacOS】Flutter 工具/Scripts/Tools/ArchiveProjectDependencies.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】ArchiveProjectDependencies.zsh/【MacOS】ArchiveProjectDependencies.zsh", "【MacOS】Flutter 工具/Scripts/Tools/CleanBuildArtifacts.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】CleanBuildArtifacts.zsh/【MacOS】CleanBuildArtifacts.zsh", "【MacOS】Flutter 工具/Scripts/Tools/FetchProjectDependencies.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】FetchProjectDependencies.zsh/【MacOS】FetchProjectDependencies.zsh", "【MacOS】Flutter 工具/Scripts/Tools/SetupCreateAndroidSimulator.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】SetupCreateAndroidSimulator.zsh/【MacOS】SetupCreateAndroidSimulator.zsh", "【MacOS】Flutter 工具/Scripts/Tools/ManageProjectJava.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】ManageProjectJava.zsh/【MacOS】ManageProjectJava.zsh", "【MacOS】Flutter 工具/Scripts/Tools/SetupCreateHarmonySimulator.zsh/SetupCreateHarmonySimulator.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】SetupCreateHarmonySimulator.zsh/【MacOS】SetupCreateHarmonySimulator.zsh", "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】Flutter运行前体检.zsh/Flutter运行前体检.jxa": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】Flutter运行前体检.zsh/Flutter运行前体检.jxa/Flutter运行前体检.jxa", "【MacOS】Flutter 工具/Scripts/Tools/SimulatorCreators/【MacOS】模拟器启动环境.zsh/模拟器实例.jxa": "【MacOS】Flutter 工具/Scripts/Tools/SimulatorCreators/【MacOS】模拟器启动环境.zsh/模拟器实例.jxa/模拟器实例.jxa", "【MacOS】Flutter 工具/Scripts/Tools/SimulatorCreators/【MacOS】模拟器启动环境.zsh/Resources/【MacOS】鸿蒙官方更新.zsh/鸿蒙官方更新.jxa": "【MacOS】Flutter 工具/Scripts/Tools/SimulatorCreators/【MacOS】模拟器启动环境.zsh/Resources/【MacOS】鸿蒙官方更新.zsh/鸿蒙官方更新.jxa/鸿蒙官方更新.jxa", "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】Flutter运行前体检.zsh/【MacOS】Flutter运行环境准备.zsh/Resources/Android/AndroidSdkSupport.zsh/AndroidSdkSupport.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】Flutter运行前体检.zsh/【MacOS】Flutter运行环境准备.zsh/Resources/Android/【MacOS】AndroidSdkSupport.zsh/【MacOS】AndroidSdkSupport.zsh", "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】Flutter运行前体检.zsh/【MacOS】Flutter运行环境准备.zsh/Resources/Android/SetupFlutterPlatform.zsh/SetupFlutterPlatform.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】Flutter运行前体检.zsh/【MacOS】Flutter运行环境准备.zsh/Resources/Android/【MacOS】SetupFlutterPlatform.zsh/【MacOS】SetupFlutterPlatform.zsh", "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Flutter运行前体检.jxa": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Flutter运行前体检.jxa/Flutter运行前体检.jxa", "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Tools/ManageHarmonyFlutterVersion.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Tools/【MacOS】ManageHarmonyFlutterVersion.zsh/【MacOS】ManageHarmonyFlutterVersion.zsh", "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Tools/CleanBuildArtifacts.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Tools/【MacOS】CleanBuildArtifacts.zsh/【MacOS】CleanBuildArtifacts.zsh", "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Tools/CreateHarmonySimulator.zsh": "【MacOS】Flutter 工具/Scripts/Tools/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/Resources/Tools/【MacOS】CreateHarmonySimulator.zsh/【MacOS】CreateHarmonySimulator.zsh", "【MacOS】提取 Flutter Pub 依赖/Scripts/ExtractFlutterDependencies.zsh": "【MacOS】提取 Flutter Pub 依赖/Scripts/【MacOS】ExtractFlutterDependencies.zsh/【MacOS】ExtractFlutterDependencies.zsh", "【MacOS】IDE 项目工具 ／ Git操作/Scripts/ManageProjectTools.zsh": "【MacOS】IDE 项目工具 ／ Git操作/Scripts/【MacOS】ManageProjectTools.zsh/【MacOS】ManageProjectTools.zsh", "【MacOS】用终端打开/Scripts/FileVolumes.zsh": "【MacOS】用终端打开/Scripts/【MacOS】FileVolumes.zsh/【MacOS】FileVolumes.zsh", "【MacOS】用终端打开/Scripts/CleanBuildArtifacts.zsh": "【MacOS】用终端打开/Scripts/【MacOS】CleanBuildArtifacts.zsh/【MacOS】CleanBuildArtifacts.zsh", "【MacOS】用终端打开/Scripts/ViewFileContent.zsh": "【MacOS】用终端打开/Scripts/【MacOS】ViewFileContent.zsh/【MacOS】ViewFileContent.zsh"}!).freeze
  FLAT_NAMES = MAP.map { |old, current| [File.basename(current), File.basename(old)] }.to_h.freeze
  SHELL = <<~'JOBS_NATIVE_LAYOUT'
    # JOBS_SOURCE_LAYOUT_V1：源码同名包装与发布旧平铺目录分别解析，不改变运行时资源名。
    # 保留实际文件路径；只有源码同名包装才向上还原原资源目录。
    jobs_layout_directory() {
      local file="${1:A}" directory="${1:A:h}" levels="${2:-0}"
      [[ "${directory:t}" != "${file:t}" ]] || directory="${directory:h}"
      while (( levels > 0 )); do
        directory="${directory:h}"
        (( levels -= 1 ))
      done
      print -r -- "$directory"
    }
    # 优先兼容已发布的平铺文件，再尝试源码中的同名包装；不跟随链接文件。
    jobs_layout_file() {
      local file="$1" directory="${1:h}" name="${1:t}" candidate="" prefixed=""
      if [[ -f "$file" && ! -L "$file" ]]; then
        print -r -- "$file"
        return 0
      fi
      case "$name" in
        EnableFinderExtension.zsh) prefixed="【MacOS@Xcode】$name" ;;
        *.zsh|*.command|*.sh) [[ "$name" == '【MacOS'* ]] && prefixed="$name" || prefixed="【MacOS】$name" ;;
        *.jxa) prefixed="$name" ;;
        *) print -r -- "$file"; return 0 ;;
      esac
      [[ "${directory:t}" != "$name" ]] || directory="${directory:h}"
      candidate="$directory/$prefixed/$prefixed"
      if [[ ! -L "$directory/$prefixed" && -f "$candidate" && ! -L "$candidate" ]]; then
        print -r -- "$candidate"
      else
        print -r -- "$file"
      fi
    }
  JOBS_NATIVE_LAYOUT
  def self.file(path)
    relative = path.to_s.start_with?(ROOT + '/') ? path.to_s[(ROOT.length + 1)..-1] : nil
    relative && MAP[relative] ? File.join(ROOT, MAP.fetch(relative)) : path
  end
  def self.directory(path)
    relative = path.to_s.start_with?(ROOT + '/') ? path.to_s[(ROOT.length + 1)..-1] : nil
    old = relative && MAP.key(relative)
    old && File.basename(File.dirname(old)) != File.basename(old) ? File.dirname(File.dirname(path)) : File.dirname(path)
  end
  def self.copy(source, destination, **options)
    source = file(source)
    name = FLAT_NAMES.fetch(File.basename(source), File.basename(source))
    destination = File.join(destination, name) if File.directory?(destination)
    FileUtils.cp(source, destination, **options)
  end
  def self.shell(source)
    names = MAP.keys.map { |p| File.basename(p) }.uniq.sort_by { |p| -p.length }
    pattern = /"([^"\n]*\/(?:#{names.map { |p| Regexp.escape(p) }.join('|')}))"/
    prepared = source.lines.map { |line| line.include?("jobs_layout_file") || line.include?("jobs_layout_directory") ? line : line.gsub(pattern) { |path| '"$(jobs_layout_file "' + Regexp.last_match(1) + '")"' } }.join
    prepared = prepared.gsub('${JOBS_TEST_SCRIPT:h}', '$(jobs_layout_directory "$JOBS_TEST_SCRIPT")')
    SHELL + "\n" + prepared
  end
end
