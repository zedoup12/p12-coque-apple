Pod::Spec.new do |s|
  s.name           = 'P12Web'
  s.version        = '1.0.0'
  s.summary        = 'Affiche le site P12Stream dans une appli Apple TV'
  s.author         = 'P12Stream'
  s.homepage       = 'https://github.com/zedoup12/p12-coque-apple'
  s.license        = 'MIT'
  s.platforms      = { :ios => '16.4', :tvos => '16.4' }
  s.swift_version  = '5.9'
  s.source         = { :path => '.' }
  s.static_framework = true
  s.dependency 'ExpoModulesCore'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.source_files = '**/*.{h,m,swift}'
  s.public_header_files = '**/*.h'
end
