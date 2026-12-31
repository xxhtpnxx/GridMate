TARGET := iphone:clang:latest:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = GridMate
GridMate_FILES = Tweak.x GMEditor.m GMWidgets.m
GridMate_FRAMEWORKS = UIKit QuartzCore LocalAuthentication
GridMate_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += gridmateprefs
include $(THEOS_MAKE_PATH)/aggregate.mk
