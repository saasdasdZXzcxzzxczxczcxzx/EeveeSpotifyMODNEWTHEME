TARGET := iphone:clang:latest:14.0
ARCHS = arm64
INSTALL_TARGET_PROCESSES = Spotify

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = PolnochTheme

PolnochTheme_FILES = Tweak.x
PolnochTheme_CFLAGS = -fobjc-arc
PolnochTheme_FRAMEWORKS = UIKit QuartzCore
# Хуки через ObjC runtime: dylib не зависит от CydiaSubstrate/ElleKit.
PolnochTheme_LOGOS_DEFAULT_GENERATOR = internal

include $(THEOS_MAKE_PATH)/tweak.mk
