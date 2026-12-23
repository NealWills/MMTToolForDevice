#
# Be sure to run `pod lib lint MMTToolForDevice.podspec' to ensure this is a
# valid spec before submitting.
#
# Any lines starting with a # are optional, but their use is encouraged
# To learn more about a Podspec see https://guides.cocoapods.org/syntax/podspec.html
#

Pod::Spec.new do |s|
  s.name             = 'MMTToolForDevice'
  s.version          = '1.0.10'
  s.summary          = 'Identify iOS devices and monitor window size and interface orientation.'

# This description is used to generate tags and improve search results.
#   * Think: What does it do? Why did you write it? What is the focus?
#   * Try to keep it short, snappy and to the point.
#   * Write the description between the DESC delimiters below.
#   * Finally, don't worry about the indent, CocoaPods strips it!

  s.description      = <<-DESC
MMTToolForDevice is a lightweight, dependency-free Swift library for iOS that
 reports the device model, screen size and device type at runtime, and observes
 window size and interface orientation changes. It maps the hardware machine
 identifier (e.g. "iPhone16,1") to a readable model, supports iOS 13.0 and
 later, and stays up to date with the latest iPhone, iPad and iPod touch models.
                       DESC

  s.homepage         = 'https://github.com/NealWills/MMTToolForDevice'
  # s.screenshots     = 'www.example.com/screenshots_1', 'www.example.com/screenshots_2'
  s.license          = { :type => 'MIT', :file => 'LICENSE' }
  s.author           = { 'NealWills' => 'nealwills93@gmail.com' }
  s.source           = { :git => 'https://github.com/NealWills/MMTToolForDevice.git', :tag => s.version.to_s }
  # s.social_media_url = 'https://twitter.com/<TWITTER_USERNAME>'

  s.ios.deployment_target = '13.0'

  s.source_files = 'MMTToolForDevice/Classes/**/*.swift'
  
  s.swift_version = '5.0'
  
  # s.resource_bundles = {
  #   'MMTToolForDevice' => ['MMTToolForDevice/Assets/*.png']
  # }

  # s.public_header_files = 'Pod/Classes/**/*.h'
  # s.frameworks = 'UIKit', 'MapKit'
  # s.dependency 'AFNetworking', '~> 2.3'
end
