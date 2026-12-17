TARGET := iphone:clang:latest:15.0
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = GridMatePrefs
GridMatePrefs_FILES = GMRootListController.m GMPairsController.m
GridMatePrefs_FRAMEWORKS = UIKit
GridMatePrefs_PRIVATE_FRAMEWORKS = Preferences FrontBoardServices SpringBoardServices
GridMatePrefs_INSTALL_PATH = /Library/PreferenceBundles
GridMatePrefs_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/bundle.mk
