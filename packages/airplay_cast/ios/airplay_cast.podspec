Pod::Spec.new do |s|
  s.name             = 'airplay_cast'
  s.version          = '0.1.0'
  s.summary          = 'AirPlay video to an Apple TV, for apps that do not play through AVFoundation.'
  s.description      = <<-DESC
Hands a stream URL to a native AVPlayer with external playback enabled, so an
Apple TV can pull and decode it. Used by Free IPTV Player, which decodes
locally with libmpv and therefore has nothing AirPlay could otherwise forward.
                       DESC
  s.homepage         = 'https://github.com/JuananGarcia/freeIPTVplayer'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Free IPTV Player contributors' => 'https://github.com/JuananGarcia/freeIPTVplayer' }
  s.source           = { :path => '.' }
  s.source_files = 'Classes/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '14.0'
  s.frameworks = 'AVFoundation', 'AVKit'

  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
