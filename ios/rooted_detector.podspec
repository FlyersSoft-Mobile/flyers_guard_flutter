Pod::Spec.new do |s|
  s.name             = 'rooted_detector'
  s.version          = '0.1.0'
  s.summary          = 'Flutter bridge over the prebuilt RootedDetector iOS SDK (jailbreak detection).'
  s.description      = <<-DESC
A thin Flutter method-channel bridge over the prebuilt RootedDetector.xcframework.
The jailbreak-detection logic ships as a compiled binary framework; no native
detection source is distributed in this package.
                       DESC
  s.homepage         = 'https://github.com/FlyersSoft-Mobile/rooted_detector_flutter'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'FlyersSoft' => 'mobile@flyerssoft.com' }
  s.source           = { :path => '.' }
  # Same sources as the Swift package (rooted_detector/Package.swift).
  s.source_files     = 'rooted_detector/Sources/rooted_detector/**/*.swift'
  s.dependency 'Flutter'
  s.platform = :ios, '12.0'

  # Prebuilt detection SDK, vendored as a binary XCFramework.
  s.vendored_frameworks = 'rooted_detector/Frameworks/RootedDetector.xcframework'

  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
